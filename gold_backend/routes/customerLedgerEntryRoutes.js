const express = require("express");
const router = express.Router();

const {
  getEntries,
  getEntryById,
  createEntry,
  deleteEntry,
} = require("../controllers/customerLedgerEntryController");

const { verifyToken } = require("../middleware/authMiddleware");

router.get("/", verifyToken, getEntries);
router.get("/:id", verifyToken, getEntryById);
router.post("/", verifyToken, createEntry);
router.delete("/:id", verifyToken, deleteEntry);

module.exports = router;
