const pool = require("../models/db");
const fs = require("fs");
const path = require("path");
const { newUuid } = require("../utils/validate");

// Settings are one row per branch (unique on ownerId, branchId). Upserts via ODKU.

exports.getSettings = async (req, res) => {
  try {
    const [rows] = await pool.query(
      `SELECT * FROM settings WHERE ownerId = ? AND branchId = ? AND isDeleted=0 LIMIT 1`,
      [req.ownerId, req.branchId]
    );
    res.json({ success: true, data: rows[0] || null });
  } catch (error) {
    console.error("Get settings error:", error);
    res.status(500).json({ success: false, message: "Failed to fetch settings" });
  }
};

// Save/update shop identity + receipt customization. shopLogoPath is managed by
// the dedicated upload/remove endpoints and only overwritten here when provided
// (COALESCE keeps the existing logo when the field is absent).
exports.saveSettings = async (req, res) => {
  try {
    const {
      shopName, shopPhone, shopAddress, currency,
      receiptHeader, receiptFooter, receiptTerms,
      taxRate, taxLabel, showShopLogo, shopLogoPath,
    } = req.body;

    const showLogoInt = parseShowLogo(showShopLogo);
    const uuid = req.body.uuid || newUuid();

    await pool.query(
      `INSERT INTO settings
        (uuid, ownerId, branchId, userId, shopName, shopPhone, shopAddress, currency,
         receiptHeader, receiptFooter, receiptTerms, taxRate, taxLabel,
         showShopLogo, shopLogoPath)
       VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)
       ON DUPLICATE KEY UPDATE
         shopName=VALUES(shopName), shopPhone=VALUES(shopPhone),
         shopAddress=VALUES(shopAddress), currency=VALUES(currency),
         receiptHeader=VALUES(receiptHeader), receiptFooter=VALUES(receiptFooter),
         receiptTerms=VALUES(receiptTerms), taxRate=VALUES(taxRate),
         taxLabel=VALUES(taxLabel), showShopLogo=VALUES(showShopLogo),
         shopLogoPath=COALESCE(VALUES(shopLogoPath), shopLogoPath),
         isDeleted=0, deletedAt=NULL`,
      [
        uuid, req.ownerId, req.branchId, req.userId,
        shopName ?? null, shopPhone ?? null, shopAddress ?? null, currency ?? null,
        nullify(receiptHeader), nullify(receiptFooter), nullify(receiptTerms),
        taxRate == null || taxRate === "" ? null : Number(taxRate),
        nullify(taxLabel), showLogoInt, nullify(shopLogoPath),
      ]
    );

    const [saved] = await pool.query(
      `SELECT * FROM settings WHERE ownerId = ? AND branchId = ? LIMIT 1`,
      [req.ownerId, req.branchId]
    );
    res.json({ success: true, message: "Settings saved successfully", data: saved[0] ?? null });
  } catch (error) {
    console.error("Save settings error:", error);
    res.status(500).json({ success: false, message: "Failed to save settings" });
  }
};

exports.uploadShopLogo = async (req, res) => {
  try {
    if (!req.file) {
      return res.status(400).json({ success: false, message: "No logo file received." });
    }
    const relPath = `/uploads/users/${req.user.userId}/settings/${req.file.filename}`;

    // Delete any previously stored logo for this branch.
    const [existing] = await pool.query(
      `SELECT shopLogoPath FROM settings WHERE ownerId = ? AND branchId = ? LIMIT 1`,
      [req.ownerId, req.branchId]
    );
    const prev = existing[0]?.shopLogoPath;
    if (prev && prev.startsWith("/uploads/")) {
      fs.promises.unlink(path.join(__dirname, "..", prev)).catch(() => {});
    }

    await pool.query(
      `INSERT INTO settings (uuid, ownerId, branchId, userId, shopLogoPath)
       VALUES (?,?,?,?,?)
       ON DUPLICATE KEY UPDATE shopLogoPath=VALUES(shopLogoPath), isDeleted=0, deletedAt=NULL`,
      [newUuid(), req.ownerId, req.branchId, req.user.userId, relPath]
    );

    res.json({ success: true, message: "Shop logo uploaded", shopLogoPath: relPath });
  } catch (error) {
    console.error("Upload shop logo error:", error);
    res.status(500).json({ success: false, message: "Failed to upload logo" });
  }
};

exports.removeShopLogo = async (req, res) => {
  try {
    const [rows] = await pool.query(
      `SELECT shopLogoPath FROM settings WHERE ownerId = ? AND branchId = ? LIMIT 1`,
      [req.ownerId, req.branchId]
    );
    const prev = rows[0]?.shopLogoPath;
    if (prev && prev.startsWith("/uploads/")) {
      fs.promises.unlink(path.join(__dirname, "..", prev)).catch(() => {});
    }
    await pool.query(
      `UPDATE settings SET shopLogoPath = NULL WHERE ownerId = ? AND branchId = ?`,
      [req.ownerId, req.branchId]
    );
    res.json({ success: true, message: "Shop logo removed" });
  } catch (error) {
    console.error("Remove shop logo error:", error);
    res.status(500).json({ success: false, message: "Failed to remove logo" });
  }
};

// ─── helpers ─────────────────────────────────────────────────────────
function nullify(v) {
  if (v == null) return null;
  if (typeof v === "string" && v.trim().length === 0) return null;
  return v;
}
function parseShowLogo(v) {
  if (v === undefined || v === null) return 1;
  if (typeof v === "boolean") return v ? 1 : 0;
  if (typeof v === "number") return v === 0 ? 0 : 1;
  if (typeof v === "string") {
    const s = v.trim().toLowerCase();
    if (["0", "false", "no", "off"].includes(s)) return 0;
  }
  return 1;
}
