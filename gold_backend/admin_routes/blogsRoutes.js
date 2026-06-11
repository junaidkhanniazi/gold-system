// Admin blog management. Mounted under `requireSuperAdmin` in index.js,
// so every handler already has a verified admin user on req.user.
const express = require("express");
const router = express.Router();
const upload = require("../middleware/uploadBlogImage");
const {
  listBlogs,
  getBlog,
  createBlog,
  updateBlog,
  deleteBlog,
  uploadCover,
  previewMarkdown,
} = require("../admin_controllers/blogsController");

router.get("/", listBlogs);
router.post("/preview", previewMarkdown);
router.get("/:id", getBlog);
router.post("/", createBlog);
router.put("/:id", updateBlog);
router.delete("/:id", deleteBlog);
router.post("/:id/cover", upload.single("file"), uploadCover);

module.exports = router;
