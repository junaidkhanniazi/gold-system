// scripts/qa/api_extra.mjs — supplementary checks: quota, plan visibility,
// mobile-gate evidence, blog XSS (INJ-01), AUTH-03 runtime revocation, FK/cascade.
import mysql from "mysql2/promise";
const BASE = process.env.BASE || "http://localhost:3000/api/v1";
const db = await mysql.createConnection({ host: "127.0.0.1", port: 3307, user: "root", password: "", database: "gold_db" });
const dbq = async (s, p = []) => (await db.query(s, p))[0];
const results = [];
let cur = "";
const section = (n) => { cur = n; console.log(`\n===== ${n} =====`); };
const check = (name, cond, detail = "") => { results.push({ section: cur, name, pass: !!cond, detail: String(detail) }); console.log(`  ${cond ? "✅ PASS" : "❌ FAIL"}  ${name}${detail ? "  → " + detail : ""}`); };
async function api(method, path, { token, body } = {}) {
  const headers = {}; if (token) headers.Authorization = `Bearer ${token}`;
  let payload; if (body !== undefined) { headers["Content-Type"] = "application/json"; payload = JSON.stringify(body); }
  const res = await fetch(BASE + path, { method, headers, body: payload });
  const t = await res.text(); let d; try { d = JSON.parse(t); } catch { d = t; }
  return { status: res.status, data: d };
}
const login = async (email) => (await api("POST", "/auth/login", { body: { login: email, password: "Test@1234" } })).data?.token;

