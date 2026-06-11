const express = require("express");
const router = express.Router();

const {
  getCategories,
  getCategoryById,
  createCategory,
  updateCategory,
  deleteCategory
} = require("../controllers/categoryController");

const { verifyToken } = require("../middleware/authMiddleware");

// ================= CATEGORIES =================

router.get("/", verifyToken, getCategories);
router.get("/:id", verifyToken, getCategoryById);
router.post("/", verifyToken, createCategory);
router.put("/:id", verifyToken, updateCategory);
router.delete("/:id", verifyToken, deleteCategory);

module.exports = router;