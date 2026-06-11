// ================= REGISTER =================
const bcrypt = require("bcryptjs");
const jwt = require("jsonwebtoken");
const pool = require("../models/db");

// ================= REGISTER =================
exports.register = async (req, res) => {
  try {
    const { name, username, email, password } = req.body;

    // Public self-service signup creates an isolated OWNER tenant only.
    // `role` and `parentId` are NEVER taken from the request body — sub-users
    // (admin/staff) are created exclusively via the authenticated, owner-gated
    // POST /api/v1/users path. This prevents privilege escalation and grafting
    // an attacker-controlled user into another tenant.
    const role = "owner";
    const parentId = null;

    if (!name || !username || !email || !password) {
      return res.status(400).json({ error: "All fields required" });
    }

    // Email validation
    const emailRegex = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
    if (!emailRegex.test(email)) {
      return res.status(400).json({ error: "Invalid email format" });
    }

    if (password.length < 8) {
      return res
        .status(400)
        .json({ error: "Password must be at least 8 characters" });
    }

    // Uniqueness — generic message to avoid account enumeration (AUTH-04).
    const [existing] = await pool.query(
      "SELECT id FROM users WHERE email = ? OR username = ? LIMIT 1",
      [email, username],
    );

    if (existing.length > 0) {
      return res
        .status(400)
        .json({ error: "That email or username is already in use." });
    }

    const hashedPassword = await bcrypt.hash(password, 10);

    const [result] = await pool.query(
      `INSERT INTO users
      (parentId, name, username, email, password, role, status, createdOn)
      VALUES (?, ?, ?, ?, ?, ?, ?, NOW())`,
      [parentId, name, username, email, hashedPassword, role, "active"],
    );

    const userId = result.insertId;

    // Assign the default starter subscription to the new owner.
    const [planRows] = await pool.query(
      "SELECT id, durationDays FROM plans WHERE status = 1 ORDER BY id ASC LIMIT 1",
    );

    if (planRows.length > 0) {
      const planId = planRows[0].id;
      const duration = planRows[0].durationDays;

      await pool.query(
        `INSERT INTO subscriptions
      (userId, planId, status, startDate, endDate, createdAt, paymentProof)
      VALUES (?, ?, 'Active', CURDATE(), DATE_ADD(CURDATE(), INTERVAL ? DAY), NOW(), NULL)`,
        [userId, planId, duration],
      );
    }

    const token = jwt.sign(
      {
        userId,
        email,
        role,
        parentId,
        tokenVersion: 0,
      },
      process.env.JWT_SECRET,
      { expiresIn: "7d" },
    );

    res.status(201).json({
      success: true,
      message: "User registered successfully",
      token,
      user: {
        id: userId,
        parentId,
        name,
        username,
        email,
        role,
      },
    });
  } catch (err) {
    console.error("Register error:", err);

    res.status(500).json({
      error: "Registration failed. Please try again.",
    });
  }
};

