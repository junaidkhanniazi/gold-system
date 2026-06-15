const fs = require("fs");
const path = require("path");
const pool = require("../models/db");

// ─── helpers ─────────────────────────────────────────────────────
function compareSemver(a, b) {
  // Returns >0 if a > b, <0 if a < b, 0 if equal.
  // Strips any pre-release suffix (e.g. "1.0.0-beta1" → ["1","0","0"]).
  const norm = (s) =>
    String(s || "")
      .split(/[-+]/)[0]
      .split(".")
      .map((n) => parseInt(n, 10) || 0);
  const aa = norm(a),
    bb = norm(b);
  for (let i = 0; i < Math.max(aa.length, bb.length); i++) {
    const x = aa[i] || 0,
      y = bb[i] || 0;
    if (x !== y) return x - y;
  }
  return 0;
}

const VALID_PLATFORMS = new Set(["windows", "macos", "linux"]);

// ============================================================
//  PUBLIC: GET /api/v1/releases/latest?platform=windows
//          → desktop app polls this and shows update popup
// ============================================================
exports.getLatest = async (req, res) => {
  try {
    const platform = String(req.query.platform || "").toLowerCase();
    if (!VALID_PLATFORMS.has(platform)) {
      return res.status(400).json({
        success: false,
        error: "platform query param required (windows | macos | linux)",
      });
    }

    const [rows] = await pool.query(
      `SELECT id, platform, version, originalName, filePath, fileSize,
              mimeType, notes, isMandatory, releasedAt
         FROM app_releases
        WHERE platform = ? AND published = 1
        ORDER BY releasedAt DESC`,
      [platform]
    );
    if (rows.length === 0) {
      return res.json({ success: true, latest: null });
    }

    // Pick the row with the highest semver, falling back to most recent.
    const latest = rows.reduce((best, cur) =>
      compareSemver(cur.version, best.version) > 0 ? cur : best
    );

    res.json({
      success: true,
      latest: {
        id: latest.id,
        platform: latest.platform,
        version: latest.version,
        fileName: latest.originalName,
        downloadUrl: latest.filePath,
        fileSize: Number(latest.fileSize || 0),
        mimeType: latest.mimeType,
        notes: latest.notes,
        isMandatory: !!latest.isMandatory,
        releasedAt: latest.releasedAt,
      },
    });
  } catch (err) {
    console.error("Get latest release error:", err);
    res
      .status(500)
      .json({ success: false, error: "Failed to fetch latest release" });
  }
};

