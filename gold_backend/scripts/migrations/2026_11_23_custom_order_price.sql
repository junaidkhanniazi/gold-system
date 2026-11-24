-- Custom orders: agreed price + discount (DSK-03). Run once on the live DB.
ALTER TABLE custom_orders
  ADD COLUMN totalPrice DECIMAL(14,2) NOT NULL DEFAULT 0 AFTER advancePayment,
  ADD COLUMN discount   DECIMAL(14,2) NOT NULL DEFAULT 0 AFTER totalPrice;
