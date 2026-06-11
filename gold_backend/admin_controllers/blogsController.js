const fs = require("fs");
const path = require("path");
const pool = require("../models/db");
const {
  slugify,
  renderMarkdown,
  readingMinutes,
} = require("../utils/blogRenderer");

// ─── helpers ─────────────────────────────────────────────────────
async function ensureUniqueSlug(base, ignoreId = null) {
  let slug = base || "post";
  let i = 1;
  while (true) {
    const params = ignoreId ? [slug, ignoreId] : [slug];
    const sql = ignoreId
      ? `SELECT id FROM blogs WHERE slug = ? AND id <> ? LIMIT 1`
      : `SELECT id FROM blogs WHERE slug = ? LIMIT 1`;
    const [rows] = await pool.query(sql, params);
    if (rows.length === 0) return slug;
    i += 1;
    slug = `${base}-${i}`;
  }
}

function asInt(v, fallback = null) {
  if (v === undefined || v === null || v === "") return fallback;
  const n = parseInt(v, 10);
  return Number.isFinite(n) ? n : fallback;
}

function asString(v, fallback = null) {
  if (v === undefined || v === null) return fallback;
  const s = String(v).trim();
  return s.length ? s : fallback;
}

function normalizeStatus(v) {
  return String(v || "").toLowerCase() === "published" ? "published" : "draft";
}

// ============================================================
//  ADMIN: GET /api/v1/admin/blogs
// ============================================================
exports.listBlogs = async (req, res) => {
  try {
    const [rows] = await pool.query(
      `SELECT id, slug, title, excerpt, coverImage, coverImageAlt,
              seoTitle, seoDescription, focusKeyword, tags, authorName,
              status, readingMinutes, viewCount, publishedAt,
              createdOn, updatedOn
         FROM blogs
        ORDER BY (updatedOn IS NULL), updatedOn DESC, createdOn DESC, id DESC`
    );
    res.json({ success: true, data: rows });
  } catch (err) {
    console.error("List blogs error:", err);
    res.status(500).json({ success: false, error: "Failed to list blogs" });
  }
};

// ============================================================
//  ADMIN: GET /api/v1/admin/blogs/:id
// ============================================================
exports.getBlog = async (req, res) => {
  try {
    const [rows] = await pool.query(
      `SELECT * FROM blogs WHERE id = ? LIMIT 1`,
      [req.params.id]
    );
    if (!rows.length) {
      return res.status(404).json({ success: false, error: "Blog not found" });
    }
    res.json({ success: true, data: rows[0] });
  } catch (err) {
    console.error("Get blog error:", err);
    res.status(500).json({ success: false, error: "Failed to fetch blog" });
  }
};

// ============================================================
//  ADMIN: POST /api/v1/admin/blogs
// ============================================================
exports.createBlog = async (req, res) => {
  try {
    const title = asString(req.body.title);
    const content = asString(req.body.content);
    if (!title) {
      return res
        .status(400)
        .json({ success: false, error: "title is required" });
    }
    if (!content) {
      return res
        .status(400)
        .json({ success: false, error: "content is required" });
    }

    const baseSlug = slugify(asString(req.body.slug) || title);
    const slug = await ensureUniqueSlug(baseSlug);
    const status = normalizeStatus(req.body.status);
    const publishedAt = status === "published" ? new Date() : null;

    const [result] = await pool.query(
      `INSERT INTO blogs
        (slug, title, excerpt, content, coverImage, coverImageAlt,
         seoTitle, seoDescription, focusKeyword, tags, authorName,
         status, readingMinutes, publishedAt)
       VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)`,
      [
        slug,
        title,
        asString(req.body.excerpt),
        content,
        asString(req.body.coverImage),
        asString(req.body.coverImageAlt),
        asString(req.body.seoTitle),
        asString(req.body.seoDescription),
        asString(req.body.focusKeyword),
        asString(req.body.tags),
        asString(req.body.authorName) || "GOFTECH Editorial",
        status,
        readingMinutes(content),
        publishedAt,
      ]
    );

    res.json({
      success: true,
      message: "Blog created",
      blogId: result.insertId,
      slug,
    });
  } catch (err) {
    console.error("Create blog error:", err);
    res.status(500).json({ success: false, error: "Failed to create blog" });
  }
};

