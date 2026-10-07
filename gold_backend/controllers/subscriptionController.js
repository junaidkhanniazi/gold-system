const pool = require("../models/db");
const { BRANCH_SETUP_FEE } = require("../config/pricing");

// ================= HELPER =================
function getOwnerId(user) {
  return user.parentId ? user.parentId : user.userId;
}

// ================= GET CURRENT SUBSCRIPTION =================
exports.getMySubscription = async (req, res) => {
  try {
    const ownerId = getOwnerId(req.user);

    const [rows] = await pool.query(
      `SELECT 
          s.*,
          p.name AS planName,
          p.price,
          p.type,
          p.durationDays,
          p.hasOnlineBackup,
          p.hasMobileApp
       FROM subscriptions s
       JOIN plans p ON s.planId = p.id
       WHERE s.userId = ?
       ORDER BY
          CASE
            WHEN s.status = 'Active' THEN 1
            WHEN s.status = 'Grace' THEN 2
            WHEN s.status = 'Pending' THEN 3
            ELSE 4
          END,
          s.endDate DESC, s.id DESC
       LIMIT 1`,
      [ownerId],
    );

    if (rows.length === 0) {
      return res.json({ subscription: null });
    }

    res.json(rows[0]);
  } catch (err) {
    console.error("Get subscription error:", err);
    res.status(500).json({ error: "Failed to fetch subscription" });
  }
};

// ================= REQUEST PLAN UPGRADE =================
exports.requestPlanUpgrade = async (req, res) => {
  try {
    // Only owner allowed
    if (req.user.parentId) {
      return res.status(403).json({
        error: "Only owner can manage subscription",
      });
    }

    const { planId } = req.body;

    if (!planId) {
      return res.status(400).json({ error: "Plan ID required" });
    }

    const ownerId = getOwnerId(req.user);

    const [planRows] = await pool.query(
      "SELECT durationDays FROM plans WHERE id = ? AND status = 1",
      [planId],
    );

    if (planRows.length === 0) {
      return res.status(404).json({ error: "Plan not found" });
    }

    const duration = planRows[0].durationDays;

    const paymentProofPath = req.file
      ? `/uploads/${ownerId}/subscription/${req.file.filename}`
      : null;

    // Atomic + dedup: replace any prior Pending request, but DO NOT touch the
    // current Active/Grace subscription — it stays usable until an admin approves
    // the new one (prevents the FIN-08 "zero subscriptions" lock-out window).
    await pool.withTransaction(async (conn) => {
      await conn.query(
        `UPDATE subscriptions SET status='Rejected' WHERE userId=? AND status='Pending'`,
        [ownerId],
      );
      await conn.query(
        `INSERT INTO subscriptions
         (userId, planId, status, startDate, endDate, createdAt, paymentProof)
         VALUES (?, ?, 'Pending', CURDATE(),
         DATE_ADD(CURDATE(), INTERVAL ? DAY), NOW(), ?)`,
        [ownerId, planId, duration, paymentProofPath],
      );
    });

    res.json({
      success: true,
      message: "Plan upgrade request submitted successfully",
    });
  } catch (err) {
    console.error("Upgrade request error:", err);
    res.status(500).json({ error: "Failed to request upgrade" });
  }
};

// ================= RENEW SUBSCRIPTION =================
exports.renewSubscription = async (req, res) => {
  try {
    if (req.user.parentId) {
      return res.status(403).json({
        error: "Only owner can renew subscription",
      });
    }

    const ownerId = getOwnerId(req.user);

    const [rows] = await pool.query(
      `SELECT * FROM subscriptions
       WHERE userId = ?
       ORDER BY id DESC
       LIMIT 1`,
      [ownerId],
    );

    if (rows.length === 0) {
      return res.status(404).json({ error: "No subscription found" });
    }

    const currentSub = rows[0];

    const [planRows] = await pool.query(
      "SELECT durationDays FROM plans WHERE id = ? AND status = 1",
      [currentSub.planId],
    );

    if (planRows.length === 0) {
      return res.status(400).json({ error: "Current plan is no longer available" });
    }

    const duration = planRows[0].durationDays;

    const paymentProofPath = req.file
      ? `/uploads/${ownerId}/subscription/${req.file.filename}`
      : null;

    await pool.withTransaction(async (conn) => {
      await conn.query(
        `UPDATE subscriptions SET status='Rejected' WHERE userId=? AND status='Pending'`,
        [ownerId],
      );
      await conn.query(
        `INSERT INTO subscriptions
         (userId, planId, status, startDate, endDate, createdAt, paymentProof)
         VALUES (?, ?, 'Pending', CURDATE(),
         DATE_ADD(CURDATE(), INTERVAL ? DAY), NOW(), ?)`,
        [ownerId, currentSub.planId, duration, paymentProofPath],
      );
    });

    res.json({
      success: true,
      message: "Renewal request submitted",
    });
  } catch (err) {
    console.error("Renew error:", err);
    res.status(500).json({ error: "Failed to renew subscription" });
  }
};

