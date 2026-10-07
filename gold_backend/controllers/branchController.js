const pool = require("../models/db");
const { newUuid, badRequest, str } = require("../utils/validate");
const { defaultBranch } = require("../middleware/attachBranch");

async function planBranchLimits(ownerId) {
  // Active paid plan wins; otherwise trial / no plan → single branch only.
  const [rows] = await pool.query(
    `SELECT p.hasMultiBranch, p.maxBranches
       FROM subscriptions s
       JOIN plans p ON p.id = s.planId
      WHERE s.userId = ?
        AND s.status IN ('Active', 'Grace')
        AND (s.endDate IS NULL OR s.endDate >= CURDATE())
      ORDER BY s.id DESC
      LIMIT 1`,
    [ownerId],
  );
  if (!rows.length) {
    return { hasMultiBranch: false, maxBranches: 1 };
  }
  return {
    hasMultiBranch: !!rows[0].hasMultiBranch,
    maxBranches: Math.max(1, Number(rows[0].maxBranches) || 1),
  };
}

async function liveBranchCount(ownerId) {
  const [rows] = await pool.query(
    `SELECT COUNT(*) AS c FROM branches WHERE ownerId = ? AND isDeleted = 0`,
    [ownerId],
  );
  return Number(rows[0].c) || 0;
}

const { BRANCH_SETUP_FEE } = require("../config/pricing");

async function purchaseCounts(ownerId) {
  const [rows] = await pool.query(
    `SELECT status, COUNT(*) AS c
       FROM branch_purchases
      WHERE ownerId = ? AND status IN ('Approved', 'Pending')
      GROUP BY status`,
    [ownerId],
  );
  const by = Object.fromEntries(rows.map((r) => [r.status, Number(r.c) || 0]));
  return { approved: by.Approved || 0, pending: by.Pending || 0 };
}

// What the owner may actually have right now: the free main branch, plus one
// slot per approved purchase, never more than the plan's hard cap.
async function branchEntitlement(ownerId) {
  const limits = await planBranchLimits(ownerId);
  const used = await liveBranchCount(ownerId);
  const { approved, pending } = await purchaseCounts(ownerId);
  const paidSlots = limits.hasMultiBranch ? approved : 0;
  const entitled = Math.min(1 + paidSlots, limits.maxBranches);
  return {
    ...limits,
    used,
    paidSlots,
    pendingPurchases: pending,
    entitled,
    setupFee: BRANCH_SETUP_FEE,
    // Room left under the plan cap — i.e. whether buying another slot is useful.
    canPurchase: limits.hasMultiBranch && entitled < limits.maxBranches,
    canCreate: limits.hasMultiBranch && used < entitled,
  };
}

// GET /api/v1/branches — owner sees all; staff sees only home branch
exports.list = async (req, res) => {
  try {
    if (req.user.parentId) {
      const [u] = await pool.query(
        `SELECT homeBranchId FROM users WHERE id = ? LIMIT 1`,
        [req.userId],
      );
      const homeId = u[0]?.homeBranchId;
      if (!homeId) {
        return res.json({ success: true, data: [], limits: { maxBranches: 1, hasMultiBranch: false } });
      }
      const [rows] = await pool.query(
        `SELECT * FROM branches WHERE id = ? AND ownerId = ? AND isDeleted = 0`,
        [homeId, req.ownerId],
      );
      return res.json({
        success: true,
        data: rows,
        activeBranchId: homeId,
        limits: { maxBranches: 1, hasMultiBranch: false },
      });
    }

    const [rows] = await pool.query(
      `SELECT * FROM branches
        WHERE ownerId = ? AND isDeleted = 0
        ORDER BY isDefault DESC, id ASC`,
      [req.ownerId],
    );
    const limits = await branchEntitlement(req.ownerId);
    const active =
      req.branchId ||
      rows.find((b) => b.isDefault)?.id ||
      rows[0]?.id ||
      null;
    res.json({
      success: true,
      data: rows,
      activeBranchId: active,
      limits,
    });
  } catch (err) {
    console.error("List branches error:", err);
    res.status(500).json({ success: false, error: "Failed to list branches" });
  }
};

