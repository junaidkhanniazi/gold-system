const express = require("express");
const cors = require("cors");
const helmet = require("helmet");
const rateLimit = require("express-rate-limit");
const morgan = require("morgan");
require("dotenv").config();
const { assertEnv } = require("./config/env");
const logger = require("./utils/logger");
assertEnv();
const path = require("path");
const multer = require("multer");
const pool = require("./models/db");
const { requireSuperAdmin, verifyToken } = require("./middleware/authMiddleware");
const { attachOwner } = require("./middleware/attachOwner");
const { attachBranch } = require("./middleware/attachBranch");
const {
  checkSubscriptionAccess,
  requireOnlineBackup,
} = require("./middleware/subscriptionMiddleware");
const { requirePermission } = require("./middleware/requirePermission");

// ================= ROUTE IMPORTS =================
const authRoutes = require("./routes/auth");
const subscriptionRoutes = require("./routes/subscriptionRoutes");
const systemOwnersRoutes = require("./admin_routes/systemOwnersRoutes");
const systemSubscriptionsRoutes = require("./admin_routes/systemSubscriptionsRoutes");
const systemPlansRoutes = require("./admin_routes/systemPlansRoutes");
const systemBranchPurchasesRoutes = require("./admin_routes/systemBranchPurchasesRoutes");
const systemProfileRoutes = require("./admin_routes/systemProfileRoutes");
const systemStatsRoutes = require("./admin_routes/systemStatsRoutes");
const systemReleasesRoutes = require("./admin_routes/systemReleasesRoutes");
const blogsRoutes = require("./admin_routes/blogsRoutes");
const {
  renderList: renderBlogList,
  renderDetail: renderBlogDetail,
  latestForLanding: latestBlogsForLanding,
  dynamicSitemap,
} = require("./routes/publicBlogsRoutes");
const releaseRoutes = require("./routes/releaseRoutes");
const settingsRoutes = require("./routes/settingsRoutes");
const userRoutes = require("./routes/userRoutes");
const customerRoutes = require("./routes/customers");
const categoryRoutes = require("./routes/categories");
const goldRateRoutes = require("./routes/goldRates");
const itemsRoutes = require("./routes/items");
const saleRoutes = require("./routes/saleRoutes");
const syncRoutes = require("./routes/syncRoutes");
const exchangeRoutes = require("./routes/exchangeRoutes");
const oldGoldRoutes = require("./routes/oldGoldRoutes");
const expenseRoutes = require("./routes/expenseRoutes");
const repairRoutes = require("./routes/repairRoutes");
const customOrderRoutes = require("./routes/customOrderRoutes");
const customerLedgerEntryRoutes = require("./routes/customerLedgerEntryRoutes");
const karigarRoutes = require("./routes/karigarRoutes");
const branchRoutes = require("./routes/branchRoutes");

const app = express();

// ================= GLOBAL MIDDLEWARE =================
app.set("trust proxy", 1); // behind Passenger/proxy → correct client IP for rate limiting

app.use(
  helmet({
    // Server-rendered marketing/admin pages pull in CDN assets, so CSP is left
    // to those pages; helmet's other protections (nosniff, frameguard, hsts…) stay on.
    contentSecurityPolicy: false,
    crossOriginResourcePolicy: { policy: "cross-origin" }, // allow app/native image loads
  })
);

// CORS: native desktop/mobile apps send no Origin and are always allowed;
// browser origins must be on the allowlist (set CORS_ORIGINS in env).
const allowedOrigins = (
  process.env.CORS_ORIGINS ||
  "https://jewellery.goftechsolutions.com,https://pos.goftechsolutions.com"
)
  .split(",")
  .map((o) => o.trim())
  .filter(Boolean);
app.use(
  cors({
    origin(origin, cb) {
      if (!origin || allowedOrigins.includes(origin)) return cb(null, true);
      return cb(new Error("Not allowed by CORS"));
    },
  })
);

// Request logging — concise combined format in prod, colored dev format locally.
app.use(morgan(process.env.NODE_ENV === "production" ? "combined" : "dev"));

app.use(express.json({ limit: "1mb" }));
app.use(express.urlencoded({ extended: true, limit: "1mb" }));

// ================= RATE LIMITING =================
const apiLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  max: 600,
  standardHeaders: true,
  legacyHeaders: false,
});
const authLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  max: 20,
  standardHeaders: true,
  legacyHeaders: false,
  message: {
    success: false,
    error: "Too many attempts. Please try again later.",
  },
});

