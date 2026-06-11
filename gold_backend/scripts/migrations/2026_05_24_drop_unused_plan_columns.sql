-- ─────────────────────────────────────────────────────────────────────
-- Migration: drop genuinely-unused plan feature columns
-- Date: 2026-05-24  (updated 2026-06-11)
--
-- LEGACY: fresh installs use scripts/schema.sql (the canonical schema).
-- This migration only upgrades pre-2026-06 databases. Do NOT run it after
-- applying schema.sql.
--
-- Why:
--   The plan model differentiates tiers by FEATURES (online backup, mobile app)
--   — NOT by capacity quotas. All the per-plan limit columns are removed.
--
--   Dead/removed columns:
--     • `hasFullBackupWithImages` → never read by any live code.
--     • `maxProducts/maxCategories/maxEmployees/maxSuppliers` → never enforced.
--     • `maxItems/maxUsers/maxCustomers` → capacity quotas are not part of the
--       plan model; removed.
--
-- Safety:
--   • DROP COLUMN IF EXISTS is supported on MariaDB 10.0+ / MySQL 8.0+.
--   • No-op when the columns weren't there.
-- ─────────────────────────────────────────────────────────────────────

ALTER TABLE plans
  DROP COLUMN IF EXISTS hasFullBackupWithImages,
  DROP COLUMN IF EXISTS maxProducts,
  DROP COLUMN IF EXISTS maxCategories,
  DROP COLUMN IF EXISTS maxEmployees,
  DROP COLUMN IF EXISTS maxSuppliers,
  DROP COLUMN IF EXISTS maxItems,
  DROP COLUMN IF EXISTS maxUsers,
  DROP COLUMN IF EXISTS maxCustomers;

SELECT 'Migration 2026_05_24_drop_unused_plan_columns complete' AS status;
