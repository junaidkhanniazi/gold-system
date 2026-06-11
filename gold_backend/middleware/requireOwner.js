// Authorises tenant-owner-only actions (e.g. managing sub-users / staff).
// Must run AFTER verifyToken so req.user is populated. An "owner" is the
// tenant root: role === 'owner' AND no parentId. Sub-users (admin/staff)
// and super-admins are rejected here.
exports.requireOwner = (req, res, next) => {
  if (!req.user) {
    return res
      .status(401)
      .json({ success: false, error: "Authentication required" });
  }
  const isOwner = req.user.role === "owner" && !req.user.parentId;
  if (!isOwner) {
    return res
      .status(403)
      .json({ success: false, error: "Owner access required" });
  }
  next();
};
