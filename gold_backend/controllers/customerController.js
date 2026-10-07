const pool = require("../models/db");
const { newUuid, badRequest, str } = require("../utils/validate");

// Tenant-scoped by ownerId+branchId; soft-deleted rows excluded.
// NOTE (FIN-04): creditBalance is a DERIVED ledger value maintained by the sale
// flow. It is NEVER accepted from the client here — doing so let a customer edit
// silently zero out outstanding dues.

exports.getCustomers = async (req, res) => {
  try {
    const [rows] = await pool.query(
      `SELECT * FROM customers WHERE ownerId=? AND branchId=? AND isDeleted=0 ORDER BY id DESC`,
      [req.ownerId, req.branchId]
    );
    res.json({ success: true, customers: rows });
  } catch (error) {
    console.error("Get customers error:", error);
    res.status(500).json({ success: false, message: "Failed to fetch customers" });
  }
};

exports.getCustomerById = async (req, res) => {
  try {
    const [rows] = await pool.query(
      `SELECT * FROM customers WHERE id=? AND ownerId=? AND branchId=? AND isDeleted=0`,
      [req.params.id, req.ownerId, req.branchId]
    );
    if (rows.length === 0) {
      return res.status(404).json({ success: false, message: "Customer not found" });
    }
    res.json({ success: true, customer: rows[0] });
  } catch (error) {
    console.error("Get customer error:", error);
    res.status(500).json({ success: false, message: "Failed to fetch customer" });
  }
};

exports.createCustomer = async (req, res) => {
  try {
    const name = str(req.body.name, { max: 191 }).trim();
    if (!name) return badRequest(res, "Customer name is required");
    const phone = str(req.body.phone, { max: 64 });
    const address = str(req.body.address, { max: 512 });
    const email = str(req.body.email, { max: 191 });
    const uuid = req.body.uuid || newUuid();

    await pool.query(
      `INSERT INTO customers (uuid, ownerId, branchId, userId, name, phone, address, email)
       VALUES (?,?,?,?,?,?,?,?)
       ON DUPLICATE KEY UPDATE name=VALUES(name), phone=VALUES(phone),
         address=VALUES(address), email=VALUES(email), isDeleted=0, deletedAt=NULL`,
      [uuid, req.ownerId, req.branchId, req.userId, name, phone || null, address || null, email || null]
    );
    const [rows] = await pool.query(
      `SELECT * FROM customers WHERE ownerId=? AND branchId=? AND uuid=?`,
      [req.ownerId, req.branchId, uuid]
    );
    res.status(201).json({
      success: true,
      message: "Customer created successfully",
      customer: rows[0],
    });
  } catch (error) {
    console.error("Create customer error:", error);
    res.status(500).json({ success: false, message: "Failed to create customer" });
  }
};

exports.updateCustomer = async (req, res) => {
  try {
    const name = str(req.body.name, { max: 191 }).trim();
    if (!name) return badRequest(res, "Customer name is required");
    const phone = str(req.body.phone, { max: 64 });
    const address = str(req.body.address, { max: 512 });
    const email = str(req.body.email, { max: 191 });

    const [result] = await pool.query(
      `UPDATE customers SET name=?, phone=?, address=?, email=?
        WHERE id=? AND ownerId=? AND branchId=? AND isDeleted=0`,
      [name, phone || null, address || null, email || null, req.params.id, req.ownerId, req.branchId]
    );
    if (result.affectedRows === 0) {
      return res.status(404).json({ success: false, message: "Customer not found" });
    }
    const [rows] = await pool.query(
      `SELECT * FROM customers WHERE id=? AND ownerId=? AND branchId=?`,
      [req.params.id, req.ownerId, req.branchId]
    );
    res.json({ success: true, message: "Customer updated successfully", customer: rows[0] });
  } catch (error) {
    console.error("Update customer error:", error);
    res.status(500).json({ success: false, message: "Failed to update customer" });
  }
};

exports.deleteCustomer = async (req, res) => {
  try {
    const [result] = await pool.query(
      `UPDATE customers SET isDeleted=1, deletedAt=NOW()
        WHERE id=? AND ownerId=? AND branchId=? AND isDeleted=0`,
      [req.params.id, req.ownerId, req.branchId]
    );
    if (result.affectedRows === 0) {
      return res.status(404).json({ success: false, message: "Customer not found" });
    }
    res.json({ success: true, message: "Customer deleted successfully" });
  } catch (error) {
    console.error("Delete customer error:", error);
    res.status(500).json({ success: false, message: "Failed to delete customer" });
  }
};
