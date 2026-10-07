const express = require("express");
const router = express.Router();
const ctrl = require("../controllers/branchController");
const { requireOwner } = require("../middleware/requireOwner");
const createUploader = require("../middleware/upload");
const { verifyImageMagicBytes } = require("../middleware/imageValidation");

const uploadBranchProof = createUploader("branch");

// List is available to any tenant member (staff sees only their home branch).
router.get("/", ctrl.list);

// Paid branch slots — owner only.
router.get("/purchases", requireOwner, ctrl.listPurchases);
router.post(
  "/purchase",
  requireOwner,
  uploadBranchProof.single("paymentProof"),
  verifyImageMagicBytes,
  ctrl.requestPurchase,
);

// Mutations are owner-only.
router.post("/", requireOwner, ctrl.create);
router.put("/:id", requireOwner, ctrl.update);
router.post("/:id/set-default", requireOwner, ctrl.setDefault);
router.delete("/:id", requireOwner, ctrl.remove);

module.exports = router;
