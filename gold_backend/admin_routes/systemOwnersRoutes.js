const express = require("express");
const router = express.Router();
// Require from our new custom controller folder
const systemOwnersController = require("../admin_controllers/systemOwnersController");

// The route will be GET /
router.get("/", systemOwnersController.getSystemOwners);

router.post("/status", systemOwnersController.toggleUserStatus);

// View / edit one owner: profile, shop details and current subscription.
router.get("/:id", systemOwnersController.getOwnerDetail);
router.put("/:id", systemOwnersController.updateOwner);

module.exports = router;
