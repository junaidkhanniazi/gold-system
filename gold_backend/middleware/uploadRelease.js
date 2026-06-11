const multer = require("multer");
const path = require("path");
const fs = require("fs-extra");

// Accepts large desktop installers (up to 500 MB) — .exe / .msi / .dmg /
// .pkg / .deb / .rpm / .AppImage / .zip.
const storage = multer.diskStorage({
  destination: async (req, file, cb) => {
    try {
      const platform = (req.body.platform || "common")
        .toLowerCase()
        .replace(/[^a-z0-9]/g, "");
      const dir = `uploads/releases/${platform}`;
      await fs.ensureDir(dir);
      cb(null, dir);
    } catch (err) {
      cb(err);
    }
  },
  filename: (req, file, cb) => {
    const safeBase = path
      .basename(file.originalname, path.extname(file.originalname))
      .replace(/[^a-zA-Z0-9._-]/g, "_");
    const ext = path.extname(file.originalname).toLowerCase();
    cb(null, `${safeBase}_${Date.now()}${ext}`);
  },
});

const ALLOWED_EXT = new Set([
  ".exe",
  ".msi",
  ".dmg",
  ".pkg",
  ".deb",
  ".rpm",
  ".appimage",
  ".zip",
]);

function fileFilter(req, file, cb) {
  const ext = path.extname(file.originalname).toLowerCase();
  if (ALLOWED_EXT.has(ext)) return cb(null, true);
  cb(
    new Error(
      `File type ${ext || "(none)"} not allowed. Use one of: ${[...ALLOWED_EXT].join(", ")}`
    )
  );
}

module.exports = multer({
  storage,
  fileFilter,
  limits: { fileSize: 500 * 1024 * 1024 }, // 500 MB
});
