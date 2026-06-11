const express = require("express");
const router = express.Router();
const syncController = require("../controllers/syncController");
const { verifyToken } = require('../middleware/authMiddleware');

router.get("/full", verifyToken, syncController.fullSync);

router.get("/changes", verifyToken, syncController.incrementalSync);

// New uuid/cursor/deletions contract for the rebuilt SyncEngine.
router.get("/pull", verifyToken, syncController.changes);

module.exports = router;