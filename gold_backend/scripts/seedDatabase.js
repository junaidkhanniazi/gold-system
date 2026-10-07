// scripts/seedDatabase.js
//
// Seeds a fresh database (after `scripts/schema.sql`) with the minimum data the
// platform needs to operate:
//   • 1 super-admin (forced to reset its password on first login)
//   • 3 subscription plans (PKR): Basic / Pro / Enterprise
//
// No demo/dummy owner accounts are created — tenant owners self-register
// through the app. Blog content is seeded separately by `scripts/seed_blogs.js`.
//
// Idempotent — every write is guarded by a SELECT.

require("dotenv").config();
const crypto = require("crypto");
const mysql = require("mysql2/promise");
const bcrypt = require("bcryptjs");

const uuid = () => crypto.randomUUID();

async function seed() {
  console.log("🌱 Seeding jewellery database (admin + 3 plans)…");

  const pool = mysql.createPool({
    host: process.env.DB_HOST || "localhost",
    user: process.env.DB_USER || "root",
    password: process.env.DB_PASSWORD || "",
    database: process.env.DB_NAME || "gold_db",
    port: Number(process.env.DB_PORT || 3306),
    waitForConnections: true,
    connectionLimit: 5,
    queueLimit: 0,
    timezone: "+05:00",
    charset: "utf8mb4",
  });

  try {
    // ── 1. Plans (PKR) ──────────────────────────────────────────────
    // Basic: cheapest, desktop-only, no sync, no mobile app, default.
    // Pro: mobile app + cloud sync.
    // Enterprise: mobile app + cloud sync, annual.
    async function upsertPlan(name, f) {
      const [rows] = await pool.query("SELECT id FROM plans WHERE name=? LIMIT 1", [name]);
      if (rows.length) {
        await pool.query(
          `UPDATE plans SET price=?, durationDays=?, type=?, hasOnlineBackup=?,
             hasMobileApp=?, hasMultiBranch=?, maxBranches=?, status=1, isDefault=? WHERE id=?`,
          [
            f.price, f.durationDays, f.type, f.hasOnlineBackup, f.hasMobileApp,
            f.hasMultiBranch, f.maxBranches, f.isDefault, rows[0].id,
          ]
        );
        console.log(`↻ updated plan "${name}" (id ${rows[0].id})`);
        return rows[0].id;
      }
      const [res] = await pool.query(
        `INSERT INTO plans
          (name, price, durationDays, type, hasOnlineBackup, hasMobileApp,
           hasMultiBranch, maxBranches, status, isDefault)
         VALUES (?,?,?,?,?,?,?,?,1,?)`,
        [
          name, f.price, f.durationDays, f.type, f.hasOnlineBackup, f.hasMobileApp,
          f.hasMultiBranch, f.maxBranches, f.isDefault,
        ]
      );
      console.log(`✅ created plan "${name}" (id ${res.insertId})`);
      return res.insertId;
    }

    // maxBranches counts the free main branch too, so it is 1 + the extras the
    // plan may buy (Pro 3, Enterprise 10). Basic stays single-branch: without
    // cloud backup a second branch could not share data with the first.
    await upsertPlan("Basic", {
      price: 999, durationDays: 30, type: "monthly",
      hasOnlineBackup: 0, hasMobileApp: 0, hasMultiBranch: 0, maxBranches: 1, isDefault: 1,
    });
    await upsertPlan("Pro", {
      price: 1999, durationDays: 30, type: "monthly",
      hasOnlineBackup: 1, hasMobileApp: 1, hasMultiBranch: 1, maxBranches: 4, isDefault: 0,
    });
    await upsertPlan("Enterprise", {
      price: 21999, durationDays: 365, type: "annual",
      hasOnlineBackup: 1, hasMobileApp: 1, hasMultiBranch: 1, maxBranches: 11, isDefault: 0,
    });

    // ── 2. Super admin (must reset password on first login) ─────────
    const [adminRows] = await pool.query(
      "SELECT id FROM users WHERE email=? LIMIT 1",
      ["admin@assan-jewel.local"]
    );
    if (adminRows.length === 0) {
      const adminPwd = await bcrypt.hash("admin123", 10);
      await pool.query(
        `INSERT INTO users (uuid, name, username, email, password, role, status, mustResetPassword)
         VALUES (?,?,?,?,?,?,?,?)`,
        [uuid(), "System Admin", "sysadmin", "admin@assan-jewel.local", adminPwd, "super-admin", "active", 1]
      );
      console.log("✅ created super-admin (admin@assan-jewel.local / admin123) — CHANGE THIS PASSWORD");
    } else {
      console.log("⏩ super-admin already exists");
    }

    console.log("\n🎉 Seed complete.");
    console.log("   Admin : admin@assan-jewel.local / admin123 (must reset on first login)");
    console.log("   Plans : Basic (499) · Pro (990) · Enterprise (9999/yr)");
    console.log("   (run `node scripts/seed_blogs.js` for blog content)");
  } catch (err) {
    console.error("❌ Seed failed:", err.message);
    process.exitCode = 1;
  } finally {
    await pool.end();
  }
}

seed();
