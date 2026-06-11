// Tiny structured logger. JSON lines in production (parseable by host log
// tooling), human-readable in dev. No heavy dependency.
//
// Level via LOG_LEVEL env (error|warn|info|debug), defaults to info.

const LEVELS = { error: 0, warn: 1, info: 2, debug: 3 };
const current = LEVELS[(process.env.LOG_LEVEL || "info").toLowerCase()] ?? 2;
const isProd = process.env.NODE_ENV === "production";

function emit(level, msg, meta) {
  if (LEVELS[level] > current) return;
  const ts = new Date().toISOString();
  const sink = level === "error" || level === "warn" ? console.error : console.log;
  if (isProd) {
    sink(JSON.stringify({ t: ts, level, msg, ...(meta || {}) }));
  } else {
    sink(`[${ts}] ${level.toUpperCase()} ${msg}${meta ? " " + JSON.stringify(meta) : ""}`);
  }
}

module.exports = {
  error: (msg, meta) => emit("error", msg, meta),
  warn: (msg, meta) => emit("warn", msg, meta),
  info: (msg, meta) => emit("info", msg, meta),
  debug: (msg, meta) => emit("debug", msg, meta),
};
