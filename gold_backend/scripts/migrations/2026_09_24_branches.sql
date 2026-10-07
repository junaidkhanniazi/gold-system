-- ============================================================================
-- Multi-branch (per-branch data isolation, plan-gated max branches)
-- Safe to run once on an existing Assan Jewel DB that already has schema.sql.
-- ============================================================================

SET NAMES utf8mb4;

-- ---------- Plans: branch entitlement ----------
ALTER TABLE plans
  ADD COLUMN IF NOT EXISTS hasMultiBranch TINYINT(1) NOT NULL DEFAULT 0
    COMMENT '1 = owner may create more than the default branch' AFTER hasMobileApp,
  ADD COLUMN IF NOT EXISTS maxBranches INT NOT NULL DEFAULT 1
    COMMENT 'Hard cap on branches for this plan (min 1)' AFTER hasMultiBranch;

-- MariaDB <10.6 may not support IF NOT EXISTS on ADD COLUMN — fallback below
-- is handled by the Node runner / manual ignore of duplicate-column errors.

UPDATE plans SET hasMultiBranch=0, maxBranches=1 WHERE name='Basic';
UPDATE plans SET hasMultiBranch=1, maxBranches=3 WHERE name='Pro';
UPDATE plans SET hasMultiBranch=1, maxBranches=10 WHERE name='Enterprise';