// POST /api/v1/branches — owner only, plan-gated
exports.create = async (req, res) => {
  try {
    if (req.user.parentId) {
      return res.status(403).json({ success: false, error: "Only the owner can create branches" });
    }

    const name = str(req.body.name, { max: 191 }).trim();
    if (!name) return badRequest(res, "Branch name is required");
    const phone = str(req.body.phone, { max: 40 });
    const address = str(req.body.address, { max: 512 });
    const code = str(req.body.code, { max: 40 }) || null;

    const limits = await branchEntitlement(req.ownerId);
    if (!limits.canCreate) {
      // Two different dead ends: the plan cap is reached (upgrade), or the cap
      // has room but this branch has not been paid for yet (buy a slot).
      const atPlanCap = !limits.hasMultiBranch || limits.used >= limits.maxBranches;
      return res.status(403).json({
        success: false,
        error: atPlanCap
          ? `Your plan allows ${limits.maxBranches} branch(es). Upgrade to add more.`
          : `Each extra branch has a one-time setup fee of Rs ${BRANCH_SETUP_FEE}. Pay for a branch slot to add this one.`,
        code: atPlanCap ? "BRANCH_LIMIT" : "BRANCH_PAYMENT_REQUIRED",
        limits,
      });
    }

    const uuid = req.body.uuid || newUuid();
    const [ins] = await pool.query(
      `INSERT INTO branches
        (uuid, ownerId, userId, name, phone, address, code, isDefault)
       VALUES (?,?,?,?,?,?,?,0)`,
      [
        uuid,
        req.ownerId,
        req.userId,
        name,
        phone || null,
        address || null,
        code,
      ],
    );

    // Fresh settings row for the new branch (empty shop identity — owner fills later)
    await pool.query(
      `INSERT INTO settings (uuid, ownerId, branchId, userId, shopName, shopPhone, shopAddress, currency)
       VALUES (?,?,?,?,?,?,?, 'PKR')
       ON DUPLICATE KEY UPDATE isDeleted=0, deletedAt=NULL`,
      [
        newUuid(),
        req.ownerId,
        ins.insertId,
        req.userId,
        name,
        phone || null,
        address || null,
      ],
    );

    const [rows] = await pool.query(`SELECT * FROM branches WHERE id = ?`, [
      ins.insertId,
    ]);
    res.status(201).json({ success: true, data: rows[0] });
  } catch (err) {
    console.error("Create branch error:", err);
    res.status(500).json({ success: false, error: "Failed to create branch" });
  }
};

// PUT /api/v1/branches/:id
exports.update = async (req, res) => {
  try {
    if (req.user.parentId) {
      return res.status(403).json({ success: false, error: "Only the owner can update branches" });
    }
    const id = Number(req.params.id);
    const [existing] = await pool.query(
      `SELECT * FROM branches WHERE id = ? AND ownerId = ? AND isDeleted = 0`,
      [id, req.ownerId],
    );
    if (!existing.length) {
      return res.status(404).json({ success: false, error: "Branch not found" });
    }

    const name = str(req.body.name, { max: 191 }).trim() || existing[0].name;
    const phone = str(req.body.phone, { max: 40 });
    const address = str(req.body.address, { max: 512 });
    const code = str(req.body.code, { max: 40 });

    await pool.query(
      `UPDATE branches SET name=?, phone=?, address=?, code=? WHERE id=? AND ownerId=?`,
      [
        name,
        phone || null,
        address || null,
        code || existing[0].code,
        id,
        req.ownerId,
      ],
    );

    // Keep settings shop identity in sync when provided
    await pool.query(
      `UPDATE settings SET shopName=?, shopPhone=?, shopAddress=?
        WHERE ownerId=? AND branchId=? AND isDeleted=0`,
      [name, phone || null, address || null, req.ownerId, id],
    );

    const [rows] = await pool.query(`SELECT * FROM branches WHERE id = ?`, [id]);
    res.json({ success: true, data: rows[0] });
  } catch (err) {
    console.error("Update branch error:", err);
    res.status(500).json({ success: false, error: "Failed to update branch" });
  }
};

// POST /api/v1/branches/:id/set-default
exports.setDefault = async (req, res) => {
  try {
    if (req.user.parentId) {
      return res.status(403).json({ success: false, error: "Only the owner can change the default branch" });
    }
    const id = Number(req.params.id);
    const [existing] = await pool.query(
      `SELECT id FROM branches WHERE id=? AND ownerId=? AND isDeleted=0`,
      [id, req.ownerId],
    );
    if (!existing.length) {
      return res.status(404).json({ success: false, error: "Branch not found" });
    }

    await pool.withTransaction(async (conn) => {
      await conn.query(
        `UPDATE branches SET isDefault=0 WHERE ownerId=? AND isDeleted=0`,
        [req.ownerId],
      );
      await conn.query(
        `UPDATE branches SET isDefault=1 WHERE id=? AND ownerId=?`,
        [id, req.ownerId],
      );
    });

    const [rows] = await pool.query(`SELECT * FROM branches WHERE id=?`, [id]);
    res.json({ success: true, data: rows[0] });
  } catch (err) {
    console.error("Set default branch error:", err);
    res.status(500).json({ success: false, error: "Failed to set default branch" });
  }
};

