-- ============================================================================
-- Assan Jewel / Gold System â€” Authoritative MySQL/MariaDB schema
-- ----------------------------------------------------------------------------
-- Single source of truth for the backend database (audit finding FIN-05).
-- Clean-slate: run this on an empty database, then `node scripts/seedDatabase.js`.
--
-- Conventions
--   â€¢ Money  : DECIMAL(14,2)   â€¢ Weight : DECIMAL(14,3)
--   â€¢ Every tenant-scoped table carries:
--       uuid       CHAR(36)  â€” client-generated, stable across devices (idempotency)
--       ownerId    INT       â€” the tenant root (users.id of the owner)
--       userId     INT       â€” the actual creator (owner or sub-user; audit)
--       isDeleted/deletedAt  â€” soft-delete tombstones (sync + history safety)
--       createdOn / updatedAt â€” updatedAt drives incremental sync
--     with UNIQUE(ownerId, uuid) for idempotent upserts and an
--     (ownerId, updatedAt) index for the sync cursor.
--   â€¢ FKs: financial parents ON DELETE RESTRICT; pure children CASCADE.
-- ============================================================================

SET FOREIGN_KEY_CHECKS = 0;
SET NAMES utf8mb4;

-- ===================== IDENTITY & BILLING ===================================

CREATE TABLE IF NOT EXISTS users (
  id           INT NOT NULL AUTO_INCREMENT,
  uuid         CHAR(36) NULL,
  parentId     INT NULL,                         -- sub-users point at their owner
  name         VARCHAR(191) NOT NULL,
  username     VARCHAR(120) NOT NULL,
  email        VARCHAR(191) NOT NULL,
  password     VARCHAR(191) NOT NULL,            -- bcrypt hash
  role         ENUM('owner','admin','staff','super-admin') NOT NULL DEFAULT 'owner',
  status       ENUM('active','suspended','inactive') NOT NULL DEFAULT 'active',
  tokenVersion INT NOT NULL DEFAULT 0,           -- bump to revoke all live tokens (AUTH-03)
  mustResetPassword TINYINT(1) NOT NULL DEFAULT 0,
  trialEndsAt  DATETIME NULL,                     -- owner's 3-day free-trial deadline (NULL = no trial)
  homeBranchId INT NULL,                          -- staff locked to this branch; owners usually default branch
  createdOn    DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updatedAt    DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_users_email (email),
  UNIQUE KEY uq_users_username (username),
  KEY idx_users_parent (parentId),
  KEY idx_users_home_branch (homeBranchId),
  CONSTRAINT fk_users_parent FOREIGN KEY (parentId) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS plans (
  id              INT NOT NULL AUTO_INCREMENT,
  name            VARCHAR(120) NOT NULL,
  price           DECIMAL(14,2) NOT NULL DEFAULT 0,
  compareAtPrice  DECIMAL(14,2) NULL,              -- struck-through "was" price on the pricing page
  type            VARCHAR(40) NOT NULL DEFAULT 'monthly',
  durationDays    INT NOT NULL DEFAULT 30,
  hasOnlineBackup TINYINT(1) NOT NULL DEFAULT 0,   -- plan includes cloud sync/backup
  hasMobileApp    TINYINT(1) NOT NULL DEFAULT 0,   -- plan includes the mobile app
  hasMultiBranch  TINYINT(1) NOT NULL DEFAULT 0,   -- plan may create more than 1 branch
  maxBranches     INT NOT NULL DEFAULT 1,            -- hard cap on branches (min 1)
  status          TINYINT(1) NOT NULL DEFAULT 1,   -- 1=active, 0=disabled
  isDefault       TINYINT(1) NOT NULL DEFAULT 0,
  createdOn       DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updatedAt       DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_plans_name (name)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS subscriptions (
  id           INT NOT NULL AUTO_INCREMENT,
  userId       INT NOT NULL,                      -- the OWNER this subscription belongs to
  planId       INT NOT NULL,
  status       ENUM('Active','Pending','Grace','Expired','Rejected','Cancelled') NOT NULL DEFAULT 'Pending',
  startDate    DATE NULL,
  endDate      DATE NULL,
  paymentProof VARCHAR(512) NULL,
  createdAt    DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updatedAt    DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  KEY idx_subscriptions_user_status (userId, status),
  KEY idx_subscriptions_plan (planId),
  CONSTRAINT fk_subscriptions_user FOREIGN KEY (userId) REFERENCES users(id) ON DELETE CASCADE,
  CONSTRAINT fk_subscriptions_plan FOREIGN KEY (planId) REFERENCES plans(id) ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- One paid branch slot. The owner's first (main) branch is free; every further
-- branch needs an approved row here, so entitlement = 1 + approved purchases,
-- still capped by the plan's maxBranches.
CREATE TABLE IF NOT EXISTS branch_purchases (
  id           INT NOT NULL AUTO_INCREMENT,
  uuid         CHAR(36) NULL,
  ownerId      INT NOT NULL,
  amount       DECIMAL(14,2) NOT NULL DEFAULT 0,
  status       ENUM('Pending','Approved','Rejected') NOT NULL DEFAULT 'Pending',
  branchName   VARCHAR(191) NULL,                 -- what the owner intends to call it
  paymentProof VARCHAR(512) NULL,
  note         VARCHAR(512) NULL,                 -- admin's reason on reject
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

-- Branches: each owner has â‰¥1 branch; domain rows are isolated per branchId.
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

-- Now that branches exists, owners may point homeBranchId at it.
ALTER TABLE users
  ADD CONSTRAINT fk_users_home_branch
  FOREIGN KEY (homeBranchId) REFERENCES branches(id) ON DELETE SET NULL;

CREATE TABLE IF NOT EXISTS permissions (
  id        INT NOT NULL AUTO_INCREMENT,
  uuid      CHAR(36) NULL,
  ownerId   INT NOT NULL,
  userId    INT NOT NULL,                         -- the staff/admin user the grant applies to
  module    VARCHAR(60) NOT NULL,
  canCreate TINYINT(1) NOT NULL DEFAULT 0,
  canRead   TINYINT(1) NOT NULL DEFAULT 1,
  canUpdate TINYINT(1) NOT NULL DEFAULT 0,
  canDelete TINYINT(1) NOT NULL DEFAULT 0,
  isDeleted TINYINT(1) NOT NULL DEFAULT 0,
  deletedAt DATETIME NULL,
  createdOn DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updatedAt DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_permissions_user_module (userId, module),
  KEY idx_permissions_owner (ownerId),
  CONSTRAINT fk_permissions_owner FOREIGN KEY (ownerId) REFERENCES users(id) ON DELETE CASCADE,
  CONSTRAINT fk_permissions_user FOREIGN KEY (userId) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ===================== MASTER DATA (per tenant) =============================

CREATE TABLE IF NOT EXISTS categories (
  id          INT NOT NULL AUTO_INCREMENT,
  uuid        CHAR(36) NULL,
  ownerId     INT NOT NULL,
  branchId      INT NOT NULL,
  userId      INT NOT NULL,
  name        VARCHAR(191) NOT NULL,
  description TEXT NULL,
  isDeleted   TINYINT(1) NOT NULL DEFAULT 0,
  deletedAt   DATETIME NULL,
  createdOn   DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updatedAt   DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_categories_owner_uuid (ownerId, uuid),
  KEY idx_categories_owner_updated (ownerId, updatedAt),
  CONSTRAINT fk_categories_owner FOREIGN KEY (ownerId) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS customers (
  id            INT NOT NULL AUTO_INCREMENT,
  uuid          CHAR(36) NULL,
  ownerId       INT NOT NULL,
  branchId      INT NOT NULL,
  userId        INT NOT NULL,
  name          VARCHAR(191) NOT NULL,
  phone         VARCHAR(64) NULL,
  address       VARCHAR(512) NULL,
  email         VARCHAR(191) NULL,
  creditBalance DECIMAL(14,2) NOT NULL DEFAULT 0,   -- derived ledger; never client-set (FIN-04)
  isDeleted     TINYINT(1) NOT NULL DEFAULT 0,
  deletedAt     DATETIME NULL,
  createdOn     DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updatedAt     DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_customers_owner_uuid (ownerId, uuid),
  KEY idx_customers_owner_updated (ownerId, updatedAt),
  CONSTRAINT fk_customers_owner FOREIGN KEY (ownerId) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- Manual prior-khata / adjustment lines for a customer. Debit = customer owes;
-- credit = received / shop owes. creditBalance is adjusted server-side on
-- create/delete (never accepted from the client on customers UPDATE).
CREATE TABLE IF NOT EXISTS customer_ledger_entries (
  id          INT NOT NULL AUTO_INCREMENT,
  uuid        CHAR(36) NULL,
  ownerId     INT NOT NULL,
  branchId      INT NOT NULL,
  userId      INT NOT NULL,
  customerId  INT NOT NULL,
  entryDate   DATETIME NULL,
  description VARCHAR(512) NULL,
  debit       DECIMAL(14,2) NOT NULL DEFAULT 0,
  credit      DECIMAL(14,2) NOT NULL DEFAULT 0,
  isDeleted   TINYINT(1) NOT NULL DEFAULT 0,
  deletedAt   DATETIME NULL,
  createdOn   DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updatedAt   DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_customer_ledger_entries_owner_uuid (ownerId, uuid),
  KEY idx_customer_ledger_entries_owner_updated (ownerId, updatedAt),
  KEY idx_customer_ledger_entries_customer (customerId),
  CONSTRAINT fk_customer_ledger_entries_owner FOREIGN KEY (ownerId) REFERENCES users(id) ON DELETE CASCADE,
  CONSTRAINT fk_customer_ledger_entries_customer FOREIGN KEY (customerId) REFERENCES customers(id) ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS suppliers (
  id        INT NOT NULL AUTO_INCREMENT,
  uuid      CHAR(36) NULL,
  ownerId   INT NOT NULL,
  branchId      INT NOT NULL,
  userId    INT NOT NULL,
  name      VARCHAR(191) NOT NULL,
  phone     VARCHAR(64) NULL,
  address   VARCHAR(512) NULL,
  isDeleted TINYINT(1) NOT NULL DEFAULT 0,
  deletedAt DATETIME NULL,
  createdOn DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updatedAt DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_suppliers_owner_uuid (ownerId, uuid),
  KEY idx_suppliers_owner_updated (ownerId, updatedAt),
  CONSTRAINT fk_suppliers_owner FOREIGN KEY (ownerId) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS karigars (
  id        INT NOT NULL AUTO_INCREMENT,
  uuid      CHAR(36) NULL,
  ownerId   INT NOT NULL,
  branchId      INT NOT NULL,
  userId    INT NOT NULL,
  name      VARCHAR(191) NOT NULL,
  phone     VARCHAR(64) NULL,
  address   VARCHAR(512) NULL,
  isDeleted TINYINT(1) NOT NULL DEFAULT 0,
  deletedAt DATETIME NULL,
  createdOn DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updatedAt DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_karigars_owner_uuid (ownerId, uuid),
  KEY idx_karigars_owner_updated (ownerId, updatedAt),
  CONSTRAINT fk_karigars_owner FOREIGN KEY (ownerId) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS gold_rates (
  id         INT NOT NULL AUTO_INCREMENT,
  uuid       CHAR(36) NULL,
  ownerId    INT NOT NULL,
  branchId      INT NOT NULL,
  userId     INT NOT NULL,
  rate24k    DECIMAL(14,2) NOT NULL DEFAULT 0,
  rate22k    DECIMAL(14,2) NOT NULL DEFAULT 0,
  rate21k    DECIMAL(14,2) NOT NULL DEFAULT 0,
  silverRate DECIMAL(14,2) NOT NULL DEFAULT 0,
  buyRate    DECIMAL(14,2) NULL,
  sellRate   DECIMAL(14,2) NULL,
  isDeleted  TINYINT(1) NOT NULL DEFAULT 0,
  deletedAt  DATETIME NULL,
  createdOn  DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updatedAt  DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_gold_rates_owner_uuid (ownerId, uuid),
  KEY idx_gold_rates_owner_updated (ownerId, updatedAt),
  CONSTRAINT fk_gold_rates_owner FOREIGN KEY (ownerId) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS jewellery_items (
  id              INT NOT NULL AUTO_INCREMENT,
  uuid            CHAR(36) NULL,
  ownerId         INT NOT NULL,
  branchId      INT NOT NULL,
  userId          INT NOT NULL,
  name            VARCHAR(191) NOT NULL,
  categoryId      INT NULL,
  metalType       VARCHAR(40) NULL,
  purity          VARCHAR(20) NULL,
  grossWeight     DECIMAL(14,3) NOT NULL DEFAULT 0,
  stoneWeight     DECIMAL(14,3) NOT NULL DEFAULT 0,
  netWeight       DECIMAL(14,3) NOT NULL DEFAULT 0,
  wastageGrams    DECIMAL(14,3) NOT NULL DEFAULT 0,   -- polish / wastage charged as metal
  makingChargeType VARCHAR(20) NULL,
  makingCharge    DECIMAL(14,2) NOT NULL DEFAULT 0,
  stonePrice      DECIMAL(14,2) NOT NULL DEFAULT 0,
  purchasePrice   DECIMAL(14,2) NOT NULL DEFAULT 0,
  salePrice       DECIMAL(14,2) NOT NULL DEFAULT 0,
  barcode         VARCHAR(128) NULL,
  tagNumber       VARCHAR(128) NULL,
  quantity        INT NOT NULL DEFAULT 0,         -- server-authoritative stock (FIN-02/SYNC-07)
  isDeleted       TINYINT(1) NOT NULL DEFAULT 0,
  deletedAt       DATETIME NULL,
  createdOn       DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updatedAt       DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_items_owner_uuid (ownerId, uuid),
  UNIQUE KEY uq_items_owner_branch_barcode (ownerId, branchId, barcode),
  UNIQUE KEY uq_items_owner_branch_tag (ownerId, branchId, tagNumber),
  KEY idx_items_owner_updated (ownerId, updatedAt),
  KEY idx_items_owner_category (ownerId, categoryId),
  CONSTRAINT fk_items_owner FOREIGN KEY (ownerId) REFERENCES users(id) ON DELETE CASCADE,
  CONSTRAINT fk_items_category FOREIGN KEY (categoryId) REFERENCES categories(id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS jewellery_images (
  id        INT NOT NULL AUTO_INCREMENT,
  uuid      CHAR(36) NULL,
  ownerId   INT NOT NULL,
  branchId      INT NOT NULL,
  userId    INT NOT NULL,
  itemId    INT NOT NULL,
  imagePath VARCHAR(512) NOT NULL,
  isDeleted TINYINT(1) NOT NULL DEFAULT 0,
  deletedAt DATETIME NULL,
  createdOn DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updatedAt DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_images_owner_uuid (ownerId, uuid),
  KEY idx_images_owner_updated (ownerId, updatedAt),
  KEY idx_images_item (itemId),
  CONSTRAINT fk_images_owner FOREIGN KEY (ownerId) REFERENCES users(id) ON DELETE CASCADE,
  CONSTRAINT fk_images_item FOREIGN KEY (itemId) REFERENCES jewellery_items(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ===================== SALES & PAYMENTS ====================================

CREATE TABLE IF NOT EXISTS sales (
  id              INT NOT NULL AUTO_INCREMENT,
  uuid            CHAR(36) NULL,
  ownerId         INT NOT NULL,
  branchId      INT NOT NULL,
  userId          INT NOT NULL,
  invoiceNumber   VARCHAR(64) NOT NULL,
  customerId      INT NULL,
  totalAmount     DECIMAL(14,2) NOT NULL DEFAULT 0,   -- server-recomputed (FIN-01)
  discount        DECIMAL(14,2) NOT NULL DEFAULT 0,
  taxAmount       DECIMAL(14,2) NOT NULL DEFAULT 0,
  finalAmount     DECIMAL(14,2) NOT NULL DEFAULT 0,
  remainingAmount DECIMAL(14,2) NOT NULL DEFAULT 0,
  paymentStatus   VARCHAR(32) NOT NULL DEFAULT 'Pending',
  paymentMethod   VARCHAR(32) NULL,
  goldRate24k     DECIMAL(14,2) NOT NULL DEFAULT 0,   -- 24K rate of the day, frozen on the invoice
  goldRateUsed    DECIMAL(14,2) NOT NULL DEFAULT 0,   -- rate actually applied (per the sale's purity)
  isDeleted       TINYINT(1) NOT NULL DEFAULT 0,
  deletedAt       DATETIME NULL,
  createdOn       DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updatedAt       DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_sales_owner_uuid (ownerId, uuid),
  UNIQUE KEY uq_sales_owner_branch_invoice (ownerId, branchId, invoiceNumber),   -- duplicate-invoice guard (FIN-03)
  KEY idx_sales_owner_updated (ownerId, updatedAt),
  KEY idx_sales_customer (customerId),
  CONSTRAINT fk_sales_owner FOREIGN KEY (ownerId) REFERENCES users(id) ON DELETE CASCADE,
  CONSTRAINT fk_sales_customer FOREIGN KEY (customerId) REFERENCES customers(id) ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS sale_items (
  id           INT NOT NULL AUTO_INCREMENT,
  uuid         CHAR(36) NULL,
  ownerId      INT NOT NULL,
  branchId      INT NOT NULL,
  userId       INT NOT NULL,
  saleId       INT NOT NULL,
  itemId       INT NULL,
  weight       DECIMAL(14,3) NOT NULL DEFAULT 0,      -- legacy total weight (kept for old rows)
  purity       VARCHAR(20) NULL,                      -- karat the line was priced at
  ratePerGram  DECIMAL(14,2) NOT NULL DEFAULT 0,
  netWeight    DECIMAL(14,3) NOT NULL DEFAULT 0,
  wastageGrams DECIMAL(14,3) NOT NULL DEFAULT 0,
  totalWeight  DECIMAL(14,3) NOT NULL DEFAULT 0,      -- netWeight + wastageGrams
  goldValue    DECIMAL(14,2) NOT NULL DEFAULT 0,      -- totalWeight x ratePerGram
  makingCharge DECIMAL(14,2) NOT NULL DEFAULT 0,
  stonePrice   DECIMAL(14,2) NOT NULL DEFAULT 0,
  price        DECIMAL(14,2) NOT NULL DEFAULT 0,
  quantity     INT NOT NULL DEFAULT 1,
  isDeleted    TINYINT(1) NOT NULL DEFAULT 0,
  deletedAt    DATETIME NULL,
  createdOn    DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updatedAt    DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_sale_items_owner_uuid (ownerId, uuid),
  KEY idx_sale_items_sale (saleId),
  KEY idx_sale_items_owner_updated (ownerId, updatedAt),
  CONSTRAINT fk_sale_items_owner FOREIGN KEY (ownerId) REFERENCES users(id) ON DELETE CASCADE,
  CONSTRAINT fk_sale_items_sale FOREIGN KEY (saleId) REFERENCES sales(id) ON DELETE CASCADE,
  CONSTRAINT fk_sale_items_item FOREIGN KEY (itemId) REFERENCES jewellery_items(id) ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS payments (
  id          INT NOT NULL AUTO_INCREMENT,
  uuid        CHAR(36) NULL,
  ownerId     INT NOT NULL,
  branchId      INT NOT NULL,
  userId      INT NOT NULL,
  saleId      INT NOT NULL,
  amount      DECIMAL(14,2) NOT NULL DEFAULT 0,
  method      VARCHAR(32) NULL,
  paymentDate DATETIME NULL,
  isDeleted   TINYINT(1) NOT NULL DEFAULT 0,
  deletedAt   DATETIME NULL,
  createdOn   DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updatedAt   DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_payments_owner_uuid (ownerId, uuid),
  KEY idx_payments_sale (saleId),
  KEY idx_payments_owner_updated (ownerId, updatedAt),
  CONSTRAINT fk_payments_owner FOREIGN KEY (ownerId) REFERENCES users(id) ON DELETE CASCADE,
  CONSTRAINT fk_payments_sale FOREIGN KEY (saleId) REFERENCES sales(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ===================== SPECIALISED TRANSACTIONS ============================

CREATE TABLE IF NOT EXISTS old_gold_purchases (
  id               INT NOT NULL AUTO_INCREMENT,
  uuid             CHAR(36) NULL,
  ownerId          INT NOT NULL,
  branchId      INT NOT NULL,
  userId           INT NOT NULL,
  customerId       INT NULL,
  grossWeight      DECIMAL(14,3) NOT NULL DEFAULT 0,
  stoneWeight      DECIMAL(14,3) NOT NULL DEFAULT 0,
  netWeight        DECIMAL(14,3) NOT NULL DEFAULT 0,
  deductionPercent DECIMAL(6,3) NOT NULL DEFAULT 0,
  finalWeight      DECIMAL(14,3) NOT NULL DEFAULT 0,
  purity           VARCHAR(20) NULL,                  -- karat the metal was valued at
  weightUnit       VARCHAR(20) NULL,                  -- gram / tola / masha / ratti (entry unit)
  rateUsed         DECIMAL(14,2) NOT NULL DEFAULT 0,
  totalPaid        DECIMAL(14,2) NOT NULL DEFAULT 0,  -- agreed payout due
  amountPaid       DECIMAL(14,2) NOT NULL DEFAULT 0,  -- cash handed to customer
  remainingAmount  DECIMAL(14,2) NOT NULL DEFAULT 0,  -- still owed by shop
  paymentStatus    VARCHAR(32) NULL,                  -- paid / partial / unpaid
  isDeleted        TINYINT(1) NOT NULL DEFAULT 0,
  deletedAt        DATETIME NULL,
  createdOn        DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updatedAt        DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_old_gold_owner_uuid (ownerId, uuid),
  KEY idx_old_gold_owner_updated (ownerId, updatedAt),
  KEY idx_old_gold_customer (customerId),
  CONSTRAINT fk_old_gold_owner FOREIGN KEY (ownerId) REFERENCES users(id) ON DELETE CASCADE,
  CONSTRAINT fk_old_gold_customer FOREIGN KEY (customerId) REFERENCES customers(id) ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS exchanges (
  id               INT NOT NULL AUTO_INCREMENT,
  uuid             CHAR(36) NULL,
  ownerId          INT NOT NULL,
  branchId      INT NOT NULL,
  userId           INT NOT NULL,
  customerId       INT NULL,
  oldGoldWeight    DECIMAL(14,3) NOT NULL DEFAULT 0,
  oldGoldPurity    VARCHAR(20) NULL,
  oldGoldRate      DECIMAL(14,2) NOT NULL DEFAULT 0,
  oldGoldValue     DECIMAL(14,2) NOT NULL DEFAULT 0,
  newItemPrice     DECIMAL(14,2) NOT NULL DEFAULT 0,
  balanceAmount    DECIMAL(14,2) NOT NULL DEFAULT 0,
  paymentMethod    VARCHAR(32) NULL,
  paymentStatus    VARCHAR(32) NULL,
  notes            TEXT NULL,
  isDeleted        TINYINT(1) NOT NULL DEFAULT 0,
  deletedAt        DATETIME NULL,
  createdOn        DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updatedAt        DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_exchanges_owner_uuid (ownerId, uuid),
  KEY idx_exchanges_owner_updated (ownerId, updatedAt),
  KEY idx_exchanges_customer (customerId),
  CONSTRAINT fk_exchanges_owner FOREIGN KEY (ownerId) REFERENCES users(id) ON DELETE CASCADE,
  CONSTRAINT fk_exchanges_customer FOREIGN KEY (customerId) REFERENCES customers(id) ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS repairs (
  id              INT NOT NULL AUTO_INCREMENT,
  uuid            CHAR(36) NULL,
  ownerId         INT NOT NULL,
  branchId      INT NOT NULL,
  userId          INT NOT NULL,
  customerId      INT NULL,
  itemDescription VARCHAR(512) NULL,
  weight          DECIMAL(14,3) NOT NULL DEFAULT 0,
  problem         TEXT NULL,
  charges         DECIMAL(14,2) NOT NULL DEFAULT 0,
  deliveryDate    DATETIME NULL,
  status          VARCHAR(32) NOT NULL DEFAULT 'Pending',
  isDeleted       TINYINT(1) NOT NULL DEFAULT 0,
  deletedAt       DATETIME NULL,
  createdOn       DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updatedAt       DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_repairs_owner_uuid (ownerId, uuid),
  KEY idx_repairs_owner_updated (ownerId, updatedAt),
  KEY idx_repairs_customer (customerId),
  CONSTRAINT fk_repairs_owner FOREIGN KEY (ownerId) REFERENCES users(id) ON DELETE CASCADE,
  CONSTRAINT fk_repairs_customer FOREIGN KEY (customerId) REFERENCES customers(id) ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS custom_orders (
  id              INT NOT NULL AUTO_INCREMENT,
  uuid            CHAR(36) NULL,
  ownerId         INT NOT NULL,
  branchId      INT NOT NULL,
  userId          INT NOT NULL,
  customerId      INT NULL,
  designDetails   TEXT NULL,
  estimatedWeight DECIMAL(14,3) NOT NULL DEFAULT 0,
  actualWeight    DECIMAL(14,3) NULL,
  advancePayment  DECIMAL(14,2) NOT NULL DEFAULT 0,
  totalPrice      DECIMAL(14,2) NOT NULL DEFAULT 0,
  discount        DECIMAL(14,2) NOT NULL DEFAULT 0,
  deliveryDate    DATETIME NULL,
  karigarId       INT NULL,
  status          VARCHAR(32) NOT NULL DEFAULT 'Pending',
  isDeleted       TINYINT(1) NOT NULL DEFAULT 0,
  deletedAt       DATETIME NULL,
  createdOn       DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updatedAt       DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_custom_orders_owner_uuid (ownerId, uuid),
  KEY idx_custom_orders_owner_updated (ownerId, updatedAt),
  KEY idx_custom_orders_customer (customerId),
  KEY idx_custom_orders_karigar (karigarId),
  CONSTRAINT fk_custom_orders_owner FOREIGN KEY (ownerId) REFERENCES users(id) ON DELETE CASCADE,
  CONSTRAINT fk_custom_orders_customer FOREIGN KEY (customerId) REFERENCES customers(id) ON DELETE RESTRICT,
  CONSTRAINT fk_custom_orders_karigar FOREIGN KEY (karigarId) REFERENCES karigars(id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS karigar_work (
  id           INT NOT NULL AUTO_INCREMENT,
  uuid         CHAR(36) NULL,
  ownerId      INT NOT NULL,
  branchId      INT NOT NULL,
  userId       INT NOT NULL,
  karigarId    INT NOT NULL,
  goldIssued   DECIMAL(14,3) NOT NULL DEFAULT 0,
  goldReturned DECIMAL(14,3) NOT NULL DEFAULT 0,
  loss         DECIMAL(14,3) NOT NULL DEFAULT 0,
  makingCharge DECIMAL(14,2) NOT NULL DEFAULT 0,
  workType     VARCHAR(60) NULL,
  isDeleted    TINYINT(1) NOT NULL DEFAULT 0,
  deletedAt    DATETIME NULL,
  createdOn    DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updatedAt    DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_karigar_work_owner_uuid (ownerId, uuid),
  KEY idx_karigar_work_owner_updated (ownerId, updatedAt),
  KEY idx_karigar_work_karigar (karigarId),
  CONSTRAINT fk_karigar_work_owner FOREIGN KEY (ownerId) REFERENCES users(id) ON DELETE CASCADE,
  CONSTRAINT fk_karigar_work_karigar FOREIGN KEY (karigarId) REFERENCES karigars(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS expenses (
  id          INT NOT NULL AUTO_INCREMENT,
  uuid        CHAR(36) NULL,
  ownerId     INT NOT NULL,
  branchId      INT NOT NULL,
  userId      INT NOT NULL,
  title       VARCHAR(191) NOT NULL,
  amount      DECIMAL(14,2) NOT NULL DEFAULT 0,
  category    VARCHAR(60) NULL,
  expenseDate DATETIME NULL,
  isDeleted   TINYINT(1) NOT NULL DEFAULT 0,
  deletedAt   DATETIME NULL,
  createdOn   DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updatedAt   DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_expenses_owner_uuid (ownerId, uuid),
  KEY idx_expenses_owner_updated (ownerId, updatedAt),
  CONSTRAINT fk_expenses_owner FOREIGN KEY (ownerId) REFERENCES users(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS installment_plans (
  id              INT NOT NULL AUTO_INCREMENT,
  uuid            CHAR(36) NULL,
  ownerId         INT NOT NULL,
  branchId      INT NOT NULL,
  userId          INT NOT NULL,
  customerId      INT NULL,
  totalAmount     DECIMAL(14,2) NOT NULL DEFAULT 0,
  advancePayment  DECIMAL(14,2) NOT NULL DEFAULT 0,
  remainingAmount DECIMAL(14,2) NOT NULL DEFAULT 0,
  months          INT NOT NULL DEFAULT 0,
  startDate       DATE NULL,
  status          VARCHAR(32) NOT NULL DEFAULT 'Active',
  isDeleted       TINYINT(1) NOT NULL DEFAULT 0,
  deletedAt       DATETIME NULL,
  createdOn       DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updatedAt       DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_installment_plans_owner_uuid (ownerId, uuid),
  KEY idx_installment_plans_owner_updated (ownerId, updatedAt),
  KEY idx_installment_plans_customer (customerId),
  CONSTRAINT fk_installment_plans_owner FOREIGN KEY (ownerId) REFERENCES users(id) ON DELETE CASCADE,
  CONSTRAINT fk_installment_plans_customer FOREIGN KEY (customerId) REFERENCES customers(id) ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS installment_payments (
  id          INT NOT NULL AUTO_INCREMENT,
  uuid        CHAR(36) NULL,
  ownerId     INT NOT NULL,
  branchId      INT NOT NULL,
  userId      INT NOT NULL,
  planId      INT NOT NULL,
  amount      DECIMAL(14,2) NOT NULL DEFAULT 0,
  paymentDate DATETIME NULL,
  isDeleted   TINYINT(1) NOT NULL DEFAULT 0,
  deletedAt   DATETIME NULL,
  createdOn   DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updatedAt   DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_installment_payments_owner_uuid (ownerId, uuid),
  KEY idx_installment_payments_plan (planId),
  KEY idx_installment_payments_owner_updated (ownerId, updatedAt),
  CONSTRAINT fk_installment_payments_owner FOREIGN KEY (ownerId) REFERENCES users(id) ON DELETE CASCADE,
  CONSTRAINT fk_installment_payments_plan FOREIGN KEY (planId) REFERENCES installment_plans(id) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS inventory_logs (
  id          INT NOT NULL AUTO_INCREMENT,
  uuid        CHAR(36) NULL,
  ownerId     INT NOT NULL,
  branchId      INT NOT NULL,
  userId      INT NOT NULL,
  itemId      INT NULL,
  action      VARCHAR(32) NOT NULL,
  quantity    INT NOT NULL DEFAULT 0,
  weight      DECIMAL(14,3) NOT NULL DEFAULT 0,
  referenceId INT NULL,
  isDeleted   TINYINT(1) NOT NULL DEFAULT 0,
  deletedAt   DATETIME NULL,
  createdOn   DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updatedAt   DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_inventory_logs_owner_uuid (ownerId, uuid),
  KEY idx_inventory_logs_owner_updated (ownerId, updatedAt),
  KEY idx_inventory_logs_item (itemId),
  CONSTRAINT fk_inventory_logs_owner FOREIGN KEY (ownerId) REFERENCES users(id) ON DELETE CASCADE,
  CONSTRAINT fk_inventory_logs_item FOREIGN KEY (itemId) REFERENCES jewellery_items(id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS settings (
  id            INT NOT NULL AUTO_INCREMENT,
  uuid          CHAR(36) NULL,
  ownerId       INT NOT NULL,
  branchId      INT NOT NULL,
  userId        INT NOT NULL,
  shopName      VARCHAR(191) NULL,
  shopPhone     VARCHAR(40) NULL,
  shopAddress   VARCHAR(512) NULL,
  currency      VARCHAR(10) NULL,
  receiptHeader TEXT NULL,
  receiptFooter TEXT NULL,
  receiptTerms  TEXT NULL,
  taxRate       DECIMAL(6,3) NULL,
  taxLabel      VARCHAR(64) NULL,
  showShopLogo  TINYINT(1) NOT NULL DEFAULT 1,
  shopLogoPath  VARCHAR(512) NULL,
  isDeleted     TINYINT(1) NOT NULL DEFAULT 0,
  deletedAt     DATETIME NULL,
  createdOn     DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updatedAt     DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_settings_owner_branch (ownerId, branchId),
  KEY idx_settings_branch (branchId),
  CONSTRAINT fk_settings_owner FOREIGN KEY (ownerId) REFERENCES users(id) ON DELETE CASCADE,
  CONSTRAINT fk_settings_branch FOREIGN KEY (branchId) REFERENCES branches(id) ON DELETE RESTRICT
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ===================== GLOBAL / ADMIN (not tenant-scoped) ==================

CREATE TABLE IF NOT EXISTS app_releases (
  id           INT NOT NULL AUTO_INCREMENT,
  platform     ENUM('windows','macos','linux') NOT NULL,
  version      VARCHAR(40) NOT NULL,
  fileName     VARCHAR(255) NOT NULL,
  originalName VARCHAR(255) NULL,
  filePath     VARCHAR(512) NOT NULL,
  fileSize     BIGINT NOT NULL DEFAULT 0,
  mimeType     VARCHAR(100) NULL,
  notes        TEXT NULL,
  isMandatory  TINYINT(1) NOT NULL DEFAULT 0,
  published    TINYINT(1) NOT NULL DEFAULT 1,
  releasedBy   INT NULL,
  releasedAt   TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  KEY idx_app_releases_platform_version (platform, version),
  KEY idx_app_releases_pub_date (published, releasedAt),
  CONSTRAINT fk_app_releases_user FOREIGN KEY (releasedBy) REFERENCES users(id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE TABLE IF NOT EXISTS blogs (
  id             INT NOT NULL AUTO_INCREMENT,
  slug           VARCHAR(180) NOT NULL,
  title          VARCHAR(220) NOT NULL,
  excerpt        VARCHAR(320) NULL,
  content        MEDIUMTEXT NULL,
  coverImage     VARCHAR(512) NULL,
  coverImageAlt  VARCHAR(220) NULL,
  seoTitle       VARCHAR(180) NULL,
  seoDescription VARCHAR(320) NULL,
  focusKeyword   VARCHAR(120) NULL,
  tags           VARCHAR(320) NULL,
  authorName     VARCHAR(120) NOT NULL DEFAULT 'GOFTECH Editorial',
  status         ENUM('draft','published') NOT NULL DEFAULT 'draft',
  readingMinutes INT NOT NULL DEFAULT 1,
  viewCount      INT NOT NULL DEFAULT 0,
  publishedAt    TIMESTAMP NULL,
  createdOn      TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updatedOn      TIMESTAMP NULL ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (id),
  UNIQUE KEY uq_blogs_slug (slug),
  KEY idx_blogs_status_publishedAt (status, publishedAt)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

SET FOREIGN_KEY_CHECKS = 1;
