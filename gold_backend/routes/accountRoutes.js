const express = require("express");
const router = express.Router();
const controller = require("../controllers/accountController");

// All routes here are for the logged-in user's OWN account.
// verifyToken is applied at mount time in index.js.
router.get("/", controller.getMe);
router.put("/profile", controller.updateProfile);
router.put("/password", controller.changePassword);

module.exports = router;
