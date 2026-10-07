// Thin nodemailer wrapper. All config comes from env so production host
// credentials never live in code. If SMTP / notify recipients are missing,
// senders no-op with a warn — callers must never fail the primary request
// because mail is down.

const nodemailer = require("nodemailer");
const log = require("./logger");

let transporter = null;

function getTransporter() {
  if (transporter) return transporter;

  // Accept both SMTP_* and Laravel-style MAIL_* names.
  const host = process.env.SMTP_HOST || process.env.MAIL_HOST;
  const user = process.env.SMTP_USER || process.env.MAIL_USERNAME;
  const pass = process.env.SMTP_PASS || process.env.MAIL_PASSWORD;
  if (!host || !user || !pass) return null;

  const port = Number(process.env.SMTP_PORT || process.env.MAIL_PORT || 587);
  const secure =
    String(process.env.SMTP_SECURE || "").toLowerCase() === "true" ||
    port === 465;

  transporter = nodemailer.createTransport({
    host,
    port,
    secure,
    auth: { user, pass },
  });
  return transporter;
}

function notifyRecipients() {
  // SIGNUP_NOTIFY_EMAIL is canonical; ADMIN_NOTIFY_EMAIL accepted as alias.
  return String(
    process.env.SIGNUP_NOTIFY_EMAIL || process.env.ADMIN_NOTIFY_EMAIL || "",
  )
    .split(",")
    .map((s) => s.trim())
    .filter(Boolean);
}

function fromAddress() {
  if (process.env.MAIL_FROM) return process.env.MAIL_FROM;
  const addr =
    process.env.MAIL_FROM_ADDRESS ||
    process.env.SMTP_USER ||
    process.env.MAIL_USERNAME;
  const name = process.env.MAIL_FROM_NAME;
  if (addr && name) return `${name} <${addr}>`;
  if (addr) return addr;
  return "Assan Jewel <noreply@assan-jewel.com>";
}

/**
 * Fire-and-forget mail. Never throws to the caller.
 * @returns {Promise<boolean>} true if accepted by the transport
 */
async function sendMail({ to, subject, text, html }) {
  const transport = getTransporter();
  if (!transport) {
    log.warn("mail.skipped", { reason: "smtp_not_configured", subject });
    return false;
  }
  const recipients = Array.isArray(to) ? to : [to].filter(Boolean);
  if (recipients.length === 0) {
    log.warn("mail.skipped", { reason: "no_recipients", subject });
    return false;
  }

  try {
    await transport.sendMail({
      from: fromAddress(),
      to: recipients.join(", "),
      subject,
      text,
      html,
    });
    log.info("mail.sent", { to: recipients, subject });
    return true;
  } catch (err) {
    log.error("mail.failed", {
      to: recipients,
      subject,
      error: err.message,
    });
    return false;
  }
}

function escapeHtml(value) {
  return String(value ?? "")
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;");
}

/**
 * Notify platform owners that a new shop owner just signed up.
 * Includes account + shop/settings fields. Never includes the password.
 */
async function notifyNewOwnerSignup({ user, shop, trialEndsAt }) {
  const to = notifyRecipients();
  if (to.length === 0) {
    log.warn("mail.skipped", { reason: "SIGNUP_NOTIFY_EMAIL_unset" });
    return false;
  }

  const createdAt = new Date().toISOString();
  const rows = [
    ["Owner ID", user.id],
    ["Name", user.name],
    ["Username", user.username],
    ["Email", user.email],
    ["Role", user.role || "owner"],
    ["Shop name", shop.shopName],
    ["WhatsApp / shop phone", shop.shopPhone],
    ["Shop address", shop.shopAddress],
    ["Currency", shop.currency || "PKR"],
    ["Trial ends", trialEndsAt ? String(trialEndsAt) : "—"],
    ["Signed up at", createdAt],
  ];

  const subject = `New Assan Jewel signup — ${shop.shopName || user.name}`;

  const text = [
    "A new shop owner just signed up on Assan Jewel.",
    "",
    ...rows.map(([k, v]) => `${k}: ${v ?? "—"}`),
    "",
    "Open the owner panel to review this account.",
  ].join("\n");

  const htmlRows = rows
    .map(
      ([k, v]) =>
        `<tr><td style="padding:6px 12px;color:#555;white-space:nowrap;">${escapeHtml(k)}</td><td style="padding:6px 12px;font-weight:600;">${escapeHtml(v ?? "—")}</td></tr>`,
    )
    .join("");

  const html = `
    <div style="font-family:Segoe UI,Arial,sans-serif;max-width:560px;color:#111;">
      <h2 style="margin:0 0 8px;">New shop owner signup</h2>
      <p style="margin:0 0 16px;color:#555;">Someone just created an Assan Jewel account. Details below.</p>
      <table style="border-collapse:collapse;width:100%;border:1px solid #eee;">${htmlRows}</table>
      <p style="margin:16px 0 0;color:#888;font-size:12px;">This alert goes only to platform owners — the new user was not emailed.</p>
    </div>
  `;

  return sendMail({ to, subject, text, html });
}

module.exports = {
  sendMail,
  notifyNewOwnerSignup,
  notifyRecipients,
};
