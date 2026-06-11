const express = require("express");
const router = express.Router();

const {
  getGoldRates,
  createGoldRate,
  updateGoldRate
} = require("../controllers/goldRateController");

const { verifyToken } = require("../middleware/authMiddleware");

// ================= GOLD RATES =================

router.get("/", verifyToken, getGoldRates);

router.post("/", verifyToken, createGoldRate);

router.put("/:id", verifyToken, updateGoldRate);

module.exports = router;