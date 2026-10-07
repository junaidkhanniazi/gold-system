const pool = require("../models/db");
const { newUuid, badRequest, str, money, weight } = require("../utils/validate");

// Verify a referenced row belongs to this tenant+branch (FK ownership). Returns the id,
// null when not provided, or false when it doesn't belong to the tenant.
async function ownedId(table, raw, ownerId, branchId) {
  if (raw == null || raw === "") return null;
  const id = Number(raw);
  const [rows] = await pool.query(
    `SELECT id FROM ${table} WHERE id=? AND ownerId=? AND branchId=? AND isDeleted=0`,
    [id, ownerId, branchId]
  );
  return rows.length ? id : false;
}

exports.getRepairs = async (req, res) => {
  try {
    const [rows] = await pool.query(
      `SELECT * FROM repairs WHERE ownerId=? AND branchId=? AND isDeleted=0 ORDER BY id DESC`,
      [req.ownerId, req.branchId]
    );
    res.json({ success: true, repairs: rows });
  } catch (error) {
    console.error("Get repairs error:", error);
    res.status(500).json({ success: false, message: "Failed to fetch repairs" });
  }
};

exports.getRepairById = async (req, res) => {
  try {
    const [rows] = await pool.query(
      `SELECT * FROM repairs WHERE id=? AND ownerId=? AND branchId=? AND isDeleted=0`,
      [req.params.id, req.ownerId, req.branchId]
    );
    if (rows.length === 0) {
      return res.status(404).json({ success: false, message: "Repair not found" });
    }
    res.json({ success: true, repair: rows[0] });
  } catch (error) {
    console.error("Get repair error:", error);
    res.status(500).json({ success: false, message: "Failed to fetch repair" });
  }
};

exports.createRepair = async (req, res) => {
  try {
    const customerId = await ownedId("customers", req.body.customerId, req.ownerId, req.branchId);
    if (customerId === false) return badRequest(res, "Invalid customer");
    const itemDescription = str(req.body.itemDescription, { max: 512 });
    const w = weight(req.body.weight);
    const charges = money(req.body.charges);
    if (Number.isNaN(w) || Number.isNaN(charges)) {
      return badRequest(res, "Weight and charges must be non-negative numbers");
    }
    const problem = str(req.body.problem, { max: 2000 }) || null;
    const status = str(req.body.status, { max: 32 }) || "Pending";
    const deliveryDate = req.body.deliveryDate || null;
    const uuid = req.body.uuid || newUuid();

    await pool.query(
      `INSERT INTO repairs
        (uuid, ownerId, branchId, userId, customerId, itemDescription, weight, problem, charges, deliveryDate, status)
       VALUES (?,?,?,?,?,?,?,?,?,?,?)
       ON DUPLICATE KEY UPDATE customerId=VALUES(customerId), itemDescription=VALUES(itemDescription),
         weight=VALUES(weight), problem=VALUES(problem), charges=VALUES(charges),
         deliveryDate=VALUES(deliveryDate), status=VALUES(status), isDeleted=0, deletedAt=NULL`,
      [uuid, req.ownerId, req.branchId, req.userId, customerId, itemDescription, w, problem, charges, deliveryDate, status]
    );
    const [rows] = await pool.query(
      `SELECT * FROM repairs WHERE ownerId=? AND branchId=? AND uuid=?`,
      [req.ownerId, req.branchId, uuid]
    );
    res.status(201).json({ success: true, message: "Repair created successfully", repair: rows[0] });
  } catch (error) {
    console.error("Create repair error:", error);
    res.status(500).json({ success: false, message: "Failed to create repair" });
  }
};

exports.updateRepair = async (req, res) => {
  try {
    const customerId = await ownedId("customers", req.body.customerId, req.ownerId, req.branchId);
    if (customerId === false) return badRequest(res, "Invalid customer");
    const itemDescription = str(req.body.itemDescription, { max: 512 });
    const w = weight(req.body.weight);
    const charges = money(req.body.charges);
    if (Number.isNaN(w) || Number.isNaN(charges)) {
      return badRequest(res, "Weight and charges must be non-negative numbers");
    }
    const problem = str(req.body.problem, { max: 2000 }) || null;
    const status = str(req.body.status, { max: 32 }) || "Pending";
    const deliveryDate = req.body.deliveryDate || null;

    const [result] = await pool.query(
      `UPDATE repairs SET customerId=?, itemDescription=?, weight=?, problem=?, charges=?,
         deliveryDate=?, status=?
        WHERE id=? AND ownerId=? AND branchId=? AND isDeleted=0`,
      [customerId, itemDescription, w, problem, charges, deliveryDate, status, req.params.id, req.ownerId, req.branchId]
    );
    if (result.affectedRows === 0) {
      return res.status(404).json({ success: false, message: "Repair not found" });
    }
    const [rows] = await pool.query(
      `SELECT * FROM repairs WHERE id=? AND ownerId=? AND branchId=?`,
      [req.params.id, req.ownerId, req.branchId]
    );
    res.json({ success: true, message: "Repair updated successfully", repair: rows[0] });
  } catch (error) {
    console.error("Update repair error:", error);
    res.status(500).json({ success: false, message: "Failed to update repair" });
  }
};

exports.deleteRepair = async (req, res) => {
  try {
    const [result] = await pool.query(
      `UPDATE repairs SET isDeleted=1, deletedAt=NOW()
        WHERE id=? AND ownerId=? AND branchId=? AND isDeleted=0`,
      [req.params.id, req.ownerId, req.branchId]
    );
    if (result.affectedRows === 0) {
      return res.status(404).json({ success: false, message: "Repair not found" });
    }
    res.json({ success: true, message: "Repair deleted successfully" });
  } catch (error) {
    console.error("Delete repair error:", error);
    res.status(500).json({ success: false, message: "Failed to delete repair" });
  }
};
