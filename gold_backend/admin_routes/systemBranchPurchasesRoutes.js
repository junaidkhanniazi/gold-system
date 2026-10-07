const express = require("express");
const router = express.Router();
const ctrl = require("../admin_controllers/systemBranchPurchasesController");

router.get("/", ctrl.getAllBranchPurchases);
router.post("/approve", ctrl.approveBranchPurchase);
router.post("/reject", ctrl.rejectBranchPurchase);

module.exports = router;
