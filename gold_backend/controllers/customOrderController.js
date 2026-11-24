const pool = require("../models/db");
const { newUuid, badRequest, str, money, weight } = require("../utils/validate");

async function ownedId(table, raw, ownerId, branchId) {
  if (raw == null || raw === "") return null;
  const id = Number(raw);
  const [rows] = await pool.query(
    `SELECT id FROM ${table} WHERE id=? AND ownerId=? AND branchId=? AND isDeleted=0`,
    [id, ownerId, branchId]
  );
  return rows.length ? id : false;
}

exports.getOrders = async (req, res) => {
  try {
    const [rows] = await pool.query(
      `SELECT * FROM custom_orders WHERE ownerId=? AND branchId=? AND isDeleted=0 ORDER BY id DESC`,
      [req.ownerId, req.branchId]
    );
    res.json({ success: true, orders: rows });
  } catch (error) {
    console.error("Get orders error:", error);
    res.status(500).json({ success: false, message: "Failed to fetch orders" });
  }
};

exports.getOrderById = async (req, res) => {
  try {
    const [rows] = await pool.query(
      `SELECT * FROM custom_orders WHERE id=? AND ownerId=? AND branchId=? AND isDeleted=0`,
      [req.params.id, req.ownerId, req.branchId]
    );
    if (rows.length === 0) {
      return res.status(404).json({ success: false, message: "Order not found" });
    }
    res.json({ success: true, order: rows[0] });
  } catch (error) {
    console.error("Get order error:", error);
    res.status(500).json({ success: false, message: "Failed to fetch order" });
  }
};

async function parseOrder(req) {
  const customerId = await ownedId("customers", req.body.customerId, req.ownerId, req.branchId);
  if (customerId === false) return { error: "Invalid customer" };
  const karigarId = await ownedId("karigars", req.body.karigarId, req.ownerId, req.branchId);
  if (karigarId === false) return { error: "Invalid karigar" };
  const estimatedWeight = weight(req.body.estimatedWeight);
  const actualWeight = weight(req.body.actualWeight);
  const advancePayment = money(req.body.advancePayment);
  const totalPrice = money(req.body.totalPrice);
  const discount = money(req.body.discount);
  if ([estimatedWeight, actualWeight, advancePayment, totalPrice, discount].some(Number.isNaN)) {
    return { error: "Weight/payment must be non-negative numbers" };
  }
  return {
    customerId,
    karigarId,
    estimatedWeight,
    actualWeight,
    advancePayment,
    totalPrice,
    discount,
    designDetails: str(req.body.designDetails, { max: 4000 }) || null,
    deliveryDate: req.body.deliveryDate || null,
    status: str(req.body.status, { max: 32 }) || "Pending",
  };
}

exports.createOrder = async (req, res) => {
  try {
    const f = await parseOrder(req);
    if (f.error) return badRequest(res, f.error);
    const uuid = req.body.uuid || newUuid();

    await pool.query(
      `INSERT INTO custom_orders
        (uuid, ownerId, branchId, userId, customerId, designDetails, estimatedWeight, actualWeight,
         advancePayment, totalPrice, discount, deliveryDate, karigarId, status)
       VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?)
       ON DUPLICATE KEY UPDATE customerId=VALUES(customerId), designDetails=VALUES(designDetails),
         estimatedWeight=VALUES(estimatedWeight), actualWeight=VALUES(actualWeight),
         advancePayment=VALUES(advancePayment), totalPrice=VALUES(totalPrice), discount=VALUES(discount), deliveryDate=VALUES(deliveryDate),
         karigarId=VALUES(karigarId), status=VALUES(status), isDeleted=0, deletedAt=NULL`,
      [uuid, req.ownerId, req.branchId, req.userId, f.customerId, f.designDetails, f.estimatedWeight,
       f.actualWeight, f.advancePayment, f.totalPrice, f.discount, f.deliveryDate, f.karigarId, f.status]
    );
    const [rows] = await pool.query(
      `SELECT * FROM custom_orders WHERE ownerId=? AND branchId=? AND uuid=?`,
      [req.ownerId, req.branchId, uuid]
    );
    res.status(201).json({ success: true, message: "Order created successfully", order: rows[0] });
  } catch (error) {
    console.error("Create order error:", error);
    res.status(500).json({ success: false, message: "Failed to create order" });
  }
};

exports.updateOrder = async (req, res) => {
  try {
    const f = await parseOrder(req);
    if (f.error) return badRequest(res, f.error);

    const [result] = await pool.query(
      `UPDATE custom_orders SET customerId=?, designDetails=?, estimatedWeight=?, actualWeight=?,
         advancePayment=?, totalPrice=?, discount=?, deliveryDate=?, karigarId=?, status=?
        WHERE id=? AND ownerId=? AND branchId=? AND isDeleted=0`,
      [f.customerId, f.designDetails, f.estimatedWeight, f.actualWeight, f.advancePayment,
       f.totalPrice, f.discount, f.deliveryDate, f.karigarId, f.status, req.params.id, req.ownerId, req.branchId]
    );
    if (result.affectedRows === 0) {
      return res.status(404).json({ success: false, message: "Order not found" });
    }
    const [rows] = await pool.query(
      `SELECT * FROM custom_orders WHERE id=? AND ownerId=? AND branchId=?`,
      [req.params.id, req.ownerId, req.branchId]
    );
    res.json({ success: true, message: "Order updated successfully", order: rows[0] });
  } catch (error) {
    console.error("Update order error:", error);
    res.status(500).json({ success: false, message: "Failed to update order" });
  }
};

exports.deleteOrder = async (req, res) => {
  try {
    const [result] = await pool.query(
      `UPDATE custom_orders SET isDeleted=1, deletedAt=NOW()
        WHERE id=? AND ownerId=? AND branchId=? AND isDeleted=0`,
      [req.params.id, req.ownerId, req.branchId]
    );
    if (result.affectedRows === 0) {
      return res.status(404).json({ success: false, message: "Order not found" });
    }
    res.json({ success: true, message: "Order deleted successfully" });
  } catch (error) {
    console.error("Delete order error:", error);
    res.status(500).json({ success: false, message: "Failed to delete order" });
  }
};
