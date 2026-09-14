// Public blog rendering — no auth.
// Mounts:
//   GET /blogs                        → listing page (HTML)
//   GET /blogs/:slug                  → detail page  (HTML)
//   GET /api/v1/public/blogs/latest   → JSON of latest 3 published (for landing strip)
//   GET /sitemap.xml                  → dynamic sitemap including all published posts

const fs = require("fs");
const path = require("path");
const pool = require("../models/db");
const {
  renderMarkdown,
  escapeHtml,
  escapeAttr,
  jsonText,
  jsonLdSafe,
} = require("../utils/blogRenderer");

const SITE_ORIGIN = process.env.PUBLIC_ORIGIN || "https://jewellery.goftechsolutions.com";

const LIST_TEMPLATE = path.join(
  __dirname,
  "..",
  "public",
  "blog-templates",
  "list.html"
);
const DETAIL_TEMPLATE = path.join(
  __dirname,
  "..",
  "public",
  "blog-templates",
  "detail.html"
);

function readTemplate(p) {
  return fs.readFileSync(p, "utf8");
}

function applyTokens(template, tokens) {
  return template.replace(/\{\{([A-Z0-9_]+)\}\}/g, (_, key) =>
    tokens[key] !== undefined && tokens[key] !== null ? String(tokens[key]) : ""
  );
}

function fmtDate(d) {
  if (!d) return "";
  const date = new Date(d);
  return date.toLocaleDateString("en-US", {
    year: "numeric",
    month: "short",
    day: "numeric",
  });
}

function fmtDateISO(d) {
  if (!d) return new Date().toISOString();
  return new Date(d).toISOString();
}

function fallbackCover(slug) {
  return `/blog-assets/heroes/${slug}.svg`;
}

function absoluteUrl(p) {
  if (!p) return `${SITE_ORIGIN}/og-image.png`;
  if (/^https?:/i.test(p)) return p;
  return `${SITE_ORIGIN}${p.startsWith("/") ? p : "/" + p}`;
}

function buildSeoTitle(blog) {
  return blog.seoTitle && blog.seoTitle.trim().length
    ? blog.seoTitle
    : `${blog.title} | Assan Jewel`;
}

function buildSeoDescription(blog) {
  if (blog.seoDescription && blog.seoDescription.trim().length)
    return blog.seoDescription;
  if (blog.excerpt && blog.excerpt.trim().length) return blog.excerpt;
  return "Insights on jewellery POS, gold-shop management and digital transformation for Pakistani jewellers — from the Assan Jewel team.";
}

function blogCardHtml(b) {
  const cover = b.coverImage || fallbackCover(b.slug);
  const alt = b.coverImageAlt || b.title;
  const date = fmtDate(b.publishedAt || b.createdOn);
  const reading = `${b.readingMinutes || 1} min read`;
  const kw = b.focusKeyword
    ? `<span class="kw-pill">${escapeHtml(b.focusKeyword)}</span>`
    : "";
  return `
    <a href="/blogs/${escapeAttr(b.slug)}" class="blog-card lift">
      <div class="blog-card-cover">
        <img src="${escapeAttr(cover)}" alt="${escapeAttr(alt)}" loading="lazy" />
        ${kw}
      </div>
      <div class="blog-card-body">
        <h3 class="blog-card-title">${escapeHtml(b.title)}</h3>
        <p class="blog-card-excerpt">${escapeHtml(b.excerpt || "")}</p>
        <div class="blog-card-meta">
          <span>${escapeHtml(date)}</span>
          <span class="dot">·</span>
          <span>${escapeHtml(reading)}</span>
        </div>
      </div>
    </a>`;
}

function relatedCardHtml(b) {
  const cover = b.coverImage || fallbackCover(b.slug);
  return `
    <a href="/blogs/${escapeAttr(b.slug)}" class="related-card lift">
      <img src="${escapeAttr(cover)}" alt="${escapeAttr(b.coverImageAlt || b.title)}" loading="lazy" />
      <div>
        <div class="related-card-title">${escapeHtml(b.title)}</div>
        <div class="related-card-meta">${escapeHtml(fmtDate(b.publishedAt || b.createdOn))} · ${b.readingMinutes || 1} min</div>
      </div>
    </a>`;
}