// ============================================================
//  ADMIN: PUT /api/v1/admin/blogs/:id
// ============================================================
exports.updateBlog = async (req, res) => {
  try {
    const id = asInt(req.params.id);
    if (!id)
      return res.status(400).json({ success: false, error: "invalid id" });

    const [existing] = await pool.query(
      `SELECT slug, status FROM blogs WHERE id = ? LIMIT 1`,
      [id]
    );
    if (!existing.length) {
      return res.status(404).json({ success: false, error: "Blog not found" });
    }
    const prev = existing[0];

    const title = asString(req.body.title);
    const content = asString(req.body.content);
    if (!title || !content) {
      return res
        .status(400)
        .json({ success: false, error: "title and content are required" });
    }

    let slug = prev.slug;
    const requestedSlug = asString(req.body.slug);
    if (requestedSlug && slugify(requestedSlug) !== prev.slug) {
      slug = await ensureUniqueSlug(slugify(requestedSlug), id);
    }

    const newStatus = normalizeStatus(req.body.status);
    // Only set publishedAt the first time it flips to published.
    let publishedAtClause = "";
    const params = [
      slug,
      title,
      asString(req.body.excerpt),
      content,
      asString(req.body.coverImage),
      asString(req.body.coverImageAlt),
      asString(req.body.seoTitle),
      asString(req.body.seoDescription),
      asString(req.body.focusKeyword),
      asString(req.body.tags),
      asString(req.body.authorName) || "GOFTECH Editorial",
      newStatus,
      readingMinutes(content),
    ];
    if (newStatus === "published" && prev.status !== "published") {
      publishedAtClause = ", publishedAt = NOW()";
    } else if (newStatus !== "published") {
      publishedAtClause = ", publishedAt = NULL";
    }
    params.push(id);

    await pool.query(
      `UPDATE blogs
          SET slug = ?, title = ?, excerpt = ?, content = ?, coverImage = ?,
              coverImageAlt = ?, seoTitle = ?, seoDescription = ?,
              focusKeyword = ?, tags = ?, authorName = ?, status = ?,
              readingMinutes = ?
              ${publishedAtClause}
        WHERE id = ?`,
      params
    );

    res.json({ success: true, message: "Blog updated", slug });
  } catch (err) {
    console.error("Update blog error:", err);
    res.status(500).json({ success: false, error: "Failed to update blog" });
  }
};

// ============================================================
//  ADMIN: DELETE /api/v1/admin/blogs/:id
// ============================================================
exports.deleteBlog = async (req, res) => {
  try {
    const id = asInt(req.params.id);
    if (!id)
      return res.status(400).json({ success: false, error: "invalid id" });

    const [rows] = await pool.query(
      `SELECT coverImage FROM blogs WHERE id = ?`,
      [id]
    );
    if (!rows.length) {
      return res.status(404).json({ success: false, error: "Blog not found" });
    }
    const cover = rows[0].coverImage;
    // Only delete files we own (under /uploads/blogs/). Leave bundled SVG heroes alone.
    if (cover && cover.startsWith("/uploads/blogs/")) {
      const abs = path.join(__dirname, "..", cover.replace(/^\//, ""));
      fs.promises.unlink(abs).catch(() => {});
    }
    await pool.query(`DELETE FROM blogs WHERE id = ?`, [id]);
    res.json({ success: true, message: "Blog deleted" });
  } catch (err) {
    console.error("Delete blog error:", err);
    res.status(500).json({ success: false, error: "Failed to delete blog" });
  }
};

// ============================================================
//  ADMIN: POST /api/v1/admin/blogs/:id/cover  (multipart)
// ============================================================
exports.uploadCover = async (req, res) => {
  try {
    if (!req.file) {
      return res
        .status(400)
        .json({ success: false, error: "No file received." });
    }
    const id = asInt(req.params.id);
    if (!id) {
      fs.promises.unlink(req.file.path).catch(() => {});
      return res.status(400).json({ success: false, error: "invalid id" });
    }
    const [rows] = await pool.query(
      `SELECT coverImage FROM blogs WHERE id = ?`,
      [id]
    );
    if (!rows.length) {
      fs.promises.unlink(req.file.path).catch(() => {});
      return res.status(404).json({ success: false, error: "Blog not found" });
    }
    const url = `/uploads/blogs/${path.basename(req.file.path)}`;
    // Replace previous owned upload (don't delete bundled SVG heroes).
    const prev = rows[0].coverImage;
    if (prev && prev.startsWith("/uploads/blogs/")) {
      const absPrev = path.join(__dirname, "..", prev.replace(/^\//, ""));
      fs.promises.unlink(absPrev).catch(() => {});
    }
    await pool.query(`UPDATE blogs SET coverImage = ? WHERE id = ?`, [url, id]);
    res.json({ success: true, url });
  } catch (err) {
    console.error("Upload cover error:", err);
    if (req.file?.path) fs.promises.unlink(req.file.path).catch(() => {});
    res.status(500).json({ success: false, error: "Failed to upload cover" });
  }
};

// ============================================================
//  ADMIN: POST /api/v1/admin/blogs/preview
//    body: { content }  → returns sanitized HTML for live preview
// ============================================================
exports.previewMarkdown = async (req, res) => {
  try {
    const html = renderMarkdown(req.body?.content || "");
    res.json({ success: true, html });
  } catch (err) {
    console.error("Preview error:", err);
    res.status(500).json({ success: false, error: "Failed to render preview" });
  }
};
