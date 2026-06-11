// Dashboard — system-wide KPIs + recent activity + pending approvals.
const DashboardPage = {
  render() {
    return `
      <section id="dashboard" class="page-section active">
        <div class="page-header">
          <h2>System overview</h2>
          <p>Live numbers from across every tenant on Assan Jewel.</p>
        </div>

        <!-- KPI strip -->
        <div class="kpi-grid">
          <div class="kpi">
            <div class="label">Shop owners</div>
            <div class="value" id="kpiOwners">—</div>
            <div class="delta" id="kpiOwnersDelta">—</div>
            <div class="icon"><i class="fas fa-users"></i></div>
          </div>
          <div class="kpi">
            <div class="label">Active subscriptions</div>
            <div class="value" id="kpiActiveSubs">—</div>
            <div class="delta" id="kpiSubsDelta">—</div>
            <div class="icon"><i class="fas fa-credit-card"></i></div>
          </div>
          <div class="kpi">
            <div class="label">Pending approvals</div>
            <div class="value" id="kpiPending">—</div>
            <div class="delta">Awaiting review</div>
            <div class="icon"><i class="fas fa-hourglass-half"></i></div>
          </div>
          <div class="kpi">
            <div class="label">Active MRR</div>
            <div class="value" id="kpiMrr">—</div>
            <div class="delta" id="kpiMrrDelta">Last 30 days revenue</div>
            <div class="icon"><i class="fas fa-coins"></i></div>
          </div>
        </div>

        <!-- Two-column layout -->
        <div class="split-2">
          <!-- Pending approvals -->
          <div class="card">
            <div class="card-h">
              <h3>Pending payment approvals</h3>
              <a href="#subscriptions" class="btn btn-ghost btn-sm" id="viewAllPending">
                View all <i class="fas fa-arrow-right"></i>
              </a>
            </div>
            <div id="pendingList"></div>
          </div>

          <!-- Plan mix -->
          <div class="card">
            <div class="card-h">
              <h3>Plan distribution</h3>
            </div>
            <div id="planMix"></div>
          </div>
        </div>

        <!-- Recent owners -->
        <div class="card" style="margin-top:18px;">
          <div class="card-h">
            <h3>Recent owner signups</h3>
            <a href="#users" class="btn btn-ghost btn-sm">
              All owners <i class="fas fa-arrow-right"></i>
            </a>
          </div>
          <div id="recentOwnersList"></div>
        </div>
      </section>
    `;
  },

  ensureMounted() {
    const main = document.getElementById("main-content");
    if (!main || document.getElementById("dashboard")) return;
    main.insertAdjacentHTML("beforeend", this.render());
  },

  load() {
    APIClient.get("/api/v1/system-stats")
      .then((res) => {
        const d = res.data || {};
        this.renderKpis(d);
        this.renderPending(d.pendingApprovals || []);
        this.renderPlanMix(d.planMix || []);
        this.renderRecent(d.recentOwners || []);
      })
      .catch((err) => {
        console.error(err);
        if (window.Toast) Toast.error("Failed to load stats");
      });
  },

  renderKpis(d) {
    const o = d.owners || {};
    const s = d.subscriptions || {};
    const r = d.revenue || {};
    document.getElementById("kpiOwners").textContent = o.total ?? 0;
    document.getElementById("kpiOwnersDelta").textContent = `${o.newLast30 ?? 0} new in last 30 days`;
    document.getElementById("kpiActiveSubs").textContent = s.active ?? 0;
    document.getElementById("kpiSubsDelta").textContent =
      `${s.pending ?? 0} pending · ${s.expired ?? 0} expired`;
    document.getElementById("kpiPending").textContent = s.pending ?? 0;
    document.getElementById("kpiMrr").textContent =
      "Rs " + Number(r.active_mrr || 0).toLocaleString();
    document.getElementById("kpiMrrDelta").textContent =
      `Rs ${Number(r.last30 || 0).toLocaleString()} in last 30 days`;
  },

  renderPending(rows) {
    const c = document.getElementById("pendingList");
    if (!rows.length) {
      c.innerHTML = `
        <div class="empty-state" style="padding:30px 10px;">
          <i class="fas fa-check-circle"></i>
          <p>No pending approvals.</p>
        </div>`;
      return;
    }
    c.innerHTML = rows
      .map(
        (r) => `
        <div class="list-row">
          <div class="avatar-sm">${(r.userName || "?").charAt(0).toUpperCase()}</div>
          <div class="meta">
            <div class="title">${escapeHtml(r.userName || "Unknown owner")}</div>
            <div class="subtitle">${escapeHtml(r.planName || "Plan")} · Rs ${Number(r.price || 0).toLocaleString()}</div>
          </div>
          <a class="btn btn-primary btn-sm" href="#subscriptions">
            <i class="fas fa-magnifying-glass"></i> Review
          </a>
        </div>`
      )
      .join("");
  },

  renderPlanMix(rows) {
    const c = document.getElementById("planMix");
    if (!rows.length) {
      c.innerHTML = `<div class="empty-state" style="padding:20px 0;">No plans yet.</div>`;
      return;
    }
    const total = rows.reduce((sum, p) => sum + Number(p.activeCount || 0), 0) || 1;
    c.innerHTML = rows
      .map((p) => {
        const count = Number(p.activeCount || 0);
        const pct = Math.round((count / total) * 100);
        return `
          <div style="margin-bottom:14px;">
            <div style="display:flex; justify-content:space-between; align-items:center; margin-bottom:6px;">
              <span style="font-size:13px; font-weight:600;">${escapeHtml(p.name || "Plan")}</span>
              <span style="font-size:12px; color:var(--text-secondary);">${count} · ${pct}%</span>
            </div>
            <div style="height:6px; background:var(--surface2); border-radius:8px; overflow:hidden;">
              <div style="height:100%; width:${pct}%; background:linear-gradient(135deg,var(--gold500),var(--gold700));"></div>
            </div>
          </div>`;
      })
      .join("");
  },

  renderRecent(rows) {
    const c = document.getElementById("recentOwnersList");
    if (!rows.length) {
      c.innerHTML = `<div class="empty-state" style="padding:30px 10px;"><i class="fas fa-users"></i><p>No owners yet.</p></div>`;
      return;
    }
    c.innerHTML = rows
      .map(
        (r) => `
        <div class="list-row">
          <div class="avatar-sm">${(r.name || "?").charAt(0).toUpperCase()}</div>
          <div class="meta">
            <div class="title">${escapeHtml(r.name || "Owner")}</div>
            <div class="subtitle">${escapeHtml(r.email || "—")} · ${new Date(r.createdOn).toLocaleDateString()}</div>
          </div>
          <span class="badge ${statusClass(r.status)}">${statusLabel(r.status)}</span>
        </div>`
      )
      .join("");
  },
};

function escapeHtml(s) {
  return String(s ?? "")
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;");
}
function statusClass(status) {
  const s = String(status || "").toLowerCase();
  if (s === "active" || s === "1") return "success";
  if (s === "pending") return "warning";
  return "neutral";
}
function statusLabel(status) {
  const s = String(status || "").toLowerCase();
  if (s === "active" || s === "1") return "Active";
  if (s === "pending") return "Pending";
  if (s === "inactive" || s === "0") return "Disabled";
  return String(status || "—");
}
