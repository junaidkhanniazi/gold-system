const pool = require("../models/db");
const { newUuid, badRequest, str, money } = require("../utils/validate");

// Tenant-scoped by ownerId+branchId; soft-deleted rows excluded; idempotent on uuid.

exports.getExpenses = async (req, res) => {
  try {
    const [rows] = await pool.query(
      `SELECT * FROM expenses WHERE ownerId=? AND branchId=? AND isDeleted=0 ORDER BY id DESC`,
      [req.ownerId, req.branchId]
    );
    res.json({ success: true, expenses: rows });
  } catch (error) {
    console.error("Get expenses error:", error);
    res.status(500).json({ success: false, message: "Failed to fetch expenses" });
  }
};

exports.getExpenseById = async (req, res) => {
  try {
    const [rows] = await pool.query(
      `SELECT * FROM expenses WHERE id=? AND ownerId=? AND branchId=? AND isDeleted=0`,
      [req.params.id, req.ownerId, req.branchId]
    );
    if (rows.length === 0) {
      return res.status(404).json({ success: false, message: "Expense not found" });
    }
    res.json({ success: true, expense: rows[0] });
  } catch (error) {
    console.error("Get expense error:", error);
    res.status(500).json({ success: false, message: "Failed to fetch expense" });
  }
};

exports.createExpense = async (req, res) => {
  try {
    const title = str(req.body.title, { max: 191 }).trim();
    if (!title) return badRequest(res, "Expense title is required");
    const amount = money(req.body.amount);
    if (Number.isNaN(amount)) return badRequest(res, "Amount must be a non-negative number");
    const category = str(req.body.category, { max: 60 }) || null;
    const expenseDate = req.body.expenseDate || null;
    const uuid = req.body.uuid || newUuid();

    await pool.query(
      `INSERT INTO expenses (uuid, ownerId, branchId, userId, title, amount, category, expenseDate)
       VALUES (?,?,?,?,?,?,?,?)
       ON DUPLICATE KEY UPDATE title=VALUES(title), amount=VALUES(amount),
         category=VALUES(category), expenseDate=VALUES(expenseDate), isDeleted=0, deletedAt=NULL`,
      [uuid, req.ownerId, req.branchId, req.userId, title, amount, category, expenseDate]
    );
    const [rows] = await pool.query(
      `SELECT * FROM expenses WHERE ownerId=? AND branchId=? AND uuid=?`,
      [req.ownerId, req.branchId, uuid]
    );
    res.status(201).json({ success: true, message: "Expense created successfully", expense: rows[0] });
  } catch (error) {
    console.error("Create expense error:", error);
    res.status(500).json({ success: false, message: "Failed to create expense" });
  }
};

exports.updateExpense = async (req, res) => {
  try {
    const title = str(req.body.title, { max: 191 }).trim();
    if (!title) return badRequest(res, "Expense title is required");
    const amount = money(req.body.amount);
    if (Number.isNaN(amount)) return badRequest(res, "Amount must be a non-negative number");
    const category = str(req.body.category, { max: 60 }) || null;
    const expenseDate = req.body.expenseDate || null;

    const [result] = await pool.query(
      `UPDATE expenses SET title=?, amount=?, category=?, expenseDate=?
        WHERE id=? AND ownerId=? AND branchId=? AND isDeleted=0`,
      [title, amount, category, expenseDate, req.params.id, req.ownerId, req.branchId]
    );
    if (result.affectedRows === 0) {
      return res.status(404).json({ success: false, message: "Expense not found" });
    }
    const [rows] = await pool.query(
      `SELECT * FROM expenses WHERE id=? AND ownerId=? AND branchId=?`,
      [req.params.id, req.ownerId, req.branchId]
    );
    res.json({ success: true, message: "Expense updated successfully", expense: rows[0] });
  } catch (error) {
    console.error("Update expense error:", error);
    res.status(500).json({ success: false, message: "Failed to update expense" });
  }
};

exports.deleteExpense = async (req, res) => {
  try {
    const [result] = await pool.query(
      `UPDATE expenses SET isDeleted=1, deletedAt=NOW()
        WHERE id=? AND ownerId=? AND branchId=? AND isDeleted=0`,
      [req.params.id, req.ownerId, req.branchId]
    );
    if (result.affectedRows === 0) {
      return res.status(404).json({ success: false, message: "Expense not found" });
    }
    res.json({ success: true, message: "Expense deleted successfully" });
  } catch (error) {
    console.error("Delete expense error:", error);
    res.status(500).json({ success: false, message: "Failed to delete expense" });
  }
};
