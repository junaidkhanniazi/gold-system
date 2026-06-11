const express = require("express");
const router = express.Router();

const {
  getOrders,
  getOrderById,
  createOrder,
  updateOrder,
  deleteOrder
} = require("../controllers/customOrderController");

const { verifyToken } = require("../middleware/authMiddleware");


// ================= CUSTOM ORDERS =================

router.get("/", verifyToken, getOrders);

router.get("/:id", verifyToken, getOrderById);

router.post("/", verifyToken, createOrder);

router.put("/:id", verifyToken, updateOrder);

router.delete("/:id", verifyToken, deleteOrder);

module.exports = router;