// ============================================================
//  GET /blogs
// ============================================================
async function renderList(req, res) {
  try {
    const [rows] = await pool.query(
      `SELECT id, slug, title, excerpt, coverImage, coverImageAlt,
              focusKeyword, readingMinutes, publishedAt, createdOn
         FROM blogs
        WHERE status = 'published'
        ORDER BY publishedAt DESC, id DESC
        LIMIT 48`
    );

    const cardsHtml = rows.length
      ? rows.map(blogCardHtml).join("\n")
      : `<div class="blog-empty">
           <i class="fas fa-feather"></i>
           <p>New articles are on the way.</p>
         </div>`;

    const listSchemaItems = rows
      .map((b, idx) => ({
        "@type": "ListItem",
        position: idx + 1,
        url: `${SITE_ORIGIN}/blogs/${b.slug}`,
        name: b.title,
      }))
      .slice(0, 24);

    const ldList = {
      "@context": "https://schema.org",
      "@type": "ItemList",
      itemListElement: listSchemaItems,
    };

    const tpl = readTemplate(LIST_TEMPLATE);
    const html = applyTokens(tpl, {
      TITLE: "Blog | Assan Jewel — Jewellery POS Insights for Pakistani Jewellers",
      DESCRIPTION:
        "Articles on jewellery POS software, gold-shop management, offline billing, karigar tracking, and digital transformation — from the team behind Assan Jewel.",
      CANONICAL: `${SITE_ORIGIN}/blogs`,
      OG_TITLE: "Assan Jewel — Blog",
      OG_DESCRIPTION:
        "Insights on jewellery POS, gold rates, inventory and shop automation in Pakistan.",
      OG_URL: `${SITE_ORIGIN}/blogs`,
      OG_IMAGE: `${SITE_ORIGIN}/og-image.png`,
      JSON_LD: jsonLdSafe(ldList),
      POSTS_HTML: cardsHtml,
      COUNT: rows.length,
    });

    res.set("Content-Type", "text/html; charset=utf-8");
    res.send(html);
  } catch (err) {
    console.error("Render blog list error:", err);
    res.status(500).send("<h1>Something went wrong</h1>");
  }
}

// ============================================================
//  GET /blogs/:slug
// ============================================================
async function renderDetail(req, res) {
  try {
    const slug = String(req.params.slug || "").trim();
    if (!slug) {
      return res.redirect(302, "/blogs");
    }

    const [rows] = await pool.query(
      `SELECT * FROM blogs WHERE slug = ? AND status = 'published' LIMIT 1`,
      [slug]
    );
    if (!rows.length) {
      res.status(404);
      return res.send(notFoundHtml(slug));
    }
    const b = rows[0];

    // Fire-and-forget view increment.
    pool
      .query(`UPDATE blogs SET viewCount = viewCount + 1 WHERE id = ?`, [b.id])
      .catch(() => {});

    const [related] = await pool.query(
      `SELECT id, slug, title, coverImage, coverImageAlt, readingMinutes,
              publishedAt, createdOn
         FROM blogs
        WHERE status = 'published' AND id <> ?
        ORDER BY publishedAt DESC
        LIMIT 3`,
      [b.id]
    );

    const cover = b.coverImage || fallbackCover(b.slug);
    const coverAbs = absoluteUrl(cover);
    const seoTitle = buildSeoTitle(b);
    const seoDesc = buildSeoDescription(b);
    const url = `${SITE_ORIGIN}/blogs/${b.slug}`;

    const articleSchema = {
      "@context": "https://schema.org",
      "@type": "BlogPosting",
      headline: b.title,
      description: seoDesc,
      image: [coverAbs],
      datePublished: fmtDateISO(b.publishedAt || b.createdOn),
      dateModified: fmtDateISO(b.updatedOn || b.publishedAt || b.createdOn),
      author: {
        "@type": "Organization",
        name: b.authorName || "GOFTECH Editorial",
      },
      publisher: {
        "@type": "Organization",
        name: "Assan Jewel",
        url: SITE_ORIGIN,
        logo: {
          "@type": "ImageObject",
          url: `${SITE_ORIGIN}/og-image.png`,
        },
      },
      mainEntityOfPage: { "@type": "WebPage", "@id": url },
      keywords: b.focusKeyword || b.tags || "",
    };

    const breadcrumbSchema = {
      "@context": "https://schema.org",
      "@type": "BreadcrumbList",
      itemListElement: [
        { "@type": "ListItem", position: 1, name: "Home", item: SITE_ORIGIN },
        {
          "@type": "ListItem",
          position: 2,
          name: "Blog",
          item: `${SITE_ORIGIN}/blogs`,
        },
        { "@type": "ListItem", position: 3, name: b.title, item: url },
      ],
    };

    const html = renderMarkdown(b.content);
    const relatedHtml = related.length
      ? `<aside class="related">
           <h2 class="related-h">Continue reading</h2>
           <div class="related-grid">${related.map(relatedCardHtml).join("")}</div>
         </aside>`
      : "";

    const shareText = encodeURIComponent(b.title);
    const shareUrl = encodeURIComponent(url);

    const tpl = readTemplate(DETAIL_TEMPLATE);
    const out = applyTokens(tpl, {
      TITLE: escapeHtml(seoTitle),
      DESCRIPTION: escapeAttr(seoDesc),
      CANONICAL: escapeAttr(url),
      OG_TITLE: escapeAttr(seoTitle),
      OG_DESCRIPTION: escapeAttr(seoDesc),
      OG_URL: escapeAttr(url),
      OG_IMAGE: escapeAttr(coverAbs),
      JSON_LD_ARTICLE: jsonLdSafe(articleSchema),
      JSON_LD_BREADCRUMB: jsonLdSafe(breadcrumbSchema),
      COVER: escapeAttr(cover),
      COVER_ALT: escapeAttr(b.coverImageAlt || b.title),
      H1: escapeHtml(b.title),
      AUTHOR: escapeHtml(b.authorName || "GOFTECH Editorial"),
      PUBLISHED_DATE: escapeHtml(fmtDate(b.publishedAt || b.createdOn)),
      READING: `${b.readingMinutes || 1} min read`,
      FOCUS_KEYWORD: b.focusKeyword
        ? `<span class="kw-pill">${escapeHtml(b.focusKeyword)}</span>`
        : "",
      EXCERPT: escapeHtml(b.excerpt || ""),
      BODY_HTML: html,
      RELATED_HTML: relatedHtml,
      SHARE_WHATSAPP: `https://wa.me/?text=${shareText}%20${shareUrl}`,
      SHARE_X: `https://twitter.com/intent/tweet?text=${shareText}&url=${shareUrl}`,
      SHARE_LINKEDIN: `https://www.linkedin.com/sharing/share-offsite/?url=${shareUrl}`,
    });

    res.set("Content-Type", "text/html; charset=utf-8");
    res.send(out);
  } catch (err) {
    console.error("Render blog detail error:", err);
    res.status(500).send("<h1>Something went wrong</h1>");
  }
}

