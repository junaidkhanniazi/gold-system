# Production database setup — Assan Jewel

Brings a **fresh** production database to the canonical schema with the minimal
seed: **1 super-admin + 3 plans + 5 blogs**. No customer/dummy data.

> ⚠️ This recreates the schema. Only run on a database with **no live data**
> you need to keep. It targets a database named `gold_db` — adjust if your prod
> DB has a different name.

## Apply via cPanel / phpMyAdmin (SQL only)

1. **Create or empty the database** (e.g. `gold_db`) in cPanel → MySQL Databases.
   If it already exists with old tables, drop those tables first (phpMyAdmin →
   select DB → Check all → Drop), or drop & recreate the database.
2. In phpMyAdmin, select the database, open the **Import** tab, and import these
   files **in order**:
   1. `prod_01_schema.sql`  — 26 tables, foreign keys, unique keys, `DECIMAL` money, `hasMobileApp`.
   2. `prod_02_seed.sql`    — super-admin + Basic/Pro/Enterprise plans (idempotent).
   3. `prod_03_blogs.sql`   — the 10 marketing blog posts.
   4. `prod_04_release.sql` — registers the v1.0.0 Windows desktop installer (idempotent).
3. Verify (phpMyAdmin → SQL):
   ```sql
   SELECT COUNT(*) FROM users;         -- 1 (admin)
   SELECT COUNT(*) FROM plans;         -- 3
   SELECT COUNT(*) FROM blogs;         -- 10
   SELECT COUNT(*) FROM app_releases;  -- 1 (windows 1.0.0)
   ```

## Desktop installer (required for downloads + auto-update)
`prod_04_release.sql` only records the release row. You must also upload the
installer **file** so it can be downloaded:
- File: `uploads/releases/windows/JewelleryPOSSetup_1781180433904.exe` (16 MB)
- It is already in the backend's `uploads/` folder — just deploy that folder to
  the server (keep the same path). The download URL the app/site uses is
  `/uploads/releases/windows/JewelleryPOSSetup_1781180433904.exe`.
- If your server stores uploads elsewhere, update `filePath` in `prod_04_release.sql`
  (and the `app_releases` row) to match.

## Apply via shell (if the host has mysql + node)
```bash
mysql -u <user> -p <db> < prod_01_schema.sql
mysql -u <user> -p <db> < prod_02_seed.sql
mysql -u <user> -p <db> < prod_03_blogs.sql
```

## First-login + secrets checklist (do this before going live)
- [ ] Log in as `admin@assan-jewel.local` / `admin123` and **immediately change the password** (you'll be forced to — `mustResetPassword=1`).
- [ ] Set a strong `JWT_SECRET` in the host env (≥ 32 chars, high-entropy). The app **fails to boot** on a weak/known secret (`config/env.js`).
- [ ] Rotate the **production DB password** on the host and put it in the host env (`DB_PASSWORD`). Never deploy the dev `.env`.
- [ ] Set `NODE_ENV=production`, and `DB_HOST/DB_USER/DB_NAME/DB_PORT` to the prod values.
- [ ] Confirm `CORS_ORIGINS` / `PUBLIC_ORIGIN` match the production domains.
- [ ] Tenant owners self-register through the app — do **not** create owner accounts here.

## Re-generating these files (maintainers)
- `prod_01_schema.sql` is a copy of `../schema.sql` (the canonical schema).
- `prod_02_seed.sql` embeds a bcrypt hash of `admin123`; regenerate with
  `node -e "console.log(require('bcryptjs').hashSync('admin123',10))"`.
- `prod_03_blogs.sql` is `mysqldump --no-create-info gold_db blogs` from a DB
  seeded by `node ../seed_blogs.js`.
