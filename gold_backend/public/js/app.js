// Assan Jewel admin app bootstrap.
(function () {
  // ── Auth guard ────────────────────────────────────────
  const token = localStorage.getItem("jwt_token");
  if (!token) {
    window.location.replace("admin_login.html");
    return;
  }

  function onReady(fn) {
    if (document.readyState === "loading") {
      document.addEventListener("DOMContentLoaded", fn);
    } else {
      fn();
    }
  }

  onReady(() => {
    // Inject user into header
    try {
      const u = JSON.parse(localStorage.getItem("user") || "null");
      if (u && typeof HeaderComponent !== "undefined") {
        HeaderComponent.setUser(u);
      }
    } catch (_) {}

    // Sign-out
    const logoutBtn = document.getElementById("logoutBtn");
    if (logoutBtn) {
      logoutBtn.addEventListener("click", () => {
        localStorage.removeItem("jwt_token");
        localStorage.removeItem("user");
        window.location.replace("admin_login.html");
      });
    }

    // Bootstrap navigation
    if (typeof NavigationManager !== "undefined") {
      NavigationManager.init();
    }
  });
})();
