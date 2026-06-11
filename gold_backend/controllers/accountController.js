const pool = require("../models/db");
const bcrypt = require("bcryptjs");
const { badRequest, str } = require("../utils/validate");
const { invalidateUser } = require("../middleware/authMiddleware");

// Self-service account management for the LOGGED-IN user (owner or sub-user).
// Mounted under /api/v1/account behind verifyToken — a user only ever touches
// their own row (req.user.userId). No password *recovery* here (by design —
// forgotten passwords are handled by the operator).

// GET /account — current user's profile.
exports.getMe = async (req, res) => {
  try {
    const [rows] = await pool.query(
      `SELECT id, parentId, name, username, email, role, status FROM users WHERE id=? LIMIT 1`,
      [req.user.userId]
    );
    if (!rows.length) return res.status(404).json({ success: false, error: "User not found" });
    res.json({ success: true, user: rows[0] });
  } catch (e) {
    console.error("getMe error:", e.message);
    res.status(500).json({ success: false, error: "Failed to load profile" });
  }
};

// PUT /account/profile — update own display NAME only.
// Email and username are immutable identifiers and are intentionally NOT
// editable here (any email/username in the body is ignored).
exports.updateProfile = async (req, res) => {
  try {
    const name = str(req.body.name, { max: 191 }).trim();
    if (!name) return badRequest(res, "Name is required");

    await pool.query(`UPDATE users SET name=? WHERE id=?`, [name, req.user.userId]);
    const [rows] = await pool.query(
      `SELECT id, parentId, name, username, email, role, status FROM users WHERE id=?`,
      [req.user.userId]
    );
    res.json({ success: true, message: "Profile updated", user: rows[0] });
  } catch (e) {
    console.error("updateProfile error:", e.message);
    res.status(500).json({ success: false, error: "Failed to update profile" });
  }
};

// PUT /account/password — change own password (requires current password).
// Bumps tokenVersion so every other live session for this user is revoked.
exports.changePassword = async (req, res) => {
  try {
    const { currentPassword, newPassword } = req.body;
    if (!currentPassword || !newPassword) return badRequest(res, "currentPassword and newPassword are required");
    if (String(newPassword).length < 8) return badRequest(res, "New password must be at least 8 characters");

    const [rows] = await pool.query(`SELECT password FROM users WHERE id=? LIMIT 1`, [req.user.userId]);
    if (!rows.length) return res.status(404).json({ success: false, error: "User not found" });

    const ok = await bcrypt.compare(String(currentPassword), rows[0].password);
    if (!ok) return res.status(401).json({ success: false, error: "Current password is incorrect" });

    const hashed = await bcrypt.hash(String(newPassword), 10);
    await pool.query(
      `UPDATE users SET password=?, mustResetPassword=0, tokenVersion=tokenVersion+1 WHERE id=?`,
      [hashed, req.user.userId]
    );
    invalidateUser(req.user.userId); // drop the per-request cache so the bump takes effect immediately

    res.json({ success: true, message: "Password changed. Please sign in again." });
  } catch (e) {
    console.error("changePassword error:", e.message);
    res.status(500).json({ success: false, error: "Failed to change password" });
  }
};
