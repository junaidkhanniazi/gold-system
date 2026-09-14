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
