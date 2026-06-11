const multer = require("multer");
const path = require("path");
const fs = require("fs-extra");

// Blog cover image upload: ≤ 4 MB, PNG / JPG / WEBP. (SVG is disallowed — it
// can carry active content and is served same-origin → stored-XSS vector.)
// Stored at uploads/blogs/ and served from /uploads/blogs/<file>.
const storage = multer.diskStorage({
  destination: async (req, file, cb) => {
    try {
      const dir = "uploads/blogs";
      await fs.ensureDir(dir);
      cb(null, dir);
    } catch (err) {
      cb(err);
    }
  },

  filename: (req, file, cb) => {
    const ext = path.extname(file.originalname).toLowerCase() || ".bin";
    const rand = Math.random().toString(36).slice(2, 8);
    cb(null, `${Date.now()}_${rand}${ext}`);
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
  limits: { fileSize: 4 * 1024 * 1024 }, // 4 MB
});