// ================= STATIC FILES =================
// Dynamic sitemap must come BEFORE express.static so it overrides any stale
// public/sitemap.xml.
app.get("/sitemap.xml", dynamicSitemap);
app.use(express.static(path.join(__dirname, "public")));
app.use(
  "/uploads",
  express.static(path.join(__dirname, "uploads"), {
    setHeaders(res) {
      // Prevent MIME-sniffing and neutralise any active content (e.g. SVG/HTML)
      // served from user uploads; images still render via <img>.
      res.setHeader("X-Content-Type-Options", "nosniff");
      res.setHeader("Content-Security-Policy", "default-src 'none'; sandbox");
    },
  })
);

// ================= PUBLIC BLOG PAGES =================
// Server-rendered HTML — no auth. Mounted before the API routes / 404 handler
// so /blogs and /blogs/:slug always hit our renderer.
app.get("/blogs", renderBlogList);
app.get("/blogs/:slug", renderBlogDetail);

// ================= API VERSIONING =================
const API_PREFIX = "/api/v1";

// General rate limiter across the whole API surface.
app.use(API_PREFIX, apiLimiter);

// ================= ROUTES =================
// Admin / system surface — gated by `requireSuperAdmin`.
// The super-admin obtains a JWT via POST /api/v1/auth/admin/login.
app.use(`${API_PREFIX}/system-owners`, requireSuperAdmin, systemOwnersRoutes);
app.use(
  `${API_PREFIX}/system-subscriptions`,
  requireSuperAdmin,
  systemSubscriptionsRoutes
);
app.use(`${API_PREFIX}/system-plans`, requireSuperAdmin, systemPlansRoutes);
app.use(
  `${API_PREFIX}/system-branch-purchases`,
  requireSuperAdmin,
  systemBranchPurchasesRoutes,
);
app.use(
  `${API_PREFIX}/system-profile`,
  requireSuperAdmin,
  systemProfileRoutes
);
app.use(`${API_PREFIX}/system-stats`, requireSuperAdmin, systemStatsRoutes);
app.use(
  `${API_PREFIX}/system-releases`,
  requireSuperAdmin,
  systemReleasesRoutes
);
app.use(`${API_PREFIX}/admin/blogs`, requireSuperAdmin, blogsRoutes);

// PUBLIC blog JSON for the landing-page "From the journal" strip — no auth.
app.get(`${API_PREFIX}/public/blogs/latest`, latestBlogsForLanding);

// PUBLIC plans for the landing-page pricing section — no auth.
const {
  getPublicPlans,
} = require("./admin_controllers/systemPlansController");
app.get(`${API_PREFIX}/public/plans`, getPublicPlans);

// Auth — stricter rate limit on credential endpoints (brute-force defence).
app.use(`${API_PREFIX}/auth`, authLimiter, authRoutes);

// Tenant / business surface.
// Every business router runs through: verifyToken → attachOwner → attachBranch
// (per-branch data isolation) → and, for writes, checkSubscription.
function gateWrites(req, res, next) {
  if (req.method === "GET" || req.method === "HEAD" || req.method === "OPTIONS") {
    return next();
  }
  return checkSubscriptionAccess(req, res, next);
}
const tenant = [verifyToken, attachOwner];
const tenantBranch = [verifyToken, attachOwner, attachBranch];
const tenantWrite = [verifyToken, attachOwner, attachBranch, gateWrites];

// Subscriptions: only owner-scoped auth — expired owners MUST be able to renew.
// PUBLIC plan list (landing page + mobile pricing screen). Registered BEFORE the
// auth-gated mount so it is not shadowed by `tenant` (BUG-04).
const subscriptionController = require("./controllers/subscriptionController");
app.get(`${API_PREFIX}/subscriptions/plans`, subscriptionController.getAllPlans);
app.use(`${API_PREFIX}/subscriptions`, tenant, subscriptionRoutes);

// Self-service account management for the logged-in user (own profile + password).
const accountRoutes = require("./routes/accountRoutes");
app.use(`${API_PREFIX}/account`, verifyToken, accountRoutes);

// Branches — no attachBranch on the collection (staff filtered in controller).
// Writes still need an active subscription.
app.use(
  `${API_PREFIX}/branches`,
  verifyToken,
  attachOwner,
  gateWrites,
  branchRoutes,
);

