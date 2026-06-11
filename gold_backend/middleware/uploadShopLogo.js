const multer = require("multer");
const path = require("path");
const fs = require("fs-extra");

// Shop-logo upload: ≤ 2 MB, PNG / JPG / WEBP only. Each owner gets their
// own folder so logos never collide.
const storage = multer.diskStorage({
  destination: async (req, file, cb) => {
    try {
      const userId = req.user.userId;
      const dir = `uploads/users/${userId}/settings`;
      await fs.ensureDir(dir);
      cb(null, dir);
    } catch (err) {
      cb(err);
    }
  },

  filename: (req, file, cb) => {
    const ext = path.extname(file.originalname).toLowerCase();
    cb(null, `logo_${Date.now()}${ext}`);
  },
});

function fileFilter(req, file, cb) {
  const allowed = new Set([
    "image/png",
    "image/jpeg",
    "image/jpg",
    "image/webp",
  ]);
  if (allowed.has(file.mimetype.toLowerCase())) {
    return cb(null, true);
  }
  cb(new Error("Only PNG, JPG, or WEBP files are allowed."));
}

module.exports = multer({
  storage,
  fileFilter,
  limits: { fileSize: 2 * 1024 * 1024 }, // 2 MB
});
