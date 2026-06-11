const express = require('express');
const router = express.Router();
const authController = require('../controllers/authController');
const { requireSuperAdmin } = require('../middleware/authMiddleware');

// POS App Routes (Flutter)
router.post('/register', authController.register);
router.post('/login', authController.login);

// Super Admin Routes (Web Dashboard) — session/logout require a valid admin JWT.
router.post('/admin/login', authController.adminLogin);
router.post('/admin/logout', requireSuperAdmin, authController.adminLogout);
router.get('/admin/session', requireSuperAdmin, authController.getAdminSession);

module.exports = router;