try {
  const basic = await login("qa.basic@test.local");
  const pro = await login("qa.pro@test.local");
  const ent = await login("qa.enterprise@test.local");
  const admin = (await api("POST", "/auth/admin/login", { body: { email: "admin@assan-jewel.local", password: "admin123" } })).data?.token;

  section("PLAN VISIBILITY — GET /subscriptions/me per tier (BUG-05: hasMobileApp surfaced)");
  for (const [k, tkn, wantBackup, wantMobile] of [["basic", basic, 0, 0], ["pro", pro, 1, 1], ["enterprise", ent, 1, 1]]) {
    const r = await api("GET", "/subscriptions/me", { token: tkn });
    const sub = r.data?.subscription || r.data;
    const hob = sub?.hasOnlineBackup;
    const hma = sub?.hasMobileApp;
    check(`${k} /me → correct plan, hasOnlineBackup=${wantBackup}`, r.status === 200 && Number(hob) === wantBackup, `status ${r.status}, plan=${sub?.planName || sub?.name}, hasOnlineBackup=${hob}`);
    check(`${k} /me → hasMobileApp=${wantMobile} (BUG-05 surfaced)`, hma !== undefined && Number(hma) === wantMobile, `hasMobileApp=${hma}`);
  }

  section("FIXES RE-VERIFICATION");
  // BUG-04: public plans reachable without a token + includes hasMobileApp
  {
    const r = await api("GET", "/subscriptions/plans");
    const plans = r.data?.plans;
    const hasFlag = Array.isArray(plans) && plans.every((p) => p.hasMobileApp !== undefined);
    check("BUG-04 GET /subscriptions/plans (no token) → 200", r.status === 200 && Array.isArray(plans), `status ${r.status}`);
    check("BUG-04/05 public plans include hasMobileApp", hasFlag, hasFlag ? "present" : "missing");
  }
  // BUG-01: barcode collision returns 409, does NOT overwrite the first item
  {
    const a = await api("POST", "/items", { token: ent, body: { name: "BarA", quantity: 1, barcode: "FIX-BC-1" } });
    const aId = a.data?.item?.id;
    const b = await api("POST", "/items", { token: ent, body: { name: "BarB", quantity: 1, barcode: "FIX-BC-1" } });
    check("BUG-01 duplicate barcode → 409 (no silent overwrite)", b.status === 409, `status ${b.status}`);
    const aStill = (await dbq("SELECT name FROM jewellery_items WHERE id=?", [aId]))[0];
    check("BUG-01 original item intact (name still 'BarA')", aStill?.name === "BarA", `name=${aStill?.name}`);
    if (aId) await dbq("DELETE FROM jewellery_items WHERE id=?", [aId]);
  }
  // BUG-02: partial update preserves omitted fields
  {
    const c = await api("POST", "/items", { token: ent, body: { name: "PartialTest", quantity: 3, barcode: "FIX-BC-2", tagNumber: "FIX-TAG-2", purity: "22k" } });
    const id = c.data?.item?.id;
    await api("PUT", `/items/${id}`, { token: ent, body: { name: "PartialTest v2", quantity: 3 } });
    const row = (await dbq("SELECT barcode,tagNumber,purity FROM jewellery_items WHERE id=?", [id]))[0];
    check("BUG-02 partial update preserves barcode/tag/purity", row?.barcode === "FIX-BC-2" && row?.tagNumber === "FIX-TAG-2" && row?.purity === "22k", `barcode=${row?.barcode}, tag=${row?.tagNumber}, purity=${row?.purity}`);
    if (id) await dbq("DELETE FROM jewellery_items WHERE id=?", [id]);
  }

  section("B1 — upload validation (reject SVG / spoofed image, accept real PNG)");
  {
    async function upload(itemId, filename, mime, bytes) {
      const fd = new FormData();
      fd.append("image", new Blob([bytes], { type: mime }), filename);
      const r = await fetch(`${BASE}/items/${itemId}/images`, {
        method: "POST", headers: { Authorization: `Bearer ${ent}` }, body: fd,
      });
      return r.status;
    }
    const ci = await api("POST", "/items", { token: ent, body: { name: "UploadTest", quantity: 1 } });
    const itemId = ci.data?.item?.id;
    const svg = await upload(itemId, "x.svg", "image/svg+xml", "<svg onload=alert(1)></svg>");
    check("B1 reject SVG upload → 400", svg === 400, `status ${svg}`);
    const spoof = await upload(itemId, "x.png", "image/png", "this is not a real image");
    check("B1 reject spoofed image (bad magic bytes) → 400", spoof === 400, `status ${spoof}`);
    const realPng = Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a, 0, 0, 0, 0]);
    const ok = await upload(itemId, "real.png", "image/png", realPng);
    check("B1 accept real PNG → 200", ok === 200, `status ${ok}`);
    if (itemId) await dbq("DELETE FROM jewellery_items WHERE id=?", [itemId]);
  }

  section("INJ-01 — blog JSON-LD / stored XSS escaping");
  const xss = `XSS</script><script>alert(1)</script>`;
  const cb = await api("POST", "/admin/blogs", { token: admin, body: { title: xss, content: "# body", status: "published", seoDescription: xss } });
  const slug = cb.data?.slug; const bid = cb.data?.blogId ?? cb.data?.id;
  if (slug) {
    const html = await (await fetch(`http://localhost:3000/blogs/${slug}`)).text();
    const hasRawBreakout = html.includes("</script><script>alert(1)</script>");
    check("INJ-01 public blog page does NOT contain raw <script> breakout", !hasRawBreakout, hasRawBreakout ? "RAW PAYLOAD PRESENT (XSS)" : "escaped/sanitized");
  } else check("INJ-01 blog created for XSS test", false, `status ${cb.status}`);
  if (bid) await api("DELETE", `/admin/blogs/${bid}`, { token: admin });

  section("AUTH-03 — runtime token revocation (suspend owner)");
  const basicId = (await dbq("SELECT id FROM users WHERE email='qa.basic@test.local'"))[0].id;
  const pre = await api("GET", "/categories", { token: basic });
  check("basic token works before suspend", pre.status === 200, `status ${pre.status}`);
  const susp = await api("POST", "/system-owners/status", { token: admin, body: { id: basicId, status: "suspended" } });
  check("admin suspends basic owner → 200", susp.status === 200, `status ${susp.status}`);
  const post = await api("GET", "/categories", { token: basic });
  check("suspended owner's existing token → 401 (AUTH-03 immediate revoke)", post.status === 401, `status ${post.status}`);
  // reactivate — old token STAYS revoked (correct); a fresh login must work.
  await api("POST", "/system-owners/status", { token: admin, body: { id: basicId, status: "active" } });
  const oldTok = await api("GET", "/categories", { token: basic });
  check("reactivated → OLD token stays revoked (correct AUTH-03)", oldTok.status === 401, `status ${oldTok.status}`);
  const fresh = await api("POST", "/auth/login", { body: { login: "qa.basic@test.local", password: "Test@1234" } });
  check("reactivated → fresh login works", fresh.status === 200 && !!fresh.data?.token, `status ${fresh.status}`);

  section("DATA INTEGRITY — FK enforcement & cascade (direct SQL)");
  let fkBlocked = false;
  try { await dbq("INSERT INTO sale_items (uuid,ownerId,userId,saleId,itemId,quantity,price) VALUES (UUID(),4,4,999999,1,1,10)"); }
  catch (e) { fkBlocked = /foreign key|constraint|cannot add|1452/i.test(e.message); }
  check("orphan sale_items (bad saleId) rejected by FK", fkBlocked, fkBlocked ? "FK enforced" : "NOT enforced");
  let fkBlocked2 = false;
  try { await dbq("INSERT INTO subscriptions (userId,planId,status) VALUES (4,999999,'Active')"); }
  catch (e) { fkBlocked2 = /foreign key|constraint/i.test(e.message); }
  check("subscription with bad planId rejected by FK", fkBlocked2, fkBlocked2 ? "FK enforced" : "NOT enforced");
  // cascade: throwaway owner + settings, delete owner → settings gone
  const r = await dbq("INSERT INTO users (uuid,name,username,email,password,role,status) VALUES (UUID(),'Casc','casc_user','casc@test.local','x','owner','active')");
  const cid = r.insertId;
  await dbq("INSERT INTO settings (uuid,ownerId,userId,shopName) VALUES (UUID(),?,?,'CascShop')", [cid, cid]);
  await dbq("DELETE FROM users WHERE id=?", [cid]);
  const left = (await dbq("SELECT COUNT(*) c FROM settings WHERE ownerId=?", [cid]))[0].c;
  check("ON DELETE CASCADE removes child settings when owner deleted", Number(left) === 0, `remaining settings=${left}`);
} catch (e) {
  console.error("EXTRA HARNESS ERROR:", e);
  check("extra harness ran", false, e.message);
} finally {
  const pass = results.filter((r) => r.pass).length, fail = results.filter((r) => !r.pass).length;
  console.log(`\n===== EXTRA TOTAL: ${results.length}  ✅ ${pass}  ❌ ${fail} =====`);
  if (fail) results.filter((r) => !r.pass).forEach((r) => console.log(`  [${r.section}] ${r.name} → ${r.detail}`));
  await db.end();
  process.exit(0);
}