function notFoundHtml(slug) {
  return `<!doctype html><html><head>
    <meta charset="UTF-8"/>
    <title>Post not found — Assan Jewel</title>
    <meta name="robots" content="noindex" />
    <style>
      body { font-family: Inter, system-ui, sans-serif; background:#F8F7F4; color:#1A1A1A;
             display:flex; align-items:center; justify-content:center; min-height:100vh; margin:0; }
      .card { background:#fff; padding:48px; border-radius:18px; max-width:520px; text-align:center;
              border:1px solid #E5E2DA; }
      a { color:#876F3A; font-weight:600; text-decoration:none; }
      h1 { font-family:'Playfair Display', Georgia, serif; margin:0 0 12px; }
    </style>
  </head><body><div class="card">
    <h1>Post not found</h1>
    <p style="color:#6B6B6B">We couldn't find a published article at <code>/blogs/${escapeHtml(slug)}</code>.</p>
    <p><a href="/blogs">← Back to all posts</a></p>
  </div></body></html>`;
}

// ============================================================
//  GET /api/v1/public/blogs/latest  → JSON for landing-page strip
// ============================================================
async function latestForLanding(req, res) {
  try {
    const [rows] = await pool.query(
      `SELECT slug, title, excerpt, coverImage, coverImageAlt, readingMinutes,
              publishedAt, createdOn
         FROM blogs
        WHERE status = 'published'
        ORDER BY publishedAt DESC
        LIMIT 3`
    );
    res.json({
      success: true,
      data: rows.map((b) => ({
        slug: b.slug,
        title: b.title,
        excerpt: b.excerpt,
        coverImage: b.coverImage || fallbackCover(b.slug),
        coverImageAlt: b.coverImageAlt || b.title,
        readingMinutes: b.readingMinutes || 1,
        publishedAt: b.publishedAt || b.createdOn,
      })),
    });
  } catch (err) {
    console.error("Latest blogs error:", err);
    res.status(500).json({ success: false, error: "Failed to fetch latest" });
  }
}

// ============================================================
//  GET /sitemap.xml  → dynamic
// ============================================================
async function dynamicSitemap(req, res) {
  try {
    const [rows] = await pool.query(
      `SELECT slug, COALESCE(updatedOn, publishedAt, createdOn) AS lastmod
         FROM blogs
        WHERE status = 'published'
        ORDER BY publishedAt DESC`
    );
    const staticUrls = [
      { loc: "/", priority: "1.0", changefreq: "weekly" },
      { loc: "/blogs", priority: "0.8", changefreq: "weekly" },
      { loc: "/privacy.html", priority: "0.3", changefreq: "yearly" },
      { loc: "/terms.html", priority: "0.3", changefreq: "yearly" },
      { loc: "/account-deletion.html", priority: "0.3", changefreq: "yearly" },
    ];
    const urls = [
      ...staticUrls.map(
        (u) => `  <url>
    <loc>${SITE_ORIGIN}${u.loc}</loc>
    <changefreq>${u.changefreq}</changefreq>
    <priority>${u.priority}</priority>
  </url>`
      ),
      ...rows.map(
        (b) => `  <url>
    <loc>${SITE_ORIGIN}/blogs/${b.slug}</loc>
    <lastmod>${fmtDateISO(b.lastmod)}</lastmod>
    <changefreq>monthly</changefreq>
    <priority>0.7</priority>
  </url>`
      ),
    ];
    const xml = `<?xml version="1.0" encoding="UTF-8"?>
<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">
${urls.join("\n")}
</urlset>`;
    res.set("Content-Type", "application/xml; charset=utf-8");
    res.send(xml);
  } catch (err) {
    console.error("Sitemap error:", err);
    res.status(500).send("<error/>");
  }
}

module.exports = {
  renderList,
  renderDetail,
  latestForLanding,
  dynamicSitemap,
};
