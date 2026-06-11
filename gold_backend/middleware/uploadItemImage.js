const multer = require("multer");
const path = require("path");
const fs = require("fs-extra");
const { imageFileFilter } = require("./imageValidation");

// Item image upload: ≤ 5 MB, PNG / JPG / WEBP only (SVG rejected). A magic-byte
// check (verifyImageMagicBytes) runs after this on the route for defense beyond
// the spoofable MIME header.
const storage = multer.diskStorage({
  destination: async (req, file, cb) => {
    try {
      const userId = req.user.userId;
      const itemId = req.params.itemId;
      const dir = `uploads/users/${userId}/items/${itemId}`;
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

module.exports = multer({
  storage,
  fileFilter: imageFileFilter,
  limits: { fileSize: 5 * 1024 * 1024 }, // 5 MB
});
