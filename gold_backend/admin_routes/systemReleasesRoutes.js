// ADMIN release management endpoints. Mounted under `requireSuperAdmin`
// in index.js, so every handler already has a verified admin user.
const express = require("express");
const router = express.Router();
const upload = require("../middleware/uploadRelease");
const {
  listReleases,
  createRelease,
  updateRelease,
  deleteRelease,
} = require("../admin_controllers/appReleasesController");

router.get("/", listReleases);
router.post("/", upload.single("file"), createRelease);
router.patch("/:id", updateRelease);
router.delete("/:id", deleteRelease);

module.exports = router;
