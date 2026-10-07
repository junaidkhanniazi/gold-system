const pool = require("../models/db");
const { newUuid, badRequest, str, money, weight, round2 } = require("../utils/validate");

// Tenant-scoped; soft-deleted excluded; idempotent on uuid.
// balanceAmount is RECOMPUTED server-side = newItemPrice − oldGoldValue (H2);
// it may legitimately be negative (the shop pays the customer the difference).

async function ownedCustomer(raw, ownerId, branchId) {
  if (raw == null || raw === "") return null;
  const id = Number(raw);
  const [rows] = await pool.query(
    `SELECT id FROM customers WHERE id=? AND ownerId=? AND branchId=? AND isDeleted=0`,
    [id, ownerId, branchId]
  );
  return rows.length ? id : false;
}

exports.getExchanges = async (req, res) => {
  try {
    const [rows] = await pool.query(
      `SELECT e.*, c.name AS customerName
         FROM exchanges e LEFT JOIN customers c ON c.id = e.customerId
        WHERE e.ownerId=? AND e.branchId=? AND e.isDeleted=0 ORDER BY e.id DESC`,
      [req.ownerId, req.branchId]
    );
    res.json({ success: true, exchanges: rows });
  } catch (error) {
    console.error("Get exchanges error:", error);
    res.status(500).json({ success: false, message: "Failed to fetch exchanges" });
  }
};

exports.getExchangeById = async (req, res) => {
  try {
    const [rows] = await pool.query(
      `SELECT e.*, c.name AS customerName
         FROM exchanges e LEFT JOIN customers c ON c.id = e.customerId
        WHERE e.id=? AND e.ownerId=? AND e.branchId=? AND e.isDeleted=0`,
      [req.params.id, req.ownerId, req.branchId]
    );
    if (rows.length === 0) {
      return res.status(404).json({ success: false, message: "Exchange not found" });
    }
    res.json({ success: true, exchange: rows[0] });
  } catch (error) {
    console.error("Get exchange error:", error);
    res.status(500).json({ success: false, message: "Failed to fetch exchange" });
  }
};

function parseExchange(req, customerId) {
  const oldGoldWeight = weight(req.body.oldGoldWeight);
  const oldGoldRate = money(req.body.oldGoldRate);
  const oldGoldValue = money(req.body.oldGoldValue);
  const newItemPrice = money(req.body.newItemPrice ?? req.body.newJewelleryValue);
  if ([oldGoldWeight, oldGoldRate, oldGoldValue, newItemPrice].some(Number.isNaN)) {
    return { error: "Old-gold/new-item values must be non-negative numbers" };
  }
  return {
    customerId,
    oldGoldWeight,
    oldGoldRate,
    oldGoldValue,
    newItemPrice,
    balanceAmount: round2(newItemPrice - oldGoldValue), // recomputed; may be negative
    oldGoldPurity: str(req.body.oldGoldPurity, { max: 20 }) || null,
    paymentMethod: str(req.body.paymentMethod, { max: 32 }) || null,
    paymentStatus: str(req.body.paymentStatus, { max: 32 }) || null,
    notes: str(req.body.notes, { max: 2000 }) || null,
  };
}

exports.createExchange = async (req, res) => {
  try {
    const customerId = await ownedCustomer(req.body.customerId, req.ownerId, req.branchId);
    if (customerId === false) return badRequest(res, "Invalid customer");
    if (customerId == null) return badRequest(res, "Customer is required");
    const f = parseExchange(req, customerId);
    if (f.error) return badRequest(res, f.error);
    const uuid = req.body.uuid || newUuid();

    await pool.query(
      `INSERT INTO exchanges
        (uuid, ownerId, branchId, userId, customerId, oldGoldWeight, oldGoldPurity, oldGoldRate,
         oldGoldValue, newItemPrice, balanceAmount, paymentMethod, paymentStatus, notes)
       VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?)
       ON DUPLICATE KEY UPDATE customerId=VALUES(customerId), oldGoldWeight=VALUES(oldGoldWeight),
         oldGoldPurity=VALUES(oldGoldPurity), oldGoldRate=VALUES(oldGoldRate),
         oldGoldValue=VALUES(oldGoldValue), newItemPrice=VALUES(newItemPrice),
         balanceAmount=VALUES(balanceAmount), paymentMethod=VALUES(paymentMethod),
         paymentStatus=VALUES(paymentStatus), notes=VALUES(notes), isDeleted=0, deletedAt=NULL`,
      [uuid, req.ownerId, req.branchId, req.userId, f.customerId, f.oldGoldWeight, f.oldGoldPurity, f.oldGoldRate,
       f.oldGoldValue, f.newItemPrice, f.balanceAmount, f.paymentMethod, f.paymentStatus, f.notes]
    );
    const [rows] = await pool.query(
      `SELECT e.*, c.name AS customerName
         FROM exchanges e LEFT JOIN customers c ON c.id = e.customerId
        WHERE e.ownerId=? AND e.branchId=? AND e.uuid=?`,
      [req.ownerId, req.branchId, uuid]
    );
    res.status(201).json({ success: true, message: "Exchange created successfully", exchange: rows[0] });
  } catch (error) {
    console.error("Create exchange error:", error);
    res.status(500).json({ success: false, message: "Failed to create exchange" });
  }
};

exports.updateExchange = async (req, res) => {
  try {
    const customerId = await ownedCustomer(req.body.customerId, req.ownerId, req.branchId);
    if (customerId === false) return badRequest(res, "Invalid customer");
    if (customerId == null) return badRequest(res, "Customer is required");
    const f = parseExchange(req, customerId);
    if (f.error) return badRequest(res, f.error);

    const [result] = await pool.query(
      `UPDATE exchanges SET customerId=?, oldGoldWeight=?, oldGoldPurity=?, oldGoldRate=?,
         oldGoldValue=?, newItemPrice=?, balanceAmount=?, paymentMethod=?, paymentStatus=?, notes=?
        WHERE id=? AND ownerId=? AND branchId=? AND isDeleted=0`,
      [f.customerId, f.oldGoldWeight, f.oldGoldPurity, f.oldGoldRate, f.oldGoldValue, f.newItemPrice,
       f.balanceAmount, f.paymentMethod, f.paymentStatus, f.notes, req.params.id, req.ownerId, req.branchId]
    );
    if (result.affectedRows === 0) {
      return res.status(404).json({ success: false, message: "Exchange not found" });
    }
    const [rows] = await pool.query(
      `SELECT e.*, c.name AS customerName
         FROM exchanges e LEFT JOIN customers c ON c.id = e.customerId
        WHERE e.id=? AND e.ownerId=? AND e.branchId=?`,
      [req.params.id, req.ownerId, req.branchId]
    );
    res.json({ success: true, message: "Exchange updated successfully", exchange: rows[0] });
  } catch (error) {
    console.error("Update exchange error:", error);
    res.status(500).json({ success: false, message: "Failed to update exchange" });
  }
};

exports.deleteExchange = async (req, res) => {
  try {
    const [result] = await pool.query(
      `UPDATE exchanges SET isDeleted=1, deletedAt=NOW()
        WHERE id=? AND ownerId=? AND branchId=? AND isDeleted=0`,
      [req.params.id, req.ownerId, req.branchId]
    );
    if (result.affectedRows === 0) {
      return res.status(404).json({ success: false, message: "Exchange not found" });
    }
    res.json({ success: true, message: "Exchange deleted successfully" });
  } catch (error) {
    console.error("Delete exchange error:", error);
    res.status(500).json({ success: false, message: "Failed to delete exchange" });
  }
};
