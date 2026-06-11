-- ─────────────────────────────────────────────────────────────────────
-- Migration: align online MySQL schema with local Flutter DB v4
-- Date: 2026-05-24
-- Target: MariaDB 10.2+ / MySQL 8.0.16+ (uses `IF NOT EXISTS` on ALTER)
--
-- WHAT THIS DOES
--   • Adds receipt customization columns (v3) to `settings`
--   • Adds shop logo path column (v4) to `settings`
--   • Adds `remainingAmount` to `sales` (if not already present)
--   • Adds `newItemPrice` to `exchanges` (companion to legacy
--     `newJewelleryValue` — both columns kept during transition)
--   • Adds missing plan-limit columns to `plans`
--   • Creates `karigar_work`, `installment_plans`,
--     `installment_payments`, `suppliers` if they don't exist
--   • Adds hot-path indexes
--
-- SAFETY
--   • No DROP TABLE / DROP COLUMN / data deletion
--   • Every ALTER uses `IF NOT EXISTS` (MariaDB 10.2+, MySQL 8.0.16+)
--   • Every CREATE uses `IF NOT EXISTS`
--   • Safe to run multiple times
--
-- HOW TO RUN
--   mysql -h <host> -u <user> -p <db_name> < 2026_05_24_align_with_local_v4.sql
-- ─────────────────────────────────────────────────────────────────────

-- ── settings: receipt customization (v3) + logo (v4) ────────────────
ALTER TABLE settings
  ADD COLUMN IF NOT EXISTS receiptHeader TEXT NULL,
  ADD COLUMN IF NOT EXISTS receiptFooter TEXT NULL,
  ADD COLUMN IF NOT EXISTS receiptTerms TEXT NULL,
  ADD COLUMN IF NOT EXISTS taxRate DECIMAL(6,3) NULL,
  ADD COLUMN IF NOT EXISTS taxLabel VARCHAR(64) NULL,
  ADD COLUMN IF NOT EXISTS showShopLogo TINYINT(1) NOT NULL DEFAULT 1,
  ADD COLUMN IF NOT EXISTS shopLogoPath VARCHAR(512) NULL,
  ADD COLUMN IF NOT EXISTS updatedOn TIMESTAMP NULL;

-- ── sales: persist remainingAmount (skipped if column exists) ───────
ALTER TABLE sales
  ADD COLUMN IF NOT EXISTS remainingAmount DECIMAL(14,2) NOT NULL DEFAULT 0;

-- ── exchanges: newItemPrice alongside legacy newJewelleryValue ──────
ALTER TABLE exchanges
  ADD COLUMN IF NOT EXISTS newItemPrice DECIMAL(14,2) NOT NULL DEFAULT 0;

-- ── customers: email + updatedOn (no-op when present) ───────────────
ALTER TABLE customers
  ADD COLUMN IF NOT EXISTS email VARCHAR(255) NULL,
  ADD COLUMN IF NOT EXISTS updatedOn TIMESTAMP NULL;

-- ── categories: description + updatedOn ─────────────────────────────
ALTER TABLE categories
  ADD COLUMN IF NOT EXISTS description TEXT NULL,
  ADD COLUMN IF NOT EXISTS updatedOn TIMESTAMP NULL;

-- ── jewellery_items: barcode + tagNumber ────────────────────────────
ALTER TABLE jewellery_items
  ADD COLUMN IF NOT EXISTS tagNumber VARCHAR(128) NULL,
  ADD COLUMN IF NOT EXISTS barcode VARCHAR(128) NULL;

-- ── gold_rates: legacy buy/sell + updatedOn ─────────────────────────
ALTER TABLE gold_rates
  ADD COLUMN IF NOT EXISTS buyRate DECIMAL(14,2) NULL,
  ADD COLUMN IF NOT EXISTS sellRate DECIMAL(14,2) NULL,
  ADD COLUMN IF NOT EXISTS updatedOn TIMESTAMP NULL;

-- ── plans: feature flags ────────────────────────────────────────────
ALTER TABLE plans
  ADD COLUMN IF NOT EXISTS `type` VARCHAR(64) NULL,
  ADD COLUMN IF NOT EXISTS isDefault TINYINT(1) NOT NULL DEFAULT 0;

-- ── inventory_logs: ensure required columns exist ───────────────────
ALTER TABLE inventory_logs
  ADD COLUMN IF NOT EXISTS weight DECIMAL(14,3) NOT NULL DEFAULT 0,
  ADD COLUMN IF NOT EXISTS referenceId INT NULL;

-- ─────────────────────────────────────────────────────────────────────
-- New tables (CREATE TABLE IF NOT EXISTS is naturally idempotent)
-- ─────────────────────────────────────────────────────────────────────