// DELETE /api/v1/branches/:id — soft delete; cannot delete last or default with siblings without reassign
exports.remove = async (req, res) => {
  try {
    if (req.user.parentId) {
      return res.status(403).json({ success: false, error: "Only the owner can delete branches" });
    }
    const id = Number(req.params.id);
    const [existing] = await pool.query(
      `SELECT * FROM branches WHERE id=? AND ownerId=? AND isDeleted=0`,
      [id, req.ownerId],
    );
    if (!existing.length) {
      return res.status(404).json({ success: false, error: "Branch not found" });
    }

    const used = await liveBranchCount(req.ownerId);
    if (used <= 1) {
      return res.status(400).json({
        success: false,
        error: "Cannot delete the only branch.",
        code: "BRANCH_LAST",
      });
    }
    if (existing[0].isDefault) {
      return res.status(400).json({
        success: false,
        error: "Set another branch as default before deleting this one.",
        code: "BRANCH_IS_DEFAULT",
      });
    }

    // Block if any operational data still points here (FK is RESTRICT on hard delete;
    // soft-delete is fine for history, but product: refuse if live rows exist)
    const checks = [
      "sales",
      "jewellery_items",
      "customers",
      "expenses",
    ];
    for (const t of checks) {
      const [c] = await pool.query(
        `SELECT COUNT(*) AS c FROM \`${t}\` WHERE branchId=? AND ownerId=? AND isDeleted=0`,
        [id, req.ownerId],
      );
      if (Number(c[0].c) > 0) {
        return res.status(400).json({
          success: false,
          error: `Branch still has ${t.replace(/_/g, " ")}. Move or clear them first.`,
          code: "BRANCH_NOT_EMPTY",
        });
      }
    }

    await pool.query(
      `UPDATE branches SET isDeleted=1, deletedAt=NOW(), isDefault=0
        WHERE id=? AND ownerId=?`,
      [id, req.ownerId],
    );
    // Clear staff still pointed here
    await pool.query(
      `UPDATE users SET homeBranchId=NULL WHERE homeBranchId=? AND parentId=?`,
      [id, req.ownerId],
    );

    res.json({ success: true, message: "Branch deleted" });
  } catch (err) {
    console.error("Delete branch error:", err);
    res.status(500).json({ success: false, error: "Failed to delete branch" });
  }
};

exports.planBranchLimits = planBranchLimits;
exports.ensureDefaultBranchForOwner = async (conn, ownerId, userId, shop) => {
  const [r] = await conn.query(
    `INSERT INTO branches
      (uuid, ownerId, userId, name, phone, address, code, isDefault)
     VALUES (?,?,?,?,?,?, 'MAIN', 1)`,
    [
      newUuid(),
      ownerId,
      userId,
      shop.shopName,
      shop.shopPhone || null,
      shop.shopAddress || null,
    ],
  );
  return r.insertId;
};

// GET /api/v1/branches/purchases — owner's branch-slot purchase history
exports.listPurchases = async (req, res) => {
  try {
    if (req.user.parentId) {
      return res.status(403).json({ success: false, error: "Only the owner can view branch purchases" });
    }
    const [rows] = await pool.query(
      `SELECT id, uuid, amount, status, branchName, paymentProof, note, reviewedAt, createdOn
         FROM branch_purchases
        WHERE ownerId = ?
        ORDER BY id DESC`,
      [req.ownerId],
    );
    res.json({
      success: true,
      data: rows,
      limits: await branchEntitlement(req.ownerId),
    });
  } catch (err) {
    console.error("List branch purchases error:", err);
    res.status(500).json({ success: false, error: "Failed to list branch purchases" });
  }
};

// POST /api/v1/branches/purchase — owner pays the one-time setup fee for one
// extra branch slot. Mirrors the subscription flow: proof in, admin approves.
exports.requestPurchase = async (req, res) => {
  try {
    if (req.user.parentId) {
      return res.status(403).json({ success: false, error: "Only the owner can buy branches" });
    }

    const limits = await branchEntitlement(req.ownerId);
    if (!limits.hasMultiBranch) {
      return res.status(403).json({
        success: false,
        error: "Your plan does not include multiple branches. Upgrade first.",
        code: "BRANCH_LIMIT",
        limits,
      });
    }
    if (!limits.canPurchase) {
      return res.status(403).json({
        success: false,
        error: `Your plan allows ${limits.maxBranches} branch(es) and you already have slots for ${limits.entitled}. Upgrade to add more.`,
        code: "BRANCH_LIMIT",
        limits,
      });
    }

    const branchName = str(req.body.branchName, { max: 191 }).trim() || null;
    const paymentProofPath = req.file
      ? `/uploads/${req.userId}/branch/${req.file.filename}`
      : null;

    const uuid = newUuid();
    const [ins] = await pool.query(
      `INSERT INTO branch_purchases (uuid, ownerId, amount, status, branchName, paymentProof)
       VALUES (?,?,?, 'Pending', ?,?)`,
      [uuid, req.ownerId, BRANCH_SETUP_FEE, branchName, paymentProofPath],
    );

    res.status(201).json({
      success: true,
      message: "Branch purchase submitted. It unlocks once we confirm the payment.",
      data: { id: ins.insertId, uuid, amount: BRANCH_SETUP_FEE, status: "Pending" },
      limits: await branchEntitlement(req.ownerId),
    });
  } catch (err) {
    console.error("Request branch purchase error:", err);
    res.status(500).json({ success: false, error: "Failed to submit branch purchase" });
  }
};

exports.defaultBranch = defaultBranch;