-- ---------- Branches table ----------
CREATE TABLE IF NOT EXISTS branches (
  id         INT NOT NULL AUTO_INCREMENT,
  uuid       CHAR(36) NULL,
  ownerId    INT NOT NULL,
  userId     INT NOT NULL,
  name       VARCHAR(191) NOT NULL,
  phone      VARCHAR(40) NULL,
  address    VARCHAR(512) NULL,
  code       VARCHAR(40) NULL,
  isDefault  TINYINT(1) NOT NULL DEFAULT 0,
  isDeleted  TINYINT(1) NOT NULL DEFAULT 0,
  deletedAt  DATETIME NULL,
  createdOn  DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updatedAt  DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_branches_owner_uuid (ownerId, uuid),
  KEY idx_branches_owner_updated (ownerId, updatedAt),
  KEY idx_branches_owner_default (ownerId, isDefault),
  CONSTRAINT fk_branches_owner FOREIGN KEY (ownerId) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------- Staff home branch ----------
ALTER TABLE users
  ADD COLUMN homeBranchId INT NULL AFTER trialEndsAt;

-- ---------- Seed one default branch per owner ----------
INSERT INTO branches (uuid, ownerId, userId, name, phone, address, code, isDefault)
SELECT
  UUID(),
  u.id,
  u.id,
  COALESCE(NULLIF(TRIM(s.shopName), ''), CONCAT(u.name, ' — Main')),
  s.shopPhone,
  s.shopAddress,
  'MAIN',
  1
FROM users u
LEFT JOIN settings s ON s.ownerId = u.id AND s.isDeleted = 0
WHERE u.role = 'owner' AND u.parentId IS NULL
  AND NOT EXISTS (
    SELECT 1 FROM branches b WHERE b.ownerId = u.id AND b.isDeleted = 0
  );

-- Point owners at their default branch as home (optional convenience)
UPDATE users u
INNER JOIN branches b ON b.ownerId = u.id AND b.isDefault = 1 AND b.isDeleted = 0
SET u.homeBranchId = b.id
WHERE u.role = 'owner' AND u.parentId IS NULL AND u.homeBranchId IS NULL;

-- ---------- Helper procedure style: add branchId to a table ----------
-- Run per table: add nullable → backfill → NOT NULL → index/FK

-- settings: was UNIQUE(ownerId); becomes UNIQUE(ownerId, branchId)
ALTER TABLE settings ADD COLUMN branchId INT NULL AFTER ownerId;
UPDATE settings s
INNER JOIN branches b ON b.ownerId = s.ownerId AND b.isDefault = 1 AND b.isDeleted = 0
SET s.branchId = b.id
WHERE s.branchId IS NULL;
ALTER TABLE settings MODIFY branchId INT NOT NULL;
-- Drop old unique if present, add composite
ALTER TABLE settings DROP INDEX uq_settings_owner;
ALTER TABLE settings ADD UNIQUE KEY uq_settings_owner_branch (ownerId, branchId);
ALTER TABLE settings ADD KEY idx_settings_branch (branchId);
ALTER TABLE settings ADD CONSTRAINT fk_settings_branch FOREIGN KEY (branchId) REFERENCES branches(id) ON DELETE RESTRICT;

-- Domain tables (same pattern)
ALTER TABLE categories ADD COLUMN branchId INT NULL AFTER ownerId;
ALTER TABLE customers ADD COLUMN branchId INT NULL AFTER ownerId;
ALTER TABLE customer_ledger_entries ADD COLUMN branchId INT NULL AFTER ownerId;
ALTER TABLE suppliers ADD COLUMN branchId INT NULL AFTER ownerId;
ALTER TABLE karigars ADD COLUMN branchId INT NULL AFTER ownerId;
ALTER TABLE gold_rates ADD COLUMN branchId INT NULL AFTER ownerId;
ALTER TABLE jewellery_items ADD COLUMN branchId INT NULL AFTER ownerId;
ALTER TABLE jewellery_images ADD COLUMN branchId INT NULL AFTER ownerId;
ALTER TABLE sales ADD COLUMN branchId INT NULL AFTER ownerId;
ALTER TABLE sale_items ADD COLUMN branchId INT NULL AFTER ownerId;
ALTER TABLE payments ADD COLUMN branchId INT NULL AFTER ownerId;
ALTER TABLE old_gold_purchases ADD COLUMN branchId INT NULL AFTER ownerId;
ALTER TABLE exchanges ADD COLUMN branchId INT NULL AFTER ownerId;
ALTER TABLE repairs ADD COLUMN branchId INT NULL AFTER ownerId;
ALTER TABLE custom_orders ADD COLUMN branchId INT NULL AFTER ownerId;
ALTER TABLE karigar_work ADD COLUMN branchId INT NULL AFTER ownerId;
ALTER TABLE expenses ADD COLUMN branchId INT NULL AFTER ownerId;
ALTER TABLE installment_plans ADD COLUMN branchId INT NULL AFTER ownerId;
ALTER TABLE installment_payments ADD COLUMN branchId INT NULL AFTER ownerId;
ALTER TABLE inventory_logs ADD COLUMN branchId INT NULL AFTER ownerId;

UPDATE categories t INNER JOIN branches b ON b.ownerId=t.ownerId AND b.isDefault=1 AND b.isDeleted=0 SET t.branchId=b.id WHERE t.branchId IS NULL;
UPDATE customers t INNER JOIN branches b ON b.ownerId=t.ownerId AND b.isDefault=1 AND b.isDeleted=0 SET t.branchId=b.id WHERE t.branchId IS NULL;
UPDATE customer_ledger_entries t INNER JOIN branches b ON b.ownerId=t.ownerId AND b.isDefault=1 AND b.isDeleted=0 SET t.branchId=b.id WHERE t.branchId IS NULL;
UPDATE suppliers t INNER JOIN branches b ON b.ownerId=t.ownerId AND b.isDefault=1 AND b.isDeleted=0 SET t.branchId=b.id WHERE t.branchId IS NULL;
UPDATE karigars t INNER JOIN branches b ON b.ownerId=t.ownerId AND b.isDefault=1 AND b.isDeleted=0 SET t.branchId=b.id WHERE t.branchId IS NULL;
UPDATE gold_rates t INNER JOIN branches b ON b.ownerId=t.ownerId AND b.isDefault=1 AND b.isDeleted=0 SET t.branchId=b.id WHERE t.branchId IS NULL;
UPDATE jewellery_items t INNER JOIN branches b ON b.ownerId=t.ownerId AND b.isDefault=1 AND b.isDeleted=0 SET t.branchId=b.id WHERE t.branchId IS NULL;
UPDATE jewellery_images t INNER JOIN branches b ON b.ownerId=t.ownerId AND b.isDefault=1 AND b.isDeleted=0 SET t.branchId=b.id WHERE t.branchId IS NULL;
UPDATE sales t INNER JOIN branches b ON b.ownerId=t.ownerId AND b.isDefault=1 AND b.isDeleted=0 SET t.branchId=b.id WHERE t.branchId IS NULL;
UPDATE sale_items t INNER JOIN branches b ON b.ownerId=t.ownerId AND b.isDefault=1 AND b.isDeleted=0 SET t.branchId=b.id WHERE t.branchId IS NULL;
UPDATE payments t INNER JOIN branches b ON b.ownerId=t.ownerId AND b.isDefault=1 AND b.isDeleted=0 SET t.branchId=b.id WHERE t.branchId IS NULL;
UPDATE old_gold_purchases t INNER JOIN branches b ON b.ownerId=t.ownerId AND b.isDefault=1 AND b.isDeleted=0 SET t.branchId=b.id WHERE t.branchId IS NULL;
UPDATE exchanges t INNER JOIN branches b ON b.ownerId=t.ownerId AND b.isDefault=1 AND b.isDeleted=0 SET t.branchId=b.id WHERE t.branchId IS NULL;
UPDATE repairs t INNER JOIN branches b ON b.ownerId=t.ownerId AND b.isDefault=1 AND b.isDeleted=0 SET t.branchId=b.id WHERE t.branchId IS NULL;
UPDATE custom_orders t INNER JOIN branches b ON b.ownerId=t.ownerId AND b.isDefault=1 AND b.isDeleted=0 SET t.branchId=b.id WHERE t.branchId IS NULL;
UPDATE karigar_work t INNER JOIN branches b ON b.ownerId=t.ownerId AND b.isDefault=1 AND b.isDeleted=0 SET t.branchId=b.id WHERE t.branchId IS NULL;
UPDATE expenses t INNER JOIN branches b ON b.ownerId=t.ownerId AND b.isDefault=1 AND b.isDeleted=0 SET t.branchId=b.id WHERE t.branchId IS NULL;
UPDATE installment_plans t INNER JOIN branches b ON b.ownerId=t.ownerId AND b.isDefault=1 AND b.isDeleted=0 SET t.branchId=b.id WHERE t.branchId IS NULL;
UPDATE installment_payments t INNER JOIN branches b ON b.ownerId=t.ownerId AND b.isDefault=1 AND b.isDeleted=0 SET t.branchId=b.id WHERE t.branchId IS NULL;
UPDATE inventory_logs t INNER JOIN branches b ON b.ownerId=t.ownerId AND b.isDefault=1 AND b.isDeleted=0 SET t.branchId=b.id WHERE t.branchId IS NULL;

ALTER TABLE categories MODIFY branchId INT NOT NULL;
ALTER TABLE customers MODIFY branchId INT NOT NULL;
ALTER TABLE customer_ledger_entries MODIFY branchId INT NOT NULL;
ALTER TABLE suppliers MODIFY branchId INT NOT NULL;
ALTER TABLE karigars MODIFY branchId INT NOT NULL;
ALTER TABLE gold_rates MODIFY branchId INT NOT NULL;
ALTER TABLE jewellery_items MODIFY branchId INT NOT NULL;
ALTER TABLE jewellery_images MODIFY branchId INT NOT NULL;
ALTER TABLE sales MODIFY branchId INT NOT NULL;
ALTER TABLE sale_items MODIFY branchId INT NOT NULL;
ALTER TABLE payments MODIFY branchId INT NOT NULL;
ALTER TABLE old_gold_purchases MODIFY branchId INT NOT NULL;
ALTER TABLE exchanges MODIFY branchId INT NOT NULL;
ALTER TABLE repairs MODIFY branchId INT NOT NULL;
ALTER TABLE custom_orders MODIFY branchId INT NOT NULL;
ALTER TABLE karigar_work MODIFY branchId INT NOT NULL;
ALTER TABLE expenses MODIFY branchId INT NOT NULL;
ALTER TABLE installment_plans MODIFY branchId INT NOT NULL;
ALTER TABLE installment_payments MODIFY branchId INT NOT NULL;
ALTER TABLE inventory_logs MODIFY branchId INT NOT NULL;

-- Rebuild uniques that must be per-branch
ALTER TABLE jewellery_items DROP INDEX uq_items_owner_barcode;
ALTER TABLE jewellery_items DROP INDEX uq_items_owner_tag;
ALTER TABLE jewellery_items ADD UNIQUE KEY uq_items_owner_branch_barcode (ownerId, branchId, barcode);
ALTER TABLE jewellery_items ADD UNIQUE KEY uq_items_owner_branch_tag (ownerId, branchId, tagNumber);

ALTER TABLE sales DROP INDEX uq_sales_owner_invoice;
ALTER TABLE sales ADD UNIQUE KEY uq_sales_owner_branch_invoice (ownerId, branchId, invoiceNumber);

-- FKs + indexes (RESTRICT so a branch with data cannot be hard-deleted)
ALTER TABLE categories ADD KEY idx_categories_branch (branchId), ADD CONSTRAINT fk_categories_branch FOREIGN KEY (branchId) REFERENCES branches(id) ON DELETE RESTRICT;
ALTER TABLE customers ADD KEY idx_customers_branch (branchId), ADD CONSTRAINT fk_customers_branch FOREIGN KEY (branchId) REFERENCES branches(id) ON DELETE RESTRICT;
ALTER TABLE customer_ledger_entries ADD KEY idx_cle_branch (branchId), ADD CONSTRAINT fk_cle_branch FOREIGN KEY (branchId) REFERENCES branches(id) ON DELETE RESTRICT;
ALTER TABLE suppliers ADD KEY idx_suppliers_branch (branchId), ADD CONSTRAINT fk_suppliers_branch FOREIGN KEY (branchId) REFERENCES branches(id) ON DELETE RESTRICT;
ALTER TABLE karigars ADD KEY idx_karigars_branch (branchId), ADD CONSTRAINT fk_karigars_branch FOREIGN KEY (branchId) REFERENCES branches(id) ON DELETE RESTRICT;
ALTER TABLE gold_rates ADD KEY idx_gold_rates_branch (branchId), ADD CONSTRAINT fk_gold_rates_branch FOREIGN KEY (branchId) REFERENCES branches(id) ON DELETE RESTRICT;
ALTER TABLE jewellery_items ADD KEY idx_items_branch (branchId), ADD CONSTRAINT fk_items_branch FOREIGN KEY (branchId) REFERENCES branches(id) ON DELETE RESTRICT;
ALTER TABLE jewellery_images ADD KEY idx_images_branch (branchId), ADD CONSTRAINT fk_images_branch FOREIGN KEY (branchId) REFERENCES branches(id) ON DELETE RESTRICT;
ALTER TABLE sales ADD KEY idx_sales_branch (branchId), ADD CONSTRAINT fk_sales_branch FOREIGN KEY (branchId) REFERENCES branches(id) ON DELETE RESTRICT;
ALTER TABLE sale_items ADD KEY idx_sale_items_branch (branchId), ADD CONSTRAINT fk_sale_items_branch FOREIGN KEY (branchId) REFERENCES branches(id) ON DELETE RESTRICT;
ALTER TABLE payments ADD KEY idx_payments_branch (branchId), ADD CONSTRAINT fk_payments_branch FOREIGN KEY (branchId) REFERENCES branches(id) ON DELETE RESTRICT;
ALTER TABLE old_gold_purchases ADD KEY idx_old_gold_branch (branchId), ADD CONSTRAINT fk_old_gold_branch FOREIGN KEY (branchId) REFERENCES branches(id) ON DELETE RESTRICT;
ALTER TABLE exchanges ADD KEY idx_exchanges_branch (branchId), ADD CONSTRAINT fk_exchanges_branch FOREIGN KEY (branchId) REFERENCES branches(id) ON DELETE RESTRICT;
ALTER TABLE repairs ADD KEY idx_repairs_branch (branchId), ADD CONSTRAINT fk_repairs_branch FOREIGN KEY (branchId) REFERENCES branches(id) ON DELETE RESTRICT;
ALTER TABLE custom_orders ADD KEY idx_custom_orders_branch (branchId), ADD CONSTRAINT fk_custom_orders_branch FOREIGN KEY (branchId) REFERENCES branches(id) ON DELETE RESTRICT;
ALTER TABLE karigar_work ADD KEY idx_karigar_work_branch (branchId), ADD CONSTRAINT fk_karigar_work_branch FOREIGN KEY (branchId) REFERENCES branches(id) ON DELETE RESTRICT;
ALTER TABLE expenses ADD KEY idx_expenses_branch (branchId), ADD CONSTRAINT fk_expenses_branch FOREIGN KEY (branchId) REFERENCES branches(id) ON DELETE RESTRICT;
ALTER TABLE installment_plans ADD KEY idx_inst_plans_branch (branchId), ADD CONSTRAINT fk_inst_plans_branch FOREIGN KEY (branchId) REFERENCES branches(id) ON DELETE RESTRICT;
ALTER TABLE installment_payments ADD KEY idx_inst_pay_branch (branchId), ADD CONSTRAINT fk_inst_pay_branch FOREIGN KEY (branchId) REFERENCES branches(id) ON DELETE RESTRICT;
ALTER TABLE inventory_logs ADD KEY idx_inv_logs_branch (branchId), ADD CONSTRAINT fk_inv_logs_branch FOREIGN KEY (branchId) REFERENCES branches(id) ON DELETE RESTRICT;

ALTER TABLE users ADD CONSTRAINT fk_users_home_branch FOREIGN KEY (homeBranchId) REFERENCES branches(id) ON DELETE SET NULL;
