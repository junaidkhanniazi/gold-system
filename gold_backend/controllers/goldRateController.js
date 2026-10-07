const pool = require("../models/db");
const { newUuid, badRequest, money } = require("../utils/validate");

// Tenant-scoped by ownerId+branchId; soft-deleted rows excluded; idempotent on uuid.
// Gold-rate rows are historical (each save is a new row unless a uuid is reused).

exports.getGoldRates = async (req, res) => {
  try {
    const [rows] = await pool.query(
      `SELECT * FROM gold_rates WHERE ownerId=? AND branchId=? AND isDeleted=0 ORDER BY createdOn DESC`,
      [req.ownerId, req.branchId]
    );
    res.json({ success: true, rates: rows });
  } catch (error) {
    console.error("Get gold rates error:", error);
    res.status(500).json({ success: false, message: "Failed to fetch gold rates" });
  }
};

exports.createGoldRate = async (req, res) => {
  try {
    const rate24k = money(req.body.rate24k);
    const rate22k = money(req.body.rate22k);
    const rate21k = money(req.body.rate21k);
    const silverRate = money(req.body.silverRate);
    if ([rate24k, rate22k, rate21k, silverRate].some(Number.isNaN)) {
      return badRequest(res, "Rates must be non-negative numbers");
    }
    const uuid = req.body.uuid || newUuid();

    await pool.query(
      `INSERT INTO gold_rates (uuid, ownerId, branchId, userId, rate24k, rate22k, rate21k, silverRate)
       VALUES (?,?,?,?,?,?,?,?)
       ON DUPLICATE KEY UPDATE rate24k=VALUES(rate24k), rate22k=VALUES(rate22k),
         rate21k=VALUES(rate21k), silverRate=VALUES(silverRate), isDeleted=0, deletedAt=NULL`,
      [uuid, req.ownerId, req.branchId, req.userId, rate24k, rate22k, rate21k, silverRate]
    );
    const [rows] = await pool.query(
      `SELECT * FROM gold_rates WHERE ownerId=? AND branchId=? AND uuid=?`,
      [req.ownerId, req.branchId, uuid]
    );
    res.status(201).json({ success: true, message: "Gold rate saved", rate: rows[0] });
  } catch (error) {
    console.error("Create gold rate error:", error);
    res.status(500).json({ success: false, message: "Failed to create gold rate" });
  }
};

exports.updateGoldRate = async (req, res) => {
  try {
    const rate24k = money(req.body.rate24k);
    const rate22k = money(req.body.rate22k);
    const rate21k = money(req.body.rate21k);
    const silverRate = money(req.body.silverRate);
    if ([rate24k, rate22k, rate21k, silverRate].some(Number.isNaN)) {
      return badRequest(res, "Rates must be non-negative numbers");
    }
    const [result] = await pool.query(
      `UPDATE gold_rates SET rate24k=?, rate22k=?, rate21k=?, silverRate=?
        WHERE id=? AND ownerId=? AND branchId=? AND isDeleted=0`,
      [rate24k, rate22k, rate21k, silverRate, req.params.id, req.ownerId, req.branchId]
    );
    if (result.affectedRows === 0) {
      return res.status(404).json({ success: false, message: "Gold rate not found" });
    }
    const [rows] = await pool.query(
      `SELECT * FROM gold_rates WHERE id=? AND ownerId=? AND branchId=?`,
      [req.params.id, req.ownerId, req.branchId]
    );
    res.json({ success: true, rate: rows[0] });
  } catch (error) {
    console.error("Update gold rate error:", error);
    res.status(500).json({ success: false, message: "Failed to update gold rate" });
  }
};

exports.deleteGoldRate = async (req, res) => {
  try {
    const [result] = await pool.query(
      `UPDATE gold_rates SET isDeleted=1, deletedAt=NOW()
        WHERE id=? AND ownerId=? AND branchId=? AND isDeleted=0`,
      [req.params.id, req.ownerId, req.branchId]
    );
    if (result.affectedRows === 0) {
      return res.status(404).json({ success: false, message: "Gold rate not found" });
    }
    res.json({ success: true, message: "Gold rate deleted successfully" });
  } catch (error) {
    console.error("Delete gold rate error:", error);
    res.status(500).json({ success: false, message: "Failed to delete gold rate" });
  }
};
