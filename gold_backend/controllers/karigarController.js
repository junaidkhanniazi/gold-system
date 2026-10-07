const pool = require("../models/db");
const { newUuid, badRequest, str } = require("../utils/validate");

// Tenant-scoped by ownerId+branchId; soft-deleted rows excluded; idempotent on uuid.

exports.getKarigars = async (req, res) => {
  try {
    const [rows] = await pool.query(
      `SELECT * FROM karigars WHERE ownerId=? AND branchId=? AND isDeleted=0 ORDER BY id DESC`,
      [req.ownerId, req.branchId]
    );
    res.json({ success: true, karigars: rows });
  } catch (error) {
    console.error("Get karigars error:", error);
    res.status(500).json({ success: false, message: "Failed to fetch karigars" });
  }
};

exports.getKarigarById = async (req, res) => {
  try {
    const [rows] = await pool.query(
      `SELECT * FROM karigars WHERE id=? AND ownerId=? AND branchId=? AND isDeleted=0`,
      [req.params.id, req.ownerId, req.branchId]
    );
    if (rows.length === 0) {
      return res.status(404).json({ success: false, message: "Karigar not found" });
    }
    res.json({ success: true, karigar: rows[0] });
  } catch (error) {
    console.error("Get karigar error:", error);
    res.status(500).json({ success: false, message: "Failed to fetch karigar" });
  }
};

exports.createKarigar = async (req, res) => {
  try {
    const name = str(req.body.name, { max: 191 }).trim();
    if (!name) return badRequest(res, "Karigar name is required");
    const phone = str(req.body.phone, { max: 64 });
    const address = str(req.body.address, { max: 512 });
    const uuid = req.body.uuid || newUuid();

    await pool.query(
      `INSERT INTO karigars (uuid, ownerId, branchId, userId, name, phone, address)
       VALUES (?,?,?,?,?,?,?)
       ON DUPLICATE KEY UPDATE name=VALUES(name), phone=VALUES(phone),
         address=VALUES(address), isDeleted=0, deletedAt=NULL`,
      [uuid, req.ownerId, req.branchId, req.userId, name, phone || null, address || null]
    );
    const [rows] = await pool.query(
      `SELECT * FROM karigars WHERE ownerId=? AND branchId=? AND uuid=?`,
      [req.ownerId, req.branchId, uuid]
    );
    res.status(201).json({
      success: true,
      message: "Karigar created successfully",
      karigar: rows[0],
    });
  } catch (error) {
    console.error("Create karigar error:", error);
    res.status(500).json({ success: false, message: "Failed to create karigar" });
  }
};

exports.updateKarigar = async (req, res) => {
  try {
    const name = str(req.body.name, { max: 191 }).trim();
    if (!name) return badRequest(res, "Karigar name is required");
    const phone = str(req.body.phone, { max: 64 });
    const address = str(req.body.address, { max: 512 });

    const [result] = await pool.query(
      `UPDATE karigars SET name=?, phone=?, address=?
        WHERE id=? AND ownerId=? AND branchId=? AND isDeleted=0`,
      [name, phone || null, address || null, req.params.id, req.ownerId, req.branchId]
    );
    if (result.affectedRows === 0) {
      return res.status(404).json({ success: false, message: "Karigar not found" });
    }
    const [rows] = await pool.query(
      `SELECT * FROM karigars WHERE id=? AND ownerId=? AND branchId=?`,
      [req.params.id, req.ownerId, req.branchId]
    );
    res.json({ success: true, message: "Karigar updated successfully", karigar: rows[0] });
  } catch (error) {
    console.error("Update karigar error:", error);
    res.status(500).json({ success: false, message: "Failed to update karigar" });
  }
};

exports.deleteKarigar = async (req, res) => {
  try {
    const [result] = await pool.query(
      `UPDATE karigars SET isDeleted=1, deletedAt=NOW()
        WHERE id=? AND ownerId=? AND branchId=? AND isDeleted=0`,
      [req.params.id, req.ownerId, req.branchId]
    );
    if (result.affectedRows === 0) {
      return res.status(404).json({ success: false, message: "Karigar not found" });
    }
    res.json({ success: true, message: "Karigar deleted successfully" });
  } catch (error) {
    console.error("Delete karigar error:", error);
    res.status(500).json({ success: false, message: "Failed to delete karigar" });
  }
};
