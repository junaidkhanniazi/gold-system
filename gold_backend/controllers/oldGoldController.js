const pool = require("../models/db");
const { newUuid, badRequest, num, money, weight, round2, str } = require("../utils/validate");

// Tenant-scoped; soft-deleted excluded; idempotent on uuid.
// netWeight / finalWeight are RECOMPUTED server-side from the inputs (H3).
// totalPaid may be overridden by the client (manual payout), otherwise
// finalWeight × rateUsed. amountPaid / remaining / paymentStatus mirror sales.

let _paymentColumnsReady = false;

/** Idempotent: add payout columns on live DBs that predate this feature. */
async function ensurePaymentColumns() {
  if (_paymentColumnsReady) return;
  const alters = [
    "ALTER TABLE old_gold_purchases ADD COLUMN amountPaid DECIMAL(14,2) NOT NULL DEFAULT 0",
    "ALTER TABLE old_gold_purchases ADD COLUMN remainingAmount DECIMAL(14,2) NOT NULL DEFAULT 0",
    "ALTER TABLE old_gold_purchases ADD COLUMN paymentStatus VARCHAR(32) NULL",
  ];
  for (const sql of alters) {
    try {
      await pool.query(sql);
    } catch (err) {
      // Duplicate column → already migrated.
      if (err && (err.code === "ER_DUP_FIELDNAME" || err.errno === 1060)) {
        continue;
      }
      console.error("old_gold ensurePaymentColumns:", err.message || err);
    }
  }
  try {
    await pool.query(
      `UPDATE old_gold_purchases
       SET remainingAmount = COALESCE(totalPaid, 0) - COALESCE(amountPaid, 0),
           paymentStatus = CASE
             WHEN COALESCE(totalPaid, 0) <= 0 THEN 'paid'
             WHEN COALESCE(amountPaid, 0) <= 0 THEN 'unpaid'
             WHEN COALESCE(amountPaid, 0) >= COALESCE(totalPaid, 0) THEN 'paid'
             ELSE 'partial'
           END
       WHERE paymentStatus IS NULL`
    );
  } catch (_) {/* ignore */}
  _paymentColumnsReady = true;
}

async function ownedCustomer(raw, ownerId, branchId) {
  if (raw == null || raw === "") return null;
  const id = Number(raw);
  const [rows] = await pool.query(
    `SELECT id FROM customers WHERE id=? AND ownerId=? AND branchId=? AND isDeleted=0`,
    [id, ownerId, branchId]
  );
  return rows.length ? id : false;
}

function settle(totalDue, paidNow) {
  const due = Math.max(0, round2(totalDue || 0));
  let paid = Math.max(0, round2(paidNow || 0));
  if (paid > due) paid = due;
  const remaining = round2(due - paid);
  let paymentStatus = "unpaid";
  if (due <= 0 || remaining <= 0) paymentStatus = "paid";
  else if (paid > 0) paymentStatus = "partial";
  return { totalPaid: due, amountPaid: paid, remainingAmount: remaining, paymentStatus };
}

