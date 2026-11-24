// Owners (tenants) — list, search, toggle active/inactive.
const UsersPage = {
  rows: [],

  render() {
    return `
      <section id="users" class="page-section">
        <div class="page-header">
          <h2>Shop owners</h2>
          <p>Every tenant on the platform. Toggle to disable an owner without deleting their data.</p>
        </div>

        <div class="table-wrap">
          <div class="table-toolbar">
            <div class="search">
              <i class="fas fa-magnifying-glass"></i>
              <input id="ownersSearch" placeholder="Search by name, email, shop or number…" oninput="UsersPage.applyFilter()"/>
            </div>
            <select id="ownersStatus" onchange="UsersPage.applyFilter()">
              <option value="all">All statuses</option>
              <option value="active">Active</option>
              <option value="inactive">Disabled</option>
            </select>
            <button class="btn btn-ghost btn-sm" onclick="UsersPage.load()">
              <i class="fas fa-rotate-right"></i> Refresh
            </button>
          </div>
          <table class="data-table">
            <thead>
              <tr>
                <th style="width:50px;">#</th>
                <th>Owner</th>
                <th>Shop</th>
                <th>Email</th>
                <th>WhatsApp</th>
                <th>Role</th>
                <th>Status</th>
                <th>Joined</th>
                <th style="width:200px;">Actions</th>
              </tr>
            </thead>
            <tbody id="ownersBody">
              <tr><td colspan="9" class="spinner-row"><i class="fas fa-spinner fa-spin"></i> Loading…</td></tr>
            </tbody>
          </table>
        </div>
      </section>
    `;
  },

  ensureMounted() {
    const main = document.getElementById("main-content");
    if (!main || document.getElementById("users")) return;
    main.insertAdjacentHTML("beforeend", this.render());
  },

  load() {
    APIClient.get("/api/v1/system-owners")
      .then((res) => {
        this.rows = res.data || [];
        this.applyFilter();
      })
      .catch((err) => {
        console.error(err);
        const tb = document.getElementById("ownersBody");
        if (tb)
          tb.innerHTML = `<tr><td colspan="9" class="empty-state"><i class="fas fa-triangle-exclamation"></i><p>Failed to load owners.</p></td></tr>`;
      });
  },

  applyFilter() {
    const q = (document.getElementById("ownersSearch")?.value || "")
      .trim()
      .toLowerCase();
    const status = document.getElementById("ownersStatus")?.value || "all";
    const list = this.rows.filter((r) => {
      const matchesQ =
        !q ||
        (r.name || "").toLowerCase().includes(q) ||
        (r.email || "").toLowerCase().includes(q) ||
        (r.shopName || "").toLowerCase().includes(q) ||
        (r.shopPhone || "").toLowerCase().includes(q);
      const s = String(r.status || "").toLowerCase();
      const isActive = s === "active" || s === "1";
      const matchesStatus =
        status === "all" ||
        (status === "active" && isActive) ||
        (status === "inactive" && !isActive);
      return matchesQ && matchesStatus;
    });
    this.renderBody(list);
  },

  // Renders the owner's WhatsApp number as plain, formatted text that still
  // opens a chat on click. Local numbers ("03001234567") are dialled as
  // Pakistani (+92); anything already carrying a country code is left alone.
  whatsappLink(phone) {
    const raw = String(phone || "").trim();
    if (!raw) return "—";
    let digits = raw.replace(/[^\d+]/g, "");
    if (digits.startsWith("+")) digits = digits.slice(1);
    else if (digits.startsWith("0")) digits = `92${digits.slice(1)}`;
    if (digits.length < 7) return escapeHtml(raw);
    const local = raw.replace(/[^\d]/g, "");
    const pretty = /^03\d{9}$/.test(local)
      ? `${local.slice(0, 4)} ${local.slice(4)}`
      : raw;
    return `<a href="https://wa.me/${digits}" target="_blank" rel="noopener"
        title="Open WhatsApp chat"
        style="color:inherit; text-decoration:none; white-space:nowrap;">
      <i class="fab fa-whatsapp" style="color:#25D366;"></i> ${escapeHtml(pretty)}
    </a>`;
  },

  renderBody(list) {
    const tbody = document.getElementById("ownersBody");
    if (!tbody) return;
    if (!list.length) {
      tbody.innerHTML = `<tr><td colspan="9" class="empty-state"><i class="fas fa-users"></i><p>No matching owners.</p></td></tr>`;
      return;
    }
    tbody.innerHTML = list
      .map((u) => {
        const s = String(u.status || "").toLowerCase();
        const isActive = s === "active" || s === "1";
        const badgeClass = isActive ? "success" : "neutral";
        const badgeLabel = isActive ? "Active" : "Disabled";
        const toggleLabel = isActive ? "Disable" : "Enable";
        const toggleClass = isActive ? "btn-danger" : "btn-success";
        const newStatus = isActive ? "inactive" : "active";
        return `
          <tr>
            <td>${u.id}</td>
            <td>
              <div style="display:flex; align-items:center; gap:10px;">
                <span class="avatar-sm" style="width:30px; height:30px; font-size:13px;">${(u.name || "?").charAt(0).toUpperCase()}</span>
                <strong>${escapeHtml(u.name || "—")}</strong>
              </div>
            </td>
            <td>
              ${u.shopName ? `<strong>${escapeHtml(u.shopName)}</strong>` : "—"}
              ${u.shopAddress ? `<div style="font-size:12px; color:var(--text-secondary);">${escapeHtml(u.shopAddress)}</div>` : ""}
            </td>
            <td>${escapeHtml(u.email || "—")}</td>
            <td>${UsersPage.whatsappLink(u.shopPhone)}</td>
            <td><span class="badge gold">${escapeHtml(u.role || "owner")}</span></td>
            <td><span class="badge ${badgeClass}">${badgeLabel}</span></td>
            <td>${u.createdOn ? new Date(u.createdOn).toLocaleDateString() : "—"}</td>
            <td style="white-space:nowrap;">
              <button class="btn btn-ghost btn-sm" onclick="UsersPage.openEdit(${u.id})">
                <i class="fas fa-pen"></i> View / Edit
              </button>
              <button class="btn ${toggleClass} btn-sm" onclick="UsersPage.toggle(${u.id}, '${newStatus}')">
                <i class="fas fa-power-off"></i> ${toggleLabel}
              </button>
            </td>
          </tr>`;
      })
      .join("");
  },

  openEdit(id) {
    APIClient.get(`/api/v1/system-owners/${id}`)
      .then((res) => this._editForm(res.data))
      .catch((err) => {
        console.error(err);
        if (window.Toast) Toast.error("Failed to load owner.");
      });
  },

  _editForm({ owner, shop, subscription, plans }) {
    const a = (v) => escapeAttr(v == null ? "" : String(v));
    const sub = subscription;
    const day = (d) => (d ? String(d).slice(0, 10) : "");
    const statuses = ["Active", "Pending", "Grace", "Expired", "Rejected", "Cancelled"];
    const overlay = document.createElement("div");
    overlay.className = "modal-overlay";
    overlay.id = "ownerFormModal";
    overlay.innerHTML = `
      <div class="modal">
        <div class="modal-head">
          <div class="icon-wrap"><i class="fas fa-store"></i></div>
          <h3>Shop owner #${owner.id}</h3>
          <button class="close" onclick="document.getElementById('ownerFormModal').remove()">
            <i class="fas fa-xmark"></i>
          </button>
        </div>
        <div class="modal-body">
          <form id="ownerForm">
            <div class="form-grid">
              <div class="field"><label>Owner name *</label><input id="ow_name" required value="${a(owner.name)}"/></div>
              <div class="field"><label>Email *</label><input id="ow_email" type="email" required value="${a(owner.email)}"/></div>
              <div class="field"><label>Shop name</label><input id="ow_shopName" value="${a(shop.shopName)}"/></div>
              <div class="field"><label>WhatsApp / phone</label><input id="ow_shopPhone" value="${a(shop.shopPhone)}"/></div>
              <div class="field full"><label>Shop address</label><input id="ow_shopAddress" value="${a(shop.shopAddress)}"/></div>
              ${sub ? `
              <div class="field"><label>Plan</label>
                <select id="ow_planId">${plans.map((p) => `<option value="${p.id}" ${p.id === sub.planId ? "selected" : ""}>${escapeHtml(p.name)}</option>`).join("")}</select>
              </div>
              <div class="field"><label>Subscription status</label>
                <select id="ow_subStatus">${statuses.map((st) => `<option ${st === sub.status ? "selected" : ""}>${st}</option>`).join("")}</select>
              </div>
              <div class="field"><label>Start date</label><input value="${day(sub.startDate)}" disabled/></div>
              <div class="field"><label>Expiry date</label><input id="ow_endDate" type="date" value="${day(sub.endDate)}"/></div>
              ` : `<div class="field full"><label>Subscription</label><p style="margin:0; color:var(--text-secondary);">No subscription yet.</p></div>`}
            </div>
          </form>
        </div>
        <div class="modal-foot">
          <button class="btn btn-ghost" onclick="document.getElementById('ownerFormModal').remove()">Cancel</button>
          <button class="btn btn-primary" id="ownerSubmitBtn"><i class="fas fa-check"></i> Save</button>
        </div>
      </div>`;
    document.body.appendChild(overlay);
    document.getElementById("ownerSubmitBtn").onclick = () => {
      const v = (id) => document.getElementById(id)?.value?.trim() ?? "";
      const body = {
        name: v("ow_name"),
        email: v("ow_email"),
        shopName: v("ow_shopName"),
        shopPhone: v("ow_shopPhone"),
        shopAddress: v("ow_shopAddress"),
      };
      if (sub) {
        body.subscription = {
          id: sub.id,
          planId: v("ow_planId"),
          status: v("ow_subStatus"),
          endDate: v("ow_endDate") || null,
        };
      }
      APIClient.put(`/api/v1/system-owners/${owner.id}`, body)
        .then(() => {
          overlay.remove();
          if (window.Toast) Toast.success("Owner updated.");
          this.load();
        })
        .catch((err) => {
          console.error(err);
          if (window.Toast) Toast.error(err?.message || "Failed to update owner.");
        });
    };
  },

  toggle(id, status) {
    APIClient.post("/api/v1/system-owners/status", { id, status })
      .then(() => {
        if (window.Toast)
          Toast.success(
            `Owner ${status === "active" ? "enabled" : "disabled"}.`
          );
        this.load();
      })
      .catch((err) => {
        console.error(err);
        if (window.Toast) Toast.error("Failed to update status.");
      });
  },
};
