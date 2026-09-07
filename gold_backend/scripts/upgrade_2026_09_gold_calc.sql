-- ===========================================================================
--  Jewellery Manager — production upgrade  (app 1.2.0 / desktop DB v7)
--  Adds the gold-calculation columns: per-line metal breakdown, the rate an
--  invoice was priced at, old-gold purity/entry-unit, and item wastage.
--
--  SAFE TO RUN ON A LIVE DATABASE:
--    • additive only — no table is dropped, no column is altered or removed
--    • idempotent — every statement checks first, so re-running is a no-op
--    • no downtime needed for a database of ordinary shop size
--
--  HOW TO RUN
--    mysql -u <user> -p <database> < upgrade_2026_09_gold_calc.sql
--  or paste the whole file into phpMyAdmin → your DB → SQL → Go.
--
--  Take a backup first:
--    mysqldump -u <user> -p <database> > backup_before_upgrade.sql
-- ===========================================================================

-- ---------------------------------------------------------------------------
-- 1. sales — the gold rate the invoice was priced at, frozen at sale time so a
--    reprint years later shows the rate that was actually charged.
-- ---------------------------------------------------------------------------
SET @ddl := (SELECT IF(EXISTS(SELECT 1 FROM information_schema.COLUMNS
    WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='sales' AND COLUMN_NAME='goldRate24k'),
  'SELECT ''sales.goldRate24k already present'' AS note',
  'ALTER TABLE sales ADD COLUMN goldRate24k DECIMAL(14,2) NOT NULL DEFAULT 0 AFTER paymentMethod'));
PREPARE stmt FROM @ddl; EXECUTE stmt; DEALLOCATE PREPARE stmt;

SET @ddl := (SELECT IF(EXISTS(SELECT 1 FROM information_schema.COLUMNS
    WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='sales' AND COLUMN_NAME='goldRateUsed'),
  'SELECT ''sales.goldRateUsed already present'' AS note',
  'ALTER TABLE sales ADD COLUMN goldRateUsed DECIMAL(14,2) NOT NULL DEFAULT 0 AFTER goldRate24k'));
PREPARE stmt FROM @ddl; EXECUTE stmt; DEALLOCATE PREPARE stmt;

-- ---------------------------------------------------------------------------
-- 2. sale_items — the per-line breakdown the new receipt prints:
--    purity, rate/g, net weight, polish (wastage), total weight, metal value.
--    `weight` is kept untouched so historic rows keep rendering.
-- ---------------------------------------------------------------------------
SET @ddl := (SELECT IF(EXISTS(SELECT 1 FROM information_schema.COLUMNS
    WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='sale_items' AND COLUMN_NAME='purity'),
  'SELECT ''sale_items.purity already present'' AS note',
  'ALTER TABLE sale_items ADD COLUMN purity VARCHAR(20) NULL AFTER weight'));
PREPARE stmt FROM @ddl; EXECUTE stmt; DEALLOCATE PREPARE stmt;

SET @ddl := (SELECT IF(EXISTS(SELECT 1 FROM information_schema.COLUMNS
    WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='sale_items' AND COLUMN_NAME='ratePerGram'),
  'SELECT ''sale_items.ratePerGram already present'' AS note',
  'ALTER TABLE sale_items ADD COLUMN ratePerGram DECIMAL(14,2) NOT NULL DEFAULT 0 AFTER purity'));
PREPARE stmt FROM @ddl; EXECUTE stmt; DEALLOCATE PREPARE stmt;

SET @ddl := (SELECT IF(EXISTS(SELECT 1 FROM information_schema.COLUMNS
    WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='sale_items' AND COLUMN_NAME='netWeight'),
  'SELECT ''sale_items.netWeight already present'' AS note',
  'ALTER TABLE sale_items ADD COLUMN netWeight DECIMAL(14,3) NOT NULL DEFAULT 0 AFTER ratePerGram'));
PREPARE stmt FROM @ddl; EXECUTE stmt; DEALLOCATE PREPARE stmt;

SET @ddl := (SELECT IF(EXISTS(SELECT 1 FROM information_schema.COLUMNS
    WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='sale_items' AND COLUMN_NAME='wastageGrams'),
  'SELECT ''sale_items.wastageGrams already present'' AS note',
  'ALTER TABLE sale_items ADD COLUMN wastageGrams DECIMAL(14,3) NOT NULL DEFAULT 0 AFTER netWeight'));
PREPARE stmt FROM @ddl; EXECUTE stmt; DEALLOCATE PREPARE stmt;

