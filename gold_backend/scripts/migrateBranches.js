// Idempotent multi-branch migration for existing databases.
// Usage: node scripts/migrateBranches.js
// Safe to re-run: skips steps that already applied.

require("dotenv").config();
const crypto = require("crypto");
const mysql = require("mysql2/promise");

const uuid = () => crypto.randomUUID();

async function columnExists(conn, table, column) {
  const [rows] = await conn.query(
    `SELECT 1 FROM information_schema.COLUMNS
      WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = ? AND COLUMN_NAME = ?
      LIMIT 1`,
    [table, column],
  );
  return rows.length > 0;
}

async function indexExists(conn, table, indexName) {
  const [rows] = await conn.query(
    `SELECT 1 FROM information_schema.STATISTICS
      WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = ? AND INDEX_NAME = ?
      LIMIT 1`,
    [table, indexName],
  );
  return rows.length > 0;
}

async function fkExists(conn, table, constraintName) {
  const [rows] = await conn.query(
    `SELECT 1 FROM information_schema.TABLE_CONSTRAINTS
      WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = ?
        AND CONSTRAINT_NAME = ? AND CONSTRAINT_TYPE = 'FOREIGN KEY'
      LIMIT 1`,
    [table, constraintName],
  );
  return rows.length > 0;
}

async function tableExists(conn, table) {
  const [rows] = await conn.query(
    `SELECT 1 FROM information_schema.TABLES
      WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = ? LIMIT 1`,
    [table],
  );
  return rows.length > 0;
}

async function ensureColumn(conn, table, column, ddl) {
  if (await columnExists(conn, table, column)) {
    console.log(`⏩ ${table}.${column} exists`);
    return;
  }
  await conn.query(`ALTER TABLE \`${table}\` ADD COLUMN ${ddl}`);
  console.log(`✅ added ${table}.${column}`);
}

async function ensureIndex(conn, table, name, ddl) {
  if (await indexExists(conn, table, name)) {
    console.log(`⏩ index ${name}`);
    return;
  }
  await conn.query(`ALTER TABLE \`${table}\` ADD ${ddl}`);
  console.log(`✅ index ${name}`);
}

async function dropIndexIfExists(conn, table, name) {
  if (!(await indexExists(conn, table, name))) return;
  await conn.query(`ALTER TABLE \`${table}\` DROP INDEX \`${name}\``);
  console.log(`🗑️ dropped index ${name}`);
}

/** Drop FKs from other tables that REFERENCE table(column) — needed before dropping a UNIQUE on that column. */
async function dropFksReferencingColumn(conn, refTable, refColumn) {
  const [rows] = await conn.query(
    `SELECT TABLE_NAME AS tbl, CONSTRAINT_NAME AS fk
       FROM information_schema.KEY_COLUMN_USAGE
      WHERE REFERENCED_TABLE_SCHEMA = DATABASE()
        AND REFERENCED_TABLE_NAME = ?
        AND REFERENCED_COLUMN_NAME = ?`,
    [refTable, refColumn],
  );
  const seen = new Set();
  for (const r of rows) {
    const key = `${r.tbl}.${r.fk}`;
    if (seen.has(key)) continue;
    seen.add(key);
    await conn.query(
      `ALTER TABLE \`${r.tbl}\` DROP FOREIGN KEY \`${r.fk}\``,
    );
    console.log(`🗑️ dropped fk ${r.fk} on ${r.tbl}`);
  }
}

/** Drop outbound FKs on table whose local column is `column`. */
async function dropFksOnColumn(conn, table, column) {
  const [rows] = await conn.query(
    `SELECT CONSTRAINT_NAME AS fk
       FROM information_schema.KEY_COLUMN_USAGE
      WHERE TABLE_SCHEMA = DATABASE()
        AND TABLE_NAME = ?
        AND COLUMN_NAME = ?
        AND REFERENCED_TABLE_NAME IS NOT NULL`,
    [table, column],
  );
  const seen = new Set();
  for (const r of rows) {
    if (seen.has(r.fk)) continue;
    seen.add(r.fk);
    await conn.query(
      `ALTER TABLE \`${table}\` DROP FOREIGN KEY \`${r.fk}\``,
    );
    console.log(`🗑️ dropped fk ${r.fk} on ${table}`);
  }
}

async function ensureFk(conn, table, name, ddl) {
  if (await fkExists(conn, table, name)) {
    console.log(`⏩ fk ${name}`);
    return;
  }
  await conn.query(`ALTER TABLE \`${table}\` ADD CONSTRAINT \`${name}\` ${ddl}`);
  console.log(`✅ fk ${name}`);
}

