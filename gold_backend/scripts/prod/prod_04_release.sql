-- prod_04_release.sql — registers the v1.0.0 Windows desktop installer.
-- Idempotent: only inserts if a published windows/1.0.0 row does not already exist.
--
-- IMPORTANT: you must ALSO upload the installer file itself to the server at:
--   uploads/releases/windows/JewelleryPOSSetup_1781180433904.exe
-- (it is included in the backend's uploads/ folder — deploy that folder).
-- The filePath below must match where the file actually lives on the server.

INSERT INTO app_releases
  (platform, version, fileName, originalName, filePath, fileSize, mimeType,
   notes, isMandatory, published, releasedBy)
SELECT
  'windows', '1.0.0',
  'JewelleryPOSSetup_1781180433904.exe', 'JewelleryPOSSetup.exe',
  '/uploads/releases/windows/JewelleryPOSSetup_1781180433904.exe',
  16637953, 'application/octet-stream',
  'Initial public release (v1.0.0)', 0, 1,
  (SELECT id FROM users WHERE email = 'admin@assan-jewel.local' LIMIT 1)
WHERE NOT EXISTS (
  SELECT 1 FROM app_releases WHERE platform = 'windows' AND version = '1.0.0' AND published = 1
);
