const bcrypt = require("bcryptjs");
const pool = require("../models/db");
const { newUuid, badRequest, str, HttpError } = require("../utils/validate");
const { invalidateUser } = require("../middleware/authMiddleware");

const SUB_ROLES = new Set(["admin", "staff"]);
const EMAIL_RE = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

// Sub-user management is owner-gated (requireOwner) → req.ownerId is the owner.

exports.createUserWithPermissions = async (req, res) => {
  try {
    const ownerId = req.ownerId;
    const name = str(req.body.name, { max: 191 }).trim();
    const username = str(req.body.username, { max: 120 }).trim();
    const email = str(req.body.email, { max: 191 }).trim();
    const password = req.body.password || "";
    const role = str(req.body.role, { max: 20 });
    const permissions = Array.isArray(req.body.permissions) ? req.body.permissions : [];
    const homeBranchId = req.body.homeBranchId != null
      ? Number(req.body.homeBranchId)
      : req.branchId;

    if (!name || !username || !email || !password) return badRequest(res, "Missing required fields");
    if (!SUB_ROLES.has(role)) return badRequest(res, "Role must be admin or staff");
    if (password.length < 8) return badRequest(res, "Password must be at least 8 characters");
    if (!EMAIL_RE.test(email)) return badRequest(res, "Invalid email format");
    if (!homeBranchId) return badRequest(res, "homeBranchId is required for staff");

    const [branchOk] = await pool.query(
      `SELECT id FROM branches WHERE id=? AND ownerId=? AND isDeleted=0 LIMIT 1`,
      [homeBranchId, ownerId]
    );
    if (!branchOk.length) return badRequest(res, "Invalid homeBranchId");

    const [dup] = await pool.query(
      `SELECT id FROM users WHERE email=? OR username=? LIMIT 1`,
      [email, username]
    );
    if (dup.length) {
      return res.status(409).json({ success: false, error: "That email or username is already in use." });
    }

    const hashed = await bcrypt.hash(password, 10);
    const uuid = newUuid();

    const userId = await pool.withTransaction(async (conn) => {
      const [r] = await conn.query(
        `INSERT INTO users (uuid, parentId, name, username, email, password, role, status, tokenVersion, homeBranchId)
         VALUES (?,?,?,?,?,?,?, 'active', 0, ?)`,
        [uuid, ownerId, name, username, email, hashed, role, homeBranchId]
      );
      const uid = r.insertId;
      for (const p of permissions) {
        await conn.query(
          `INSERT INTO permissions (uuid, ownerId, userId, module, canCreate, canRead, canUpdate, canDelete)
           VALUES (?,?,?,?,?,?,?,?)
           ON DUPLICATE KEY UPDATE canCreate=VALUES(canCreate), canRead=VALUES(canRead),
             canUpdate=VALUES(canUpdate), canDelete=VALUES(canDelete), isDeleted=0, deletedAt=NULL`,
          [newUuid(), ownerId, uid, str(p.module, { max: 60 }),
           p.canCreate ? 1 : 0, p.canRead ? 1 : 0, p.canUpdate ? 1 : 0, p.canDelete ? 1 : 0]
        );
      }
      return uid;
    });

    res.status(201).json({
      success: true,
      message: "User created successfully",
      user: { id: userId, name, username, email, role, parentId: ownerId, homeBranchId },
    });
  } catch (err) {
    if (err && err.code === "ER_DUP_ENTRY") {
      return res.status(409).json({ success: false, error: "That email or username is already in use." });
    }
    console.error("Create user error:", err);
    res.status(500).json({ success: false, message: "User creation failed" });
  }
};

