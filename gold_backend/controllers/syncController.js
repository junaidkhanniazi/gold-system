const pool = require("../models/db");

exports.fullSync = async (req, res) => {
  try {

    const loggedInUserId = req.user.userId;

    /// ================= GET USER =================
    const [userRows] = await pool.query(
      "SELECT * FROM users WHERE id=?",
      [loggedInUserId]
    );

    if (userRows.length === 0) {
      return res.status(404).json({ error: "User not found" });
    }

    const loggedUser = userRows[0];

    /// ================= BLOCK SUBUSER =================
    if (loggedUser.parentId) {
      return res.status(403).json({
        error: "SubUsers are not allowed to perform full sync"
      });
    }

    const ownerId = loggedUser.id;

    /// ================= GET OWNER + SUBUSERS =================
    const [allUsers] = await pool.query(
      "SELECT * FROM users WHERE id=? OR parentId=?",
      [ownerId, ownerId]
    );

    const userIds = allUsers.map(u => u.id);
    const placeholders = userIds.map(() => "?").join(",");

    /// ================= FETCH DATA =================
    const [

      categories,
      customers,
      suppliers,
      jewelleryItems,
      jewelleryImages,
      goldRates,
      sales,
      saleItems,
      payments,
      oldGoldPurchases,
      exchanges,
      repairs,
      customOrders,
      karigars,
      karigarWork,
      expenses,
      installmentPlans,
      installmentPayments,
      inventoryLogs,
      settings,
      permissions,
      customerLedgerEntries

    ] = await Promise.all([

      pool.query(`SELECT * FROM categories WHERE userId IN (${placeholders})`, userIds),

      pool.query(`SELECT * FROM customers WHERE userId IN (${placeholders})`, userIds),

      pool.query(`SELECT * FROM suppliers WHERE userId IN (${placeholders})`, userIds),

      pool.query(`SELECT * FROM jewellery_items WHERE userId IN (${placeholders})`, userIds),

      pool.query(`SELECT * FROM jewellery_images WHERE userId IN (${placeholders})`, userIds),

      pool.query(`SELECT * FROM gold_rates WHERE userId IN (${placeholders})`, userIds),

      pool.query(`SELECT * FROM sales WHERE userId IN (${placeholders})`, userIds),

      pool.query(`SELECT * FROM sale_items WHERE userId IN (${placeholders})`, userIds),

      pool.query(`SELECT * FROM payments WHERE userId IN (${placeholders})`, userIds),

      pool.query(`SELECT * FROM old_gold_purchases WHERE userId IN (${placeholders})`, userIds),

      pool.query(`SELECT * FROM exchanges WHERE userId IN (${placeholders})`, userIds),

      pool.query(`SELECT * FROM repairs WHERE userId IN (${placeholders})`, userIds),

      pool.query(`SELECT * FROM custom_orders WHERE userId IN (${placeholders})`, userIds),

      pool.query(`SELECT * FROM karigars WHERE userId IN (${placeholders})`, userIds),

      pool.query(`SELECT * FROM karigar_work WHERE userId IN (${placeholders})`, userIds),

      pool.query(`SELECT * FROM expenses WHERE userId IN (${placeholders})`, userIds),

      pool.query(`SELECT * FROM installment_plans WHERE userId IN (${placeholders})`, userIds),

      pool.query(`SELECT * FROM installment_payments WHERE userId IN (${placeholders})`, userIds),

      pool.query(`SELECT * FROM inventory_logs WHERE userId IN (${placeholders})`, userIds),

      pool.query(`SELECT * FROM settings WHERE userId IN (${placeholders})`, userIds),

      pool.query(`SELECT * FROM permissions WHERE userId IN (${placeholders})`, userIds),

      pool.query(`SELECT * FROM customer_ledger_entries WHERE userId IN (${placeholders})`, userIds),

    ]);

    /// ================= RESPONSE =================
    res.json({
      success: true,
      ownerId,
      // Deleted (deactivated) sub-users stay out of the device's user list;
      // otherwise every login brought them back (APP-04). allUsers is still
      // used above so their past records sync.
      users: allUsers.filter((u) => u.status !== "inactive"),
      data: {

        categories: categories[0],
        customers: customers[0],
        suppliers: suppliers[0],

        jewellery_items: jewelleryItems[0],
        jewellery_images: jewelleryImages[0],

        gold_rates: goldRates[0],

        sales: sales[0],
        sale_items: saleItems[0],
        payments: payments[0],

        old_gold_purchases: oldGoldPurchases[0],
        exchanges: exchanges[0],

        repairs: repairs[0],
        custom_orders: customOrders[0],

        karigars: karigars[0],
        karigar_work: karigarWork[0],

        expenses: expenses[0],

        installment_plans: installmentPlans[0],
        installment_payments: installmentPayments[0],

        inventory_logs: inventoryLogs[0],

        settings: settings[0],

        permissions: permissions[0],

        customer_ledger_entries: customerLedgerEntries[0]

      }
    });

  } catch (err) {

    console.error("FULL SYNC ERROR:", err);

    res.status(500).json({
      error: "Sync failed"
    });

  }
};


