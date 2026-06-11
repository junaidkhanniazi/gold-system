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
              <input id="ownersSearch" placeholder="Search by name or email…" oninput="UsersPage.applyFilter()"/>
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
                <th>Email</th>
                <th>Role</th>
                <th>Status</th>
                <th>Joined</th>
                <th style="width:140px;">Actions</th>
              </tr>
            </thead>
            <tbody id="ownersBody">
              <tr><td colspan="7" class="spinner-row"><i class="fas fa-spinner fa-spin"></i> Loading…</td></tr>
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
          tb.innerHTML = `<tr><td colspan="7" class="empty-state"><i class="fas fa-triangle-exclamation"></i><p>Failed to load owners.</p></td></tr>`;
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
        (r.email || "").toLowerCase().includes(q);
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

  renderBody(list) {
    const tbody = document.getElementById("ownersBody");
    if (!tbody) return;
    if (!list.length) {
      tbody.innerHTML = `<tr><td colspan="7" class="empty-state"><i class="fas fa-users"></i><p>No matching owners.</p></td></tr>`;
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
            <td>${escapeHtml(u.email || "—")}</td>
            <td><span class="badge gold">${escapeHtml(u.role || "owner")}</span></td>
            <td><span class="badge ${badgeClass}">${badgeLabel}</span></td>
            <td>${u.createdOn ? new Date(u.createdOn).toLocaleDateString() : "—"}</td>
            <td>
              <button class="btn ${toggleClass} btn-sm" onclick="UsersPage.toggle(${u.id}, '${newStatus}')">
                <i class="fas fa-power-off"></i> ${toggleLabel}
              </button>
            </td>
          </tr>`;
      })
      .join("");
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
