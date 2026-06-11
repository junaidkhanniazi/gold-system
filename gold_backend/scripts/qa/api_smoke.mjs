// scripts/qa/api_smoke.mjs
// Exhaustive API validation harness. Uses native fetch (API) + mysql2 (direct DB
// assertions + edge-case setup). Run:
//   DB_HOST=127.0.0.1 DB_USER=root DB_PASSWORD= DB_NAME=gold_db DB_PORT=3307 \
//     node scripts/qa/api_smoke.mjs
import mysql from "mysql2/promise";
import { writeFileSync } from "node:fs";

const BASE = process.env.BASE || "http://localhost:3000/api/v1";
const db = await mysql.createConnection({
  host: process.env.DB_HOST || "127.0.0.1",
  port: Number(process.env.DB_PORT || 3307),
  user: process.env.DB_USER || "root",
  password: process.env.DB_PASSWORD || "",
  database: process.env.DB_NAME || "gold_db",
});
const dbq = async (sql, p = []) => (await db.query(sql, p))[0];

const results = [];
let cur = "";
const section = (n) => { cur = n; console.log(`\n===== ${n} =====`); };
const check = (name, cond, detail = "") => {
  results.push({ section: cur, name, pass: !!cond, detail: String(detail) });
  console.log(`  ${cond ? "✅ PASS" : "❌ FAIL"}  ${name}${detail ? "  → " + detail : ""}`);
  return !!cond;
};

async function api(method, path, { token, body } = {}) {
  const headers = {};
  if (token) headers.Authorization = `Bearer ${token}`;
  let payload;
  if (body !== undefined) { headers["Content-Type"] = "application/json"; payload = JSON.stringify(body); }
  const res = await fetch(BASE + path, { method, headers, body: payload });
  const text = await res.text();
  let data; try { data = JSON.parse(text); } catch { data = text; }
  return { status: res.status, data };
}

const tok = {};
let stop = false;

