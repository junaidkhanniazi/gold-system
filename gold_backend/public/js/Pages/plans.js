// Plans — CRUD for subscription tiers.
const PlansPage = {
  rows: [],

  render() {
    return `
      <section id="plans" class="page-section">
        <div class="page-header" style="display:flex; justify-content:space-between; align-items:flex-start;">
          <div>
            <h2>Subscription plans</h2>
            <p>Manage pricing tiers and basic feature flags.</p>
          </div>
          <button class="btn btn-primary" onclick="PlansPage.openCreate()">
            <i class="fas fa-plus"></i> New plan
          </button>
        </div>

        <div class="table-wrap">
          <div class="table-toolbar">
            <div class="search">
              <i class="fas fa-magnifying-glass"></i>
              <input id="planSearch" placeholder="Search plans…" oninput="PlansPage.applyFilter()"/>
            </div>
            <button class="btn btn-ghost btn-sm" onclick="PlansPage.load()">
              <i class="fas fa-rotate-right"></i> Refresh
            </button>
          </div>
          <table class="data-table">
            <thead>
              <tr>
                <th style="width:50px;">#</th>
                <th>Plan</th>
                <th>Price</th>
                <th>Duration</th>
                <th>Type</th>
                <th>Online backup</th>
                <th>Status</th>
                <th style="width:180px;">Actions</th>
              </tr>
            </thead>
            <tbody id="plansBody">
              <tr><td colspan="8" class="spinner-row"><i class="fas fa-spinner fa-spin"></i> Loading…</td></tr>
            </tbody>
          </table>
        </div>
      </section>
    `;
  },

  ensureMounted() {
    const main = document.getElementById("main-content");
    if (!main || document.getElementById("plans")) return;
    main.insertAdjacentHTML("beforeend", this.render());
  },

  load() {
    APIClient.get("/api/v1/system-plans")
      .then((res) => {
        this.rows = res.data || res.plans || [];
        this.applyFilter();
      })
      .catch((err) => {
        console.error(err);
        const tb = document.getElementById("plansBody");
        if (tb)
          tb.innerHTML = `<tr><td colspan="8" class="empty-state"><i class="fas fa-triangle-exclamation"></i><p>Failed to load plans.</p></td></tr>`;
      });
  },

  applyFilter() {
    const q = (document.getElementById("planSearch")?.value || "")
      .trim()
      .toLowerCase();
    const list = q
      ? this.rows.filter((r) => (r.name || "").toLowerCase().includes(q))
      : this.rows;
    this.renderBody(list);
  },

  renderBody(list) {
    const tbody = document.getElementById("plansBody");
    if (!tbody) return;
    if (!list.length) {
      tbody.innerHTML = `<tr><td colspan="8" class="empty-state"><i class="fas fa-tags"></i><p>No plans yet.</p></td></tr>`;
      return;
    }
    tbody.innerHTML = list
      .map((p) => {
        const statusBadge =
          p.status === 1 || p.status === "1"
            ? `<span class="badge success">Active</span>`
            : `<span class="badge neutral">Disabled</span>`;
        const backupBadge = p.hasOnlineBackup
          ? `<span class="badge gold">Online backup</span>`
          : `<span class="badge neutral">—</span>`;
        return `
          <tr>
            <td>${p.id}</td>
            <td>
              <strong>${escapeHtml(p.name || "—")}</strong>
              ${p.isDefault ? ' <span class="badge gold">Default</span>' : ""}
            </td>
            <td><strong>Rs ${Number(p.price || 0).toLocaleString()}</strong></td>
            <td>${p.durationDays || "—"} days</td>
            <td>${escapeHtml(p.type || "—")}</td>
            <td>${backupBadge}</td>
            <td>${statusBadge}</td>
            <td style="white-space:nowrap;">
              <button class="btn btn-ghost btn-sm" onclick="PlansPage.openEdit(${p.id})">
                <i class="fas fa-pen"></i> Edit
              </button>
              <button class="btn btn-danger btn-sm" onclick="PlansPage.confirmDelete(${p.id}, '${escapeAttr(p.name)}')">
                <i class="fas fa-trash"></i>
              </button>
            </td>
          </tr>`;
      })
      .join("");
  },

  openCreate() {
    this._openForm({});
  },

  openEdit(id) {
    const plan = this.rows.find((r) => r.id === id);
    if (!plan) return;
    this._openForm(plan);
  },

  _openForm(plan) {
    const isEdit = !!plan.id;
    const f = (v) => (v == null ? "" : v);
    const overlay = document.createElement("div");
    overlay.className = "modal-overlay";
    overlay.id = "planFormModal";
    overlay.innerHTML = `
      <div class="modal">
        <div class="modal-head">
          <div class="icon-wrap"><i class="fas fa-tag"></i></div>
          <h3>${isEdit ? "Edit plan" : "New plan"}</h3>
          <button class="close" onclick="document.getElementById('planFormModal').remove()">
            <i class="fas fa-xmark"></i>
          </button>
        </div>
        <div class="modal-body">
          <form id="planForm">
            <div class="form-grid">
              <div class="field full">
                <label>Plan name *</label>
                <input id="pn_name" required value="${escapeAttr(f(plan.name))}" placeholder="e.g. Pro"/>
              </div>
              <div class="field">
                <label>Price (PKR) *</label>
                <input id="pn_price" type="number" step="0.01" required value="${f(plan.price)}" placeholder="0"/>
              </div>
              <div class="field">
                <label>Was price (PKR)</label>
                <input id="pn_compareAtPrice" type="number" step="0.01" value="${f(plan.compareAtPrice)}" placeholder="Leave blank for no discount"/>
              </div>
              <div class="field">
                <label>Duration (days) *</label>
                <input id="pn_durationDays" type="number" required value="${f(plan.durationDays)}" placeholder="30"/>
              </div>
              <div class="field">
                <label>Billing type</label>
                <select id="pn_type">
                  <option value="free" ${plan.type === "free" ? "selected" : ""}>free</option>
                  <option value="monthly" ${!plan.type || plan.type === "monthly" ? "selected" : ""}>monthly</option>
                  <option value="yearly" ${plan.type === "yearly" ? "selected" : ""}>yearly</option>
                  <option value="lifetime" ${plan.type === "lifetime" ? "selected" : ""}>lifetime</option>
                </select>
              </div>
              <div class="field">
                <label>Default plan?</label>
                <select id="pn_isDefault">
                  <option value="0" ${!plan.isDefault ? "selected" : ""}>No</option>
                  <option value="1" ${plan.isDefault ? "selected" : ""}>Yes</option>
                </select>
              </div>
              <div class="field">
                <label>Online backup</label>
                <select id="pn_hasOnlineBackup">
                  <option value="0" ${!plan.hasOnlineBackup ? "selected" : ""}>No</option>
                  <option value="1" ${plan.hasOnlineBackup ? "selected" : ""}>Yes</option>
                </select>
              </div>
              <div class="field">
                <label>Status</label>
                <select id="pn_status">
                  <option value="1" ${plan.status !== 0 && plan.status !== "0" ? "selected" : ""}>Active</option>
                  <option value="0" ${plan.status === 0 || plan.status === "0" ? "selected" : ""}>Disabled</option>
                </select>
              </div>
            </div>
          </form>
        </div>
        <div class="modal-foot">
          <button class="btn btn-ghost" onclick="document.getElementById('planFormModal').remove()">Cancel</button>
          <button class="btn btn-primary" id="planSubmitBtn">
            <i class="fas fa-check"></i> ${isEdit ? "Save changes" : "Create plan"}
          </button>
        </div>
      </div>`;
    document.body.appendChild(overlay);
    document
      .getElementById("planSubmitBtn")
      .addEventListener("click", () =>
        isEdit ? this.submitEdit(plan.id) : this.submitCreate()
      );
  },

  collectForm() {
    const get = (id) => document.getElementById(id)?.value;
    return {
      name: get("pn_name"),
      price: Number(get("pn_price")) || 0,
      // Blank means "no struck-through price", so send null rather than 0.
      compareAtPrice: get("pn_compareAtPrice") === "" ? null : Number(get("pn_compareAtPrice")),
      durationDays: Number(get("pn_durationDays")) || 0,
      type: get("pn_type"),
      isDefault: get("pn_isDefault") === "1",
      hasOnlineBackup: get("pn_hasOnlineBackup") === "1",
      status: Number(get("pn_status")),
    };
  },

  submitCreate() {
    const payload = this.collectForm();
    if (!payload.name) return Toast.error("Plan name is required.");
    APIClient.post("/api/v1/system-plans", payload)
      .then(() => {
        document.getElementById("planFormModal")?.remove();
        Toast.success("Plan created.");
        this.load();
      })
      .catch((err) => {
        console.error(err);
        Toast.error("Failed to create plan.");
      });
  },

  submitEdit(id) {
    const payload = this.collectForm();
    APIClient.put(`/api/v1/system-plans/${id}`, payload)
      .then(() => {
        document.getElementById("planFormModal")?.remove();
        Toast.success("Plan saved.");
        this.load();
      })
      .catch((err) => {
        console.error(err);
        Toast.error("Failed to save plan.");
      });
  },

  confirmDelete(id, name) {
    if (!confirm(`Delete plan "${name}"? This is irreversible.`)) return;
    APIClient.delete(`/api/v1/system-plans/${id}`)
      .then(() => {
        Toast.success("Plan deleted.");
        this.load();
      })
      .catch((err) => {
        console.error(err);
        Toast.error(
          err?.message ||
            "Cannot delete a plan that has subscriptions attached."
        );
      });
  },
};
