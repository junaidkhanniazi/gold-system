const fs = require("fs-extra");

// Shared image-upload validation. SVG is rejected everywhere (it can carry
// active content and is served same-origin → stored-XSS, INJ-02).

const ALLOWED_MIME = new Set([
  "image/png",
  "image/jpeg",
  "image/jpg",
  "image/webp",
]);
const ALLOWED_EXT = new Set([".png", ".jpg", ".jpeg", ".webp"]);

// multer fileFilter — MIME + extension whitelist (cheap, pre-write).
function imageFileFilter(req, file, cb) {
  const name = (file.originalname || "").toLowerCase();
  const ext = name.slice(name.lastIndexOf("."));
  if (ALLOWED_MIME.has((file.mimetype || "").toLowerCase()) && ALLOWED_EXT.has(ext)) {
    return cb(null, true);
  }
  cb(new Error("Only PNG, JPG, or WEBP images are allowed."));
}

// Post-upload magic-byte check (defense beyond the spoofable MIME header).
// Reads the saved file's first bytes; deletes it + 400s if it isn't a real
// PNG / JPEG / WEBP. Safe no-op when there is no file.
async function verifyImageMagicBytes(req, res, next) {
  try {
    if (!req.file || !req.file.path) return next();
    const fd = await fs.open(req.file.path, "r");
    const buf = Buffer.alloc(12);
    await fs.read(fd, buf, 0, 12, 0);
    await fs.close(fd);

    const isPng = buf[0] === 0x89 && buf[1] === 0x50 && buf[2] === 0x4e && buf[3] === 0x47;
    const isJpeg = buf[0] === 0xff && buf[1] === 0xd8 && buf[2] === 0xff;
    const isWebp =
      buf.toString("ascii", 0, 4) === "RIFF" && buf.toString("ascii", 8, 12) === "WEBP";

    if (!isPng && !isJpeg && !isWebp) {
      await fs.remove(req.file.path).catch(() => {});
      return res.status(400).json({ success: false, error: "Uploaded file is not a valid image." });
    }
    next();
  } catch (e) {
    next(e);
  }
}

module.exports = { imageFileFilter, verifyImageMagicBytes, ALLOWED_MIME, ALLOWED_EXT };
