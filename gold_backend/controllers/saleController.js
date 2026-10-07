const pool = require("../models/db");
const { newUuid, badRequest, str, money, weight, round2, HttpError } = require("../utils/validate");

// All money/stock is computed and enforced SERVER-SIDE (FIN-01..04):
//   • header totals are recomputed from the line items (client values ignored)
//   • stock is decremented atomically with an availability guard (no oversell)
//   • the whole sale is one transaction; partial failures roll back
//   • creation is idempotent on (ownerId, uuid) — a retried submit never dupes
//   • customer dues (creditBalance) are maintained here and reversed on delete

exports.getSales = async (req, res) => {
  try {
    const [rows] = await pool.query(
      `SELECT * FROM sales WHERE ownerId=? AND branchId=? AND isDeleted=0 ORDER BY id DESC`,
      [req.ownerId, req.branchId]
    );
    res.json({ success: true, sales: rows });
  } catch (error) {
    console.error("Get sales error:", error);
    res.status(500).json({ success: false, message: "Failed to fetch sales" });
  }
};

exports.getSaleById = async (req, res) => {
  try {
    const [sales] = await pool.query(
      `SELECT * FROM sales WHERE id=? AND ownerId=? AND branchId=? AND isDeleted=0`,
      [req.params.id, req.ownerId, req.branchId]
    );
    if (sales.length === 0) {
      return res.status(404).json({ success: false, message: "Sale not found" });
    }
    const [items] = await pool.query(
      `SELECT * FROM sale_items WHERE saleId=? AND ownerId=? AND branchId=? AND isDeleted=0`,
      [req.params.id, req.ownerId, req.branchId]
    );
    const [payments] = await pool.query(
      `SELECT * FROM payments WHERE saleId=? AND ownerId=? AND branchId=? AND isDeleted=0`,
      [req.params.id, req.ownerId, req.branchId]
    );
    res.json({ success: true, sale: sales[0], items, payments });
  } catch (error) {
    console.error("Get sale details error:", error);
    res.status(500).json({ success: false, message: "Failed to fetch sale" });
  }
};

