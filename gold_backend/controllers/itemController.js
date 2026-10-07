const pool = require("../models/db");
const { newUuid, badRequest, str, num, money, weight } = require("../utils/validate");

// Tenant-scoped by ownerId+branchId; soft-deleted rows excluded; idempotent on uuid.
// Stock `quantity` is editable here for manual corrections; sale-driven changes
// are owned by the sale transaction (saleController).

exports.getItems = async (req, res) => {
  try {
    const [rows] = await pool.query(
      `SELECT * FROM jewellery_items WHERE ownerId=? AND branchId=? AND isDeleted=0 ORDER BY id DESC`,
      [req.ownerId, req.branchId]
    );
    res.json({ success: true, items: rows });
  } catch (error) {
    console.error("Get items error:", error);
    res.status(500).json({ success: false, message: "Failed to fetch items" });
  }
};

exports.getItemById = async (req, res) => {
  try {
    const [rows] = await pool.query(
      `SELECT * FROM jewellery_items WHERE id=? AND ownerId=? AND branchId=? AND isDeleted=0`,
      [req.params.id, req.ownerId, req.branchId]
    );
    if (rows.length === 0) {
      return res.status(404).json({ success: false, message: "Item not found" });
    }
    res.json({ success: true, item: rows[0] });
  } catch (error) {
    console.error("Get item error:", error);
    res.status(500).json({ success: false, message: "Failed to fetch item" });
  }
};

// Validate + coerce the item field set shared by create/update.
async function parseItemFields(req) {
  const name = str(req.body.name, { max: 191 }).trim();
  if (!name) return { error: "Item name is required" };

  let categoryId =
    req.body.categoryId != null && req.body.categoryId !== ""
      ? Number(req.body.categoryId)
      : null;
  if (categoryId) {
    const [cat] = await pool.query(
      `SELECT id FROM categories WHERE id=? AND ownerId=? AND branchId=? AND isDeleted=0`,
      [categoryId, req.ownerId, req.branchId]
    );
    if (!cat.length) return { error: "Invalid category" };
  }

  const grossWeight = weight(req.body.grossWeight);
  const stoneWeight = weight(req.body.stoneWeight);
  const netWeight = weight(req.body.netWeight);
  const wastageGrams = weight(req.body.wastageGrams);
  const makingCharge = money(req.body.makingCharge);
  const stonePrice = money(req.body.stonePrice);
  const purchasePrice = money(req.body.purchasePrice);
  const salePrice = money(req.body.salePrice);
  const quantity = num(req.body.quantity, { min: 0 });
  if (
    [grossWeight, stoneWeight, netWeight, wastageGrams, makingCharge, stonePrice, purchasePrice, salePrice, quantity].some(
      Number.isNaN
    )
  ) {
    return { error: "Numeric fields must be non-negative numbers" };
  }

  return {
    name,
    categoryId,
    metalType: str(req.body.metalType, { max: 40 }) || null,
    purity: str(req.body.purity, { max: 20 }) || null,
    grossWeight,
    stoneWeight,
    netWeight,
    wastageGrams,
    makingChargeType: str(req.body.makingChargeType, { max: 20 }) || null,
    makingCharge,
    stonePrice,
    purchasePrice,
    salePrice,
    barcode: str(req.body.barcode, { max: 128 }).trim() || null,
    tagNumber: str(req.body.tagNumber, { max: 128 }).trim() || null,
    quantity,
  };
}

exports.createItem = async (req, res) => {
  try {
    const f = await parseItemFields(req);
    if (f.error) return badRequest(res, f.error);
    const uuid = req.body.uuid || newUuid();

    const cols = [f.name, f.categoryId, f.metalType, f.purity, f.grossWeight, f.stoneWeight,
      f.netWeight, f.wastageGrams, f.makingChargeType, f.makingCharge, f.stonePrice,
      f.purchasePrice, f.salePrice, f.barcode, f.tagNumber, f.quantity];

    // uuid is the ONLY idempotency key (safe for sync re-push). A barcode/tag
    // collision with a *different* row must NOT silently overwrite it — the
    // unique key raises ER_DUP_ENTRY → 409 (BUG-01). So we branch on uuid
    // existence instead of a blanket ON DUPLICATE KEY UPDATE.
    const [existing] = await pool.query(
      `SELECT id FROM jewellery_items WHERE ownerId=? AND branchId=? AND uuid=?`,
      [req.ownerId, req.branchId, uuid]
    );
    if (existing.length) {
      await pool.query(
        `UPDATE jewellery_items SET
           name=?, categoryId=?, metalType=?, purity=?, grossWeight=?, stoneWeight=?, netWeight=?,
           wastageGrams=?, makingChargeType=?, makingCharge=?, stonePrice=?, purchasePrice=?,
           salePrice=?, barcode=?, tagNumber=?, quantity=?, isDeleted=0, deletedAt=NULL
         WHERE ownerId=? AND branchId=? AND uuid=?`,
        [...cols, req.ownerId, req.branchId, uuid]
      );
    } else {
      await pool.query(
        `INSERT INTO jewellery_items
          (uuid, ownerId, branchId, userId, name, categoryId, metalType, purity, grossWeight, stoneWeight, netWeight,
           wastageGrams, makingChargeType, makingCharge, stonePrice, purchasePrice, salePrice,
           barcode, tagNumber, quantity)
         VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?)`,
        [uuid, req.ownerId, req.branchId, req.userId, ...cols]
      );
    }
    const [rows] = await pool.query(
      `SELECT * FROM jewellery_items WHERE ownerId=? AND branchId=? AND uuid=?`,
      [req.ownerId, req.branchId, uuid]
    );
    res.status(201).json({ success: true, message: "Item created successfully", item: rows[0] });
  } catch (error) {
    if (error && error.code === "ER_DUP_ENTRY") {
      return res.status(409).json({ success: false, error: "Barcode or tag number already exists" });
    }
    console.error("Create item error:", error);
    res.status(500).json({ success: false, message: "Failed to create item" });
  }
};