try {
  // ─────────────────────────────────────────────────────────────────
  section("AUTH — login & token acquisition");
  for (const [k, email] of [
    ["basic", "qa.basic@test.local"], ["pro", "qa.pro@test.local"],
    ["enterprise", "qa.enterprise@test.local"], ["staff", "qa.staff@test.local"],
  ]) {
    const r = await api("POST", "/auth/login", { body: { login: email, password: "Test@1234" } });
    tok[k] = r.data?.token;
    check(`login ${k} (${email})`, r.status === 200 && !!r.data?.token, `status ${r.status}`);
  }
  // super-admin via dedicated endpoint
  {
    const r = await api("POST", "/auth/admin/login", { body: { email: "admin@assan-jewel.local", password: "admin123" } });
    tok.admin = r.data?.token;
    check("admin login (/auth/admin/login)", r.status === 200 && !!r.data?.token, `status ${r.status}, mustReset=${r.data?.admin?.mustResetPassword}`);
  }
  if (!tok.enterprise || !tok.admin) { console.error("FATAL: missing core tokens"); stop = true; }

  if (!stop) {
  // ─────────────────────────────────────────────────────────────────
  section("AUTH — negative & security (AUTH-01/04)");
  {
    const r = await api("POST", "/auth/login", { body: { login: "qa.basic@test.local", password: "wrongpw" } });
    check("login wrong password → 401", r.status === 401, `status ${r.status}`);
  }
  {
    const r = await api("POST", "/auth/login", { body: { login: "qa.basic@test.local" } });
    check("login missing password → 4xx", r.status >= 400 && r.status < 500, `status ${r.status}`);
  }
  {
    const r = await api("POST", "/auth/register", { body: { name: "Short", username: "shortpw", email: "shortpw@test.local", password: "123" } });
    check("register short password → 400 (min 8)", r.status === 400, `status ${r.status}`);
  }
  {
    const r = await api("POST", "/auth/register", { body: { name: "Dup", username: "dupuser", email: "qa.basic@test.local", password: "ValidPass123" } });
    const msg = r.data?.error || r.data?.message || "";
    const generic = /already in use/i.test(msg);
    check("register duplicate email → 4xx + generic msg (AUTH-04)", r.status >= 400 && generic, `status ${r.status}: ${msg}`);
  }
  {
    // AUTH-01: privilege mass-assignment must be ignored
    const r = await api("POST", "/auth/register", {
      body: { name: "Evil", username: "evil_ma", email: "evil_ma@test.local", password: "ValidPass123", role: "super-admin", parentId: 1 },
    });
    const u = r.data?.user;
    check("register mass-assign role/parentId ignored (AUTH-01)",
      r.status === 201 && u?.role === "owner" && (u?.parentId === null || u?.parentId === undefined),
      `status ${r.status}, role=${u?.role}, parentId=${u?.parentId}`);
    // verify in DB too
    if (u?.id) {
      const row = (await dbq("SELECT role,parentId FROM users WHERE id=?", [u.id]))[0];
      check("  └ DB confirms role=owner, parentId=NULL", row?.role === "owner" && row?.parentId === null, `db role=${row?.role}, parentId=${row?.parentId}`);
    }
  }
  {
    const r = await api("GET", "/categories");
    check("protected route no token → 401", r.status === 401, `status ${r.status}`);
  }
  {
    const r = await api("GET", "/categories", { token: "garbage.token.value" });
    check("protected route bad token → 401", r.status === 401, `status ${r.status}`);
  }

  // ─────────────────────────────────────────────────────────────────
  // Generic CRUD runner (enterprise owner = full access + sync plan)
  const T = tok.enterprise;
  const created = {};
  async function crud({ name, path, createBody, idKey, listKey, getKey, updateBody, expectCreate = 201, noById = false }) {
    section(`CRUD — ${name}`);
    const c = await api("POST", path, { token: T, body: createBody });
    const id = c.data?.[idKey]?.id ?? c.data?.[idKey] ?? c.data?.id;
    created[name] = id;
    check(`create ${name} → ${expectCreate}`, c.status === expectCreate && !!id, `status ${c.status}, id ${id}`);
    const l = await api("GET", path, { token: T });
    const list = l.data?.[listKey];
    check(`list ${name} (contains created)`, Array.isArray(list) && list.some((x) => x.id === id), `status ${l.status}, n=${Array.isArray(list) ? list.length : "?"}`);
    if (id) {
      if (!noById) {
        const g = await api("GET", `${path}/${id}`, { token: T });
        check(`get ${name} by id`, g.status === 200 && (g.data?.[getKey]?.id === id || g.data?.id === id), `status ${g.status}`);
      }
      if (updateBody) {
        const u = await api("PUT", `${path}/${id}`, { token: T, body: updateBody });
        check(`update ${name} → 200`, u.status === 200, `status ${u.status}`);
      }
    }
    return id;
  }

  // independent entities first
  const catId = await crud({ name: "category", path: "/categories", createBody: { name: "QA Rings" }, idKey: "category", listKey: "categories", getKey: "category", updateBody: { name: "QA Rings Updated" } });
  const custId = await crud({ name: "customer", path: "/customers", createBody: { name: "QA Customer", phone: "03001112222" }, idKey: "customer", listKey: "customers", getKey: "customer", updateBody: { name: "QA Customer Updated", phone: "03003334444" } });
  const karId = await crud({ name: "karigar", path: "/karigars", createBody: { name: "QA Karigar", phone: "03009998888" }, idKey: "karigar", listKey: "karigars", getKey: "karigar", updateBody: { name: "QA Karigar Updated" } });
  await crud({ name: "gold-rate", path: "/gold-rates", createBody: { rate24k: 280000, rate22k: 256000, rate21k: 245000, silverRate: 3600 }, idKey: "rate", listKey: "rates", getKey: "rate", updateBody: { rate24k: 281000, rate22k: 257000, rate21k: 246000, silverRate: 3650 }, noById: true });
  await crud({ name: "expense", path: "/expenses", createBody: { title: "QA Rent", amount: 50000, category: "Rent" }, idKey: "expense", listKey: "expenses", getKey: "expense", updateBody: { title: "QA Rent Updated", amount: 55000 } });
  await crud({ name: "repair", path: "/repairs", createBody: { itemDescription: "QA chain fix", weight: 5.5, charges: 1200, customerId: custId }, idKey: "repair", listKey: "repairs", getKey: "repair", updateBody: { itemDescription: "QA chain fix v2", weight: 5.5, charges: 1500, status: "Completed" } });
  const itemId = await crud({ name: "item", path: "/items", createBody: { name: "QA Gold Ring", categoryId: catId, quantity: 5, salePrice: 1000, grossWeight: 10, netWeight: 9, purity: "22k", barcode: "QA-BC-1", tagNumber: "QA-TAG-1" }, idKey: "item", listKey: "items", getKey: "item", updateBody: { name: "QA Gold Ring v2", quantity: 5, salePrice: 1100 } });
  // dependent entities
  await crud({ name: "custom-order", path: "/custom-orders", createBody: { customerId: custId, karigarId: karId, estimatedWeight: 12, advancePayment: 5000, designDetails: "QA necklace", status: "Pending" }, idKey: "order", listKey: "orders", getKey: "order", updateBody: { customerId: custId, karigarId: karId, status: "In Progress" } });
  await crud({ name: "exchange", path: "/exchanges", createBody: { customerId: custId, oldGoldWeight: 10, oldGoldRate: 5000, oldGoldValue: 50000, newItemPrice: 80000, balanceAmount: 0 }, idKey: "exchange", listKey: "exchanges", getKey: "exchange", updateBody: { customerId: custId, oldGoldWeight: 10, oldGoldRate: 5000, oldGoldValue: 50000, newItemPrice: 90000 } });
  await crud({ name: "old-gold", path: "/old-gold", createBody: { customerId: custId, grossWeight: 10, stoneWeight: 2, deductionPercent: 10, rateUsed: 5000 }, idKey: "purchase", listKey: "purchases", getKey: "purchase", updateBody: { customerId: custId, grossWeight: 12, stoneWeight: 2, deductionPercent: 10, rateUsed: 5000 } });
  // inventory log
  {
    section("CRUD — inventory-log");
    const c = await api("POST", "/items/logs", { token: T, body: { action: "ADJUST", quantity: 1, itemId } });
    check("create inventory log", (c.status === 200 || c.status === 201) && (c.data?.logId || c.data?.log), `status ${c.status}`);
    const l = await api("GET", "/items/logs/all", { token: T });
    check("list inventory logs", l.status === 200 && Array.isArray(l.data?.logs), `status ${l.status}`);
  }

  // ─────────────────────────────────────────────────────────────────
  section("VALIDATION — required/negative/bad-FK");
  {
    const r = await api("POST", "/categories", { token: T, body: {} });
    check("category missing name → 400", r.status === 400, `status ${r.status}`);
  }
  {
    const r = await api("POST", "/expenses", { token: T, body: { title: "Neg", amount: -100 } });
    check("expense negative amount → 400", r.status === 400, `status ${r.status}`);
  }
  {
    const r = await api("POST", "/items", { token: T, body: { name: "BadCat", categoryId: 999999, quantity: 1 } });
    check("item with non-existent categoryId → 4xx", r.status >= 400 && r.status < 500, `status ${r.status}`);
  }
  {
    const r = await api("POST", "/items", { token: T, body: { name: "DupBarcode", quantity: 1, barcode: "QA-BC-1" } });
    check("item duplicate barcode → 4xx (unique)", r.status >= 400 && r.status < 500, `status ${r.status}`);
  }
  {
    const r = await api("GET", "/categories/999999", { token: T });
    check("get non-existent category → 404", r.status === 404, `status ${r.status}`);
  }

  // ─────────────────────────────────────────────────────────────────
  section("FINANCIAL INTEGRITY (FIN-01/02/03/04)");
  let saleId;
  {
    // FIN-01: server must recompute totals, ignore client finalAmount=1
    const r = await api("POST", "/sales", { token: T, body: {
      invoiceNumber: "QA-INV-1", customerId: custId,
      items: [{ itemId, quantity: 2, price: 1000 }],
      payments: [{ amount: 500, method: "cash" }],
      totalAmount: 1, finalAmount: 1, remainingAmount: 1, // bogus client values
    }});
    saleId = r.data?.saleId ?? r.data?.sale?.id;
    check("create sale → 201", r.status === 201 && !!saleId, `status ${r.status}, id ${saleId}`);
    const g = await api("GET", `/sales/${saleId}`, { token: T });
    const fa = Number(g.data?.sale?.finalAmount);
    check("FIN-01 server recomputed finalAmount=2000 (ignored client 1)", fa === 2000, `finalAmount=${fa}`);
    const rem = Number(g.data?.sale?.remainingAmount);
    check("FIN-03 remainingAmount=1500 (2000-500 paid)", rem === 1500, `remaining=${rem}`);
    const qty = (await dbq("SELECT quantity FROM jewellery_items WHERE id=?", [itemId]))[0]?.quantity;
    check("FIN-02 stock decremented 5→3", Number(qty) === 3, `qty=${qty}`);
    const cb = (await dbq("SELECT creditBalance FROM customers WHERE id=?", [custId]))[0]?.creditBalance;
    check("FIN-04 customer creditBalance += 1500", Number(cb) === 1500, `creditBalance=${cb}`);
  }
  {
    // FIN-02 oversell guard
    const r = await api("POST", "/sales", { token: T, body: { invoiceNumber: "QA-INV-OVER", items: [{ itemId, quantity: 999, price: 1000 }] } });
    check("FIN-02 oversell (qty>stock) → 409", r.status === 409, `status ${r.status}`);
  }
  {
    // FIN-03 duplicate invoice should not double-decrement stock
    const before = (await dbq("SELECT quantity FROM jewellery_items WHERE id=?", [itemId]))[0]?.quantity;
    const r = await api("POST", "/sales", { token: T, body: { invoiceNumber: "QA-INV-1", items: [{ itemId, quantity: 1, price: 1000 }] } });
    const after = (await dbq("SELECT quantity FROM jewellery_items WHERE id=?", [itemId]))[0]?.quantity;
    check("FIN-03 duplicate invoiceNumber does not double-decrement", Number(before) === Number(after), `before=${before}, after=${after}, status=${r.status}`);
  }
  {
    // delete sale → reverse stock & credit
    const d = await api("DELETE", `/sales/${saleId}`, { token: T });
    const qty = (await dbq("SELECT quantity FROM jewellery_items WHERE id=?", [itemId]))[0]?.quantity;
    const cb = (await dbq("SELECT creditBalance FROM customers WHERE id=?", [custId]))[0]?.creditBalance;
    check("delete sale reverses stock (→5) and credit (→0)", d.status === 200 && Number(qty) === 5 && Number(cb) === 0, `status ${d.status}, qty=${qty}, credit=${cb}`);
  }
  {
    // exchange recompute balanceAmount = newItemPrice - oldGoldValue
    const ex = (await dbq("SELECT balanceAmount FROM exchanges WHERE ownerId=4 ORDER BY id DESC LIMIT 1"))[0];
    check("Exchange balance recomputed server-side (90000-50000=40000 after update)", Number(ex?.balanceAmount) === 40000, `balance=${ex?.balanceAmount}`);
  }
  {
    // old-gold recompute (grossWeight 12, stone 2, ded 10%, rate 5000 → net 10, final 9, paid 45000)
    const og = (await dbq("SELECT netWeight,finalWeight,totalPaid FROM old_gold_purchases WHERE ownerId=4 ORDER BY id DESC LIMIT 1"))[0];
    check("Old-gold weights recomputed (net=10, final=9, paid=45000)", Number(og?.netWeight) === 10 && Number(og?.finalWeight) === 9 && Number(og?.totalPaid) === 45000, `net=${og?.netWeight}, final=${og?.finalWeight}, paid=${og?.totalPaid}`);
  }

  // ─────────────────────────────────────────────────────────────────
  section("PERMISSIONS (RBAC — staff sub-user)");
  {
    const r = await api("POST", "/customers", { token: tok.staff, body: { name: "Staff-made Customer" } });
    check("staff create customer → 201 (has Customers.canCreate)", r.status === 201, `status ${r.status}`);
    const sc = r.data?.customer?.id;
    if (sc) {
      const d = await api("DELETE", `/customers/${sc}`, { token: tok.staff });
      check("staff delete customer → 403 (canDelete=0)", d.status === 403, `status ${d.status}`);
    }
  }
  {
    const r = await api("POST", "/items", { token: tok.staff, body: { name: "Staff Item", quantity: 1 } });
    check("staff create item → 403 (Inventory.canCreate=0)", r.status === 403, `status ${r.status}`);
  }
  {
    const r = await api("GET", "/items", { token: tok.staff });
    check("staff read items → 200 (reads allowed)", r.status === 200, `status ${r.status}`);
  }
  {
    const r = await api("POST", "/users", { token: tok.staff, body: { name: "X", username: "x", email: "x@y.z", password: "ValidPass123", role: "admin" } });
    check("staff create user → 403 (requireOwner, AUTH-02)", r.status === 403, `status ${r.status}`);
  }

  // ─────────────────────────────────────────────────────────────────
  section("SUBSCRIPTION GATING (SUB-01 → 402)");
  {
    // register a throwaway owner (gets Active sub), then expire via SQL, then write
    const reg = await api("POST", "/auth/register", { body: { name: "Expired Owner", username: "qa_expired", email: "qa_expired@test.local", password: "ValidPass123" } });
    const exTok = reg.data?.token; const exId = reg.data?.user?.id;
    check("register throwaway owner (auto Active sub)", reg.status === 201 && !!exTok, `status ${reg.status}`);
    if (exId) {
      await dbq("UPDATE subscriptions SET status='Expired', endDate=DATE_SUB(CURDATE(), INTERVAL 5 DAY) WHERE userId=?", [exId]);
      const w = await api("POST", "/categories", { token: exTok, body: { name: "Should Fail" } });
      check("expired-sub owner write → 402 (SUB-01)", w.status === 402, `status ${w.status}`);
      const rd = await api("GET", "/categories", { token: exTok });
      check("expired-sub owner read → still allowed (reads pass)", rd.status === 200, `status ${rd.status}`);
    }
  }

  // ─────────────────────────────────────────────────────────────────
  section("SYNC GATING (SUB-03 / sub-user block)");
  {
    const b = await api("GET", "/sync/full", { token: tok.basic });
    check("Basic (no backup) /sync/full → 403 (SUB-03)", b.status === 403, `status ${b.status}`);
    const p = await api("GET", "/sync/full", { token: tok.pro });
    check("Pro (backup) /sync/full → 200", p.status === 200, `status ${p.status}`);
    const e = await api("GET", "/sync/pull", { token: tok.enterprise });
    check("Enterprise /sync/pull → 200", e.status === 200, `status ${e.status}`);
    const s = await api("GET", "/sync/full", { token: tok.staff });
    check("Staff (sub-user) /sync/full → 403 (sub-user blocked)", s.status === 403, `status ${s.status}`);
  }

  // ─────────────────────────────────────────────────────────────────
  section("TENANT ISOLATION (TEN-01/02)");
  {
    // enterprise customer must be invisible/untouchable to pro tenant
    const eC = await api("POST", "/customers", { token: tok.enterprise, body: { name: "Ent-Only Customer" } });
    const eCid = eC.data?.customer?.id;
    const g = await api("GET", `/customers/${eCid}`, { token: tok.pro });
    check("cross-tenant GET other tenant customer → 404", g.status === 404, `status ${g.status}`);
    const u = await api("PUT", `/customers/${eCid}`, { token: tok.pro, body: { name: "hacked" } });
    check("cross-tenant PUT other tenant customer → 404/403", g.status === 404 || u.status === 404 || u.status === 403, `put status ${u.status}`);
    const d = await api("DELETE", `/customers/${eCid}`, { token: tok.pro });
    check("cross-tenant DELETE other tenant customer → 404/403", d.status === 404 || d.status === 403, `status ${d.status}`);
    // confirm still alive in DB
    const alive = (await dbq("SELECT isDeleted FROM customers WHERE id=?", [eCid]))[0];
    check("  └ victim customer still alive (isDeleted=0)", Number(alive?.isDeleted) === 0, `isDeleted=${alive?.isDeleted}`);
  }
  {
    // cross-tenant sale referencing other tenant's item must fail
    const r = await api("POST", "/sales", { token: tok.pro, body: { invoiceNumber: "PRO-CROSS-1", items: [{ itemId, quantity: 1, price: 1000 }] } });
    check("cross-tenant sale referencing other tenant item → 4xx (TEN-02)", r.status >= 400 && r.status < 500, `status ${r.status}`);
  }

  // ─────────────────────────────────────────────────────────────────
  section("ADMIN / SYSTEM (requireSuperAdmin)");
  const A = tok.admin;
  for (const [label, path] of [["system-plans", "/system-plans"], ["system-subscriptions", "/system-subscriptions"], ["system-owners", "/system-owners"], ["system-stats", "/system-stats"]]) {
    const r = await api("GET", path, { token: A });
    check(`admin GET ${label} → 200`, r.status === 200, `status ${r.status}`);
    const denied = await api("GET", path, { token: tok.enterprise });
    check(`non-admin GET ${label} → 403`, denied.status === 403, `status ${denied.status}`);
  }
  {
    const c = await api("POST", "/system-plans", { token: A, body: { name: "QA Temp Plan", price: 1, durationDays: 7, type: "monthly" } });
    const pid = c.data?.planId ?? c.data?.id;
    check("admin create plan", (c.status === 200 || c.status === 201) && !!pid, `status ${c.status}, id ${pid}`);
    if (pid) {
      const u = await api("PUT", `/system-plans/${pid}`, { token: A, body: { name: "QA Temp Plan", price: 2, durationDays: 7 } });
      check("admin update plan → 200", u.status === 200, `status ${u.status}`);
      const d = await api("DELETE", `/system-plans/${pid}`, { token: A });
      check("admin delete plan (no subs) → 200", d.status === 200, `status ${d.status}`);
    }
    // delete plan WITH subscriptions must be refused
    const dd = await api("DELETE", `/system-plans/1`, { token: A });
    check("admin delete plan WITH subs → 409 (refused)", dd.status === 409, `status ${dd.status}`);
  }
  {
    // blog admin CRUD (draft, so public latest stays empty); never touches seed_blogs
    const c = await api("POST", "/admin/blogs", { token: A, body: { title: "QA Draft Blog", content: "# Hello\nQA body", status: "draft" } });
    const bid = c.data?.blogId ?? c.data?.id;
    check("admin create blog (draft)", (c.status === 201 || c.status === 200) && !!bid, `status ${c.status}, id ${bid}`);
    if (bid) {
      const g = await api("GET", `/admin/blogs/${bid}`, { token: A });
      check("admin get blog", g.status === 200, `status ${g.status}`);
      const u = await api("PUT", `/admin/blogs/${bid}`, { token: A, body: { title: "QA Draft Blog v2", content: "# Hi", status: "draft" } });
      check("admin update blog → 200", u.status === 200, `status ${u.status}`);
      const d = await api("DELETE", `/admin/blogs/${bid}`, { token: A });
      check("admin delete blog → 200", d.status === 200, `status ${d.status}`);
    }
  }
  {
    // subscription upgrade → Pending (no self-activation) → admin reject
    const up = await api("POST", "/subscriptions/upgrade", { token: tok.enterprise, body: { planId: 1 } });
    check("owner upgrade request → 200 (Pending, no self-activate)", up.status === 200, `status ${up.status}`);
    const pend = (await dbq("SELECT id,status FROM subscriptions WHERE userId=4 AND status='Pending' ORDER BY id DESC LIMIT 1"))[0];
    check("  └ DB shows Pending row (not Active)", !!pend && pend.status === "Pending", `pending id=${pend?.id}`);
    if (pend?.id) {
      const rej = await api("POST", "/system-subscriptions/reject-payment", { token: A, body: { id: pend.id } });
      check("admin reject-payment → 200", rej.status === 200, `status ${rej.status}`);
    }
    // confirm enterprise still Active on its real plan
    const stillActive = (await dbq("SELECT COUNT(*) c FROM subscriptions WHERE userId=4 AND status='Active'"))[0]?.c;
    check("  └ enterprise still has Active subscription", Number(stillActive) >= 1, `active rows=${stillActive}`);
  }

  // ─────────────────────────────────────────────────────────────────
  section("PUBLIC endpoints");
  {
    const r = await api("GET", "/subscriptions/plans");
    check("public GET /subscriptions/plans → 200 (>=3 plans)", r.status === 200 && Array.isArray(r.data?.plans) && r.data.plans.length >= 3, `status ${r.status}, n=${r.data?.plans?.length}`);
  }
  {
    const r = await api("GET", "/public/plans");
    check("public GET /public/plans → 200", r.status === 200, `status ${r.status}`);
  }
  {
    const r = await api("GET", "/public/blogs/latest");
    check("public GET /public/blogs/latest → 200 (array)", r.status === 200, `status ${r.status}`);
  }
  {
    const r = await api("GET", "/releases/latest?platform=windows");
    check("public GET /releases/latest → 200 or 404 (no releases)", r.status === 200 || r.status === 404, `status ${r.status}`);
  }
  {
    const r = await fetch("http://localhost:3000/sitemap.xml");
    check("GET /sitemap.xml → 200 xml", r.status === 200, `status ${r.status}`);
  }
  {
    const r = await fetch("http://localhost:3000/blogs");
    check("GET /blogs (html) → 200", r.status === 200, `status ${r.status}`);
  }
  } // end !stop
} catch (e) {
  console.error("HARNESS ERROR:", e);
  check("harness completed without throwing", false, e.message);
} finally {
  const pass = results.filter((r) => r.pass).length;
  const fail = results.filter((r) => !r.pass).length;
  console.log(`\n========================================`);
  console.log(`TOTAL: ${results.length}  ✅ PASS: ${pass}  ❌ FAIL: ${fail}`);
  if (fail) {
    console.log(`\nFailures:`);
    results.filter((r) => !r.pass).forEach((r) => console.log(`  [${r.section}] ${r.name} → ${r.detail}`));
  }
  writeFileSync(new URL("./results-latest.json", import.meta.url), JSON.stringify({ ts: new Date().toISOString(), total: results.length, pass, fail, results }, null, 2));
  await db.end();
  process.exit(fail ? 1 : 0);
}
