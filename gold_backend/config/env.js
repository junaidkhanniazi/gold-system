// Boot-time configuration validation. Fails fast so a misconfigured or
// insecure deployment never starts serving traffic.

const WEAK_SECRETS = new Set([
  "Jewellery_Super_Secret_Key_2026",
  "secret",
  "changeme",
  "jwt_secret",
  "your_jwt_secret",
]);

// All JWTs are signed/verified with this algorithm. Pinning it prevents
// algorithm-confusion attacks (e.g. "alg":"none").
const JWT_ALGORITHMS = ["HS256"];

function assertEnv() {
  const errors = [];
  const secret = process.env.JWT_SECRET;

  if (!secret) {
    errors.push("JWT_SECRET is missing.");
  } else {
    if (secret.length < 32) {
      errors.push(
        "JWT_SECRET is too short — use >= 32 chars of high-entropy randomness."
      );
    }
    if (WEAK_SECRETS.has(secret)) {
      errors.push(
        'JWT_SECRET is a known weak/default value. Rotate it: ' +
          'node -e "console.log(require(\'crypto\').randomBytes(48).toString(\'hex\'))"'
      );
    }
  }

  if (!process.env.DB_HOST || !process.env.DB_USER || !process.env.DB_NAME) {
    errors.push("Database env vars (DB_HOST, DB_USER, DB_NAME) are missing.");
  }

  if (errors.length) {
    console.error("❌ Startup aborted — insecure/invalid configuration:");
    for (const e of errors) console.error("   • " + e);
    process.exit(1);
  }
}

module.exports = { assertEnv, JWT_ALGORITHMS };
