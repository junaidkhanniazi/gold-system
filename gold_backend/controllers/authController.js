// ================= REGISTER =================
const bcrypt = require("bcryptjs");
const jwt = require("jsonwebtoken");
const pool = require("../models/db");
const { newUuid, str } = require("../utils/validate");
const { notifyNewOwnerSignup } = require("../utils/mailer");

// ================= REGISTER =================
exports.register = async (req, res) => {
  try {
    const { name, username, email, password, shopName, shopAddress } = req.body;

    // The WhatsApp number is how we actually reach a new signup, so it is
    // required alongside the shop identity. `shopPhone` is accepted as an alias
    // because that is what the settings screen calls the same column.
    const whatsapp = req.body.whatsapp ?? req.body.shopPhone;

    // Public self-service signup creates an isolated OWNER tenant only.
    // `role` and `parentId` are NEVER taken from the request body — sub-users
    // (admin/staff) are created exclusively via the authenticated, owner-gated
    // POST /api/v1/users path. This prevents privilege escalation and grafting
    // an attacker-controlled user into another tenant.
    const role = "owner";
    const parentId = null;

    if (
      !name ||
      !username ||
      !email ||
      !password ||
      !shopName ||
      !shopAddress ||
      !whatsapp
    ) {
      return res.status(400).json({ error: "All fields required" });
    }

    // Email validation
    const emailRegex = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;
    if (!emailRegex.test(email)) {
      return res.status(400).json({ error: "Invalid email format" });
    }

    const whatsappNumber = normalizeWhatsapp(whatsapp);
    if (!whatsappNumber) {
      return res
        .status(400)
        .json({ error: "Enter a valid WhatsApp number, e.g. 0300 1234567" });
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

    // New owners get a 3-day (72-hour) free trial that starts the moment
    // signup completes. No subscription row is created — the trial lives on
    // users.trialEndsAt. When it lapses the owner must buy a plan (see login
    // `mustPurchase` and checkSubscriptionAccess).
    //
    // The shop identity from the form goes into the tenant's default branch +
    // matching settings row (one settings row per branch). Both writes share a
    // transaction: an owner must never exist without a reachable number.
    const shop = {
      shopName: str(shopName, { max: 191 }).trim(),
      shopPhone: whatsappNumber,
      shopAddress: str(shopAddress, { max: 512 }).trim(),
      currency: "PKR",
    };

    const { userId, branchId } = await pool.withTransaction(async (conn) => {
      const [result] = await conn.query(
        `INSERT INTO users
        (parentId, name, username, email, password, role, status, trialEndsAt, createdOn)
        VALUES (?, ?, ?, ?, ?, ?, ?, DATE_ADD(NOW(), INTERVAL 72 HOUR), NOW())`,
        [parentId, name, username, email, hashedPassword, role, "active"],
      );

      const newUserId = result.insertId;

      const [branchIns] = await conn.query(
        `INSERT INTO branches
          (uuid, ownerId, userId, name, phone, address, code, isDefault)
         VALUES (?,?,?,?,?,?, 'MAIN', 1)`,
        [
          newUuid(),
          newUserId,
          newUserId,
          shop.shopName,
          shop.shopPhone,
          shop.shopAddress,
        ],
      );
      const newBranchId = branchIns.insertId;

      await conn.query(
        `UPDATE users SET homeBranchId = ? WHERE id = ?`,
        [newBranchId, newUserId],
      );

      await conn.query(
        `INSERT INTO settings
          (uuid, ownerId, branchId, userId, shopName, shopPhone, shopAddress, currency)
         VALUES (?, ?, ?, ?, ?, ?, ?, ?)`,
        [
          newUuid(),
          newUserId,
          newBranchId,
          newUserId,
          shop.shopName,
          shop.shopPhone,
          shop.shopAddress,
          shop.currency,
        ],
      );

      return { userId: newUserId, branchId: newBranchId };
    });

    // Read back the exact trial deadline so the client can start its countdown.
    const [trialRows] = await pool.query(
      "SELECT trialEndsAt FROM users WHERE id = ? LIMIT 1",
      [userId],
    );
    const trialEndsAt = trialRows.length ? trialRows[0].trialEndsAt : null;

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

    // Alert platform owners (not the new user). Fire-and-forget so a mail
    // outage never blocks or fail the signup response.
    void notifyNewOwnerSignup({
      user: { id: userId, name, username, email, role },
      shop,
      trialEndsAt,
    });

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
        trialEndsAt,
        homeBranchId: branchId,
      },
      shop,
      branchId,
      trialEndsAt,
      mustPurchase: false, // fresh trial is always active right after signup
    });
  } catch (err) {
    console.error("Register error:", err);

    res.status(500).json({
      error: "Registration failed. Please try again.",
    });
  }
};

// Accepts the shapes people actually type — "0300 1234567", "+92 300-1234567",
// "(0300) 1234567" — and returns the compact digits (keeping any leading "+"),
// or null when the value cannot be a phone number.
function normalizeWhatsapp(raw) {
  const compact = String(raw).replace(/[\s\-().]/g, "");
  return /^\+?\d{7,15}$/.test(compact) ? compact : null;
}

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

    // ==========================================
    // TRIAL LOGIC
    // The 3-day trial lives on the OWNER's trialEndsAt. Sub-users inherit it.
    // - Active paid subscription   -> full access (trial irrelevant).
    // - No subscription, trial live -> full access, client shows countdown.
    // - No subscription, trial over -> mustPurchase: client routes straight to
    //   the buy-plans screen. super-admin is never gated.
    // ==========================================
    let trialEndsAt = user.trialEndsAt;
    if (user.parentId) {
      const [ownerRows] = await pool.query(
        "SELECT trialEndsAt FROM users WHERE id = ? LIMIT 1",
        [subscriptionUserId],
      );
      trialEndsAt = ownerRows.length ? ownerRows[0].trialEndsAt : null;
    }

    const trialActive = !!trialEndsAt && new Date(trialEndsAt) > new Date();
    const isSuperAdmin = user.role === "super-admin";

    // Don't force the buy-screen on owners who already have a subscription in
    // flight (Pending payment approval / Grace) — only when there is nothing
    // usable or pending AND the trial has lapsed.
    const [pendingRows] = await pool.query(
      `SELECT 1 FROM subscriptions
        WHERE userId = ? AND status IN ('Active','Pending','Grace')
        LIMIT 1`,
      [subscriptionUserId],
    );
    const hasUsableOrPending = pendingRows.length > 0;
    const mustPurchase =
      !isSuperAdmin && !subscription && !hasUsableOrPending && !trialActive;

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
        trialEndsAt,
      },
      subscription,
      trialEndsAt,
      trialActive,
      mustPurchase,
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
