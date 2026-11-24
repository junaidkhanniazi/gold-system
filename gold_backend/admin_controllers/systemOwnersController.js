const pool = require("../models/db"); // Goes up one directory to access your existing DB connection
const { invalidateUser } = require("../middleware/authMiddleware");

exports.getSystemOwners = async (req, res) => {
  try {
    // Query the users table specifically for owners. The shop identity comes
    // from the tenant's settings row (captured at signup) so the dashboard can
    // show — and reach — a new owner on WhatsApp.
    const [rows] = await pool.query(
      `SELECT u.id, u.name, u.email, u.status, u.role, u.createdOn,
              s.shopName, s.shopPhone, s.shopAddress
       FROM users u
       LEFT JOIN settings s ON s.ownerId = u.id AND s.isDeleted = 0
       WHERE u.parentId IS NULL AND u.role = 'owner'
       ORDER BY u.id DESC`,
    );

    return res.json({
      success: true,
      data: rows,
    });
  } catch (err) {
    console.error("Get system owners error:", err);
    return res.status(500).json({ error: "Failed to fetch system owners" });
  }
};

exports.toggleUserStatus = async (req, res) => {
  const { id, status } = req.body; // Expects { id: 5, status: 1 | 0 | 'active' | 'suspended' }

  // Map legacy 1/0/boolean to the status enum.
  const statusStr =
    status === 1 || status === "1" || status === true || status === "active"
      ? "active"
      : "suspended";

  try {
    // Bumping tokenVersion immediately revokes the user's existing tokens (AUTH-03).
    const [result] = await pool.query(
      "UPDATE users SET status = ?, tokenVersion = tokenVersion + 1 WHERE id = ?",
      [statusStr, id],
    );

    if (result.affectedRows === 0) {
      return res
        .status(404)
        .json({ success: false, message: "User not found" });
    }

    invalidateUser(id);
    return res.json({ success: true, message: "Status updated successfully" });
  } catch (err) {
    console.error("Toggle status error:", err);
    return res
      .status(500)
      .json({ success: false, error: "Database update failed" });
  }
};

const SUB_STATUSES = ["Active", "Pending", "Grace", "Expired", "Rejected", "Cancelled"];

exports.getOwnerDetail = async (req, res) => {
  try {
    const id = Number(req.params.id);
    const [[owner]] = await pool.query(
      `SELECT id, name, email, status, createdOn FROM users
        WHERE id=? AND parentId IS NULL AND role='owner'`,
      [id],
    );
    if (!owner) return res.status(404).json({ success: false, message: "Owner not found" });
    const [[shop]] = await pool.query(
      `SELECT shopName, shopPhone, shopAddress FROM settings
        WHERE ownerId=? AND isDeleted=0 ORDER BY id LIMIT 1`,
      [id],
    );
    const [[subscription]] = await pool.query(
      `SELECT s.id, s.planId, s.status, s.startDate, s.endDate, p.name AS planName
         FROM subscriptions s LEFT JOIN plans p ON p.id = s.planId
        WHERE s.userId=? ORDER BY s.id DESC LIMIT 1`,
      [id],
    );
    const [plans] = await pool.query(`SELECT id, name FROM plans ORDER BY price`);
    return res.json({
      success: true,
      data: { owner, shop: shop || {}, subscription: subscription || null, plans },
    });
  } catch (err) {
    console.error("Get owner detail error:", err);
    return res.status(500).json({ success: false, message: "Failed to load owner" });
  }
};

exports.updateOwner = async (req, res) => {
  const id = Number(req.params.id);
  const { name, email, shopName, shopPhone, shopAddress, subscription } = req.body || {};
  const conn = await pool.getConnection();
  try {
    const [[owner]] = await conn.query(
      `SELECT id FROM users WHERE id=? AND parentId IS NULL AND role='owner'`,
      [id],
    );
    if (!owner) return res.status(404).json({ success: false, message: "Owner not found" });
    const cleanName = String(name || "").trim();
    const cleanEmail = String(email || "").trim().toLowerCase();
    if (!cleanName || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(cleanEmail)) {
      return res.status(400).json({ success: false, message: "Name and a valid email are required" });
    }
    const [dup] = await conn.query(`SELECT id FROM users WHERE email=? AND id<>?`, [cleanEmail, id]);
    if (dup.length) {
      return res.status(409).json({ success: false, message: "That email is already used by another account" });
    }
    if (subscription && subscription.status && !SUB_STATUSES.includes(subscription.status)) {
      return res.status(400).json({ success: false, message: "Invalid subscription status" });
    }

    await conn.beginTransaction();
    await conn.query(`UPDATE users SET name=?, email=? WHERE id=?`, [cleanName, cleanEmail, id]);
    await conn.query(
      `UPDATE settings SET shopName=?, shopPhone=?, shopAddress=?
        WHERE ownerId=? AND isDeleted=0 ORDER BY id LIMIT 1`,
      [shopName || null, shopPhone || null, shopAddress || null, id],
    );
    if (subscription && subscription.id) {
      await conn.query(
        `UPDATE subscriptions SET planId=?, status=?, endDate=? WHERE id=? AND userId=?`,
        [Number(subscription.planId), subscription.status, subscription.endDate || null,
         Number(subscription.id), id],
      );
    }
    await conn.commit();
    invalidateUser(id);
    return res.json({ success: true, message: "Owner updated" });
  } catch (err) {
    await conn.rollback().catch(() => {});
    console.error("Update owner error:", err);
    return res.status(500).json({ success: false, message: "Failed to update owner" });
  } finally {
    conn.release();
  }
};
