const pool = require("../models/db");
const { newUuid, badRequest, str, money } = require("../utils/validate");

// Manual prior-khata / adjustment lines. On create/delete we adjust
// customers.creditBalance by (debit − credit) so the Customer List stays
// aligned. creditBalance is NEVER accepted from the client on customers UPDATE.

async function resolveCustomerId(body, ownerId, branchId) {
  if (body.customerUuid) {
    const [rows] = await pool.query(
      `SELECT id FROM customers WHERE uuid=? AND ownerId=? AND branchId=? AND isDeleted=0`,
      [body.customerUuid, ownerId, branchId]
    );
    if (rows.length) return rows[0].id;
  }
  if (body.customerId == null || body.customerId === "") return null;
  const id = Number(body.customerId);
  const [rows] = await pool.query(
    `SELECT id FROM customers WHERE id=? AND ownerId=? AND branchId=? AND isDeleted=0`,
    [id, ownerId, branchId]
  );
  return rows.length ? id : false;
}

exports.getEntries = async (req, res) => {
  try {
    const customerId = req.query.customerId
      ? Number(req.query.customerId)
      : null;
    let rows;
    if (customerId) {
      [rows] = await pool.query(
        `SELECT * FROM customer_ledger_entries
          WHERE ownerId=? AND branchId=? AND customerId=? AND isDeleted=0
          ORDER BY entryDate ASC, id ASC`,
        [req.ownerId, req.branchId, customerId]
      );
    } else {
      [rows] = await pool.query(
        `SELECT * FROM customer_ledger_entries
          WHERE ownerId=? AND branchId=? AND isDeleted=0
          ORDER BY entryDate ASC, id ASC`,
        [req.ownerId, req.branchId]
      );
    }
    res.json({ success: true, entries: rows });
  } catch (error) {
    console.error("Get ledger entries error:", error);
    res.status(500).json({ success: false, message: "Failed to fetch ledger entries" });
  }
};

exports.getEntryById = async (req, res) => {
  try {
    const [rows] = await pool.query(
      `SELECT * FROM customer_ledger_entries WHERE id=? AND ownerId=? AND branchId=? AND isDeleted=0`,
      [req.params.id, req.ownerId, req.branchId]
    );
    if (rows.length === 0) {
      return res.status(404).json({ success: false, message: "Entry not found" });
    }
    res.json({ success: true, entry: rows[0] });
  } catch (error) {
    console.error("Get ledger entry error:", error);
    res.status(500).json({ success: false, message: "Failed to fetch ledger entry" });
  }
};

exports.createEntry = async (req, res) => {
  const conn = await pool.getConnection();
  try {
    const customerId = await resolveCustomerId(req.body, req.ownerId, req.branchId);
    if (customerId === false || customerId == null) {
      return badRequest(res, "Invalid customer");
    }

    const debit = money(req.body.debit);
    const credit = money(req.body.credit);
    if (Number.isNaN(debit) || Number.isNaN(credit)) {
      return badRequest(res, "Debit and credit must be non-negative numbers");
    }
    if (debit <= 0 && credit <= 0) {
      return badRequest(res, "Enter a debit or a credit amount");
    }
    if (debit > 0 && credit > 0) {
      return badRequest(res, "Use either debit or credit, not both");
    }

    const description = str(req.body.description, { max: 512 }) || "Prior khata";
    const entryDate = req.body.entryDate || new Date();
    const uuid = req.body.uuid || newUuid();
    const net = Math.round((debit - credit) * 100) / 100;

    await conn.beginTransaction();

    // Detect whether this uuid already exists so idempotent sync retries
    // do not double-apply the creditBalance delta.
    const [prior] = await conn.query(
      `SELECT id, isDeleted, debit, credit FROM customer_ledger_entries
        WHERE ownerId=? AND branchId=? AND uuid=?`,
      [req.ownerId, req.branchId, uuid]
    );

    await conn.query(
      `INSERT INTO customer_ledger_entries
        (uuid, ownerId, branchId, userId, customerId, entryDate, description, debit, credit)
       VALUES (?,?,?,?,?,?,?,?,?)
       ON DUPLICATE KEY UPDATE customerId=VALUES(customerId), entryDate=VALUES(entryDate),
         description=VALUES(description), debit=VALUES(debit), credit=VALUES(credit),
         isDeleted=0, deletedAt=NULL`,
      [uuid, req.ownerId, req.branchId, req.userId, customerId, entryDate, description, debit, credit]
    );

    const wasActive = prior.length && Number(prior[0].isDeleted) === 0;
    if (!wasActive) {
      await conn.query(
        `UPDATE customers SET creditBalance = creditBalance + ?
          WHERE id=? AND ownerId=? AND branchId=?`,
        [net, customerId, req.ownerId, req.branchId]
      );
    }

    await conn.commit();

    const [rows] = await pool.query(
      `SELECT * FROM customer_ledger_entries WHERE ownerId=? AND branchId=? AND uuid=?`,
      [req.ownerId, req.branchId, uuid]
    );
    res.status(201).json({
      success: true,
      message: "Ledger entry created successfully",
      entry: rows[0],
    });
  } catch (error) {
    await conn.rollback();
    console.error("Create ledger entry error:", error);
    res.status(500).json({ success: false, message: "Failed to create ledger entry" });
  } finally {
    conn.release();
  }
};

exports.deleteEntry = async (req, res) => {
  const conn = await pool.getConnection();
  try {
    await conn.beginTransaction();

    const [rows] = await conn.query(
      `SELECT * FROM customer_ledger_entries
        WHERE id=? AND ownerId=? AND branchId=? AND isDeleted=0 FOR UPDATE`,
      [req.params.id, req.ownerId, req.branchId]
    );
    if (rows.length === 0) {
      await conn.rollback();
      return res.status(404).json({ success: false, message: "Entry not found" });
    }

    const entry = rows[0];
    const net =
      Math.round((Number(entry.debit) - Number(entry.credit)) * 100) / 100;

    await conn.query(
      `UPDATE customer_ledger_entries SET isDeleted=1, deletedAt=NOW()
        WHERE id=? AND ownerId=? AND branchId=?`,
      [req.params.id, req.ownerId, req.branchId]
    );
    await conn.query(
      `UPDATE customers SET creditBalance = creditBalance - ?
        WHERE id=? AND ownerId=? AND branchId=?`,
      [net, entry.customerId, req.ownerId, req.branchId]
    );

    await conn.commit();
    res.json({ success: true, message: "Ledger entry deleted successfully" });
  } catch (error) {
    await conn.rollback();
    console.error("Delete ledger entry error:", error);
    res.status(500).json({ success: false, message: "Failed to delete ledger entry" });
  } finally {
    conn.release();
  }
};
