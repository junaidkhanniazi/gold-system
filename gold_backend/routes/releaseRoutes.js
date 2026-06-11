// PUBLIC release endpoints — no auth so the desktop app can poll for
// updates even before the user is signed in.
const express = require("express");
const router = express.Router();
const {
  getLatest,
  downloadRelease,
} = require("../admin_controllers/appReleasesController");

router.get("/latest", getLatest);
router.get("/download/:id", downloadRelease);

module.exports = router;
