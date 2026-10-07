// Resolves the active branch for a tenant request.
// Must run AFTER attachOwner.
//
// Rules (product):
//   • Owner  — may switch via X-Branch-Id / ?branchId / body.branchId;
//              falls back to the default branch.
//   • Staff/admin (parentId set) — locked to users.homeBranchId; client
//              cannot override. Missing homeBranchId → 403.
//
// Sets: req.branchId (INT), req.branch (row), req.isBranchOwner (bool)

const pool = require("../models/db");

function requestedBranchId(req) {
  const raw =
    req.headers["x-branch-id"] ||
    req.query.branchId ||
    (req.body && req.body.branchId);
  if (raw == null || raw === "") return null;
  const n = Number(raw);
  return Number.isFinite(n) && n > 0 ? n : null;
}

async function loadBranch(ownerId, branchId) {
  const [rows] = await pool.query(
    `SELECT * FROM branches
      WHERE id = ? AND ownerId = ? AND isDeleted = 0
      LIMIT 1`,
    [branchId, ownerId],
  );
  return rows[0] || null;
}

async function defaultBranch(ownerId) {
  const [rows] = await pool.query(
    `SELECT * FROM branches
      WHERE ownerId = ? AND isDeleted = 0
      ORDER BY isDefault DESC, id ASC
      LIMIT 1`,
    [ownerId],
  );
  return rows[0] || null;
}

exports.attachBranch = async (req, res, next) => {
  try {
    if (!req.ownerId || !req.user) {
      return res
        .status(401)
        .json({ success: false, error: "Authentication required" });
    }

    const isSubUser = !!req.user.parentId;
    req.isBranchOwner = !isSubUser;

    let branch;
    if (isSubUser) {
      const [uRows] = await pool.query(
        `SELECT homeBranchId FROM users WHERE id = ? LIMIT 1`,
        [req.userId],
      );
      const homeId = uRows[0]?.homeBranchId;
      if (!homeId) {
        return res.status(403).json({
          success: false,
          error: "No branch assigned. Ask your shop owner to assign one.",
          code: "BRANCH_REQUIRED",
        });
      }
      branch = await loadBranch(req.ownerId, homeId);
      if (!branch) {
        return res.status(403).json({
          success: false,
          error: "Assigned branch is invalid. Contact your shop owner.",
          code: "BRANCH_INVALID",
        });
      }
    } else {
      const want = requestedBranchId(req);
      branch = want
        ? await loadBranch(req.ownerId, want)
        : await defaultBranch(req.ownerId);
      if (!branch) {
        return res.status(400).json({
          success: false,
          error: "No branch available for this account.",
          code: "BRANCH_MISSING",
        });
      }
    }

    req.branchId = branch.id;
    req.branch = branch;
    next();
  } catch (err) {
    console.error("attachBranch error:", err);
    res.status(500).json({ success: false, error: "Failed to resolve branch" });
  }
};

/** Like attachBranch but skips routes that manage the branch list itself. */
exports.attachBranchOptional = async (req, res, next) => {
  try {
    if (!req.ownerId) return next();
    // Still lock staff; owners may omit and we leave req.branchId unset.
    if (req.user?.parentId) return exports.attachBranch(req, res, next);
    const want = requestedBranchId(req);
    if (want) {
      const branch = await loadBranch(req.ownerId, want);
      if (!branch) {
        return res.status(403).json({
          success: false,
          error: "Invalid branch",
          code: "BRANCH_INVALID",
        });
      }
      req.branchId = branch.id;
      req.branch = branch;
    } else {
      const branch = await defaultBranch(req.ownerId);
      if (branch) {
        req.branchId = branch.id;
        req.branch = branch;
      }
    }
    req.isBranchOwner = !req.user?.parentId;
    next();
  } catch (err) {
    console.error("attachBranchOptional error:", err);
    res.status(500).json({ success: false, error: "Failed to resolve branch" });
  }
};

exports.defaultBranch = defaultBranch;
exports.loadBranch = loadBranch;
