// Helpers for branch-scoped SQL. Controllers should always filter by both
// ownerId and branchId for domain tables (product: each branch is isolated).

/** WHERE fragment + params for owner+branch scoping. */
function ownerBranchWhere(req, alias = "") {
  const p = alias ? `${alias}.` : "";
  return {
    sql: `${p}ownerId = ? AND ${p}branchId = ?`,
    params: [req.ownerId, req.branchId],
  };
}

/** INSERT column helpers — always stamp branchId from the request. */
function ownerBranchInsert(req) {
  return {
    ownerId: req.ownerId,
    branchId: req.branchId,
    userId: req.userId,
  };
}

module.exports = { ownerBranchWhere, ownerBranchInsert };
