// scripts/qa/test_accounts.mjs — TEST-ONLY fixture (never part of the prod seed).
// Creates the QA accounts the harnesses use, then tears them down, so api_smoke /
// api_extra can run against a clean DB without permanently seeding dummy users.
//   node scripts/qa/test_accounts.mjs up     # create qa.* owners + staff
//   node scripts/qa/test_accounts.mjs down   # remove them (FK cascade wipes data)
import mysql from "mysql2/promise";
import crypto from "node:crypto";
import bcrypt from "bcryptjs";

const db = await mysql.createConnection({
  host: process.env.DB_HOST || "127.0.0.1",
  port: Number(process.env.DB_PORT || 3307),
  user: process.env.DB_USER || "root",
  password: process.env.DB_PASSWORD || "",
  database: process.env.DB_NAME || "gold_db",
});
const q = async (s, p = []) => (await db.query(s, p))[0];
const uuid = () => crypto.randomUUID();

const EMAILS = ["qa.basic@test.local", "qa.pro@test.local", "qa.enterprise@test.local", "qa.staff@test.local"];
const mode = process.argv[2];

async function down() {
  // Test DB only: disable FK checks so we can drop owners that accumulated
  // transactional data (RESTRICT FKs like exchanges→customers would block it).
  await q("SET FOREIGN_KEY_CHECKS=0");
  try {
    for (const e of EMAILS) await q("DELETE FROM users WHERE email=?", [e]);
  } finally {
    await q("SET FOREIGN_KEY_CHECKS=1");
  }
}

async function up() {
  await down(); // idempotent
  const pw = await bcrypt.hash("Test@1234", 10);
  const planId = async (name) => (await q("SELECT id FROM plans WHERE name=?", [name]))[0].id;
  const basic = await planId("Basic"), pro = await planId("Pro"), ent = await planId("Enterprise");

  async function owner(name, username, email, plan, days, shop) {
    const r = await q(
      `INSERT INTO users (uuid,name,username,email,password,role,status) VALUES (?,?,?,?,?,'owner','active')`,
      [uuid(), name, username, email, pw]
    );
    const id = r.insertId;
    await q(`INSERT INTO subscriptions (userId,planId,status,startDate,endDate) VALUES (?,?, 'Active', CURDATE(), DATE_ADD(CURDATE(), INTERVAL ? DAY))`, [id, plan, days]);
    await q(`INSERT INTO settings (uuid,ownerId,userId,shopName,currency,showShopLogo) VALUES (?,?,?,?,'Rs',1)`, [uuid(), id, id, shop]);
    await q(`INSERT INTO gold_rates (uuid,ownerId,userId,rate24k,rate22k,rate21k,silverRate) VALUES (?,?,?,?,?,?,?)`, [uuid(), id, id, 275000, 252000, 240000, 3500]);
    return id;
  }

  await owner("QA Basic Owner", "qa_basic", "qa.basic@test.local", basic, 30, "QA Basic Jewellers");
  await owner("QA Pro Owner", "qa_pro", "qa.pro@test.local", pro, 30, "QA Pro Jewellers");
  const entId = await owner("QA Enterprise Owner", "qa_enterprise", "qa.enterprise@test.local", ent, 365, "QA Enterprise Jewellers");

  const sr = await q(`INSERT INTO users (uuid,parentId,name,username,email,password,role,status) VALUES (?,?,?,?,?,?,'staff','active')`,
    [uuid(), entId, "QA Staff", "qa_staff", "qa.staff@test.local", pw]);
  const staffId = sr.insertId;
  for (const p of [
    { m: "Customers", c: 1, r: 1, u: 1, d: 0 },
    { m: "Inventory", c: 0, r: 1, u: 0, d: 0 },
  ]) {
    await q(`INSERT INTO permissions (uuid,ownerId,userId,module,canCreate,canRead,canUpdate,canDelete) VALUES (?,?,?,?,?,?,?,?)`,
      [uuid(), entId, staffId, p.m, p.c, p.r, p.u, p.d]);
  }
  console.log("✅ QA test accounts created (basic/pro/enterprise/staff)");
}

try {
  if (mode === "up") await up();
  else if (mode === "down") { await down(); console.log("🧹 QA test accounts removed"); }
  else { console.error("usage: node test_accounts.mjs up|down"); process.exitCode = 1; }
} finally {
  await db.end();
}
