const express = require("express");
const router = express.Router();

const {
  getKarigars,
  getKarigarById,
  createKarigar,
  updateKarigar,
  deleteKarigar
} = require("../controllers/karigarController");

const { verifyToken } = require("../middleware/authMiddleware");


// ================= KARIGARS =================

router.get("/", verifyToken, getKarigars);
router.get("/:id", verifyToken, getKarigarById);
router.post("/", verifyToken, createKarigar);
router.put("/:id", verifyToken, updateKarigar);
router.delete("/:id", verifyToken, deleteKarigar);

module.exports = router;