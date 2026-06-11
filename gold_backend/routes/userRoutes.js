const express = require("express");
const router = express.Router();

const userController = require("../controllers/userController");
const { verifyToken } = require("../middleware/authMiddleware");
const { requireOwner } = require("../middleware/requireOwner");

// ================= USERS =================
// Sub-user management is OWNER-only. Reads stay available to any authenticated
// tenant member (controllers scope results to the owner family).

// Create user with permissions
router.post("/", verifyToken, requireOwner, userController.createUserWithPermissions);

// Update user
router.put("/:id", verifyToken, requireOwner, userController.updateUserWithPermissions);

// Get all users
router.get("/", verifyToken, userController.getUsers);

// Get user permissions
router.get("/:id/permissions", verifyToken, userController.getUserPermissions);

// Delete user
router.delete("/:id", verifyToken, requireOwner, userController.deleteUser);

module.exports = router;