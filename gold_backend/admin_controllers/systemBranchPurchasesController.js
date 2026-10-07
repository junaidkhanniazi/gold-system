const pool = require("../models/db");

// ================= LIST BRANCH PURCHASES =================
// Optional ?status=Pending to work just the approval queue.
exports.getAllBranchPurchases = async (req, res) => {
  try {
    const status = String(req.query.status || "").trim();
    const params = [];
    let where = "";
    if (status) {
      where = "WHERE bp.status = ?";
      params.push(status);
    }

    const [rows] = await pool.query(
      `SELECT
         bp.id,
         bp.ownerId,
         u.name  AS ownerName,
         u.email AS ownerEmail,
         bp.amount,
         bp.status,
         bp.branchName,
         bp.paymentProof,
         bp.note,
         bp.reviewedAt,
         bp.createdOn
       FROM branch_purchases bp
       LEFT JOIN users u ON u.id = bp.ownerId
       ${where}
       ORDER BY bp.id DESC`,
      params,
    );

    return res.json({ success: true, data: rows });
  } catch (err) {
    console.error("Get branch purchases error:", err);
    return res
      .status(500)
      .json({ success: false, error: "Failed to fetch branch purchases" });
  }
};

// ================= APPROVE =================
// Approving grants one extra branch slot. The plan's maxBranches still caps how
// many the owner can actually create, so a slot beyond the cap is refused here
// rather than silently sold.
exports.approveBranchPurchase = async (req, res) => {
  const { id } = req.body;
  if (!id) {
    return res
      .status(400)
      .json({ success: false, error: "Branch purchase id required" });
  }

  try {
    const out = await pool.withTransaction(async (conn) => {
      const [rows] = await conn.query(
        `SELECT id, ownerId, status FROM branch_purchases WHERE id = ? FOR UPDATE`,
        [id],
      );
      if (!rows.length) return { notFound: true };
      if (rows[0].status === "Approved") return { already: true };

      const ownerId = rows[0].ownerId;

      const [planRows] = await conn.query(
        `SELECT p.hasMultiBranch, p.maxBranches
           FROM subscriptions s JOIN plans p ON p.id = s.planId
          WHERE s.userId = ?
            AND s.status IN ('Active', 'Grace')
            AND (s.endDate IS NULL OR s.endDate >= CURDATE())
          ORDER BY s.id DESC LIMIT 1`,
        [ownerId],
      );
      const hasMultiBranch = !!planRows[0]?.hasMultiBranch;
      const maxBranches = Math.max(1, Number(planRows[0]?.maxBranches) || 1);

      const [approvedRows] = await conn.query(
        `SELECT COUNT(*) AS c FROM branch_purchases
          WHERE ownerId = ? AND status = 'Approved'`,
        [ownerId],
      );
      const approved = Number(approvedRows[0].c) || 0;

      // 1 free main branch + the slots already approved + this one.
      if (!hasMultiBranch || 1 + approved + 1 > maxBranches) {
        return { overCap: true, maxBranches };
      }

      await conn.query(
        `UPDATE branch_purchases
            SET status = 'Approved', reviewedBy = ?, reviewedAt = NOW(), note = NULL
          WHERE id = ?`,
        [req.user.userId, id],
      );
      return { ok: true, slots: 1 + approved + 1 };
    });

    if (out.notFound) {
      return res
        .status(404)
        .json({ success: false, error: "Branch purchase not found" });
    }
    if (out.already) {
      return res.json({ success: true, message: "Already approved." });
    }
    if (out.overCap) {
      return res.status(409).json({
        success: false,
        error: `Owner's plan caps them at ${out.maxBranches} branch(es) — upgrade the plan before approving this slot.`,
      });
    }

    res.json({
      success: true,
      message: "Branch slot approved.",
      entitledBranches: out.slots,
    });
  } catch (err) {
    console.error("Approve branch purchase error:", err);
    res
      .status(500)
      .json({ success: false, error: "Failed to approve branch purchase" });
  }
};

// ================= REJECT =================
exports.rejectBranchPurchase = async (req, res) => {
  const { id, note } = req.body;
  if (!id) {
    return res
      .status(400)
      .json({ success: false, error: "Branch purchase id required" });
  }

  try {
    const [r] = await pool.query(
      `UPDATE branch_purchases
          SET status = 'Rejected', reviewedBy = ?, reviewedAt = NOW(), note = ?
        WHERE id = ? AND status = 'Pending'`,
      [req.user.userId, note ? String(note).slice(0, 512) : null, id],
    );
    if (!r.affectedRows) {
      return res
        .status(404)
        .json({ success: false, error: "No pending branch purchase with that id" });
    }
    res.json({ success: true, message: "Branch purchase rejected." });
  } catch (err) {
    console.error("Reject branch purchase error:", err);
    res
      .status(500)
      .json({ success: false, error: "Failed to reject branch purchase" });
  }
};
