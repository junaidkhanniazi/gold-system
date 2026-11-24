// Routes hash → page section + triggers data load.
const NavigationManager = {
  currentSection: "dashboard",

  init() {
    // Honour deep-link hash on first load
    const initial = window.location.hash.replace("#", "") || "dashboard";
    this.showSection(initial);

    window.addEventListener("hashchange", () => {
      const id = window.location.hash.replace("#", "") || "dashboard";
      this.showSection(id);
    });
  },

  showSection(sectionId) {
    // Mount (and start loading) first: a page's section only exists after
    // ensureMounted(), so activating before it left the first visit blank.
    this.currentSection = sectionId;
    this.loadSectionData(sectionId);

    document
      .querySelectorAll(".page-section")
      .forEach((s) => s.classList.remove("active"));
    const sec = document.getElementById(sectionId);
    if (sec) sec.classList.add("active");

    if (typeof SidebarComponent !== "undefined")
      SidebarComponent.setActive(sectionId);
    if (typeof HeaderComponent !== "undefined")
      HeaderComponent.setActiveSection(sectionId);
  },

  loadSectionData(sectionId) {
    switch (sectionId) {
      case "dashboard":
        if (typeof DashboardPage !== "undefined") {
          DashboardPage.ensureMounted();
          DashboardPage.load();
        }
        break;
      case "users":
        if (typeof UsersPage !== "undefined") {
          UsersPage.ensureMounted();
          UsersPage.load();
        }
        break;
      case "subscriptions":
        if (typeof SubscriptionsPage !== "undefined") {
          SubscriptionsPage.ensureMounted();
          SubscriptionsPage.load();
        }
        break;
      case "branch-purchases":
        if (typeof BranchPurchasesPage !== "undefined") {
          BranchPurchasesPage.ensureMounted();
          BranchPurchasesPage.load();
        }
        break;
      case "plans":
        if (typeof PlansPage !== "undefined") {
          PlansPage.ensureMounted();
          PlansPage.load();
        }
        break;
      case "releases":
        if (typeof ReleasesPage !== "undefined") {
          ReleasesPage.ensureMounted();
          ReleasesPage.load();
        }
        break;
      case "blogs":
        if (typeof BlogsPage !== "undefined") {
          BlogsPage.ensureMounted();
          BlogsPage.load();
        }
        break;
      case "settings":
        if (typeof SettingsPage !== "undefined") {
          SettingsPage.ensureMounted();
          SettingsPage.load();
        }
        break;
    }
  },
};
