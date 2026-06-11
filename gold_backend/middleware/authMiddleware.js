const jwt = require("jsonwebtoken");
const pool = require("../models/db");
const { JWT_ALGORITHMS } = require("../config/env");

// ---------------------------------------------------------------------------
// Per-request auth state, re-validated against the DB so that suspension,
// deletion, role changes and token revocation take effect immediately
// (AUTH-03). A short in-process cache avoids a DB hit on every request; a
// `tokenVersion` bump or `invalidateUser()` clears it within seconds.
// ---------------------------------------------------------------------------
const CACHE_TTL_MS = 15 * 1000;
const userCache = new Map(); // userId -> { at, row }

async function loadUser(userId) {
  const now = Date.now();
  const cached = userCache.get(userId);
  if (cached && now - cached.at < CACHE_TTL_MS) return cached.row;
  const [rows] = await pool.query(
    "SELECT id, email, role, parentId, status, tokenVersion FROM users WHERE id = ? LIMIT 1",
    [userId]
  );
  const row = rows[0] || null;
  userCache.set(userId, { at: now, row });
  return row;
}

// Call after suspending a user / bumping tokenVersion / changing a password.
function invalidateUser(userId) {
  userCache.delete(Number(userId));
}

function extractToken(req) {
  const h = req.headers["authorization"];
  if (!h || !h.startsWith("Bearer ")) return null;
  const t = h.slice(7).trim();
  return t || null;
}

async function authenticate(req) {
  const token = extractToken(req);
  if (!token) return { error: "Access denied. No token provided." };

  let decoded;
  try {
    decoded = jwt.verify(token, process.env.JWT_SECRET, {
      algorithms: JWT_ALGORITHMS,
    });
  } catch {
    return { error: "Invalid or expired token" };
  }

  const user = await loadUser(decoded.userId);
  if (!user) return { error: "Account not found" };
  if (user.status !== "active") return { error: "Account is not active" };
  if ((decoded.tokenVersion || 0) !== (user.tokenVersion || 0)) {
    return { error: "Session expired. Please log in again." };
  }

  // Trust the DB for role/parentId, not the (possibly stale) token.
  return {
    user: {
      userId: user.id,
      email: user.email,
      role: user.role,
      parentId: user.parentId,
    },
  };
}

exports.verifyToken = async (req, res, next) => {
  const result = await authenticate(req);
  if (result.error) {
    return res.status(401).json({ success: false, error: result.error });
  }
  req.user = result.user;
  next();
};

// Gates the /api/v1/system-* surface — requires a valid super-admin token.
exports.requireSuperAdmin = async (req, res, next) => {
  const result = await authenticate(req);
  if (result.error) {
    return res.status(401).json({ success: false, error: result.error });
  }
  if (result.user.role !== "super-admin") {
    return res
      .status(403)
      .json({ success: false, error: "Super admin access required." });
  }
  req.user = result.user;
  next();
};

exports.invalidateUser = invalidateUser;
