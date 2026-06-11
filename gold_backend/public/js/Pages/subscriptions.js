// Subscriptions — list, filter, review payment proof, approve/reject.
const SubscriptionsPage = {
  rows: [],

  render() {
    return `
      <section id="subscriptions" class="page-section">
        <div class="page-header">
          <h2>Subscriptions</h2>
          <p>Review payment proofs and approve, reject, or pause subscriptions.</p>
        </div>

        <div class="table-wrap">
          <div class="table-toolbar">
            <div class="search">
              <i class="fas fa-magnifying-glass"></i>
              <input id="subSearch" placeholder="Search by owner or plan…" oninput="SubscriptionsPage.applyFilter()"/>
            </div>
            <select id="subStatus" onchange="SubscriptionsPage.applyFilter()">
              <option value="all">All statuses</option>
              <option value="Pending">Pending approval</option>
              <option value="Active">Active</option>
              <option value="Rejected">Rejected</option>
              <option value="Expired">Expired</option>
            </select>
            <button class="btn btn-ghost btn-sm" onclick="SubscriptionsPage.load()">
              <i class="fas fa-rotate-right"></i> Refresh
            </button>
          </div>
          <table class="data-table">
            <thead>
              <tr>
                <th style="width:50px;">#</th>
                <th>Owner</th>
                <th>Plan</th>
                <th>Status</th>
                <th>Start</th>
                <th>End</th>
                <th>Price</th>
                <th style="width:150px;">Actions</th>
              </tr>
            </thead>
            <tbody id="subsBody">
              <tr><td colspan="8" class="spinner-row"><i class="fas fa-spinner fa-spin"></i> Loading…</td></tr>
            </tbody>
          </table>
        </div>
      </section>
    `;
  },

  ensureMounted() {
    const main = document.getElementById("main-content");
    if (!main || document.getElementById("subscriptions")) return;
    main.insertAdjacentHTML("beforeend", this.render());
  },

  load() {
    APIClient.get("/api/v1/system-subscriptions")
      .then((res) => {
        this.rows = res.data || [];
        this.applyFilter();
      })
      .catch((err) => {
        console.error(err);
        const tb = document.getElementById("subsBody");
        if (tb)
          tb.innerHTML = `<tr><td colspan="8" class="empty-state"><i class="fas fa-triangle-exclamation"></i><p>Failed to load subscriptions.</p></td></tr>`;
      });
  },

  applyFilter() {
    const q = (document.getElementById("subSearch")?.value || "")
      .trim()
      .toLowerCase();
    const status = document.getElementById("subStatus")?.value || "all";
    const list = this.rows.filter((r) => {
      const matchesQ =
        !q ||
        (r.userName || "").toLowerCase().includes(q) ||
        (r.planName || "").toLowerCase().includes(q);
      const matchesStatus = status === "all" || r.status === status;
      return matchesQ && matchesStatus;
    });
    this.renderBody(list);
  },

  renderBody(list) {
    const tbody = document.getElementById("subsBody");
    if (!tbody) return;
    if (!list.length) {
      tbody.innerHTML = `<tr><td colspan="8" class="empty-state"><i class="fas fa-credit-card"></i><p>No matching subscriptions.</p></td></tr>`;
      return;
    }
    const fmt = (d) => (d ? new Date(d).toLocaleDateString() : "—");
    tbody.innerHTML = list
      .map((s) => {
        const statusBadge = {
          Active: "success",
          Pending: "warning",
          Rejected: "danger",
          Expired: "neutral",
        }[s.status] || "neutral";
        let action = "";
        if (s.status === "Pending") {
          const proof = (s.paymentProof || "").replace(/'/g, "\\'");
          action = `
            <button class="btn btn-primary btn-sm" onclick="SubscriptionsPage.openReview(${s.id}, '${proof}', '${escapeAttr(s.userName)}', '${escapeAttr(s.planName)}')">
              <i class="fas fa-magnifying-glass"></i> Review
            </button>`;
        } else {
          action = `<span class="badge neutral">Processed</span>`;
        }
        return `
          <tr>
            <td>${s.id}</td>
            <td>
              <div style="display:flex; align-items:center; gap:10px;">
                <span class="avatar-sm" style="width:30px; height:30px; font-size:13px;">${(s.userName || "?").charAt(0).toUpperCase()}</span>
                <strong>${escapeHtml(s.userName || "—")}</strong>
              </div>
            </td>
            <td>${escapeHtml(s.planName || "—")}</td>
            <td><span class="badge ${statusBadge}">${escapeHtml(s.status || "—")}</span></td>
            <td>${fmt(s.startDate)}</td>
            <td>${fmt(s.endDate)}</td>
            <td><strong>Rs ${Number(s.price || 0).toLocaleString()}</strong></td>
            <td>${action}</td>
          </tr>`;
      })
      .join("");
  },

  openReview(id, proofPath, userName, planName) {
    const proofHtml = proofPath
      ? `<img src="${proofPath}" style="max-width:100%; max-height:400px; border-radius:10px; border:1px solid var(--border);" onerror="this.outerHTML='<div class=&quot;empty-state&quot;><i class=&quot;fas fa-image&quot;></i><p>Could not load payment proof image.</p></div>'"/>`
      : `<div class="empty-state" style="padding:30px;"><i class="fas fa-image"></i><p>No payment proof uploaded.</p></div>`;

    const overlay = document.createElement("div");
    overlay.className = "modal-overlay";
    overlay.id = "subReviewModal";
    overlay.innerHTML = `
      <div class="modal wide">
        <div class="modal-head">
          <div class="icon-wrap"><i class="fas fa-receipt"></i></div>
          <div>
            <h3>Review payment</h3>
            <p style="margin:2px 0 0; font-size:12px; color:var(--text-secondary);">
              ${escapeHtml(userName)} · ${escapeHtml(planName)}
            </p>
          </div>
          <button class="close" onclick="document.getElementById('subReviewModal').remove()">
            <i class="fas fa-xmark"></i>
          </button>
        </div>
        <div class="modal-body">${proofHtml}</div>
        <div class="modal-foot">
          <button class="btn btn-ghost" onclick="document.getElementById('subReviewModal').remove()">Cancel</button>
          <button class="btn btn-danger" id="rejectBtn">
            <i class="fas fa-xmark"></i> Reject
          </button>
          <button class="btn btn-success" id="approveBtn">
            <i class="fas fa-check"></i> Approve
          </button>
        </div>
      </div>`;
    document.body.appendChild(overlay);
    document
      .getElementById("approveBtn")
      .addEventListener("click", () => this.decide(id, "approve"));
    document
      .getElementById("rejectBtn")
      .addEventListener("click", () => this.decide(id, "reject"));
  },

  decide(id, decision) {
    const endpoint =
      decision === "approve"
        ? "/api/v1/system-subscriptions/approve-payment"
        : "/api/v1/system-subscriptions/reject-payment";
    const modal = document.getElementById("subReviewModal");
    if (modal)
      modal.querySelectorAll("button").forEach((b) => (b.disabled = true));
    APIClient.post(endpoint, { id })
      .then(() => {
        if (modal) modal.remove();
        if (window.Toast)
          Toast.success(
            decision === "approve"
              ? "Subscription approved."
              : "Subscription rejected."
          );
        this.load();
      })
      .catch((err) => {
        console.error(err);
        if (window.Toast) Toast.error("Failed to update payment.");
        if (modal)
          modal
            .querySelectorAll("button")
            .forEach((b) => (b.disabled = false));
      });
  },
};

function escapeAttr(s) {
  return String(s ?? "").replace(/'/g, "\\'").replace(/"/g, "&quot;");
}
