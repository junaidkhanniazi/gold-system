-- ─────────────────────────────────────────────────────────────────────
-- Migration: create app_releases table for desktop auto-update
-- Date: 2026-05-24
--
-- Purpose:
--   • Store uploaded desktop installer artefacts (.exe / .msi / .dmg /
--     .deb / .AppImage)
--   • Each row is one release. The desktop app polls
--     GET /api/v1/releases/latest?platform=windows and shows an in-app
--     update popup when its installed version < releases.version.
--
-- Schema notes:
--   • `version` is stored as a string (semver-friendly: "1.0.0",
--     "1.2.3-beta1", etc).
--   • `platform` is an enum-like string: windows / macos / linux.
--   • `isMandatory` triggers a non-dismissible update popup.
--   • `published` controls visibility — admins can stage releases then
--     flip them live.
-- ─────────────────────────────────────────────────────────────────────

CREATE TABLE IF NOT EXISTS app_releases (
  id INT PRIMARY KEY AUTO_INCREMENT,
  platform VARCHAR(20) NOT NULL,                -- windows | macos | linux
  version VARCHAR(40) NOT NULL,                 -- e.g. "1.0.0"
  fileName VARCHAR(255) NOT NULL,               -- stored filename on disk
  originalName VARCHAR(255) NOT NULL,           -- as uploaded
  filePath VARCHAR(512) NOT NULL,               -- URL path served by static handler
  fileSize BIGINT NOT NULL DEFAULT 0,
  mimeType VARCHAR(100) NULL,
  notes TEXT NULL,                              -- changelog / release notes (markdown OK)
  isMandatory TINYINT(1) NOT NULL DEFAULT 0,    -- force-update flag
  published TINYINT(1) NOT NULL DEFAULT 1,      -- visible to clients
  releasedBy INT NULL,                          -- userId of admin who uploaded
  releasedAt TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,

  INDEX idx_app_releases_platform_version (platform, version),
  INDEX idx_app_releases_pub_date (published, releasedAt)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

SELECT 'Migration 2026_05_24_app_releases complete' AS status;
