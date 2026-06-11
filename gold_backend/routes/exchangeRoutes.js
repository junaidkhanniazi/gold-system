const express = require("express");
const router = express.Router();

const {
  getExchanges,
  getExchangeById,
  createExchange,
  updateExchange,
  deleteExchange
} = require("../controllers/exchangeController");

const { verifyToken } = require("../middleware/authMiddleware");


// ================= EXCHANGES =================

router.get("/", verifyToken, getExchanges);

router.get("/:id", verifyToken, getExchangeById);

router.post("/", verifyToken, createExchange);

router.put("/:id", verifyToken, updateExchange);

router.delete("/:id", verifyToken, deleteExchange);


module.exports = router;