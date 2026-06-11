// scripts/qa/concurrency_sales.mjs
// Proves the FIN-02 atomic stock guard under REAL concurrency: an item with
// quantity=5 hit by 20 simultaneous single-unit sales must yield exactly 5
// successes (201), 15 insufficient-stock (409), and final stock 0 (never < 0).
// Self-bootstraps its own throwaway owner (cleaned up after).
//   DB_HOST=127.0.0.1 DB_USER=root DB_PASSWORD= DB_NAME=gold_db DB_PORT=3307 \
//     BASE=http://localhost:3000/api/v1 node scripts/qa/concurrency_sales.mjs
import mysql from "mysql2/promise";

const BASE = process.env.BASE || "http://localhost:3000/api/v1";
const db = await mysql.createConnection({
  host: process.env.DB_HOST || "127.0.0.1",
  port: Number(process.env.DB_PORT || 3307),
  user: process.env.DB_USER || "root",
  password: process.env.DB_PASSWORD || "",
  database: process.env.DB_NAME || "gold_db",
});
const dbq = async (s, p = []) => (await db.query(s, p))[0];

async function api(method, path, { token, body } = {}) {
  const headers = {};
  if (token) headers.Authorization = `Bearer ${token}`;
  if (body !== undefined) headers["Content-Type"] = "application/json";
  const res = await fetch(BASE + path, { method, headers, body: body !== undefined ? JSON.stringify(body) : undefined });
  let data; try { data = JSON.parse(await res.text()); } catch { data = null; }
  return { status: res.status, data };
}

let ok = true;
const STOCK = 5;
const FIRE = 20;
let ownerEmail = "qa_conc@test.local";
try {
  // Self-bootstrap owner.
  await dbq("DELETE FROM users WHERE email=?", [ownerEmail]).catch(() => {});
  const reg = await api("POST", "/auth/register", { body: { name: "Conc Owner", username: "qa_conc", email: ownerEmail, password: "ValidPass123" } });
  const token = reg.data?.token;
  if (!token) throw new Error(`register failed: ${reg.status}`);

  // Create the item with known stock.
  const ci = await api("POST", "/items", { token, body: { name: "Conc Item", quantity: STOCK, salePrice: 1000 } });
  const itemId = ci.data?.item?.id;
  if (!itemId) throw new Error(`item create failed: ${ci.status}`);

  // Fire FIRE simultaneous single-unit sales (unique invoice each).
  const calls = Array.from({ length: FIRE }, (_, i) =>
    api("POST", "/sales", { token, body: { invoiceNumber: `CONC-${i + 1}`, items: [{ itemId, quantity: 1, price: 1000 }] } })
  );
  const results = await Promise.all(calls);
  const created = results.filter((r) => r.status === 201).length;
  const rejected = results.filter((r) => r.status === 409).length;
  const other = results.filter((r) => r.status !== 201 && r.status !== 409).map((r) => r.status);

  const qty = Number((await dbq("SELECT quantity FROM jewellery_items WHERE id=?", [itemId]))[0]?.quantity);

  console.log(`fired=${FIRE}  created(201)=${created}  rejected(409)=${rejected}  other=[${other}]  finalStock=${qty}`);
  const pass = created === STOCK && rejected === FIRE - STOCK && qty === 0 && other.length === 0;
  console.log(pass ? "✅ PASS — atomic stock guard holds under concurrency (no oversell, no negative stock)"
                   : "❌ FAIL — concurrency guard did not behave as expected");
  ok = pass;
} catch (e) {
  console.error("❌ harness error:", e.message);
  ok = false;
} finally {
  await dbq("DELETE FROM users WHERE email=?", [ownerEmail]).catch(() => {});
  await db.end();
  process.exit(ok ? 0 : 1);
}
