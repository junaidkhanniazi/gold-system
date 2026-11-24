const pool = require("../models/db");
const { newUuid, badRequest, str } = require("../utils/validate");

// All queries are tenant-scoped by ownerId+branchId and exclude soft-deleted rows.
// Creates are idempotent on (ownerId, uuid) so a retried sync never duplicates.

exports.getCategories = async (req, res) => {
  try {
    const [rows] = await pool.query(
      `SELECT * FROM categories WHERE ownerId=? AND branchId=? AND isDeleted=0 ORDER BY id DESC`,
      [req.ownerId, req.branchId]
    );
    res.json({ success: true, categories: rows });
  } catch (error) {
    console.error("Get categories error:", error);
    res.status(500).json({ success: false, message: "Failed to fetch categories" });
  }
};

exports.getCategoryById = async (req, res) => {
  try {
    const [rows] = await pool.query(
      `SELECT * FROM categories WHERE id=? AND ownerId=? AND branchId=? AND isDeleted=0`,
      [req.params.id, req.ownerId, req.branchId]
    );
    if (rows.length === 0) {
      return res.status(404).json({ success: false, message: "Category not found" });
    }
    res.json({ success: true, category: rows[0] });
  } catch (error) {
    console.error("Get category error:", error);
    res.status(500).json({ success: false, message: "Failed to fetch category" });
  }
};

exports.createCategory = async (req, res) => {
  try {
    const name = str(req.body.name, { max: 191 }).trim();
    if (!name) return badRequest(res, "Category name is required");
    const description = str(req.body.description, { max: 2000 });
    const uuid = req.body.uuid || newUuid();

    await pool.query(
      `INSERT INTO categories (uuid, ownerId, branchId, userId, name, description)
       VALUES (?,?,?,?,?,?)
       ON DUPLICATE KEY UPDATE name=VALUES(name), description=VALUES(description),
                               isDeleted=0, deletedAt=NULL`,
      [uuid, req.ownerId, req.branchId, req.userId, name, description || null]
    );
    const [rows] = await pool.query(
      `SELECT * FROM categories WHERE ownerId=? AND branchId=? AND uuid=?`,
      [req.ownerId, req.branchId, uuid]
    );
    res.status(201).json({
      success: true,
      message: "Category created successfully",
      category: rows[0],
    });
  } catch (error) {
    console.error("Create category error:", error);
    res.status(500).json({ success: false, message: "Failed to create category" });
  }
};

exports.updateCategory = async (req, res) => {
  try {
    const name = str(req.body.name, { max: 191 }).trim();
    if (!name) return badRequest(res, "Category name is required");
    const description = str(req.body.description, { max: 2000 });

    const [result] = await pool.query(
      `UPDATE categories SET name=?, description=?
        WHERE id=? AND ownerId=? AND branchId=? AND isDeleted=0`,
      [name, description || null, req.params.id, req.ownerId, req.branchId]
    );
    if (result.affectedRows === 0) {
      return res.status(404).json({ success: false, message: "Category not found" });
    }
    const [rows] = await pool.query(
      `SELECT * FROM categories WHERE id=? AND ownerId=? AND branchId=?`,
      [req.params.id, req.ownerId, req.branchId]
    );
    res.json({ success: true, message: "Category updated successfully", category: rows[0] });
  } catch (error) {
    console.error("Update category error:", error);
    res.status(500).json({ success: false, message: "Failed to update category" });
  }
};

exports.deleteCategory = async (req, res) => {
  try {
    // A category still used by live items cannot go (DSK-10).
    const [[{ inUse }]] = await pool.query(
      `SELECT COUNT(*) AS inUse FROM jewellery_items
        WHERE categoryId=? AND ownerId=? AND branchId=? AND isDeleted=0`,
      [req.params.id, req.ownerId, req.branchId]
    );
    if (inUse > 0) {
      return res.status(409).json({
        success: false,
        message: `This category is used by ${inUse} item(s). Move them to another category first.`,
      });
    }
    const [result] = await pool.query(
      `UPDATE categories SET isDeleted=1, deletedAt=NOW()
        WHERE id=? AND ownerId=? AND branchId=? AND isDeleted=0`,
      [req.params.id, req.ownerId, req.branchId]
    );
    if (result.affectedRows === 0) {
      return res.status(404).json({ success: false, message: "Category not found" });
    }
    res.json({ success: true, message: "Category deleted successfully" });
  } catch (error) {
    console.error("Delete category error:", error);
    res.status(500).json({ success: false, message: "Failed to delete category" });
  }
};
