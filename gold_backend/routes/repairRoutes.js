const express = require("express");
const router = express.Router();

const {
  getRepairs,
  getRepairById,
  createRepair,
  updateRepair,
  deleteRepair
} = require("../controllers/repairController");

const { verifyToken } = require("../middleware/authMiddleware");


// ================= REPAIRS =================

router.get("/", verifyToken, getRepairs);

router.get("/:id", verifyToken, getRepairById);

router.post("/", verifyToken, createRepair);

router.put("/:id", verifyToken, updateRepair);

router.delete("/:id", verifyToken, deleteRepair);

module.exports = router;