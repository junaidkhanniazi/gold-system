const pool = require("../models/db");

// ================= GET ALL SUBSCRIPTIONS =================
exports.getAllSubscriptions = async (req, res) => {
  try {
    // Removed s.paymentStatus from the query
    const [rows] = await pool.query(
      `SELECT 
         s.id, 
         u.name AS userName, 
         p.name AS planName, 
         s.status, 
         s.startDate, 
         s.endDate, 
         p.price,
         s.paymentProof
       FROM subscriptions s
       LEFT JOIN users u ON s.userId = u.id
       LEFT JOIN plans p ON s.planId = p.id
       ORDER BY s.id DESC`,
    );

    return res.json({
      success: true,
      data: rows,
    });
  } catch (err) {
    console.error("Get system subscriptions error:", err);
    return res
      .status(500)
      .json({ error: "Failed to fetch system subscriptions" });
  }
};

// Allowed subscription statuses (SUB-05) — guards against typo'd values that
// would silently lock out or wrongly grant a tenant.
const ALLOWED_STATUS = new Set([
  "Active", "Pending", "Grace", "Expired", "Rejected", "Cancelled",
]);

// ================= TOGGLE SUBSCRIPTION STATUS =================
exports.toggleSubscriptionStatus = async (req, res) => {
  const { id, status } = req.body;

  if (!ALLOWED_STATUS.has(status)) {
    return res
      .status(400)
      .json({ success: false, error: "Invalid status value" });
  }

  try {
    const [result] = await pool.query(
      "UPDATE subscriptions SET status = ? WHERE id = ?",
      [status, id],
    );

    if (result.affectedRows === 0) {
      return res
        .status(404)
        .json({ success: false, message: "Subscription not found" });
    }

    return res.json({ success: true, message: "Subscription status updated" });
  } catch (err) {
    console.error("Toggle subscription error:", err);
    return res
      .status(500)
      .json({ success: false, error: "Database update failed" });
  }
};

// ================= APPROVE PAYMENT =================
// Atomic, single-active-row + proration (FIN-08): activate the approved row,
// expire every other row for the owner, and carry over any remaining days from
// the previously-active subscription so paid time isn't lost on upgrade.
exports.approvePayment = async (req, res) => {
  const { id } = req.body;
  if (!id) return res.status(400).json({ success: false, error: "Subscription id required" });

  try {
    const out = await pool.withTransaction(async (conn) => {
      const [subRows] = await conn.query(
        `SELECT s.id, s.userId, p.durationDays
           FROM subscriptions s JOIN plans p ON s.planId = p.id
          WHERE s.id = ? FOR UPDATE`,
        [id]
      );
      if (!subRows.length) return { notFound: true };
      const sub = subRows[0];
      const ownerId = sub.userId;

      // Carry over remaining days from the current Active/Grace subscription.
      const [act] = await conn.query(
        `SELECT endDate FROM subscriptions
          WHERE userId=? AND id<>? AND status IN ('Active','Grace')
          ORDER BY endDate DESC LIMIT 1`,
        [ownerId, id]
      );
      let carry = 0;
      if (act.length && act[0].endDate) {
        const end = new Date(act[0].endDate);
        const today = new Date();
        end.setHours(0, 0, 0, 0);
        today.setHours(0, 0, 0, 0);
        carry = Math.max(0, Math.round((end - today) / 86400000));
      }
      const totalDays = Number(sub.durationDays) + carry;

      // Single-active-row: expire all other rows for this owner.
      await conn.query(
        `UPDATE subscriptions SET status='Expired'
          WHERE userId=? AND id<>? AND status IN ('Active','Grace','Pending')`,
        [ownerId, id]
      );
      await conn.query(
        `UPDATE subscriptions
            SET status='Active', startDate=CURDATE(),
                endDate=DATE_ADD(CURDATE(), INTERVAL ? DAY)
          WHERE id=?`,
        [totalDays, id]
      );
      return { ok: true, carry };
    });

    if (out.notFound) {
      return res.status(404).json({ success: false, message: "Subscription not found" });
    }
    res.json({
      success: true,
      message: "Payment approved and subscription activated.",
      carriedOverDays: out.carry,
    });
  } catch (err) {
    console.error("Approve payment error:", err);
    res
      .status(500)
      .json({ success: false, error: "Failed to approve payment" });
  }
};

// ================= REJECT PAYMENT =================
exports.rejectPayment = async (req, res) => {
  const { id } = req.body;

  try {
    await pool.query(
      "UPDATE subscriptions SET status = 'Rejected' WHERE id = ?",
      [id],
    );

    res.json({
      success: true,
      message: "Payment rejected. Status set to rejected.",
    });
  } catch (err) {
    console.error("Reject payment error:", err);
    res.status(500).json({ success: false, error: "Failed to reject payment" });
  }
};
