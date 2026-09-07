const pool = require("../models/db");
const { newUuid, badRequest, num, money, weight, round2, str } = require("../utils/validate");

// Tenant-scoped; soft-deleted excluded; idempotent on uuid.
// netWeight / finalWeight / totalPaid are RECOMPUTED server-side from the inputs
// (H3) — the client can no longer claim a 100g final weight from an 8g net.

async function ownedCustomer(raw, ownerId) {
  if (raw == null || raw === "") return null;
  const id = Number(raw);
  const [rows] = await pool.query(
    `SELECT id FROM customers WHERE id=? AND ownerId=? AND isDeleted=0`,
    [id, ownerId]
  );
  return rows.length ? id : false;
}

exports.getOldGoldPurchases = async (req, res) => {
  try {
    const [rows] = await pool.query(
      `SELECT p.*, c.name AS customerName
         FROM old_gold_purchases p LEFT JOIN customers c ON c.id = p.customerId
        WHERE p.ownerId=? AND p.isDeleted=0 ORDER BY p.id DESC`,
      [req.ownerId]
    );
    res.json({ success: true, purchases: rows });
  } catch (error) {
    console.error("Get old gold purchases error:", error);
    res.status(500).json({ success: false, message: "Failed to fetch purchases" });
  }
};

exports.getOldGoldPurchaseById = async (req, res) => {
  try {
    const [rows] = await pool.query(
      `SELECT p.*, c.name AS customerName
         FROM old_gold_purchases p LEFT JOIN customers c ON c.id = p.customerId
        WHERE p.id=? AND p.ownerId=? AND p.isDeleted=0`,
      [req.params.id, req.ownerId]
    );
    if (rows.length === 0) {
      return res.status(404).json({ success: false, message: "Purchase not found" });
    }
    res.json({ success: true, purchase: rows[0] });
  } catch (error) {
    console.error("Get purchase error:", error);
    res.status(500).json({ success: false, message: "Failed to fetch purchase" });
  }
};

function parsePurchase(req, customerId) {
  const grossWeight = weight(req.body.grossWeight);
  const stoneWeight = weight(req.body.stoneWeight);
  const deductionPercent = num(req.body.deductionPercent, { min: 0, max: 100 });
  const rateUsed = money(req.body.rateUsed);
  if ([grossWeight, stoneWeight, deductionPercent, rateUsed].some(Number.isNaN)) {
    return { error: "Weights/rate must be valid (deduction 0–100)" };
  }
  if (stoneWeight > grossWeight) {
    return { error: "Stone weight cannot exceed gross weight" };
  }
  const netWeight = round2(grossWeight - stoneWeight);
  const finalWeight = Math.round(netWeight * (1 - deductionPercent / 100) * 1000) / 1000;
  const totalPaid = round2(finalWeight * rateUsed);
  // Purity drives the rate the counter quoted; weightUnit is only how the
  // metal was keyed in (tola/masha/ratti) — weights are always stored in grams.
  const purity = str(req.body.purity, { max: 20 }) || null;
  const weightUnit = str(req.body.weightUnit, { max: 20 }) || null;
  return { customerId, grossWeight, stoneWeight, netWeight, deductionPercent,
    finalWeight, purity, weightUnit, rateUsed, totalPaid };
}

exports.createOldGoldPurchase = async (req, res) => {
  try {
    const customerId = await ownedCustomer(req.body.customerId, req.ownerId);
    if (customerId === false) return badRequest(res, "Invalid customer");
    const f = parsePurchase(req, customerId);
    if (f.error) return badRequest(res, f.error);
    const uuid = req.body.uuid || newUuid();

    await pool.query(
      `INSERT INTO old_gold_purchases
        (uuid, ownerId, userId, customerId, grossWeight, stoneWeight, netWeight,
         deductionPercent, finalWeight, purity, weightUnit, rateUsed, totalPaid)
       VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?)
       ON DUPLICATE KEY UPDATE customerId=VALUES(customerId), grossWeight=VALUES(grossWeight),
         stoneWeight=VALUES(stoneWeight), netWeight=VALUES(netWeight),
         deductionPercent=VALUES(deductionPercent), finalWeight=VALUES(finalWeight),
         purity=VALUES(purity), weightUnit=VALUES(weightUnit),
         rateUsed=VALUES(rateUsed), totalPaid=VALUES(totalPaid), isDeleted=0, deletedAt=NULL`,
      [uuid, req.ownerId, req.userId, f.customerId, f.grossWeight, f.stoneWeight, f.netWeight,
       f.deductionPercent, f.finalWeight, f.purity, f.weightUnit, f.rateUsed, f.totalPaid]
    );
    const [rows] = await pool.query(
      `SELECT * FROM old_gold_purchases WHERE ownerId=? AND uuid=?`,
      [req.ownerId, uuid]
    );
    res.status(201).json({ success: true, message: "Old gold purchase created", purchase: rows[0] });
  } catch (error) {
    console.error("Create purchase error:", error);
    res.status(500).json({ success: false, message: "Failed to create purchase" });
  }
};

exports.updateOldGoldPurchase = async (req, res) => {
  try {
    const customerId = await ownedCustomer(req.body.customerId, req.ownerId);
    if (customerId === false) return badRequest(res, "Invalid customer");
    const f = parsePurchase(req, customerId);
    if (f.error) return badRequest(res, f.error);

    const [result] = await pool.query(
      `UPDATE old_gold_purchases SET customerId=?, grossWeight=?, stoneWeight=?, netWeight=?,
         deductionPercent=?, finalWeight=?, purity=?, weightUnit=?, rateUsed=?, totalPaid=?
        WHERE id=? AND ownerId=? AND isDeleted=0`,
      [f.customerId, f.grossWeight, f.stoneWeight, f.netWeight, f.deductionPercent,
       f.finalWeight, f.purity, f.weightUnit, f.rateUsed, f.totalPaid, req.params.id, req.ownerId]
    );
    if (result.affectedRows === 0) {
      return res.status(404).json({ success: false, message: "Purchase not found" });
    }
    const [rows] = await pool.query(
      `SELECT * FROM old_gold_purchases WHERE id=? AND ownerId=?`,
      [req.params.id, req.ownerId]
    );
    res.json({ success: true, message: "Purchase updated", purchase: rows[0] });
  } catch (error) {
    console.error("Update purchase error:", error);
    res.status(500).json({ success: false, message: "Failed to update purchase" });
  }
};

exports.deleteOldGoldPurchase = async (req, res) => {
  try {
    const [result] = await pool.query(
      `UPDATE old_gold_purchases SET isDeleted=1, deletedAt=NOW()
        WHERE id=? AND ownerId=? AND isDeleted=0`,
      [req.params.id, req.ownerId]
    );
    if (result.affectedRows === 0) {
      return res.status(404).json({ success: false, message: "Purchase not found" });
    }
    res.json({ success: true, message: "Purchase deleted" });
  } catch (error) {
    console.error("Delete purchase error:", error);
    res.status(500).json({ success: false, message: "Failed to delete purchase" });
  }
};
