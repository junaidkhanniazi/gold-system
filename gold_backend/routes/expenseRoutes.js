const express = require("express");
const router = express.Router();

const {
  getExpenses,
  getExpenseById,
  createExpense,
  updateExpense,
  deleteExpense
} = require("../controllers/expenseController");

const { verifyToken } = require("../middleware/authMiddleware");


// ================= EXPENSES =================

router.get("/", verifyToken, getExpenses);

router.get("/:id", verifyToken, getExpenseById);

router.post("/", verifyToken, createExpense);

router.put("/:id", verifyToken, updateExpense);

router.delete("/:id", verifyToken, deleteExpense);


module.exports = router;