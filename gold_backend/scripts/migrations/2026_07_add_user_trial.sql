-- ============================================================================
-- Migration: 3-day free-trial support (app v1.1.0)
-- Apply ONCE to the PRODUCTION database before deploying the v1.1.0 backend.
-- Safe to re-run: the ALTER is guarded so it won't error if already applied.
-- ============================================================================

-- Adds the owner's free-trial deadline. NULL = no trial (e.g. existing owners).
-- New signups get NOW() + 72h set by the register controller.
SET @col_exists := (
  SELECT COUNT(*) FROM INFORMATION_SCHEMA.COLUMNS
   WHERE TABLE_SCHEMA = DATABASE()
     AND TABLE_NAME   = 'users'
     AND COLUMN_NAME  = 'trialEndsAt'
);

SET @ddl := IF(@col_exists = 0,
  'ALTER TABLE users ADD COLUMN trialEndsAt DATETIME NULL AFTER mustResetPassword',
  'SELECT "trialEndsAt already exists — skipping" AS note'
);

PREPARE stmt FROM @ddl;
EXECUTE stmt;
DEALLOCATE PREPARE stmt;