// Per-module RBAC (requirePermission) gates writes for sub-users; owners bypass.
// Domain data is isolated per branch via attachBranch.
app.use(`${API_PREFIX}/settings`, ...tenantWrite, requirePermission("Settings"), settingsRoutes);
app.use(`${API_PREFIX}/users`, ...tenantWrite, requirePermission("Settings"), userRoutes);
app.use(`${API_PREFIX}/customers`, ...tenantWrite, requirePermission("Customers"), customerRoutes);
app.use(`${API_PREFIX}/customer-ledger-entries`, ...tenantWrite, requirePermission("Customers"), customerLedgerEntryRoutes);
app.use(`${API_PREFIX}/categories`, ...tenantWrite, requirePermission("Inventory"), categoryRoutes);
app.use(`${API_PREFIX}/gold-rates`, ...tenantWrite, requirePermission("Inventory"), goldRateRoutes);
app.use(`${API_PREFIX}/items`, ...tenantWrite, requirePermission("Inventory"), itemsRoutes);
app.use(`${API_PREFIX}/sales`, ...tenantWrite, requirePermission("Sales"), saleRoutes);
app.use(`${API_PREFIX}/exchanges`, ...tenantWrite, requirePermission("Sales"), exchangeRoutes);
app.use(`${API_PREFIX}/old-gold`, ...tenantWrite, requirePermission("Sales"), oldGoldRoutes);
app.use(`${API_PREFIX}/expenses`, ...tenantWrite, requirePermission("Finance"), expenseRoutes);
app.use(`${API_PREFIX}/repairs`, ...tenantWrite, requirePermission("Work"), repairRoutes);
app.use(`${API_PREFIX}/custom-orders`, ...tenantWrite, requirePermission("Work"), customOrderRoutes);
app.use(`${API_PREFIX}/karigars`, ...tenantWrite, requirePermission("Work"), karigarRoutes);

// PUBLIC release polling — desktop app calls /api/v1/releases/latest
// without auth so the update popup works before the user signs in.
app.use(`${API_PREFIX}/releases`, releaseRoutes);

// Sync (desktop only). Gated by online-backup entitlement — server-authoritative.
// Branch header scopes the pull to the active branch (staff locked to home).
app.use(
  `${API_PREFIX}/sync`,
  verifyToken,
  attachOwner,
  attachBranch,
  requireOnlineBackup,
  syncRoutes
);

// ================= HEALTH CHECK =================
app.get(`${API_PREFIX}/health`, async (req, res) => {
  try {
    await pool.query("SELECT 1");
    res.json({
      status: "OK",
      database: "Connected",
      timezone: "Asia/Karachi",
      timestamp: new Date(),
      version: "1.0.0",
    });
  } catch (err) {
    res.status(500).json({
      status: "ERROR",
      database: "Disconnected",
    });
  }
});

// ================= ROOT =================
app.get("/", (req, res) => {
  res.json({
    message: "🚀 Jewellery SaaS Backend Running",
    version: "1.3.0",
    apiBase: API_PREFIX,
    endpoints: {
      health: `${API_PREFIX}/health`,
      auth: `${API_PREFIX}/auth`,
    },
  });
});

// ================= 404 HANDLER =================
app.use((req, res) => {
  res.status(404).json({
    success: false,
    error: "Route not found",
    path: req.originalUrl,
  });
});

// ================= GLOBAL ERROR HANDLER =================
// Surfaces multer / validation errors as 4xx and keeps everything else 500.
app.use((err, req, res, next) => {
  if (err instanceof multer.MulterError) {
    return res.status(400).json({
      success: false,
      error: err.message,
      code: err.code,
    });
  }
  if (err && err.message && /allowed/i.test(err.message)) {
    return res.status(400).json({ success: false, error: err.message });
  }
  // Log a single structured line (message + stack + request context) — never
  // dump the full error object / PII to stdout. Client gets a generic 500.
  logger.error("Unhandled error", {
    message: err && err.message,
    stack: err && err.stack,
    method: req.method,
    path: req.originalUrl,
  });
  res.status(500).json({
    success: false,
    error: "Internal Server Error",
  });
});

// ================= START SERVER =================
const PORT = process.env.PORT || 3000;

app.listen(PORT, "0.0.0.0", async () => {
  try {
    await pool.query("SELECT 1");
    logger.info("Database connected");
    logger.info(`Server running on port ${PORT}`, { apiBase: `${API_PREFIX}` });
  } catch (err) {
    logger.error("Database connection failed", { message: err.message });
  }
});