CREATE TABLE IF NOT EXISTS karigar_work (
  id INT PRIMARY KEY AUTO_INCREMENT,
  userId INT NOT NULL,
  karigarId INT NOT NULL,
  goldIssued DECIMAL(14,3) NOT NULL DEFAULT 0,
  goldReturned DECIMAL(14,3) NOT NULL DEFAULT 0,
  loss DECIMAL(14,3) NOT NULL DEFAULT 0,
  makingCharge DECIMAL(14,2) NOT NULL DEFAULT 0,
  workType VARCHAR(64) NULL,
  createdOn TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  INDEX idx_karigar_work_user (userId),
  INDEX idx_karigar_work_karigar (karigarId)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS installment_plans (
  id INT PRIMARY KEY AUTO_INCREMENT,
  userId INT NOT NULL,
  customerId INT NOT NULL,
  totalAmount DECIMAL(14,2) NOT NULL DEFAULT 0,
  advancePayment DECIMAL(14,2) NOT NULL DEFAULT 0,
  remainingAmount DECIMAL(14,2) NOT NULL DEFAULT 0,
  months INT NOT NULL DEFAULT 0,
  startDate DATE NULL,
  status VARCHAR(32) NULL,
  createdOn TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  INDEX idx_installment_plans_user (userId),
  INDEX idx_installment_plans_customer (customerId)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS installment_payments (
  id INT PRIMARY KEY AUTO_INCREMENT,
  userId INT NOT NULL,
  planId INT NOT NULL,
  amount DECIMAL(14,2) NOT NULL DEFAULT 0,
  paymentDate TIMESTAMP NULL,
  createdOn TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  INDEX idx_installment_payments_user (userId),
  INDEX idx_installment_payments_plan (planId)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS suppliers (
  id INT PRIMARY KEY AUTO_INCREMENT,
  userId INT NOT NULL,
  name VARCHAR(255) NOT NULL,
  phone VARCHAR(64) NULL,
  address VARCHAR(512) NULL,
  createdOn TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  INDEX idx_suppliers_user (userId)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

-- ─────────────────────────────────────────────────────────────────────
-- Hot-path indexes (CREATE INDEX IF NOT EXISTS — MariaDB 10.5+ syntax
-- via `IF NOT EXISTS` inside CREATE INDEX. For 10.4 compatibility we
-- use ALTER TABLE ... ADD INDEX IF NOT EXISTS instead.)
-- ─────────────────────────────────────────────────────────────────────

ALTER TABLE sales
  ADD INDEX IF NOT EXISTS idx_sales_user_created (userId, createdOn);

ALTER TABLE sale_items
  ADD INDEX IF NOT EXISTS idx_sale_items_sale (saleId);

ALTER TABLE payments
  ADD INDEX IF NOT EXISTS idx_payments_sale (saleId),
  ADD INDEX IF NOT EXISTS idx_payments_user_date (userId, paymentDate);

ALTER TABLE inventory_logs
  ADD INDEX IF NOT EXISTS idx_inventory_logs_user_id (userId, id);

ALTER TABLE jewellery_items
  ADD INDEX IF NOT EXISTS idx_jewellery_items_user_category (userId, categoryId);

ALTER TABLE exchanges
  ADD INDEX IF NOT EXISTS idx_exchanges_user_created (userId, createdOn);

ALTER TABLE old_gold_purchases
  ADD INDEX IF NOT EXISTS idx_old_gold_user_created (userId, createdOn);

ALTER TABLE repairs
  ADD INDEX IF NOT EXISTS idx_repairs_user_created (userId, createdOn);

ALTER TABLE custom_orders
  ADD INDEX IF NOT EXISTS idx_custom_orders_user_created (userId, createdOn);

ALTER TABLE expenses
  ADD INDEX IF NOT EXISTS idx_expenses_user_created (userId, createdOn);

ALTER TABLE subscriptions
  ADD INDEX IF NOT EXISTS idx_subscriptions_user_status (userId, status);

-- ─────────────────────────────────────────────────────────────────────
-- Backfills
-- ─────────────────────────────────────────────────────────────────────

-- newJewelleryValue → newItemPrice on existing rows.
-- Guarded: the legacy `newJewelleryValue` column does not exist in the canonical
-- schema.sql, so only run this backfill on older DBs that still have it (BUG-08).
SET @has_njv := (SELECT COUNT(*) FROM information_schema.columns
                 WHERE table_schema = DATABASE()
                   AND table_name = 'exchanges'
                   AND column_name = 'newJewelleryValue');
SET @njv_sql := IF(@has_njv > 0,
  'UPDATE exchanges SET newItemPrice = COALESCE(newJewelleryValue, 0) WHERE newItemPrice = 0 AND newJewelleryValue IS NOT NULL',
  'DO 0');
PREPARE njv_stmt FROM @njv_sql;
EXECUTE njv_stmt;
DEALLOCATE PREPARE njv_stmt;

-- finalAmount − SUM(payments) → sales.remainingAmount when zero.
UPDATE sales s
LEFT JOIN (
  SELECT saleId, COALESCE(SUM(amount), 0) AS paid
  FROM payments
  GROUP BY saleId
) p ON p.saleId = s.id
SET s.remainingAmount = GREATEST(0, COALESCE(s.finalAmount, 0) - COALESCE(p.paid, 0))
WHERE s.remainingAmount = 0;

-- ─────────────────────────────────────────────────────────────────────
-- Done
-- ─────────────────────────────────────────────────────────────────────
SELECT 'Migration 2026_05_24_align_with_local_v4 complete' AS status;
