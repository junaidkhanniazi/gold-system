const express = require("express");
const router = express.Router();
const { getStats } = require("../admin_controllers/systemStatsController");

// Aggregated dashboard data.
router.get("/", getStats);

module.exports = router;
