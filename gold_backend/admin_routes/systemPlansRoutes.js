const express = require("express");
const router = express.Router();
const systemPlansController = require("../admin_controllers/systemPlansController");

// Note: this router is mounted under `requireSuperAdmin` in index.js,
// so every handler already has req.user set with role='super-admin'.

router.get("/", systemPlansController.getAllPlans);
router.post("/", systemPlansController.createPlan);
router.put("/:id", systemPlansController.updatePlan);
router.delete("/:id", systemPlansController.deletePlan);

module.exports = router;