exports.createSale = async (req, res) => {
  const { ownerId, userId, branchId } = req;
  const invoiceNumber = str(req.body.invoiceNumber, { max: 64 }).trim();
  if (!invoiceNumber) return badRequest(res, "Invoice number is required");
  const uuid = req.body.uuid || newUuid();
  const items = Array.isArray(req.body.items) ? req.body.items : [];
  const payments = Array.isArray(req.body.payments) ? req.body.payments : [];
  if (!items.length) return badRequest(res, "A sale must have at least one item");

  try {
    const result = await pool.withTransaction(async (conn) => {
      // Idempotency: a retried submit with the same uuid returns the existing sale.
      const [ex] = await conn.query(
        `SELECT * FROM sales WHERE ownerId=? AND branchId=? AND uuid=?`,
        [ownerId, branchId, uuid]
      );
      if (ex.length) return { sale: ex[0], status: 200 };

      // Customer (optional) must belong to the tenant+branch.
      let customerId = null;
      if (req.body.customerId != null && req.body.customerId !== "") {
        const [c] = await conn.query(
          `SELECT id FROM customers WHERE id=? AND ownerId=? AND branchId=? AND isDeleted=0`,
          [Number(req.body.customerId), ownerId, branchId]
        );
        if (!c.length) throw new HttpError(400, "Invalid customer");
        customerId = c[0].id;
      }

      // Validate every line, resolve the item (tenant-owned), recompute the total.
      let totalAmount = 0;
      const lines = [];
      for (const it of items) {
        const [im] = await conn.query(
          `SELECT id FROM jewellery_items WHERE id=? AND ownerId=? AND branchId=? AND isDeleted=0`,
          [Number(it.itemId), ownerId, branchId]
        );
        if (!im.length) throw new HttpError(400, "Invalid item in sale");
        const qty = Math.trunc(Number(it.quantity) || 0);
        if (!(qty > 0)) throw new HttpError(400, "Quantity must be a positive integer");
        const price = money(it.price);
        if (Number.isNaN(price)) throw new HttpError(400, "Invalid line price");
        const w = weight(it.weight);
        const mc = money(it.makingCharge);
        const sp = money(it.stonePrice);

        // Metal breakdown (receipt line detail). Derived values are recomputed
        // here rather than trusted, and older clients that send only `weight`
        // still get a sensible net/total instead of zeroes.
        const nw = weight(it.netWeight);
        const wg = weight(it.wastageGrams);
        const rpg = money(it.ratePerGram);
        const netWeight = Number.isNaN(nw) || nw === 0 ? (Number.isNaN(w) ? 0 : w) : nw;
        const wastageGrams = Number.isNaN(wg) ? 0 : wg;
        const ratePerGram = Number.isNaN(rpg) ? 0 : rpg;
        const totalWeight = Math.round((netWeight + wastageGrams) * 1000) / 1000;
        const gv = money(it.goldValue);
        const goldValue =
          ratePerGram > 0
            ? round2(totalWeight * ratePerGram)
            : (Number.isNaN(gv) ? 0 : gv);

        lines.push({
          id: im[0].id, qty, price,
          w: Number.isNaN(w) ? 0 : w,
          mc: Number.isNaN(mc) ? 0 : mc,
          sp: Number.isNaN(sp) ? 0 : sp,
          purity: str(it.purity, { max: 20 }) || null,
          ratePerGram, netWeight, wastageGrams, totalWeight, goldValue,
          uuid: it.uuid || newUuid(),
        });
        // `price` is the per-piece price; the line total is price × quantity.
        totalAmount += price * qty;
      }
      totalAmount = round2(totalAmount);

      const discount = money(req.body.discount);
      const taxAmount = money(req.body.taxAmount);
      if (Number.isNaN(discount) || Number.isNaN(taxAmount)) {
        throw new HttpError(400, "Invalid discount/tax");
      }
      if (discount > totalAmount + 0.01) throw new HttpError(400, "Discount exceeds total");
      const finalAmount = round2(totalAmount - discount + taxAmount);

      // Payments — recompute paid + remaining.
      let paid = 0;
      const pays = [];
      for (const p of payments) {
        const amt = money(p.amount);
        if (Number.isNaN(amt)) throw new HttpError(400, "Invalid payment amount");
        // Skip zero stubs (sale created with a method but nothing paid yet).
        if (amt <= 0) continue;
        pays.push({
          amt,
          method: str(p.method, { max: 32 }) || null,
          date: p.paymentDate || null,
          uuid: p.uuid || newUuid(),
        });
        paid += amt;
      }
      paid = round2(paid);
      if (paid > finalAmount + 0.01) throw new HttpError(400, "Payments exceed sale total");
      const remainingAmount = round2(finalAmount - paid);
      const paymentStatus =
        remainingAmount <= 0.01 ? "Paid" : paid <= 0.01 ? "Pending" : "Partial";
      const paymentMethod = str(req.body.paymentMethod, { max: 32 }) || null;

      // Freeze the day's rate onto the invoice so a reprint months later shows
      // what was actually charged, not today's rate.
      const r24 = money(req.body.goldRate24k);
      const rUsed = money(req.body.goldRateUsed);
      const goldRate24k = Number.isNaN(r24) ? 0 : r24;
      const goldRateUsed = Number.isNaN(rUsed) ? 0 : rUsed;

      // Insert the sale header.
      const [ins] = await conn.query(
        `INSERT INTO sales
          (uuid, ownerId, branchId, userId, invoiceNumber, customerId, totalAmount, discount,
           taxAmount, finalAmount, remainingAmount, paymentStatus, paymentMethod,
           goldRate24k, goldRateUsed)
         VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)`,
        [uuid, ownerId, branchId, userId, invoiceNumber, customerId, totalAmount, discount,
         taxAmount, finalAmount, remainingAmount, paymentStatus, paymentMethod,
         goldRate24k, goldRateUsed]
      );
      const saleId = ins.insertId;

      // Lines: atomic stock guard + line row + server-generated inventory log.
      for (const ln of lines) {
        const [upd] = await conn.query(
          `UPDATE jewellery_items SET quantity = quantity - ?
            WHERE id=? AND ownerId=? AND branchId=? AND quantity >= ?`,
          [ln.qty, ln.id, ownerId, branchId, ln.qty]
        );
        if (upd.affectedRows === 0) throw new HttpError(409, "Insufficient stock for an item");

        await conn.query(
          `INSERT INTO sale_items
            (uuid, ownerId, branchId, userId, saleId, itemId, weight, purity, ratePerGram,
             netWeight, wastageGrams, totalWeight, goldValue,
             makingCharge, stonePrice, price, quantity)
           VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)`,
          [ln.uuid, ownerId, branchId, userId, saleId, ln.id, ln.w, ln.purity, ln.ratePerGram,
           ln.netWeight, ln.wastageGrams, ln.totalWeight, ln.goldValue,
           ln.mc, ln.sp, ln.price, ln.qty]
        );
        await conn.query(
          `INSERT INTO inventory_logs
            (uuid, ownerId, branchId, userId, itemId, action, quantity, weight, referenceId)
           VALUES (?,?,?,?,?, 'SALE', ?, ?, ?)`,
          [newUuid(), ownerId, branchId, userId, ln.id, -ln.qty, ln.w, saleId]
        );
      }

      // Payments.
      for (const p of pays) {
        await conn.query(
          `INSERT INTO payments (uuid, ownerId, branchId, userId, saleId, amount, method, paymentDate)
           VALUES (?,?,?,?,?,?,?,?)`,
          [p.uuid, ownerId, branchId, userId, saleId, p.amt, p.method, p.date]
        );
      }

      // Customer dues.
      if (customerId && remainingAmount > 0) {
        await conn.query(
          `UPDATE customers SET creditBalance = creditBalance + ? WHERE id=? AND ownerId=? AND branchId=?`,
          [remainingAmount, customerId, ownerId, branchId]
        );
      }

      const [saleRow] = await conn.query(`SELECT * FROM sales WHERE id=?`, [saleId]);
      return { sale: saleRow[0], status: 201 };
    });

    return res.status(result.status).json({
      success: true,
      message: "Sale created successfully",
      sale: result.sale,
      saleId: result.sale.id,
    });
  } catch (err) {
    if (err instanceof HttpError) {
      return res.status(err.status).json({ success: false, error: err.message });
    }
    if (err && err.code === "ER_DUP_ENTRY") {
      // Duplicate invoice number → treat as a double-submit; return the existing sale.
      const [exist] = await pool.query(
        `SELECT * FROM sales WHERE ownerId=? AND branchId=? AND invoiceNumber=?`,
        [req.ownerId, req.branchId, invoiceNumber]
      );
      if (exist.length) {
        return res.status(200).json({
          success: true,
          message: "Sale already recorded",
          sale: exist[0],
          saleId: exist[0].id,
        });
      }
      return res.status(409).json({ success: false, error: "Duplicate sale" });
    }
    console.error("Create sale error:", err);
    res.status(500).json({ success: false, message: "Failed to create sale" });
  }
};