exports.updateUserWithPermissions = async (req, res) => {
  try {
    const ownerId = req.ownerId;
    const targetId = Number(req.params.id);
    const name = str(req.body.name, { max: 191 }).trim();
    const username = str(req.body.username, { max: 120 }).trim();
    const role = str(req.body.role, { max: 20 });
    const permissions = Array.isArray(req.body.permissions) ? req.body.permissions : [];
    const newPassword = req.body.password;
    const homeBranchId = req.body.homeBranchId != null
      ? Number(req.body.homeBranchId)
      : null;

    if (role && !SUB_ROLES.has(role)) return badRequest(res, "Role must be admin or staff");
    if (!homeBranchId) return badRequest(res, "homeBranchId is required for staff");

    const [branchOk] = await pool.query(
      `SELECT id FROM branches WHERE id=? AND ownerId=? AND isDeleted=0 LIMIT 1`,
      [homeBranchId, ownerId]
    );
    if (!branchOk.length) return badRequest(res, "Invalid homeBranchId");

    const [t] = await pool.query(
      `SELECT id FROM users WHERE id=? AND parentId=?`,
      [targetId, ownerId]
    );
    if (!t.length) return res.status(404).json({ success: false, message: "User not found" });

    if (username) {
      const [u] = await pool.query(
        `SELECT id FROM users WHERE username=? AND id<>? LIMIT 1`,
        [username, targetId]
      );
      if (u.length) return res.status(409).json({ success: false, error: "That username is already in use." });
    }

    let bumped = false;
    await pool.withTransaction(async (conn) => {
      if (newPassword) {
        if (String(newPassword).length < 8) throw new HttpError(400, "Password must be at least 8 characters");
        const hashed = await bcrypt.hash(String(newPassword), 10);
        await conn.query(
          `UPDATE users SET name=?, username=?, role=?, password=?, homeBranchId=?, tokenVersion=tokenVersion+1
            WHERE id=? AND parentId=?`,
          [name, username, role, hashed, homeBranchId, targetId, ownerId]
        );
        bumped = true;
      } else {
        await conn.query(
          `UPDATE users SET name=?, username=?, role=?, homeBranchId=? WHERE id=? AND parentId=?`,
          [name, username, role, homeBranchId, targetId, ownerId]
        );
      }
      await conn.query(`DELETE FROM permissions WHERE userId=?`, [targetId]);
      for (const p of permissions) {
        await conn.query(
          `INSERT INTO permissions (uuid, ownerId, userId, module, canCreate, canRead, canUpdate, canDelete)
           VALUES (?,?,?,?,?,?,?,?)`,
          [newUuid(), ownerId, targetId, str(p.module, { max: 60 }),
           p.canCreate ? 1 : 0, p.canRead ? 1 : 0, p.canUpdate ? 1 : 0, p.canDelete ? 1 : 0]
        );
      }
    });
    if (bumped) invalidateUser(targetId);
    res.json({ success: true, message: "User updated successfully" });
  } catch (err) {
    if (err instanceof HttpError) return res.status(err.status).json({ success: false, error: err.message });
    console.error("Update user error:", err);
    res.status(500).json({ success: false, message: "User update failed" });
  }
};

exports.getUsers = async (req, res) => {
  try {
    const [rows] = await pool.query(
      `SELECT id, parentId, name, username, email, role, status, homeBranchId
         FROM users WHERE parentId=? AND status<>'inactive'`,
      [req.ownerId]
    );
    res.json({ success: true, users: rows });
  } catch (err) {
    console.error("Get users error:", err);
    res.status(500).json({ success: false, message: "Failed to fetch users" });
  }
};

// Deactivate (preserves audit history) and revoke the user's live tokens.
exports.deleteUser = async (req, res) => {
  try {
    const targetId = Number(req.params.id);
    const [r] = await pool.query(
      `UPDATE users SET status='inactive', tokenVersion=tokenVersion+1 WHERE id=? AND parentId=?`,
      [targetId, req.ownerId]
    );
    if (r.affectedRows === 0) return res.status(404).json({ success: false, message: "User not found" });
    invalidateUser(targetId);
    res.json({ success: true, message: "User deleted" });
  } catch (err) {
    console.error("Delete user error:", err);
    res.status(500).json({ success: false, message: "Delete failed" });
  }
};

exports.getUserPermissions = async (req, res) => {
  try {
    const targetId = Number(req.params.id);
    const [check] = await pool.query(
      `SELECT id FROM users WHERE id=? AND (parentId=? OR id=?)`,
      [targetId, req.ownerId, req.ownerId]
    );
    if (!check.length) return res.status(403).json({ success: false, message: "Unauthorized access" });
    const [rows] = await pool.query(
      `SELECT module, canCreate, canRead, canUpdate, canDelete
         FROM permissions WHERE userId=? AND isDeleted=0`,
      [targetId]
    );
    res.json({ success: true, permissions: rows });
  } catch (err) {
    console.error("Get permissions error:", err);
    res.status(500).json({ success: false, message: "Failed to fetch permissions" });
  }
};
