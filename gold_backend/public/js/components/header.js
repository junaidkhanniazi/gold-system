// Top header — page title + user chip.
const HeaderComponent = {
  titles: {
    dashboard: { title: "Dashboard", subtitle: "System overview" },
    users: { title: "Shop owners", subtitle: "Tenant accounts & status" },
    subscriptions: {
      title: "Subscriptions",
      subtitle: "Approve, reject, and monitor billing",
    },
    plans: { title: "Plans", subtitle: "Pricing tiers and quotas" },
    releases: {
      title: "Desktop releases",
      subtitle: "Manage installer downloads & auto-update",
    },
    settings: { title: "Profile & security", subtitle: "Your admin account" },
    "branch-purchases": { title: "Branch slots", subtitle: "Extra branch purchases" },
    blogs: { title: "Blog posts", subtitle: "Marketing site articles" },
    analytics: { title: "Analytics", subtitle: "Platform usage" },
  },

  render() {
    return `
      <div>
        <h1 id="headerTitle">Dashboard</h1>
        <p style="margin:2px 0 0; color:var(--text-secondary); font-size:13px;" id="headerSubtitle">System overview</p>
      </div>
      <div class="header-right">
        <div class="user-chip">
          <span class="avatar" id="userInitial">A</span>
          <div class="meta">
            <div class="name" id="userName">Admin</div>
            <div class="role" id="userEmail">admin@example.com</div>
          </div>
        </div>
      </div>
    `;
  },

  init() {
    const c = document.getElementById("header-container");
    if (!c) return;
    c.innerHTML = this.render();
  },

  setActiveSection(sectionId) {
    const meta = this.titles[sectionId];
    if (!meta) return;
    const t = document.getElementById("headerTitle");
    const s = document.getElementById("headerSubtitle");
    if (t) t.textContent = meta.title;
    if (s) s.textContent = meta.subtitle;
  },

  setUser(user) {
    if (!user) return;
    const name = document.getElementById("userName");
    const email = document.getElementById("userEmail");
    const initial = document.getElementById("userInitial");
    if (name) name.textContent = user.name || "Admin";
    if (email) email.textContent = user.email || "—";
    if (initial)
      initial.textContent = (user.name || "A").trim().charAt(0).toUpperCase();
  },
};

document.addEventListener("DOMContentLoaded", () => HeaderComponent.init());
