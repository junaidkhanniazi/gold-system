const pool = require("../models/db");
const { newUuid } = require("../utils/validate");

// Tenant-scoped; itemId ownership enforced (INJ-05) so a user can't attach
// images to another tenant's item.

exports.uploadImage = async (req, res) => {
  try {
    if (!req.file) {
      return res.status(400).json({ success: false, message: "No image file received" });
    }
    const itemId = Number(req.params.itemId);
    const [it] = await pool.query(
      `SELECT id FROM jewellery_items WHERE id=? AND ownerId=? AND isDeleted=0`,
      [itemId, req.ownerId]
    );
    if (!it.length) {
      return res.status(404).json({ success: false, message: "Item not found" });
    }
    const imagePath = req.file.path;
    const [result] = await pool.query(
      `INSERT INTO jewellery_images (uuid, ownerId, userId, itemId, imagePath)
       VALUES (?,?,?,?,?)`,
      [newUuid(), req.ownerId, req.userId, itemId, imagePath]
    );
    res.json({ success: true, imageId: result.insertId, imagePath });
  } catch (error) {
    console.error("Upload image error:", error);
    res.status(500).json({ success: false, message: "Image upload failed" });
  }
};

exports.getItemImages = async (req, res) => {
  try {
    const itemId = Number(req.params.itemId);
    const [rows] = await pool.query(
      `SELECT * FROM jewellery_images WHERE itemId=? AND ownerId=? AND isDeleted=0`,
      [itemId, req.ownerId]
    );
    res.json({ success: true, images: rows });
  } catch (error) {
    console.error("Get images error:", error);
    res.status(500).json({ success: false, message: "Failed to fetch images" });
  }
};