exports.incrementalSync = async (req, res) => {
  try {

    const loggedInUserId = req.user.userId;
    const lastSync = req.query.lastSync;

    if (!lastSync) {
      return res.status(400).json({ error: "lastSync required" });
    }

    const [userRows] = await pool.query(
      "SELECT * FROM users WHERE id=?",
      [loggedInUserId]
    );

    if (userRows.length === 0) {
      return res.status(404).json({ error: "User not found" });
    }

    const loggedUser = userRows[0];

    const ownerId = loggedUser.parentId || loggedUser.id;

    const [allUsers] = await pool.query(
      "SELECT * FROM users WHERE id=? OR parentId=?",
      [ownerId, ownerId]
    );

    const userIds = allUsers.map(u => u.id);
    const placeholders = userIds.map(() => "?").join(",");

    const params = [...userIds, lastSync];

    const [

      categories,
      customers,
      suppliers,
      jewelleryItems,
      jewelleryImages,
      goldRates,
      sales,
      saleItems,
      payments,
      oldGoldPurchases,
      exchanges,
      repairs,
      customOrders,
      karigars,
      karigarWork,
      expenses,
      installmentPlans,
      installmentPayments,
      inventoryLogs,
      settings,
      permissions,
      customerLedgerEntries

    ] = await Promise.all([

      pool.query(`SELECT * FROM categories WHERE userId IN (${placeholders}) AND createdOn > ?`, params),

      pool.query(`SELECT * FROM customers WHERE userId IN (${placeholders}) AND createdOn > ?`, params),

      pool.query(`SELECT * FROM suppliers WHERE userId IN (${placeholders}) AND createdOn > ?`, params),

      pool.query(`SELECT * FROM jewellery_items WHERE userId IN (${placeholders}) AND createdOn > ?`, params),

      pool.query(`SELECT * FROM jewellery_images WHERE userId IN (${placeholders}) AND createdOn > ?`, params),

      pool.query(`SELECT * FROM gold_rates WHERE userId IN (${placeholders}) AND createdOn > ?`, params),

      pool.query(`SELECT * FROM sales WHERE userId IN (${placeholders}) AND createdOn > ?`, params),

      pool.query(`SELECT * FROM sale_items WHERE userId IN (${placeholders}) AND createdOn > ?`, params),

      pool.query(`SELECT * FROM payments WHERE userId IN (${placeholders}) AND createdOn > ?`, params),

      pool.query(`SELECT * FROM old_gold_purchases WHERE userId IN (${placeholders}) AND createdOn > ?`, params),

      pool.query(`SELECT * FROM exchanges WHERE userId IN (${placeholders}) AND createdOn > ?`, params),

      pool.query(`SELECT * FROM repairs WHERE userId IN (${placeholders}) AND createdOn > ?`, params),

      pool.query(`SELECT * FROM custom_orders WHERE userId IN (${placeholders}) AND createdOn > ?`, params),

      pool.query(`SELECT * FROM karigars WHERE userId IN (${placeholders}) AND createdOn > ?`, params),

      pool.query(`SELECT * FROM karigar_work WHERE userId IN (${placeholders}) AND createdOn > ?`, params),

      pool.query(`SELECT * FROM expenses WHERE userId IN (${placeholders}) AND createdOn > ?`, params),

      pool.query(`SELECT * FROM installment_plans WHERE userId IN (${placeholders}) AND createdOn > ?`, params),

      pool.query(`SELECT * FROM installment_payments WHERE userId IN (${placeholders}) AND createdOn > ?`, params),

      pool.query(`SELECT * FROM inventory_logs WHERE userId IN (${placeholders}) AND createdOn > ?`, params),

      pool.query(`SELECT * FROM settings WHERE userId IN (${placeholders}) AND createdOn > ?`, params),

      pool.query(`SELECT * FROM permissions WHERE userId IN (${placeholders}) AND createdOn > ?`, params),

      pool.query(`SELECT * FROM customer_ledger_entries WHERE userId IN (${placeholders}) AND createdOn > ?`, params),

    ]);

    res.json({
      success: true,
      serverTime: new Date(),
      data: {

        categories: categories[0],
        customers: customers[0],
        suppliers: suppliers[0],

        jewellery_items: jewelleryItems[0],
        jewellery_images: jewelleryImages[0],

        gold_rates: goldRates[0],

        sales: sales[0],
        sale_items: saleItems[0],
        payments: payments[0],

        old_gold_purchases: oldGoldPurchases[0],
        exchanges: exchanges[0],

        repairs: repairs[0],
        custom_orders: customOrders[0],

        karigars: karigars[0],
        karigar_work: karigarWork[0],

        expenses: expenses[0],

        installment_plans: installmentPlans[0],
        installment_payments: installmentPayments[0],

        inventory_logs: inventoryLogs[0],

        settings: settings[0],

        permissions: permissions[0],

        customer_ledger_entries: customerLedgerEntries[0]

      }
    });

  } catch (err) {

    console.error("INCREMENTAL SYNC ERROR:", err);

    res.status(500).json({
      error: "Incremental sync failed"
    });

  }
};

