-- ===========================================================================
--  Paid branch slots + struck-through pricing.
--
--  SAFE TO RUN ON A LIVE DATABASE:
--    * additive only -- no table is dropped, no column is altered or removed
--    * idempotent -- every statement checks first, so re-running is a no-op
--
--  HOW TO RUN
--    mysql -u <user> -p <database> < 2026_10_07_branch_purchases.sql
-- ===========================================================================

-- ---------------------------------------------------------------------------
-- 1. plans.compareAtPrice -- the struck-through "was" price on the pricing page.
--    NULL means "no discount shown", which is what every existing plan gets.
-- ---------------------------------------------------------------------------
SET @ddl := (SELECT IF(
  EXISTS(SELECT 1 FROM information_schema.COLUMNS
          WHERE TABLE_SCHEMA = DATABASE() AND TABLE_NAME = 'plans'
            AND COLUMN_NAME = 'compareAtPrice'),
  'SELECT "plans.compareAtPrice exists"',
  'ALTER TABLE plans ADD COLUMN compareAtPrice DECIMAL(14,2) NULL AFTER price'));
PREPARE s FROM @ddl; EXECUTE s; DEALLOCATE PREPARE s;

-- ---------------------------------------------------------------------------
-- 2. branch_purchases -- one row per paid branch slot. The owner's first (main)
--    branch is free; every further branch needs an Approved row here.
-- ---------------------------------------------------------------------------
CREATE TABLE IF NOT EXISTS branch_purchases (
  id           INT NOT NULL AUTO_INCREMENT,
  uuid         CHAR(36) NULL,
  ownerId      INT NOT NULL,
  amount       DECIMAL(14,2) NOT NULL DEFAULT 0,
  status       ENUM('Pending','Approved','Rejected') NOT NULL DEFAULT 'Pending',
  branchName   VARCHAR(191) NULL,
  paymentProof VARCHAR(512) NULL,
  note         VARCHAR(512) NULL,
  reviewedBy   INT NULL,
  reviewedAt   DATETIME NULL,
  createdOn    DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updatedAt    DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_branch_purchases_uuid (uuid),
  KEY idx_branch_purchases_owner_status (ownerId, status),
  CONSTRAINT fk_branch_purchases_owner FOREIGN KEY (ownerId) REFERENCES users(id) ON DELETE CASCADE,
  CONSTRAINT fk_branch_purchases_reviewer FOREIGN KEY (reviewedBy) REFERENCES users(id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------------
-- 3. Verification -- compareAtPrice plus the new table should both be listed.
-- ---------------------------------------------------------------------------
SELECT TABLE_NAME, COLUMN_NAME, COLUMN_TYPE
  FROM information_schema.COLUMNS
 WHERE TABLE_SCHEMA = DATABASE()
   AND ((TABLE_NAME = 'plans' AND COLUMN_NAME = 'compareAtPrice')
     OR (TABLE_NAME = 'branch_purchases' AND COLUMN_NAME IN ('id','ownerId','status')))
 ORDER BY TABLE_NAME, COLUMN_NAME;
