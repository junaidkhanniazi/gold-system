// Sidebar — Modern Atelier admin navigation.
const SidebarComponent = {
  items: [
    {
      section: "Overview",
      links: [
        { id: "dashboard", label: "Dashboard", icon: "fas fa-gauge-high" },
      ],
    },
    {
      section: "Tenants",
      links: [
        { id: "users", label: "Shop owners", icon: "fas fa-users" },
        {
          id: "subscriptions",
          label: "Subscriptions",
          icon: "fas fa-credit-card",
        },
        {
          id: "branch-purchases",
          label: "Branch slots",
          icon: "fas fa-store",
        },
        { id: "plans", label: "Plans", icon: "fas fa-tags" },
      ],
    },
    {
      section: "Content",
      links: [
        { id: "blogs", label: "Blog posts", icon: "fas fa-feather" },
      ],
    },
    {
      section: "System",
      links: [
        { id: "releases", label: "Desktop releases", icon: "fas fa-cloud-arrow-up" },
        { id: "settings", label: "Profile & security", icon: "fas fa-user-shield" },
      ],
    },
  ],

  render() {
    let html = `
      <div class="sidebar-brand">
        <div class="sidebar-brand-mark">A</div>
        <div class="sidebar-brand-name">
          <span class="name">Assan Jewel</span>
          <span class="role">Super Admin</span>
        </div>
      </div>
      <nav class="sidebar-nav" id="sidebarNav">
    `;
    this.items.forEach((group) => {
      html += `<div class="sidebar-section-label">${group.section}</div>`;
      group.links.forEach((link, idx) => {
        const active = group.section === "Overview" && idx === 0 ? "active" : "";
        html += `
          <a href="#${link.id}" class="nav-link ${active}" data-section="${link.id}">
            <i class="${link.icon}"></i>
            <span>${link.label}</span>
          </a>
        `;
      });
    });
    html += `
      </nav>
      <div class="sidebar-footer">
        <button class="logout-btn" id="logoutBtn">
          <i class="fas fa-right-from-bracket"></i> Sign out
        </button>
      </div>
    `;
    return html;
  },

  init() {
    const c = document.getElementById("sidebar-container");
    if (!c) return;
    c.innerHTML = this.render();
    this.attachEventListeners();
  },

  attachEventListeners() {
    document.querySelectorAll(".nav-link").forEach((link) => {
      link.addEventListener("click", (e) => {
        e.preventDefault();
        const id = e.currentTarget.dataset.section;
        this.setActive(id);
        if (typeof NavigationManager !== "undefined")
          NavigationManager.showSection(id);
      });
    });
  },

  setActive(id) {
    document
      .querySelectorAll(".nav-link")
      .forEach((l) => l.classList.remove("active"));
    const el = document.querySelector(`.nav-link[data-section="${id}"]`);
    if (el) el.classList.add("active");
  },
};

document.addEventListener("DOMContentLoaded", () => SidebarComponent.init());
