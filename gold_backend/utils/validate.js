// Lightweight server-side validation helpers. Controllers must never trust
// client-sent values for money/weight/identity — validate and coerce here.
const crypto = require("crypto");

const newUuid = () => crypto.randomUUID();

function badRequest(res, message) {
  return res.status(400).json({ success: false, error: message });
}

// Finite number within [min,max]. Returns NaN when invalid so callers can reject.
function num(v, { min = 0, max = Number.MAX_SAFE_INTEGER } = {}) {
  if (v === undefined || v === null || v === "") return 0;
  const n = Number(v);
  if (!Number.isFinite(n) || n < min || n > max) return NaN;
  return n;
}

// Money rounded to 2 dp; weight to 3 dp. Both reject negatives by default.
const money = (v, opts = {}) => {
  const n = num(v, { min: 0, ...opts });
  return Number.isNaN(n) ? NaN : Math.round(n * 100) / 100;
};
const weight = (v, opts = {}) => {
  const n = num(v, { min: 0, ...opts });
  return Number.isNaN(n) ? NaN : Math.round(n * 1000) / 1000;
};

function str(v, { max = 1000 } = {}) {
  if (v === undefined || v === null) return "";
  return String(v).slice(0, max);
}

// Returns the list of missing field names, or null when all present.
function requireFields(obj, fields) {
  const missing = fields.filter(
    (f) => obj[f] === undefined || obj[f] === null || obj[f] === ""
  );
  return missing.length ? missing : null;
}

// Two money/weight values are "equal" within a rounding epsilon.
const approxEqual = (a, b, eps = 0.01) => Math.abs(Number(a) - Number(b)) <= eps;

// Round to 2 dp for money sums.
const round2 = (v) => Math.round((Number(v) + Number.EPSILON) * 100) / 100;

// Throwable carrying an HTTP status — lets transaction bodies signal a 4xx.
class HttpError extends Error {
  constructor(status, message) {
    super(message);
    this.status = status;
  }
}

module.exports = {
  newUuid, badRequest, num, money, weight, str, requireFields, approxEqual, round2, HttpError,
};
