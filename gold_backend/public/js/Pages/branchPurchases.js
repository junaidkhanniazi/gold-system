// Branch slots — owners pay a one-time setup fee per extra branch; review the
// proof here and approve to unlock the slot.
const BranchPurchasesPage = {
  rows: [],

  render() {
    return `
      <section id="branch-purchases" class="page-section">
        <div class="page-header">
          <h2>Branch slots</h2>
          <p>One-time setup fee per extra branch. Approving a payment unlocks one branch for that owner.</p>
        </div>

        <div class="table-wrap">
          <div class="table-toolbar">
            <div class="search">
              <i class="fas fa-magnifying-glass"></i>
              <input id="bpSearch" placeholder="Search by owner or branch…" oninput="BranchPurchasesPage.applyFilter()"/>
            </div>
            <select id="bpStatus" onchange="BranchPurchasesPage.applyFilter()">
              <option value="Pending">Pending approval</option>
              <option value="all">All statuses</option>
              <option value="Approved">Approved</option>
              <option value="Rejected">Rejected</option>
            </select>
            <button class="btn btn-ghost btn-sm" onclick="BranchPurchasesPage.load()">
              <i class="fas fa-rotate-right"></i> Refresh
            </button>
          </div>
          <table class="data-table">
            <thead>
              <tr>
                <th style="width:50px;">#</th>
                <th>Owner</th>
                <th>Branch</th>
                <th>Status</th>
                <th>Requested</th>
                <th>Amount</th>
                <th style="width:150px;">Actions</th>
              </tr>
            </thead>
            <tbody id="bpBody">
              <tr><td colspan="7" class="spinner-row"><i class="fas fa-spinner fa-spin"></i> Loading…</td></tr>
            </tbody>
          </table>
        </div>
      </section>
    `;
  },

  ensureMounted() {
    const main = document.getElementById("main-content");
    if (!main || document.getElementById("branch-purchases")) return;
    main.insertAdjacentHTML("beforeend", this.render());
  },

  load() {
    APIClient.get("/api/v1/system-branch-purchases")
      .then((res) => {
        this.rows = res.data || [];
        this.applyFilter();
      })
      .catch((err) => {
        console.error(err);
        const tb = document.getElementById("bpBody");
        if (tb)
          tb.innerHTML = `<tr><td colspan="7" class="empty-state"><i class="fas fa-triangle-exclamation"></i><p>Failed to load branch slots.</p></td></tr>`;
      });
  },

  applyFilter() {
    const q = (document.getElementById("bpSearch")?.value || "")
      .trim()
      .toLowerCase();
    const status = document.getElementById("bpStatus")?.value || "Pending";
    const list = this.rows.filter((r) => {
      const matchesQ =
        !q ||
        (r.ownerName || "").toLowerCase().includes(q) ||
        (r.ownerEmail || "").toLowerCase().includes(q) ||
        (r.branchName || "").toLowerCase().includes(q);
      const matchesStatus = status === "all" || r.status === status;
      return matchesQ && matchesStatus;
    });
    this.renderBody(list);
  },

  renderBody(list) {
    const tbody = document.getElementById("bpBody");
    if (!tbody) return;
    if (!list.length) {
      tbody.innerHTML = `<tr><td colspan="7" class="empty-state"><i class="fas fa-store"></i><p>No matching branch slots.</p></td></tr>`;
      return;
    }
    const fmt = (d) => (d ? new Date(d).toLocaleDateString() : "—");
    tbody.innerHTML = list
      .map((r) => {
        const badge =
          { Approved: "success", Pending: "warning", Rejected: "danger" }[
            r.status
          ] || "neutral";
        const action =
          r.status === "Pending"
            ? `<button class="btn btn-primary btn-sm" onclick="BranchPurchasesPage.openReview(${r.id}, '${(r.paymentProof || "").replace(/'/g, "\\'")}', '${escapeAttr(r.ownerName)}', '${escapeAttr(r.branchName || "New branch")}')">
                 <i class="fas fa-magnifying-glass"></i> Review
               </button>`
            : `<span class="badge neutral">Processed</span>`;
        return `
          <tr>
            <td>${r.id}</td>
            <td>
              <div style="display:flex; align-items:center; gap:10px;">
                <span class="avatar-sm" style="width:30px; height:30px; font-size:13px;">${(r.ownerName || "?").charAt(0).toUpperCase()}</span>
                <div>
                  <strong>${escapeHtml(r.ownerName || "—")}</strong>
                  <div style="font-size:11px; color:var(--text-secondary);">${escapeHtml(r.ownerEmail || "")}</div>
                </div>
              </div>
            </td>
            <td>${escapeHtml(r.branchName || "—")}</td>
            <td><span class="badge ${badge}">${escapeHtml(r.status || "—")}</span></td>
            <td>${fmt(r.createdOn)}</td>
            <td><strong>Rs ${Number(r.amount || 0).toLocaleString()}</strong></td>
            <td>${action}</td>
          </tr>`;
      })
      .join("");
  },

  openReview(id, proofPath, ownerName, branchName) {
    const proofHtml = proofPath
      ? `<img src="${proofPath}" style="max-width:100%; max-height:400px; border-radius:10px; border:1px solid var(--border);" onerror="this.outerHTML='<div class=&quot;empty-state&quot;><i class=&quot;fas fa-image&quot;></i><p>Could not load payment proof image.</p></div>'"/>`
      : `<div class="empty-state" style="padding:30px;"><i class="fas fa-image"></i><p>No payment proof uploaded.</p></div>`;

    const overlay = document.createElement("div");
    overlay.className = "modal-overlay";
    overlay.id = "bpReviewModal";
    overlay.innerHTML = `
      <div class="modal wide">
        <div class="modal-head">
          <div class="icon-wrap"><i class="fas fa-store"></i></div>
          <div>
            <h3>Review branch payment</h3>
            <p style="margin:2px 0 0; font-size:12px; color:var(--text-secondary);">
              ${escapeHtml(ownerName)} · ${escapeHtml(branchName)}
            </p>
          </div>
          <button class="close" onclick="document.getElementById('bpReviewModal').remove()">
            <i class="fas fa-xmark"></i>
          </button>
        </div>
        <div class="modal-body">${proofHtml}</div>
        <div class="modal-foot">
          <button class="btn btn-ghost" onclick="document.getElementById('bpReviewModal').remove()">Cancel</button>
          <button class="btn btn-danger" id="bpRejectBtn">
            <i class="fas fa-xmark"></i> Reject
          </button>
          <button class="btn btn-success" id="bpApproveBtn">
            <i class="fas fa-check"></i> Approve
          </button>
        </div>
      </div>`;
    document.body.appendChild(overlay);
    document
      .getElementById("bpApproveBtn")
      .addEventListener("click", () => this.decide(id, "approve"));
    document
      .getElementById("bpRejectBtn")
      .addEventListener("click", () => this.decide(id, "reject"));
  },

  decide(id, decision) {
    const endpoint = `/api/v1/system-branch-purchases/${decision}`;
    const modal = document.getElementById("bpReviewModal");
    if (modal)
      modal.querySelectorAll("button").forEach((b) => (b.disabled = true));
    APIClient.post(endpoint, { id })
      .then((res) => {
        if (modal) modal.remove();
        if (window.Toast)
          Toast.success(
            res && res.message
              ? res.message
              : decision === "approve"
                ? "Branch slot approved."
                : "Branch purchase rejected."
          );
        this.load();
      })
      .catch((err) => {
        console.error(err);
        // The API refuses a slot that would push the owner past their plan cap.
        if (window.Toast)
          Toast.error(
            (err && err.message) || "Failed to update the branch purchase."
          );
        if (modal)
          modal.querySelectorAll("button").forEach((b) => (b.disabled = false));
      });
  },
};
