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
      `SELECT id FROM jewellery_items WHERE id=? AND ownerId=? AND branchId=? AND isDeleted=0`,
      [itemId, req.ownerId, req.branchId]
    );
    if (!it.length) {
      return res.status(404).json({ success: false, message: "Item not found" });
    }
    const imagePath = req.file.path;
    const [result] = await pool.query(
      `INSERT INTO jewellery_images (uuid, ownerId, branchId, userId, itemId, imagePath)
       VALUES (?,?,?,?,?,?)`,
      [newUuid(), req.ownerId, req.branchId, req.userId, itemId, imagePath]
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
      `SELECT * FROM jewellery_images WHERE itemId=? AND ownerId=? AND branchId=? AND isDeleted=0`,
      [itemId, req.ownerId, req.branchId]
    );
    res.json({ success: true, images: rows });
  } catch (error) {
    console.error("Get images error:", error);
    res.status(500).json({ success: false, message: "Failed to fetch images" });
  }
};

// Tenant-scoped soft delete (tombstone, consistent with the sync model). The
// client (mobile + desktop) already calls DELETE /items/images/:imageId — this
// is the matching handler (it was previously missing, so deletes 404'd).
exports.deleteImage = async (req, res) => {
  try {
    const imageId = Number(req.params.imageId);
    if (!imageId) {
      return res.status(400).json({ success: false, message: "Image id required" });
    }
    const [rows] = await pool.query(
      `SELECT id, imagePath FROM jewellery_images WHERE id=? AND ownerId=? AND branchId=? AND isDeleted=0`,
      [imageId, req.ownerId, req.branchId]
    );
    if (!rows.length) {
      return res.status(404).json({ success: false, message: "Image not found" });
    }
    await pool.query(
      `UPDATE jewellery_images
         SET isDeleted=1, deletedAt=NOW(), updatedAt=NOW()
       WHERE id=? AND ownerId=? AND branchId=?`,
      [imageId, req.ownerId, req.branchId]
    );
    // Best-effort file cleanup — never fail the request over a missing file.
    try {
      const fs = require("fs-extra");
      if (rows[0].imagePath) await fs.remove(rows[0].imagePath).catch(() => {});
    } catch (_) {}
    res.json({ success: true, message: "Image deleted" });
  } catch (error) {
    console.error("Delete image error:", error);
    res.status(500).json({ success: false, message: "Failed to delete image" });
  }
};