exports.deleteSale = async (req, res) => {
  try {
    const out = await pool.withTransaction(async (conn) => {
      const [s] = await conn.query(
        `SELECT * FROM sales WHERE id=? AND ownerId=? AND branchId=? AND isDeleted=0`,
        [req.params.id, req.ownerId, req.branchId]
      );
      if (!s.length) return { notFound: true };
      const sale = s[0];

      // Restore stock + log the reversal.
      const [lineItems] = await conn.query(
        `SELECT * FROM sale_items WHERE saleId=? AND ownerId=? AND branchId=? AND isDeleted=0`,
        [sale.id, req.ownerId, req.branchId]
      );
      for (const it of lineItems) {
        if (it.itemId) {
          await conn.query(
            `UPDATE jewellery_items SET quantity = quantity + ? WHERE id=? AND ownerId=? AND branchId=?`,
            [it.quantity, it.itemId, req.ownerId, req.branchId]
          );
          await conn.query(
            `INSERT INTO inventory_logs
              (uuid, ownerId, branchId, userId, itemId, action, quantity, weight, referenceId)
             VALUES (?,?,?,?,?, 'SALE_REVERSAL', ?, ?, ?)`,
            [newUuid(), req.ownerId, req.branchId, req.userId, it.itemId, it.quantity, it.weight, sale.id]
          );
        }
      }

      // Reverse customer dues that this sale added (FIN-04).
      if (sale.customerId && Number(sale.remainingAmount) > 0) {
        await conn.query(
          `UPDATE customers SET creditBalance = creditBalance - ? WHERE id=? AND ownerId=? AND branchId=?`,
          [sale.remainingAmount, sale.customerId, req.ownerId, req.branchId]
        );
      }

      await conn.query(
        `UPDATE sale_items SET isDeleted=1, deletedAt=NOW() WHERE saleId=? AND ownerId=? AND branchId=?`,
        [sale.id, req.ownerId, req.branchId]
      );
      await conn.query(
        `UPDATE payments SET isDeleted=1, deletedAt=NOW() WHERE saleId=? AND ownerId=? AND branchId=?`,
        [sale.id, req.ownerId, req.branchId]
      );
      await conn.query(
        `UPDATE sales SET isDeleted=1, deletedAt=NOW() WHERE id=? AND ownerId=? AND branchId=?`,
        [sale.id, req.ownerId, req.branchId]
      );
      return { ok: true };
    });

    if (out.notFound) {
      return res.status(404).json({ success: false, message: "Sale not found" });
    }
    res.json({ success: true, message: "Sale deleted successfully" });
  } catch (error) {
    console.error("Delete sale error:", error);
    res.status(500).json({ success: false, message: "Failed to delete sale" });
  }
};