exports.getOldGoldPurchases = async (req, res) => {
  try {
    await ensurePaymentColumns();
    const [rows] = await pool.query(
      `SELECT p.*, c.name AS customerName
         FROM old_gold_purchases p LEFT JOIN customers c ON c.id = p.customerId
        WHERE p.ownerId=? AND p.branchId=? AND p.isDeleted=0 ORDER BY p.id DESC`,
      [req.ownerId, req.branchId]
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
        WHERE p.id=? AND p.ownerId=? AND p.branchId=? AND p.isDeleted=0`,
      [req.params.id, req.ownerId, req.branchId]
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
  const computedDue = round2(finalWeight * rateUsed);
  // Manual payout wins when the client sends a non-empty totalPaid.
  const rawDue = req.body.totalPaid;
  const totalDue =
    rawDue === undefined || rawDue === null || rawDue === ""
      ? computedDue
      : money(rawDue);
  if (Number.isNaN(totalDue)) {
    return { error: "totalPaid must be a valid amount" };
  }
  const rawPaid = req.body.amountPaid;
  const paidNow =
    rawPaid === undefined || rawPaid === null || rawPaid === ""
      ? totalDue // default: full payout at the counter
      : money(rawPaid);
  if (Number.isNaN(paidNow)) {
    return { error: "amountPaid must be a valid amount" };
  }
  const settled = settle(totalDue, paidNow);
  const purity = str(req.body.purity, { max: 20 }) || null;
  const weightUnit = str(req.body.weightUnit, { max: 20 }) || null;
  return {
    customerId,
    grossWeight,
    stoneWeight,
    netWeight,
    deductionPercent,
    finalWeight,
    purity,
    weightUnit,
    rateUsed,
    ...settled,
  };
}

exports.createOldGoldPurchase = async (req, res) => {
  const conn = await pool.getConnection();
  try {
    await ensurePaymentColumns();
    const customerId = await ownedCustomer(req.body.customerId, req.ownerId, req.branchId);
    if (customerId === false) return badRequest(res, "Invalid customer");
    const f = parsePurchase(req, customerId);
    if (f.error) return badRequest(res, f.error);
    const uuid = req.body.uuid || newUuid();

    await conn.beginTransaction();
    await conn.query(
      `INSERT INTO old_gold_purchases
        (uuid, ownerId, branchId, userId, customerId, grossWeight, stoneWeight, netWeight,
         deductionPercent, finalWeight, purity, weightUnit, rateUsed,
         totalPaid, amountPaid, remainingAmount, paymentStatus)
       VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)
       ON DUPLICATE KEY UPDATE customerId=VALUES(customerId), grossWeight=VALUES(grossWeight),
         stoneWeight=VALUES(stoneWeight), netWeight=VALUES(netWeight),
         deductionPercent=VALUES(deductionPercent), finalWeight=VALUES(finalWeight),
         purity=VALUES(purity), weightUnit=VALUES(weightUnit),
         rateUsed=VALUES(rateUsed), totalPaid=VALUES(totalPaid),
         amountPaid=VALUES(amountPaid), remainingAmount=VALUES(remainingAmount),
         paymentStatus=VALUES(paymentStatus), isDeleted=0, deletedAt=NULL`,
      [uuid, req.ownerId, req.branchId, req.userId, f.customerId, f.grossWeight, f.stoneWeight, f.netWeight,
       f.deductionPercent, f.finalWeight, f.purity, f.weightUnit, f.rateUsed,
       f.totalPaid, f.amountPaid, f.remainingAmount, f.paymentStatus]
    );

    // Shop still owes the customer → decrease creditBalance (payable).
    if (f.customerId && f.remainingAmount > 0) {
      await conn.query(
        `UPDATE customers SET creditBalance = creditBalance - ? WHERE id=? AND ownerId=? AND branchId=?`,
        [f.remainingAmount, f.customerId, req.ownerId, req.branchId]
      );
    }

    await conn.commit();
    const [rows] = await pool.query(
      `SELECT * FROM old_gold_purchases WHERE ownerId=? AND branchId=? AND uuid=?`,
      [req.ownerId, req.branchId, uuid]
    );
    res.status(201).json({ success: true, message: "Old gold purchase created", purchase: rows[0] });
  } catch (error) {
    await conn.rollback();
    console.error("Create purchase error:", error);
    res.status(500).json({ success: false, message: "Failed to create purchase" });
  } finally {
    conn.release();
  }
};

exports.updateOldGoldPurchase = async (req, res) => {
  const conn = await pool.getConnection();
  try {
    await ensurePaymentColumns();
    const customerId = await ownedCustomer(req.body.customerId, req.ownerId, req.branchId);
    if (customerId === false) return badRequest(res, "Invalid customer");
    const f = parsePurchase(req, customerId);
    if (f.error) return badRequest(res, f.error);

    await conn.beginTransaction();
    const [existing] = await conn.query(
      `SELECT * FROM old_gold_purchases WHERE id=? AND ownerId=? AND branchId=? AND isDeleted=0`,
      [req.params.id, req.ownerId, req.branchId]
    );
    if (existing.length === 0) {
      await conn.rollback();
      return res.status(404).json({ success: false, message: "Purchase not found" });
    }
    const prev = existing[0];
    const prevRemaining = Number(prev.remainingAmount) || 0;
    const prevCustomerId = prev.customerId;

    await conn.query(
      `UPDATE old_gold_purchases SET customerId=?, grossWeight=?, stoneWeight=?, netWeight=?,
         deductionPercent=?, finalWeight=?, purity=?, weightUnit=?, rateUsed=?,
         totalPaid=?, amountPaid=?, remainingAmount=?, paymentStatus=?
        WHERE id=? AND ownerId=? AND branchId=? AND isDeleted=0`,
      [f.customerId, f.grossWeight, f.stoneWeight, f.netWeight, f.deductionPercent,
       f.finalWeight, f.purity, f.weightUnit, f.rateUsed,
       f.totalPaid, f.amountPaid, f.remainingAmount, f.paymentStatus,
       req.params.id, req.ownerId, req.branchId]
    );

    // Reverse previous payable, apply new.
    if (prevCustomerId && prevRemaining > 0) {
      await conn.query(
        `UPDATE customers SET creditBalance = creditBalance + ? WHERE id=? AND ownerId=? AND branchId=?`,
        [prevRemaining, prevCustomerId, req.ownerId, req.branchId]
      );
    }
    if (f.customerId && f.remainingAmount > 0) {
      await conn.query(
        `UPDATE customers SET creditBalance = creditBalance - ? WHERE id=? AND ownerId=? AND branchId=?`,
        [f.remainingAmount, f.customerId, req.ownerId, req.branchId]
      );
    }

    await conn.commit();
    const [rows] = await pool.query(
      `SELECT * FROM old_gold_purchases WHERE id=? AND ownerId=? AND branchId=?`,
      [req.params.id, req.ownerId, req.branchId]
    );
    res.json({ success: true, message: "Purchase updated", purchase: rows[0] });
  } catch (error) {
    await conn.rollback();
    console.error("Update purchase error:", error);
    res.status(500).json({ success: false, message: "Failed to update purchase" });
  } finally {
    conn.release();
  }
};

exports.deleteOldGoldPurchase = async (req, res) => {
  const conn = await pool.getConnection();
  try {
    await ensurePaymentColumns();
    await conn.beginTransaction();
    const [existing] = await conn.query(
      `SELECT * FROM old_gold_purchases WHERE id=? AND ownerId=? AND branchId=? AND isDeleted=0`,
      [req.params.id, req.ownerId, req.branchId]
    );
    if (existing.length === 0) {
      await conn.rollback();
      return res.status(404).json({ success: false, message: "Purchase not found" });
    }
    const prev = existing[0];
    const prevRemaining = Number(prev.remainingAmount) || 0;

    const [result] = await conn.query(
      `UPDATE old_gold_purchases SET isDeleted=1, deletedAt=NOW()
        WHERE id=? AND ownerId=? AND branchId=? AND isDeleted=0`,
      [req.params.id, req.ownerId, req.branchId]
    );
    if (result.affectedRows === 0) {
      await conn.rollback();
      return res.status(404).json({ success: false, message: "Purchase not found" });
    }

    if (prev.customerId && prevRemaining > 0) {
      await conn.query(
        `UPDATE customers SET creditBalance = creditBalance + ? WHERE id=? AND ownerId=? AND branchId=?`,
        [prevRemaining, prev.customerId, req.ownerId, req.branchId]
      );
    }

    await conn.commit();
    res.json({ success: true, message: "Purchase deleted" });
  } catch (error) {
    await conn.rollback();
    console.error("Delete purchase error:", error);
    res.status(500).json({ success: false, message: "Failed to delete purchase" });
  } finally {
    conn.release();
  }
};