SET @ddl := (SELECT IF(EXISTS(SELECT 1 FROM information_schema.COLUMNS
    WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='sale_items' AND COLUMN_NAME='totalWeight'),
  'SELECT ''sale_items.totalWeight already present'' AS note',
  'ALTER TABLE sale_items ADD COLUMN totalWeight DECIMAL(14,3) NOT NULL DEFAULT 0 AFTER wastageGrams'));
PREPARE stmt FROM @ddl; EXECUTE stmt; DEALLOCATE PREPARE stmt;

SET @ddl := (SELECT IF(EXISTS(SELECT 1 FROM information_schema.COLUMNS
    WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='sale_items' AND COLUMN_NAME='goldValue'),
  'SELECT ''sale_items.goldValue already present'' AS note',
  'ALTER TABLE sale_items ADD COLUMN goldValue DECIMAL(14,2) NOT NULL DEFAULT 0 AFTER totalWeight'));
PREPARE stmt FROM @ddl; EXECUTE stmt; DEALLOCATE PREPARE stmt;

-- ---------------------------------------------------------------------------
-- 3. old_gold_purchases — karat the metal was valued at, and the unit it was
--    weighed in (gram / tola / masha / ratti). Weights stay stored in grams.
-- ---------------------------------------------------------------------------
SET @ddl := (SELECT IF(EXISTS(SELECT 1 FROM information_schema.COLUMNS
    WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='old_gold_purchases' AND COLUMN_NAME='purity'),
  'SELECT ''old_gold_purchases.purity already present'' AS note',
  'ALTER TABLE old_gold_purchases ADD COLUMN purity VARCHAR(20) NULL AFTER finalWeight'));
PREPARE stmt FROM @ddl; EXECUTE stmt; DEALLOCATE PREPARE stmt;

SET @ddl := (SELECT IF(EXISTS(SELECT 1 FROM information_schema.COLUMNS
    WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='old_gold_purchases' AND COLUMN_NAME='weightUnit'),
  'SELECT ''old_gold_purchases.weightUnit already present'' AS note',
  'ALTER TABLE old_gold_purchases ADD COLUMN weightUnit VARCHAR(20) NULL AFTER purity'));
PREPARE stmt FROM @ddl; EXECUTE stmt; DEALLOCATE PREPARE stmt;

-- ---------------------------------------------------------------------------
-- 4. jewellery_items — polish / wastage in grams, charged as metal.
-- ---------------------------------------------------------------------------
SET @ddl := (SELECT IF(EXISTS(SELECT 1 FROM information_schema.COLUMNS
    WHERE TABLE_SCHEMA=DATABASE() AND TABLE_NAME='jewellery_items' AND COLUMN_NAME='wastageGrams'),
  'SELECT ''jewellery_items.wastageGrams already present'' AS note',
  'ALTER TABLE jewellery_items ADD COLUMN wastageGrams DECIMAL(14,3) NOT NULL DEFAULT 0 AFTER netWeight'));
PREPARE stmt FROM @ddl; EXECUTE stmt; DEALLOCATE PREPARE stmt;

-- ---------------------------------------------------------------------------
-- 5. Backfill. Historic sale lines predate the breakdown, so their weight is
--    copied into the two columns it can honestly fill. Rate and metal value
--    are left at 0 rather than guessed — an invented rate on a reprinted
--    invoice is worse than a blank one.
-- ---------------------------------------------------------------------------
UPDATE sale_items SET netWeight   = weight WHERE netWeight   = 0 AND weight > 0;
UPDATE sale_items SET totalWeight = weight WHERE totalWeight = 0 AND weight > 0;

-- ---------------------------------------------------------------------------
-- 6. Verification — all 11 rows should be listed.
-- ---------------------------------------------------------------------------
SELECT TABLE_NAME, COLUMN_NAME, COLUMN_TYPE
  FROM information_schema.COLUMNS
 WHERE TABLE_SCHEMA = DATABASE()
   AND ((TABLE_NAME='sales'              AND COLUMN_NAME IN ('goldRate24k','goldRateUsed'))
     OR (TABLE_NAME='sale_items'         AND COLUMN_NAME IN ('purity','ratePerGram','netWeight','wastageGrams','totalWeight','goldValue'))
     OR (TABLE_NAME='old_gold_purchases' AND COLUMN_NAME IN ('purity','weightUnit'))
     OR (TABLE_NAME='jewellery_items'    AND COLUMN_NAME IN ('wastageGrams')))
 ORDER BY TABLE_NAME, COLUMN_NAME;