// ===========================================================================
// NEW uuid/cursor/deletions PULL contract for the rebuilt SyncEngine.
// GET /api/v1/sync/pull?since=<ISO>  (omit `since` for a full snapshot)
// Returns: { success, serverTime, tables: { <table>: { upserts:[...], deletions:[{uuid,deletedAt}] } } }
// Each upsert row includes its own uuid + parent uuids (FK remap) so the client
// resolves references without server integer ids (audit SYNC-03/05/06).
// ===========================================================================
const SYNC_TABLES = [
  { t: "branches", noBranch: true },
  { t: "categories" },
  { t: "customers" },
  { t: "suppliers" },
  { t: "karigars" },
  { t: "gold_rates" },
  { t: "expenses" },
  { t: "settings" },
  { t: "permissions", noBranch: true },
  { t: "jewellery_items", fks: [["categoryId", "categories", "categoryUuid"]] },
  { t: "jewellery_images", fks: [["itemId", "jewellery_items", "itemUuid"]] },
  { t: "sales", fks: [["customerId", "customers", "customerUuid"]] },
  { t: "sale_items", fks: [["saleId", "sales", "saleUuid"], ["itemId", "jewellery_items", "itemUuid"]] },
  { t: "payments", fks: [["saleId", "sales", "saleUuid"]] },
  { t: "old_gold_purchases", fks: [["customerId", "customers", "customerUuid"]] },
  { t: "exchanges", fks: [["customerId", "customers", "customerUuid"]] },
  { t: "repairs", fks: [["customerId", "customers", "customerUuid"]] },
  { t: "custom_orders", fks: [["customerId", "customers", "customerUuid"], ["karigarId", "karigars", "karigarUuid"]] },
  { t: "karigar_work", fks: [["karigarId", "karigars", "karigarUuid"]] },
  { t: "installment_plans", fks: [["customerId", "customers", "customerUuid"]] },
  { t: "installment_payments", fks: [["planId", "installment_plans", "planUuid"]] },
  { t: "inventory_logs", fks: [["itemId", "jewellery_items", "itemUuid"], ["referenceId", "sales", "referenceUuid"]] },
  { t: "customer_ledger_entries", fks: [["customerId", "customers", "customerUuid"]] },
];

