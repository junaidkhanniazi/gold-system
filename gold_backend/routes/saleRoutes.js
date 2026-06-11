const express = require("express");
const router = express.Router();

const {
  getSales,
  getSaleById,
  createSale,
  deleteSale
} = require("../controllers/saleController");

const { verifyToken } = require("../middleware/authMiddleware");


// ================= SALES =================

router.get("/", verifyToken, getSales);

router.get("/:id", verifyToken, getSaleById);

router.post("/", verifyToken, createSale);

router.delete("/:id", verifyToken, deleteSale);


module.exports = router;