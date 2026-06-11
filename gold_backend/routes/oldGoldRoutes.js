const express = require("express");
const router = express.Router();

const {
  getOldGoldPurchases,
  getOldGoldPurchaseById,
  createOldGoldPurchase,
  updateOldGoldPurchase,
  deleteOldGoldPurchase
} = require("../controllers/oldGoldController");

const { verifyToken } = require("../middleware/authMiddleware");


/// ================= OLD GOLD PURCHASES =================

router.get("/", verifyToken, getOldGoldPurchases);

router.get("/:id", verifyToken, getOldGoldPurchaseById);

router.post("/", verifyToken, createOldGoldPurchase);

router.put("/:id", verifyToken, updateOldGoldPurchase);

router.delete("/:id", verifyToken, deleteOldGoldPurchase);


module.exports = router;