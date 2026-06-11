// Shared helpers — used by both admin (preview / save) and public route (render).
const { marked } = require("marked");
const sanitizeHtml = require("sanitize-html");

marked.setOptions({
  gfm: true,
  breaks: false,
  headerIds: false,
  mangle: false,
});

const SANITIZE_OPTIONS = {
  allowedTags: [
    "h2", "h3", "h4", "p", "ul", "ol", "li", "blockquote",
    "img", "a", "strong", "em", "code", "pre", "table", "thead",
    "tbody", "tr", "td", "th", "br", "hr", "span", "div",
  ],
  allowedAttributes: {
    a: ["href", "title", "target", "rel"],
    img: ["src", "alt", "title", "width", "height", "loading"],
    span: ["class"],
    div: ["class"],
    th: ["scope"],
  },
  allowedSchemes: ["http", "https", "mailto", "tel"],
  transformTags: {
    a: (tagName, attribs) => ({
      tagName,
      attribs: {
        ...attribs,
        rel: /^https?:/i.test(attribs.href || "")
          ? "noopener nofollow ugc"
          : attribs.rel,
        target: /^https?:/i.test(attribs.href || "") ? "_blank" : attribs.target,
      },
    }),
    img: (tagName, attribs) => ({
      tagName,
      attribs: { ...attribs, loading: "lazy" },
    }),
  },
};

function slugify(text) {
  return String(text || "")
    .toLowerCase()
    .normalize("NFKD")
    .replace(/[̀-ͯ]/g, "")
    .replace(/[^a-z0-9\s-]/g, "")
    .trim()
    .replace(/\s+/g, "-")
    .replace(/-+/g, "-")
    .slice(0, 180);
}

function renderMarkdown(md) {
  if (!md) return "";
  const html = marked.parse(String(md));
  return sanitizeHtml(html, SANITIZE_OPTIONS);
}

function readingMinutes(md) {
  const words = String(md || "").trim().split(/\s+/).filter(Boolean).length;
  return Math.max(1, Math.round(words / 200));
}

function escapeHtml(s) {
  return String(s || "")
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;")
    .replace(/'/g, "&#39;");
}

function escapeAttr(s) {
  return escapeHtml(s);
}

// JSON-safe text for JSON-LD blocks (no HTML escaping, but escape backslashes/quotes).
function jsonText(s) {
  return JSON.stringify(String(s || "")).slice(1, -1);
}

// Safely embed a JSON object inside an HTML <script> block. JSON.stringify does
// NOT escape <, > or & — a value containing "</script>" would break out of the
// tag (stored XSS). Escaping those (and the JS line/paragraph separators) makes
// the serialised JSON safe to inject verbatim into
// <script type="application/ld+json">.
function jsonLdSafe(obj) {
  return JSON.stringify(obj)
    .replace(/</g, "\\u003c")
    .replace(/>/g, "\\u003e")
    .replace(/&/g, "\\u0026");
}

module.exports = {
  slugify,
  renderMarkdown,
  readingMinutes,
  escapeHtml,
  escapeAttr,
  jsonText,
  jsonLdSafe,
};
