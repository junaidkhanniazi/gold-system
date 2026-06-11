const express = require("express");
const router = express.Router();

const {
  getSettings,
  saveSettings,
  uploadShopLogo,
  removeShopLogo,
} = require("../controllers/settingsController");

const { verifyToken } = require("../middleware/authMiddleware");
const logoUpload = require("../middleware/uploadShopLogo");

// ================= SETTINGS =================
router.get("/", verifyToken, getSettings);
router.post("/", verifyToken, saveSettings);

// ================= SHOP LOGO =================
router.post(
  "/logo",
  verifyToken,
  logoUpload.single("logo"),
  uploadShopLogo
);
router.delete("/logo", verifyToken, removeShopLogo);

module.exports = router;