const BRANCHED = [
  "settings",
  "categories",
  "customers",
  "customer_ledger_entries",
  "suppliers",
  "karigars",
  "gold_rates",
  "jewellery_items",
  "jewellery_images",
  "sales",
  "sale_items",
  "payments",
  "old_gold_purchases",
  "exchanges",
  "repairs",
  "custom_orders",
  "karigar_work",
  "expenses",
  "installment_plans",
  "installment_payments",
  "inventory_logs",
];

async function main() {
  const conn = await mysql.createConnection({
    host: process.env.DB_HOST || "127.0.0.1",
    user: process.env.DB_USER || "root",
    password: process.env.DB_PASSWORD || "",
    database: process.env.DB_NAME || "gold_db",
    port: Number(process.env.DB_PORT || 3306),
    multipleStatements: true,
  });

  console.log("🌱 Migrating multi-branch…", process.env.DB_NAME || "gold_db");

  try {
    await ensureColumn(
      conn,
      "plans",
      "hasMultiBranch",
      "hasMultiBranch TINYINT(1) NOT NULL DEFAULT 0 AFTER hasMobileApp",
    );
    await ensureColumn(
      conn,
      "plans",
      "maxBranches",
      "maxBranches INT NOT NULL DEFAULT 1 AFTER hasMultiBranch",
    );

    await conn.query(
      "UPDATE plans SET hasMultiBranch=0, maxBranches=1 WHERE name='Basic'",
    );
    await conn.query(
      "UPDATE plans SET hasMultiBranch=1, maxBranches=3 WHERE name='Pro'",
    );
    await conn.query(
      "UPDATE plans SET hasMultiBranch=1, maxBranches=10 WHERE name='Enterprise'",
    );
    console.log("✅ plan branch limits set");

    if (!(await tableExists(conn, "branches"))) {
      await conn.query(`
        CREATE TABLE branches (
          id         INT NOT NULL AUTO_INCREMENT,
          uuid       CHAR(36) NULL,
          ownerId    INT NOT NULL,
          userId     INT NOT NULL,
          name       VARCHAR(191) NOT NULL,
          phone      VARCHAR(40) NULL,
          address    VARCHAR(512) NULL,
          code       VARCHAR(40) NULL,
          isDefault  TINYINT(1) NOT NULL DEFAULT 0,
          isDeleted  TINYINT(1) NOT NULL DEFAULT 0,
          deletedAt  DATETIME NULL,
          createdOn  DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
          updatedAt  DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
          PRIMARY KEY (id),
          UNIQUE KEY uq_branches_owner_uuid (ownerId, uuid),
          KEY idx_branches_owner_updated (ownerId, updatedAt),
          KEY idx_branches_owner_default (ownerId, isDefault),
          CONSTRAINT fk_branches_owner FOREIGN KEY (ownerId) REFERENCES users(id) ON DELETE CASCADE
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci`);
      console.log("✅ created branches");
    } else {
      console.log("⏩ branches table exists");
    }

    await ensureColumn(
      conn,
      "users",
      "homeBranchId",
      "homeBranchId INT NULL AFTER trialEndsAt",
    );

    // Default branch per owner
    const [owners] = await conn.query(
      `SELECT u.id, u.name, s.shopName, s.shopPhone, s.shopAddress
         FROM users u
         LEFT JOIN settings s ON s.ownerId = u.id AND s.isDeleted = 0
        WHERE u.role = 'owner' AND u.parentId IS NULL`,
    );
    for (const o of owners) {
      const [existing] = await conn.query(
        `SELECT id FROM branches WHERE ownerId=? AND isDeleted=0 LIMIT 1`,
        [o.id],
      );
      if (existing.length) continue;
      const name =
        (o.shopName && String(o.shopName).trim()) ||
        `${o.name} — Main`;
      const [ins] = await conn.query(
        `INSERT INTO branches
          (uuid, ownerId, userId, name, phone, address, code, isDefault)
         VALUES (?,?,?,?,?,?, 'MAIN', 1)`,
        [uuid(), o.id, o.id, name, o.shopPhone || null, o.shopAddress || null],
      );
      console.log(`✅ default branch for owner ${o.id} → ${ins.insertId}`);
    }

    await conn.query(`
      UPDATE users u
      INNER JOIN branches b ON b.ownerId = u.id AND b.isDefault = 1 AND b.isDeleted = 0
         SET u.homeBranchId = b.id
       WHERE u.role = 'owner' AND u.parentId IS NULL AND u.homeBranchId IS NULL`);

    for (const table of BRANCHED) {
      if (!(await tableExists(conn, table))) {
        console.log(`⚠️ skip missing table ${table}`);
        continue;
      }
      await ensureColumn(
        conn,
        table,
        "branchId",
        "branchId INT NULL AFTER ownerId",
      );
      await conn.query(
        `UPDATE \`${table}\` t
         INNER JOIN branches b ON b.ownerId = t.ownerId AND b.isDefault = 1 AND b.isDeleted = 0
            SET t.branchId = b.id
          WHERE t.branchId IS NULL`,
      );
      // Only tighten NOT NULL when every row has a value
      const [nulls] = await conn.query(
        `SELECT COUNT(*) AS c FROM \`${table}\` WHERE branchId IS NULL`,
      );
      if (Number(nulls[0].c) === 0) {
        await conn.query(
          `ALTER TABLE \`${table}\` MODIFY branchId INT NOT NULL`,
        );
      } else {
        console.warn(
          `⚠️ ${table} still has ${nulls[0].c} NULL branchId — left nullable`,
        );
      }
      await ensureIndex(
        conn,
        table,
        `idx_${table}_branch`.slice(0, 64),
        `KEY \`idx_${table.slice(0, 40)}_branch\` (branchId)`,
      );
      const fkName = `fk_${table.slice(0, 40)}_branch`;
      await ensureFk(
        conn,
        table,
        fkName,
        `FOREIGN KEY (branchId) REFERENCES branches(id) ON DELETE RESTRICT`,
      );
    }

    // settings unique — fk_settings_owner uses uq_settings_owner as its supporting index
    try {
      await conn.query(
        "ALTER TABLE `settings` DROP FOREIGN KEY `fk_settings_owner`",
      );
      console.log("🗑️ dropped fk fk_settings_owner on settings");
    } catch (e) {
      if (!/Unknown|check that (column\/key|it) exists/i.test(e.message)) {
        throw e;
      }
    }
    await dropIndexIfExists(conn, "settings", "uq_settings_owner");
    await ensureIndex(
      conn,
      "settings",
      "uq_settings_owner_branch",
      "UNIQUE KEY uq_settings_owner_branch (ownerId, branchId)",
    );
    await ensureFk(
      conn,
      "settings",
      "fk_settings_owner",
      "FOREIGN KEY (ownerId) REFERENCES users(id) ON DELETE CASCADE",
    );

    // items uniques
    await dropFksOnColumn(conn, "jewellery_items", "barcode");
    await dropFksOnColumn(conn, "jewellery_items", "tagNumber");
    await dropFksReferencingColumn(conn, "jewellery_items", "barcode");
    await dropFksReferencingColumn(conn, "jewellery_items", "tagNumber");
    await dropIndexIfExists(conn, "jewellery_items", "uq_items_owner_barcode");
    await dropIndexIfExists(conn, "jewellery_items", "uq_items_owner_tag");
    await ensureIndex(
      conn,
      "jewellery_items",
      "uq_items_owner_branch_barcode",
      "UNIQUE KEY uq_items_owner_branch_barcode (ownerId, branchId, barcode)",
    );
    await ensureIndex(
      conn,
      "jewellery_items",
      "uq_items_owner_branch_tag",
      "UNIQUE KEY uq_items_owner_branch_tag (ownerId, branchId, tagNumber)",
    );

    await dropFksOnColumn(conn, "sales", "invoiceNumber");
    await dropFksReferencingColumn(conn, "sales", "invoiceNumber");
    await dropIndexIfExists(conn, "sales", "uq_sales_owner_invoice");
    await ensureIndex(
      conn,
      "sales",
      "uq_sales_owner_branch_invoice",
      "UNIQUE KEY uq_sales_owner_branch_invoice (ownerId, branchId, invoiceNumber)",
    );

    await ensureFk(
      conn,
      "users",
      "fk_users_home_branch",
      "FOREIGN KEY (homeBranchId) REFERENCES branches(id) ON DELETE SET NULL",
    );

    console.log("\n🎉 Multi-branch migration complete.");
  } finally {
    await conn.end();
  }
}

main().catch((err) => {
  console.error("❌ Migration failed:", err.message);
  process.exitCode = 1;
});
