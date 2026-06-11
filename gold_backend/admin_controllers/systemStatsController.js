const pool = require("../models/db");

// ================= GET SYSTEM-WIDE STATS =================
// Single aggregated endpoint for the admin dashboard. Returns
// owner / subscription / revenue / pending-payment counts so the UI
// only needs one round-trip on load.
exports.getStats = async (req, res) => {
  try {
    // Owners
    const [ownersRows] = await pool.query(
      `SELECT
         COUNT(*) AS total,
         SUM(CASE WHEN status IN ('active', '1') THEN 1 ELSE 0 END) AS active,
         SUM(CASE WHEN status NOT IN ('active', '1') OR status IS NULL THEN 1 ELSE 0 END) AS inactive,
         SUM(CASE WHEN createdOn >= DATE_SUB(NOW(), INTERVAL 30 DAY) THEN 1 ELSE 0 END) AS newLast30
       FROM users
       WHERE role = 'owner'`
    );

    // Subscriptions
    const [subsRows] = await pool.query(
      `SELECT
         COUNT(*) AS total,
         SUM(CASE WHEN status = 'Active' THEN 1 ELSE 0 END) AS active,
         SUM(CASE WHEN status = 'Pending' THEN 1 ELSE 0 END) AS pending,
         SUM(CASE WHEN status = 'Expired' OR endDate < CURDATE() THEN 1 ELSE 0 END) AS expired,
         SUM(CASE WHEN status = 'Rejected' THEN 1 ELSE 0 END) AS rejected
       FROM subscriptions`
    );

    // Revenue (sum of plan price for Active subscriptions only)
    const [revRows] = await pool.query(
      `SELECT COALESCE(SUM(p.price), 0) AS active_mrr,
              COALESCE(SUM(CASE WHEN s.createdAt >= DATE_SUB(NOW(), INTERVAL 30 DAY) THEN p.price ELSE 0 END), 0) AS last30
         FROM subscriptions s
         JOIN plans p ON p.id = s.planId
        WHERE s.status = 'Active'`
    );

    // Plan distribution (used by a small donut chart)
    const [planMix] = await pool.query(
      `SELECT p.id, p.name, p.price,
              SUM(CASE WHEN s.status = 'Active' THEN 1 ELSE 0 END) AS activeCount
         FROM plans p
         LEFT JOIN subscriptions s ON s.planId = p.id
        GROUP BY p.id
        ORDER BY p.price ASC`
    );

    // Recent owners (last 5 signups)
    const [recentOwners] = await pool.query(
      `SELECT id, name, email, createdOn, status
         FROM users
        WHERE role = 'owner'
        ORDER BY createdOn DESC
        LIMIT 5`
    );

    // Pending approvals (last 5)
    const [pendingApprovals] = await pool.query(
      `SELECT s.id, u.name AS userName, p.name AS planName, p.price,
              s.createdAt, s.paymentProof
         FROM subscriptions s
         LEFT JOIN users u ON u.id = s.userId
         LEFT JOIN plans p ON p.id = s.planId
        WHERE s.status = 'Pending'
        ORDER BY s.id DESC
        LIMIT 5`
    );

    res.json({
      success: true,
      data: {
        owners: ownersRows[0],
        subscriptions: subsRows[0],
        revenue: revRows[0],
        planMix,
        recentOwners,
        pendingApprovals,
      },
    });
  } catch (err) {
    console.error("System stats error:", err);
    res
      .status(500)
      .json({ success: false, error: "Failed to fetch system stats" });
  }
};
