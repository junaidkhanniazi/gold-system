const express = require("express");
const router = express.Router();

const upload = require("../middleware/uploadItemImage");
const { verifyImageMagicBytes } = require("../middleware/imageValidation");

const {
  getItems,
  getItemById,
  createItem,
  updateItem,
  deleteItem
} = require("../controllers/itemController");

const {
  uploadImage,
  getItemImages,
  deleteImage
} = require("../controllers/itemImageController");

const {
  getLogs,
  createLog
} = require("../controllers/inventoryLogController");

const { verifyToken } = require("../middleware/authMiddleware");


// ================= ITEMS =================
router.get("/", verifyToken, getItems);
router.get("/:id", verifyToken, getItemById);
router.post("/", verifyToken, createItem);
router.put("/:id", verifyToken, updateItem);
router.delete("/:id", verifyToken, deleteItem);


// ================= IMAGES =================
router.post("/:itemId/images", verifyToken, upload.single("image"), verifyImageMagicBytes, uploadImage);
router.get("/:itemId/images", verifyToken, getItemImages);
router.delete("/images/:imageId", verifyToken, deleteImage);


// ================= INVENTORY LOGS =================
router.get("/logs/all", verifyToken, getLogs);
router.post("/logs", verifyToken, createLog);


module.exports = router;