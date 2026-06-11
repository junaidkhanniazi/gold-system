# Blog Management — Setup

## 1. Run the migration

```bash
mysql -h 127.0.0.1 -u root gold_db < scripts/migrations/2026_05_28_blogs.sql
```

(No password by default in dev. Use the same `DB_*` credentials from `.env`.)

## 2. Seed the 5 launch posts

```bash
node scripts/seed_blogs.js
```

Re-runnable safely — the seed uses `INSERT ... ON DUPLICATE KEY UPDATE` keyed on `slug`, so re-running overwrites the latest copy without duplicating rows.

## 3. Verify

- Public listing: <http://localhost:3000/blogs>
- Public detail: <http://localhost:3000/blogs/best-jewellery-pos-software-pakistan-2026>
- Dynamic sitemap: <http://localhost:3000/sitemap.xml>
- Admin panel: log in at `/admin_login.html` → sidebar → **Content → Blog posts**

## Files

- Migration: `scripts/migrations/2026_05_28_blogs.sql`
- Seed: `scripts/seed_blogs.js`
- Admin CRUD: `admin_controllers/blogsController.js` + `admin_routes/blogsRoutes.js`
- Public render: `routes/publicBlogsRoutes.js` + `public/blog-templates/list.html` + `public/blog-templates/detail.html`
- Upload middleware: `middleware/uploadBlogImage.js` (writes to `uploads/blogs/`)
- Shared helpers: `utils/blogRenderer.js`
- SVG hero covers: `public/blog-assets/heroes/*.svg`
- Admin UI: `public/js/Pages/blogs.js` (loaded from `admin.html`)
