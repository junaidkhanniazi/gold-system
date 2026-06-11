# Deployment & Operations

## 1. Secrets — rotate before going live
The previous `JWT_SECRET` and DB password in the repo's `.env` are **burned** (they were committed-adjacent / low-entropy). Before production:

1. Generate a new JWT secret:
   ```
   node -e "console.log(require('crypto').randomBytes(48).toString('hex'))"
   ```
   Put it in `.env` as `JWT_SECRET=`. The server **refuses to boot** if it is missing, shorter than 32 chars, or a known weak/default value (see `config/env.js`).
2. Rotate the MySQL/MariaDB password and update `DB_PASSWORD`.
3. Rotating `JWT_SECRET` invalidates all existing tokens (users must log in again) — acceptable pre-launch.

`.env` is git-ignored. Use `.env.example` as the template. Never commit real secrets.

## 2. Environment variables
See `.env.example`. Required: `JWT_SECRET`, `DB_HOST`, `DB_USER`, `DB_NAME`. Recommended: `DB_PASSWORD`, `DB_PORT`, `CORS_ORIGINS`, `PUBLIC_ORIGIN`.

## 3. Database setup (clean slate)
Run, in order, against the target database:
1. Canonical schema: `scripts/schema.sql`  *(added in Phase 2 — authoritative CREATE TABLE for all tables)*
2. Any dated migrations in `scripts/migrations/` newer than the schema.
3. Seed baseline data: `node scripts/seedDatabase.js` (default plan, super-admin, settings). **Change the seeded super-admin password immediately.**
4. Optional marketing content: `node scripts/seed_blogs.js`.

## 4. Run
```
npm install
node index.js     # listens on PORT or 3000
```
Behind Phusion Passenger (shared hosting) the startup file is `index.js` (see `.htaccess`). `app.set("trust proxy", 1)` is enabled so rate limiting sees the real client IP.

## 5. Security posture (implemented)
- JWT: HS256 pinned, strong secret enforced at boot.
- `helmet` security headers; `express-rate-limit` (600/15min API-wide, 20/15min on `/auth`).
- CORS allowlist (`CORS_ORIGINS`); native apps (no Origin) allowed.
- Uploads served with `X-Content-Type-Options: nosniff` + `Content-Security-Policy: default-src 'none'; sandbox`; SVG uploads disallowed.
- Public registration creates owner tenants only (no client-supplied role/parentId); sub-user management is owner-gated.
- JSON-LD and `<head>` meta/title on public blog pages are escaped (no stored/reflected XSS).

## 6. Local development / testing
Point at a local DB by overriding env on the command line (dotenv does not override existing env vars):
```
DB_HOST=127.0.0.1 DB_PORT=3306 DB_USER=root DB_PASSWORD= DB_NAME=gold_db node index.js
```
