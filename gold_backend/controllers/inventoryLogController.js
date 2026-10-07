const pool = require("../models/db");
const { newUuid, str, weight } = require("../utils/validate");

// Inventory logs are an audit trail, tenant-scoped by ownerId+branchId. Sale-driven logs
// are written by the sale transaction; this endpoint records manual movements.

exports.createLog = async (req, res) => {
  try {
    const action = str(req.body.action, { max: 32 }).trim();
    if (!action) {
      return res.status(400).json({ success: false, error: "Log action is required" });
    }
    const qty = Number(req.body.quantity);
    const quantity = Number.isFinite(qty) ? Math.trunc(qty) : 0; // signed: negative for sales
    const w = weight(req.body.weight);
    const referenceId =
      req.body.referenceId != null && req.body.referenceId !== ""
        ? Number(req.body.referenceId)
        : null;

    // Only attach itemId if it belongs to this tenant+branch; otherwise null (FK-safe).
    let itemId = null;
    if (req.body.itemId != null && req.body.itemId !== "") {
      const [it] = await pool.query(
        `SELECT id FROM jewellery_items WHERE id=? AND ownerId=? AND branchId=?`,
        [Number(req.body.itemId), req.ownerId, req.branchId]
      );
      itemId = it.length ? it[0].id : null;
    }
    const uuid = req.body.uuid || newUuid();

    await pool.query(
      `INSERT INTO inventory_logs (uuid, ownerId, branchId, userId, itemId, action, quantity, weight, referenceId)
       VALUES (?,?,?,?,?,?,?,?,?)
       ON DUPLICATE KEY UPDATE action=VALUES(action), quantity=VALUES(quantity),
         weight=VALUES(weight), referenceId=VALUES(referenceId), isDeleted=0, deletedAt=NULL`,
      [uuid, req.ownerId, req.branchId, req.userId, itemId, action, quantity, Number.isNaN(w) ? 0 : w, referenceId]
    );
    const [rows] = await pool.query(
      `SELECT * FROM inventory_logs WHERE ownerId=? AND branchId=? AND uuid=?`,
      [req.ownerId, req.branchId, uuid]
    );
    res.json({ success: true, log: rows[0], logId: rows[0] ? rows[0].id : null });
  } catch (error) {
    console.error("Create log error:", error);
    res.status(500).json({ success: false, message: "Failed to create log" });
  }
};

exports.getLogs = async (req, res) => {
  try {
    const [rows] = await pool.query(
      `SELECT inventory_logs.*, jewellery_items.name AS itemName
         FROM inventory_logs
         LEFT JOIN jewellery_items ON jewellery_items.id = inventory_logs.itemId
        WHERE inventory_logs.ownerId=? AND inventory_logs.branchId=? AND inventory_logs.isDeleted=0
        ORDER BY inventory_logs.id DESC`,
      [req.ownerId, req.branchId]
    );
    res.json({ success: true, logs: rows });
  } catch (error) {
    console.error("Get logs error:", error);
    res.status(500).json({ success: false, message: "Failed to fetch logs" });
  }
};