exports.updateItem = async (req, res) => {
  try {
    // Partial update: only touch fields actually present in the payload so an
    // omitted field is preserved, never nulled (BUG-02). Column names are a
    // fixed allow-list (no SQL injection).
    const b = req.body;
    const has = (k) => Object.prototype.hasOwnProperty.call(b, k);
    const sets = [];
    const vals = [];

    if (has("name")) {
      const name = str(b.name, { max: 191 }).trim();
      if (!name) return badRequest(res, "Item name is required");
      sets.push("name=?"); vals.push(name);
    }
    if (has("categoryId")) {
      const categoryId = b.categoryId != null && b.categoryId !== "" ? Number(b.categoryId) : null;
      if (categoryId) {
        const [cat] = await pool.query(
          `SELECT id FROM categories WHERE id=? AND ownerId=? AND branchId=? AND isDeleted=0`,
          [categoryId, req.ownerId, req.branchId]
        );
        if (!cat.length) return badRequest(res, "Invalid category");
      }
      sets.push("categoryId=?"); vals.push(categoryId);
    }
    const numFields = {
      grossWeight: weight, stoneWeight: weight, netWeight: weight, wastageGrams: weight,
      makingCharge: money, stonePrice: money, purchasePrice: money, salePrice: money,
      quantity: (v) => num(v, { min: 0 }),
    };
    for (const [k, fn] of Object.entries(numFields)) {
      if (has(k)) {
        const v = fn(b[k]);
        if (Number.isNaN(v)) return badRequest(res, `${k} must be a non-negative number`);
        sets.push(`${k}=?`); vals.push(v);
      }
    }
    const strFields = { metalType: 40, purity: 20, makingChargeType: 20, barcode: 128, tagNumber: 128 };
    for (const [k, max] of Object.entries(strFields)) {
      if (has(k)) { sets.push(`${k}=?`); vals.push(str(b[k], { max }).trim() || null); }
    }
    if (!sets.length) return badRequest(res, "No fields to update");

    vals.push(req.params.id, req.ownerId, req.branchId);
    const [result] = await pool.query(
      `UPDATE jewellery_items SET ${sets.join(", ")} WHERE id=? AND ownerId=? AND branchId=? AND isDeleted=0`,
      vals
    );
    if (result.affectedRows === 0) {
      return res.status(404).json({ success: false, message: "Item not found" });
    }
    const [rows] = await pool.query(
      `SELECT * FROM jewellery_items WHERE id=? AND ownerId=? AND branchId=?`,
      [req.params.id, req.ownerId, req.branchId]
    );
    res.json({ success: true, message: "Item updated successfully", item: rows[0] });
  } catch (error) {
    if (error && error.code === "ER_DUP_ENTRY") {
      return badRequest(res, "Barcode or tag number already exists");
    }
    console.error("Update item error:", error);
    res.status(500).json({ success: false, message: "Failed to update item" });
  }
};

exports.deleteItem = async (req, res) => {
  try {
    const [result] = await pool.query(
      `UPDATE jewellery_items SET isDeleted=1, deletedAt=NOW()
        WHERE id=? AND ownerId=? AND branchId=? AND isDeleted=0`,
      [req.params.id, req.ownerId, req.branchId]
    );
    if (result.affectedRows === 0) {
      return res.status(404).json({ success: false, message: "Item not found" });
    }
    await pool.query(
      `UPDATE jewellery_images SET isDeleted=1, deletedAt=NOW()
        WHERE itemId=? AND ownerId=? AND branchId=?`,
      [req.params.id, req.ownerId, req.branchId]
    );
    res.json({ success: true, message: "Item deleted successfully" });
  } catch (error) {
    console.error("Delete item error:", error);
    res.status(500).json({ success: false, message: "Failed to delete item" });
  }
};
