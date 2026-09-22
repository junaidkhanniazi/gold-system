-- Old gold payout settlement (paid / partial / unpaid), mirrors sales.
-- Run once on existing production DBs. Fresh installs use schema.sql.
-- If a column already exists, skip that ALTER and continue.

ALTER TABLE old_gold_purchases
  ADD COLUMN amountPaid DECIMAL(14,2) NOT NULL DEFAULT 0 AFTER totalPaid;

ALTER TABLE old_gold_purchases
  ADD COLUMN remainingAmount DECIMAL(14,2) NOT NULL DEFAULT 0 AFTER amountPaid;

ALTER TABLE old_gold_purchases
  ADD COLUMN paymentStatus VARCHAR(32) NULL AFTER remainingAmount;

UPDATE old_gold_purchases
SET remainingAmount = COALESCE(totalPaid, 0) - COALESCE(amountPaid, 0),
    paymentStatus = CASE
      WHEN COALESCE(totalPaid, 0) <= 0 THEN 'paid'
      WHEN COALESCE(amountPaid, 0) <= 0 THEN 'unpaid'
      WHEN COALESCE(amountPaid, 0) >= COALESCE(totalPaid, 0) THEN 'paid'
      ELSE 'partial'
    END
WHERE paymentStatus IS NULL OR remainingAmount IS NULL;
