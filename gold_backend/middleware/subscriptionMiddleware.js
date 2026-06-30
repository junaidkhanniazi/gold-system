const pool = require("../models/db");

// Resolve the owner's current usable subscription (Active or Grace, not expired).
async function loadActiveSubscription(ownerId) {
  const [rows] = await pool.query(
    `SELECT s.*, p.name AS planName, p.price, p.durationDays,
            p.hasOnlineBackup, p.hasMobileApp
       FROM subscriptions s
       JOIN plans p ON s.planId = p.id
      WHERE s.userId = ? AND s.status IN ('Active','Grace')
      ORDER BY s.endDate DESC
      LIMIT 1`,
    [ownerId]
  );
  if (!rows.length) return null;
  const sub = rows[0];
  if (sub.endDate) {
    const end = new Date(sub.endDate);
    end.setHours(23, 59, 59, 999); // end-of-day, server-authoritative (SUB-06)
    if (new Date() > end) return { ...sub, expired: true };
  }
  return sub;
}

// Gate write-heavy endpoints behind an active, non-expired subscription (SUB-01).
// Tenant model: sub-users inherit their owner's plan.
exports.checkSubscriptionAccess = async (req, res, next) => {
  try {
    if (!req.user || !req.user.userId) {
      return res
        .status(401)
        .json({ success: false, error: "Authentication required" });
    }
    const ownerId = req.ownerId || req.user.parentId || req.user.userId;
    const sub = await loadActiveSubscription(ownerId);

    // During the owner's 3-day free trial, writes are allowed even without a
    // subscription. The trial deadline is server-authoritative.
    if (!sub || sub.expired) {
      const [trialRows] = await pool.query(
        "SELECT trialEndsAt FROM users WHERE id = ? LIMIT 1",
        [ownerId]
      );
      const trialEndsAt = trialRows.length ? trialRows[0].trialEndsAt : null;
      if (trialEndsAt && new Date(trialEndsAt) > new Date()) {
        req.ownerId = ownerId;
        req.trialActive = true;
        return next();
      }
    }

    if (!sub) {
      return res
        .status(402)
        .json({ success: false, error: "Subscription required" });
    }
    if (sub.expired) {
      return res.status(402).json({
        success: false,
        error: "Subscription expired",
        endDate: sub.endDate,
      });
    }
    req.subscription = sub;
    req.ownerId = ownerId;
    next();
  } catch (err) {
    console.error("checkSubscriptionAccess error:", err);
    res.status(500).json({ success: false, error: "Subscription check failed" });
  }
};

// Gate cloud-sync / backup features behind a plan that includes online backup
// (SUB-03). Server-authoritative — never trust the client's hasOnlineBackup flag.
exports.requireOnlineBackup = async (req, res, next) => {
  try {
    if (!req.user || !req.user.userId) {
      return res
        .status(401)
        .json({ success: false, error: "Authentication required" });
    }
    const ownerId = req.ownerId || req.user.parentId || req.user.userId;
    const sub = await loadActiveSubscription(ownerId);
    if (!sub || sub.expired) {
      return res
        .status(402)
        .json({ success: false, error: "Active subscription required" });
    }
    if (!sub.hasOnlineBackup) {
      return res.status(403).json({
        success: false,
        error: "Your plan does not include online backup.",
      });
    }
    req.subscription = sub;
    req.ownerId = ownerId;
    next();
  } catch (err) {
    console.error("requireOnlineBackup error:", err);
    res.status(500).json({ success: false, error: "Backup check failed" });
  }
};

exports.loadActiveSubscription = loadActiveSubscription;