// ============================================================
//  PUBLIC: GET /api/v1/releases/download/:id
//          → forces a download of the installer
// ============================================================
exports.downloadRelease = async (req, res) => {
  try {
    const { id } = req.params;
    const [rows] = await pool.query(
      `SELECT filePath, originalName, mimeType, published
         FROM app_releases WHERE id = ?`,
      [id]
    );
    if (rows.length === 0 || !rows[0].published) {
      return res
        .status(404)
        .json({ success: false, error: "Release not found" });
    }
    const rec = rows[0];
    const uploadsRoot = path.join(__dirname, "..", "uploads");
    const abs = path.resolve(__dirname, "..", rec.filePath.replace(/^\//, ""));
    // Defense-in-depth (INJ-08): never serve a file resolved outside uploads/.
    if (!abs.startsWith(uploadsRoot + path.sep)) {
      return res.status(400).json({ success: false, error: "Invalid file path" });
    }
    if (!fs.existsSync(abs)) {
      return res
        .status(404)
        .json({ success: false, error: "File missing on server" });
    }
    res.download(abs, rec.originalName);
  } catch (err) {
    console.error("Download release error:", err);
    res
      .status(500)
      .json({ success: false, error: "Failed to download release" });
  }
};

// ============================================================
//  ADMIN: GET /api/v1/system-releases
// ============================================================
exports.listReleases = async (req, res) => {
  try {
    const [rows] = await pool.query(
      `SELECT id, platform, version, originalName, filePath, fileSize,
              mimeType, notes, isMandatory, published, releasedBy, releasedAt
         FROM app_releases
        ORDER BY releasedAt DESC, id DESC`
    );
    res.json({ success: true, data: rows });
  } catch (err) {
    console.error("List releases error:", err);
    res
      .status(500)
      .json({ success: false, error: "Failed to list releases" });
  }
};

// ============================================================
//  ADMIN: POST /api/v1/system-releases  (multipart)
//    fields:
//      file        — installer file (required)
//      platform    — windows | macos | linux  (required)
//      version     — semver, e.g. "1.0.0"     (required)
//      notes       — changelog text           (optional)
//      isMandatory — "true" / "false"         (optional)
//      published   — "true" / "false"         (default true)
// ============================================================
exports.createRelease = async (req, res) => {
  try {
    if (!req.file) {
      return res
        .status(400)
        .json({ success: false, error: "No file received." });
    }
    const platform = String(req.body.platform || "").toLowerCase();
    const version = String(req.body.version || "").trim();
    if (!VALID_PLATFORMS.has(platform)) {
      // Clean up the uploaded file since we're rejecting it.
      fs.promises.unlink(req.file.path).catch(() => {});
      return res.status(400).json({
        success: false,
        error: "platform must be windows | macos | linux",
      });
    }
    if (!version) {
      fs.promises.unlink(req.file.path).catch(() => {});
      return res
        .status(400)
        .json({ success: false, error: "version is required" });
    }

    // Multipart field order is not guaranteed, so the upload middleware may have
    // written the file to the default folder before it saw `platform`. Make sure
    // the file actually lives under uploads/releases/<platform>/ before we record
    // its path — otherwise the DB path and the file on disk diverge (→ 404).
    const destDir = path.join(__dirname, "..", "uploads", "releases", platform);
    await fs.promises.mkdir(destDir, { recursive: true });
    const finalPath = path.join(destDir, path.basename(req.file.path));
    if (path.resolve(req.file.path) !== path.resolve(finalPath)) {
      await fs.promises.rename(req.file.path, finalPath);
      req.file.path = finalPath;
    }

    const isMandatory = String(req.body.isMandatory || "")
      .toLowerCase() === "true"
      ? 1
      : 0;
    const published =
      String(req.body.published || "true").toLowerCase() === "false" ? 0 : 1;
    const notes = req.body.notes ? String(req.body.notes) : null;

    const relPath = `/uploads/releases/${platform}/${path.basename(req.file.path)}`;
    const releasedBy = req.user?.userId || null;

    const [result] = await pool.query(
      `INSERT INTO app_releases
        (platform, version, fileName, originalName, filePath,
         fileSize, mimeType, notes, isMandatory, published, releasedBy)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
      [
        platform,
        version,
        path.basename(req.file.path),
        req.file.originalname,
        relPath,
        req.file.size,
        req.file.mimetype || null,
        notes,
        isMandatory,
        published,
        releasedBy,
      ]
    );

    res.json({
      success: true,
      message: "Release uploaded",
      releaseId: result.insertId,
    });
  } catch (err) {
    console.error("Create release error:", err);
    // Try to clean up upload on failure.
    if (req.file?.path) fs.promises.unlink(req.file.path).catch(() => {});
    res
      .status(500)
      .json({ success: false, error: "Failed to upload release" });
  }
};

// ============================================================
//  ADMIN: PATCH /api/v1/system-releases/:id
//    body: { isMandatory?, published?, notes? }
// ============================================================
exports.updateRelease = async (req, res) => {
  try {
    const { id } = req.params;
    const fields = [];
    const values = [];
    if (req.body.isMandatory !== undefined) {
      fields.push("isMandatory = ?");
      values.push(
        String(req.body.isMandatory).toLowerCase() === "true" ||
          req.body.isMandatory === true ||
          req.body.isMandatory === 1
          ? 1
          : 0
      );
    }
    if (req.body.published !== undefined) {
      fields.push("published = ?");
      values.push(
        String(req.body.published).toLowerCase() === "false" ||
          req.body.published === false ||
          req.body.published === 0
          ? 0
          : 1
      );
    }
    if (req.body.notes !== undefined) {
      fields.push("notes = ?");
      values.push(req.body.notes ? String(req.body.notes) : null);
    }
    if (!fields.length) {
      return res
        .status(400)
        .json({ success: false, error: "No updatable fields provided" });
    }
    values.push(id);
    await pool.query(
      `UPDATE app_releases SET ${fields.join(", ")} WHERE id = ?`,
      values
    );
    res.json({ success: true, message: "Release updated" });
  } catch (err) {
    console.error("Update release error:", err);
    res
      .status(500)
      .json({ success: false, error: "Failed to update release" });
  }
};

// ============================================================
//  ADMIN: DELETE /api/v1/system-releases/:id
//    Removes DB row + the file on disk.
// ============================================================
exports.deleteRelease = async (req, res) => {
  try {
    const { id } = req.params;
    const [rows] = await pool.query(
      `SELECT filePath FROM app_releases WHERE id = ?`,
      [id]
    );
    if (rows.length === 0) {
      return res
        .status(404)
        .json({ success: false, error: "Release not found" });
    }
    const abs = path.join(__dirname, "..", rows[0].filePath.replace(/^\//, ""));
    fs.promises.unlink(abs).catch(() => {});
    await pool.query(`DELETE FROM app_releases WHERE id = ?`, [id]);
    res.json({ success: true, message: "Release deleted" });
  } catch (err) {
    console.error("Delete release error:", err);
    res
      .status(500)
      .json({ success: false, error: "Failed to delete release" });
  }
};
