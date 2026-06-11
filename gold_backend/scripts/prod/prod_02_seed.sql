-- prod_02_seed.sql — minimal production seed: 1 super-admin + 3 plans (PKR).
-- Idempotent: safe to re-run. Re-running does NOT overwrite an existing admin's
-- password. Apply AFTER prod_01_schema.sql. Blogs are seeded by prod_03_blogs.sql.

-- ── Plans (Basic / Pro / Enterprise) ───────────────────────────────────────
INSERT INTO plans (name, price, durationDays, type, hasOnlineBackup, hasMobileApp, status, isDefault)
VALUES
  ('Basic',      499.00,  30,  'monthly', 0, 0, 1, 1),
  ('Pro',        990.00,  30,  'monthly', 1, 1, 1, 0),
  ('Enterprise', 9999.00, 365, 'annual',  1, 1, 1, 0)
ON DUPLICATE KEY UPDATE
  price = VALUES(price),
  durationDays = VALUES(durationDays),
  type = VALUES(type),
  hasOnlineBackup = VALUES(hasOnlineBackup),
  hasMobileApp = VALUES(hasMobileApp),
  status = VALUES(status),
  isDefault = VALUES(isDefault);

-- ── Super-admin (admin@assan-jewel.local / admin123 — MUST be changed) ───────
-- mustResetPassword=1 forces a password change on first login.
-- bcrypt hash below is for "admin123"; rotate it after first login.
INSERT INTO users (uuid, name, username, email, password, role, status, mustResetPassword)
VALUES (
  UUID(), 'System Admin', 'sysadmin', 'admin@assan-jewel.local',
  '$2b$10$XfhDeecJ5NEH/y0pADOMsefib3tTaGbq4Y5fDD.BnPJKFa3wH6BL2',
  'super-admin', 'active', 1
)
ON DUPLICATE KEY UPDATE id = id;  -- no-op if admin already exists (keeps current password)