// ================= CHECK SUBSCRIPTION STATUS =================
exports.checkSubscriptionStatus = async (req, res) => {
  try {
    const ownerId = getOwnerId(req.user);

    // Owner's free-trial deadline — drives the "Trial" state and the
    // mustPurchase redirect when there is no usable subscription.
    const [ownerRows] = await pool.query(
      "SELECT trialEndsAt FROM users WHERE id = ? LIMIT 1",
      [ownerId],
    );
    const trialEndsAt = ownerRows.length ? ownerRows[0].trialEndsAt : null;
    const trialActive = !!trialEndsAt && new Date(trialEndsAt) > new Date();

    const [rows] = await pool.query(
      `SELECT 
          s.*,
          p.name AS planName,
          p.price,
          p.type,
          p.durationDays,
          p.hasOnlineBackup,
          p.hasMobileApp
       FROM subscriptions s
       JOIN plans p ON s.planId = p.id
       WHERE s.userId = ?
       ORDER BY
          CASE
            WHEN s.status = 'Active' THEN 1
            WHEN s.status = 'Grace' THEN 2
            WHEN s.status = 'Pending' THEN 3
            ELSE 4
          END,
          s.endDate DESC
       LIMIT 1`,
      [ownerId],
    );

    if (rows.length === 0) {
      // No subscription at all. If the free trial is still live, the app is
      // fully usable; otherwise the owner must buy a plan.
      if (trialActive) {
        return res.json({
          state: "Trial",
          message: "Free trial active",
          trialEndsAt,
          trialActive: true,
          mustPurchase: false,
        });
      }
      return res.json({
        state: "Locked",
        message: "No subscription found",
        trialEndsAt,
        trialActive: false,
        mustPurchase: true,
      });
    }

    const sub = rows[0];

    const today = new Date();
    const endDate = new Date(sub.endDate);

    today.setHours(0, 0, 0, 0);
    endDate.setHours(0, 0, 0, 0);

    const GRACE_DAYS = 5;

    if (sub.status === "Pending") {
      return res.json({
        state: "Locked",
        message: "Subscription pending approval",
      });
    }

    if (sub.status === "Expired") {
      return res.json({
        state: "Locked",
        message: "Subscription expired",
      });
    }

    if (today <= endDate) {
      return res.json({
        state: "Active",
        subscription: sub,
      });
    }

    const diffDays = Math.floor((today - endDate) / (1000 * 60 * 60 * 24));

    if (diffDays > 0 && diffDays <= GRACE_DAYS) {
      return res.json({
        state: "Grace",
        remainingDays: GRACE_DAYS - diffDays,
        subscription: sub,
      });
    }

    return res.json({
      state: "Locked",
      message: "Subscription expired",
    });
  } catch (err) {
    console.error("Subscription status error:", err);
    res.status(500).json({
      error: "Failed to check subscription",
    });
  }
};

// ================= GET ALL ACTIVE PLANS =================
exports.getAllPlans = async (req, res) => {
  try {
    const [rows] = await pool.query(
      `SELECT 
          id,
          name,
          price,
          compareAtPrice,
          type,
          durationDays,
          hasOnlineBackup,
          hasMobileApp,
          hasMultiBranch,
          maxBranches,
          isDefault
       FROM plans
       WHERE status = 1
       ORDER BY price ASC`,
    );

    res.json({
      success: true,
      branchSetupFee: BRANCH_SETUP_FEE,
      plans: rows,
    });
  } catch (err) {
    console.error("Get plans error:", err);
    res.status(500).json({
      error: "Failed to fetch plans",
    });
  }
};

// ================= GET SUBSCRIPTION HISTORY =================
exports.getSubscriptionHistory = async (req, res) => {
  try {
    const ownerId = getOwnerId(req.user);

    const [rows] = await pool.query(
      `SELECT 
          s.*,
          p.name AS planName,
          p.price,
          p.type,
          p.durationDays,
          p.hasOnlineBackup
       FROM subscriptions s
       JOIN plans p ON s.planId = p.id
       WHERE s.userId = ?
       ORDER BY s.id DESC`,
      [ownerId],
    );

    res.json({
      success: true,
      history: rows,
    });
  } catch (err) {
    console.error("Subscription history error:", err);
    res.status(500).json({
      error: "Failed to fetch subscription history",
    });
  }
};