exports.changes = async (req, res) => {
  try {
    const ownerId = req.ownerId || req.user.parentId || req.user.userId;
    const branchId = req.branchId;
    const since = req.query.since || null;
    const tables = {};

    for (const cfg of SYNC_TABLES) {
      const joins = (cfg.fks || [])
        .map((fk, i) => `LEFT JOIN ${fk[1]} p${i} ON p${i}.id = t.${fk[0]}`)
        .join(" ");
      const uuidCols = (cfg.fks || [])
        .map((fk, i) => `, p${i}.uuid AS ${fk[2]}`)
        .join("");

      const upParams = [ownerId];
      let branchSql = "";
      if (!cfg.noBranch) {
        if (!branchId) {
          return res.status(400).json({
            success: false,
            error: "Branch required for sync",
            code: "BRANCH_REQUIRED",
          });
        }
        branchSql = "AND t.branchId = ?";
        upParams.push(branchId);
      }
      let cursor = "";
      if (since) {
        cursor = "AND COALESCE(t.updatedAt, t.createdOn) > ?";
        upParams.push(since);
      }
      const [upserts] = await pool.query(
        `SELECT t.*${uuidCols} FROM ${cfg.t} t ${joins}
          WHERE t.ownerId = ? ${branchSql} AND t.isDeleted = 0 ${cursor} ORDER BY t.id`,
        upParams
      );

      let deletions = [];
      if (since) {
        const delParams = [ownerId];
        let delBranch = "";
        if (!cfg.noBranch) {
          delBranch = "AND branchId = ?";
          delParams.push(branchId);
        }
        delParams.push(since);
        const [del] = await pool.query(
          `SELECT uuid, deletedAt FROM ${cfg.t}
            WHERE ownerId = ? ${delBranch} AND isDeleted = 1
              AND COALESCE(updatedAt, deletedAt, createdOn) > ?`,
          delParams
        );
        deletions = del;
      }
      tables[cfg.t] = { upserts, deletions };
    }

    // users (no ownerId/isDeleted) — owner + sub-users for local auth/permissions.
    const userParams = [ownerId, ownerId];
    let userCursor = "";
    if (since) {
      userCursor = "AND COALESCE(updatedAt, createdOn) > ?";
      userParams.push(since);
    }
    const [users] = await pool.query(
      `SELECT id, uuid, parentId, name, username, email, role, status, createdOn, updatedAt
         FROM users WHERE (id = ? OR parentId = ?) ${userCursor}`,
      userParams
    );
    // Deactivated sub-users go out as deletions so devices drop them (APP-04).
    tables.users = {
      upserts: users.filter((u) => u.status !== "inactive"),
      deletions: users
        .filter((u) => u.status === "inactive" && u.uuid)
        .map((u) => ({ uuid: u.uuid, deletedAt: u.updatedAt || u.createdOn })),
    };

    res.json({
      success: true,
      serverTime: new Date().toISOString(),
      tables,
    });
  } catch (err) {
    console.error("SYNC PULL ERROR:", err);
    res.status(500).json({ success: false, error: "Sync pull failed" });
  }
};