// ================= LOGIN =================
exports.login = async (req, res) => {
  try {
    const { login, password } = req.body;

    if (!login || !password) {
      return res
        .status(400)
        .json({ error: "Email/Username and password required" });
    }

    // Find user by email OR username
    const [rows] = await pool.query(
      `SELECT * FROM users 
       WHERE (email = ? OR username = ?) 
       AND status = 'active'
       LIMIT 1`,
      [login, login],
    );

    if (rows.length === 0) {
      return res.status(401).json({ error: "Invalid credentials" });
    }

    const user = rows[0];

    // Check password
    const isValidPassword = await bcrypt.compare(password, user.password);

    if (!isValidPassword) {
      return res.status(401).json({ error: "Invalid credentials" });
    }

    if (!process.env.JWT_SECRET) {
      return res.status(500).json({ error: "JWT secret missing" });
    }

    // ==========================================
    // SUBSCRIPTION OWNER LOGIC
    // ==========================================

    const subscriptionUserId = user.parentId ? user.parentId : user.id;

    const [subRows] = await pool.query(
      `SELECT s.*, p.name AS planName, p.hasOnlineBackup, p.hasMobileApp
       FROM subscriptions s
       JOIN plans p ON s.planId = p.id
       WHERE s.userId = ?
       AND s.status = 'Active'
       AND s.endDate >= CURDATE()
       LIMIT 1`,
      [subscriptionUserId],
    );

    const subscription = subRows.length > 0 ? subRows[0] : null;

    // Create JWT
    const token = jwt.sign(
      {
        userId: user.id,
        email: user.email,
        role: user.role,
        parentId: user.parentId,
        tokenVersion: user.tokenVersion || 0,
      },
      process.env.JWT_SECRET,
      { expiresIn: "7d" },
    );

    res.json({
      success: true,
      message: "Login successful",
      token,
      user: {
        id: user.id,
        parentId: user.parentId,
        name: user.name,
        username: user.username,
        email: user.email,
        role: user.role,
      },
      subscription,
    });
  } catch (err) {
    console.error("Login error:", err);

    res.status(500).json({
      error: "Login failed. Please try again.",
    });
  }
};

// ============================================
// SUPER ADMIN FUNCTIONS (Session Based)
// ============================================

// Super Admin Login — JWT-based, consistent with the rest of the system.
// Looks up `users` table where role = 'super-admin'. Returns a token
// with role=super-admin so `requireSuperAdmin` middleware can gate the
// system-* surface.
exports.adminLogin = async (req, res) => {
  try {
    const { email, password } = req.body;

    if (!email || !password) {
      return res
        .status(400)
        .json({ success: false, error: "Email and password required" });
    }

    const [rows] = await pool.query(
      `SELECT id, name, email, password, role, status, tokenVersion, mustResetPassword
         FROM users
        WHERE email = ? AND role = 'super-admin'
        LIMIT 1`,
      [email]
    );

    if (rows.length === 0) {
      return res
        .status(401)
        .json({ success: false, error: "Invalid admin credentials" });
    }

    const admin = rows[0];

    // Accept both legacy numeric (1/0) and string ("active"/"inactive") status.
    const statusActive =
      admin.status === 1 ||
      admin.status === "1" ||
      admin.status === "active" ||
      admin.status === true;
    if (!statusActive) {
      return res
        .status(403)
        .json({ success: false, error: "Admin account is disabled" });
    }

    const isValidPassword = await bcrypt.compare(password, admin.password);
    if (!isValidPassword) {
      return res
        .status(401)
        .json({ success: false, error: "Invalid admin credentials" });
    }

    const token = jwt.sign(
      {
        userId: admin.id,
        email: admin.email,
        role: "super-admin",
        tokenVersion: admin.tokenVersion || 0,
      },
      process.env.JWT_SECRET,
      { expiresIn: "7d" }
    );

    res.json({
      success: true,
      message: "Admin login successful",
      token,
      admin: {
        id: admin.id,
        name: admin.name,
        email: admin.email,
        mustResetPassword: !!admin.mustResetPassword,
      },
    });
  } catch (err) {
    console.error("Admin login error:", err);
    res.status(500).json({ error: "Login failed. Please try again." });
  }
};

// Super Admin Logout — JWT is stateless, so logout is a client-side
// action (drop the token). The endpoint exists for API symmetry.
exports.adminLogout = async (req, res) => {
  res.json({ success: true, message: "Logout successful" });
};

// Get Admin Session — returns the decoded JWT payload when the
// `requireSuperAdmin` middleware has run upstream.
exports.getAdminSession = async (req, res) => {
  if (!req.user || req.user.role !== "super-admin") {
    return res
      .status(401)
      .json({ success: false, error: "Not authenticated" });
  }
  res.json({
    success: true,
    admin: {
      id: req.user.userId,
      email: req.user.email,
      role: req.user.role,
    },
  });
};
