const pool = require("../models/db");

// Map HTTP write methods to the permission flag they require.
function actionForMethod(method) {
  if (method === "POST") return "canCreate";
  if (method === "PUT" || method === "PATCH") return "canUpdate";
  if (method === "DELETE") return "canDelete";
  return null; // reads
}

// Per-module RBAC for sub-users (closes the "permissions are decorative" gap).
// Owners (tenant root) and super-admins bypass. Sub-users may READ any tenant
// module, but a WRITE requires a permissions row for (userId, module) with the
// matching action flag = 1. Module strings match the client UI
// (Dashboard/Sales/Inventory/Customers/Work/Finance/Settings).
exports.requirePermission = (module) => async (req, res, next) => {
  try {
    if (!req.user || !req.user.userId) {
      return res
        .status(401)
        .json({ success: false, error: "Authentication required" });
    }
    // Owner (no parentId) and super-admin have full access.
    if (req.user.role === "super-admin" || !req.user.parentId) return next();

    const action = actionForMethod(req.method);
    if (!action) return next(); // reads are allowed for any tenant member

    const [rows] = await pool.query(
      `SELECT canCreate, canUpdate, canDelete
         FROM permissions
        WHERE userId = ? AND module = ? AND isDeleted = 0
        LIMIT 1`,
      [req.user.userId, module]
    );
    const perm = rows[0];
    if (!perm || !perm[action]) {
      return res.status(403).json({
        success: false,
        error: `You don't have permission to modify ${module}.`,
      });
    }
    next();
  } catch (err) {
    console.error("requirePermission error:", err);
    res.status(500).json({ success: false, error: "Permission check failed" });
  }
};
