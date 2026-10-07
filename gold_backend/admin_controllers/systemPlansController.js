const pool = require("../models/db");
const { BRANCH_SETUP_FEE } = require("../config/pricing");

const setNullIfEmpty = (v) =>
  v === "" || v === null || v === undefined ? null : v;

// ================= GET ALL PLANS =================
exports.getAllPlans = async (req, res) => {
  try {
    const [rows] = await pool.query("SELECT * FROM plans ORDER BY price ASC");
    return res.json({ success: true, data: rows });
  } catch (err) {
    console.error("Get system plans error:", err);
    return res.status(500).json({ error: "Failed to fetch system plans" });
  }
};

// ================= PUBLIC: GET ACTIVE PLANS =================
// Powers the landing page pricing section. No auth — returns only the
// fields safe to show to a prospect, and only plans with status=1.
exports.getPublicPlans = async (req, res) => {
  try {
    const [rows] = await pool.query(
      `SELECT id, name, price, compareAtPrice, type, durationDays, hasOnlineBackup,
              hasMobileApp, hasMultiBranch, maxBranches, isDefault
         FROM plans
        WHERE status = 1
        ORDER BY price ASC`
    );
    return res.json({
      success: true,
      branchSetupFee: BRANCH_SETUP_FEE,
      data: rows.map((p) => ({
        id: p.id,
        name: p.name,
        price: Number(p.price),
        compareAtPrice: p.compareAtPrice == null ? null : Number(p.compareAtPrice),
        type: p.type,
        durationDays: p.durationDays,
        hasOnlineBackup: !!p.hasOnlineBackup,
        hasMobileApp: !!p.hasMobileApp,
        hasMultiBranch: !!p.hasMultiBranch,
        maxBranches: Number(p.maxBranches) || 1,
        isDefault: !!p.isDefault,
      })),
    });
  } catch (err) {
    console.error("Get public plans error:", err);
    return res.status(500).json({ success: false, error: "Failed to fetch plans" });
  }
};

// ================= CREATE PLAN =================
exports.createPlan = async (req, res) => {
  try {
    const {
      name,
      price,
      compareAtPrice,
      durationDays,
      type,
      hasOnlineBackup,
      hasMobileApp,
      hasMultiBranch,
      maxBranches,
      status,
      isDefault,
    } = req.body;

    if (!name || price == null || !durationDays) {
      return res.status(400).json({
        success: false,
        error: "name, price, durationDays are required",
      });
    }

    const [result] = await pool.query(
      `INSERT INTO plans
         (name, price, compareAtPrice, durationDays, type,
          hasOnlineBackup, hasMobileApp, hasMultiBranch, maxBranches, status, isDefault)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
      [
        name,
        price,
        compareAtPrice === "" || compareAtPrice == null ? null : compareAtPrice,
        durationDays,
        setNullIfEmpty(type) || "monthly",
        hasOnlineBackup ? 1 : 0,
        hasMobileApp ? 1 : 0,
        hasMultiBranch ? 1 : 0,
        Math.max(1, Number(maxBranches) || 1),
        status === 0 || status === "0" ? 0 : 1,
        isDefault ? 1 : 0,
      ]
    );

    return res.json({
      success: true,
      message: "Plan created",
      planId: result.insertId,
    });
  } catch (err) {
    console.error("Create plan error:", err);
    return res.status(500).json({ error: "Failed to create plan" });
  }
};

// ================= UPDATE PLAN =================
exports.updatePlan = async (req, res) => {
  try {
    const { id } = req.params;
    const {
      name,
      price,
      compareAtPrice,
      durationDays,
      type,
      hasOnlineBackup,
      hasMobileApp,
      hasMultiBranch,
      maxBranches,
      status,
      isDefault,
    } = req.body;

    await pool.query(
      `UPDATE plans SET
        name = ?, price = ?, compareAtPrice = ?, durationDays = ?, type = ?,
        hasOnlineBackup = ?, hasMobileApp = ?, hasMultiBranch = ?, maxBranches = ?,
        status = ?, isDefault = ?
       WHERE id = ?`,
      [
        name,
        price,
        compareAtPrice === "" || compareAtPrice == null ? null : compareAtPrice,
        durationDays,
        setNullIfEmpty(type) || "monthly",
        hasOnlineBackup ? 1 : 0,
        hasMobileApp ? 1 : 0,
        hasMultiBranch ? 1 : 0,
        Math.max(1, Number(maxBranches) || 1),
        status === 0 || status === "0" ? 0 : 1,
        isDefault ? 1 : 0,
        id,
      ]
    );

    return res.json({ success: true, message: "Plan updated successfully" });
  } catch (err) {
    console.error("Update plan error:", err);
    return res.status(500).json({ error: "Failed to update plan" });
  }
};

// ================= DELETE PLAN =================
// Refuses to delete plans that have any subscriptions attached so we
// don't orphan billing records.
exports.deletePlan = async (req, res) => {
  try {
    const { id } = req.params;
    const [refs] = await pool.query(
      `SELECT COUNT(*) AS n FROM subscriptions WHERE planId = ?`,
      [id]
    );
    if (Number(refs[0]?.n || 0) > 0) {
      return res.status(409).json({
        success: false,
        error:
          "Cannot delete a plan with existing subscriptions. Disable it instead (status = 0).",
      });
    }
    await pool.query(`DELETE FROM plans WHERE id = ?`, [id]);
    return res.json({ success: true, message: "Plan deleted" });
  } catch (err) {
    console.error("Delete plan error:", err);
    return res.status(500).json({ error: "Failed to delete plan" });
  }
};
