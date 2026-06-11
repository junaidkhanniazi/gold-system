// Resolves the tenant for the authenticated request. Every resource row is
// scoped to its OWNER (the tenant root): a sub-user (admin/staff) shares its
// owner's data. Must run after verifyToken.
//
//   req.ownerId  — the owner's user id (parentId || userId)
//   req.userId   — the acting user's id (creator, for audit)
exports.attachOwner = (req, res, next) => {
  if (!req.user || !req.user.userId) {
    return res
      .status(401)
      .json({ success: false, error: "Authentication required" });
  }
  req.ownerId = req.user.parentId || req.user.userId;
  req.userId = req.user.userId;
  next();
};
