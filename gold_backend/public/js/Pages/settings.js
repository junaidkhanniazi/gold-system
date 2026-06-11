// Profile & security — admin's own account.
const SettingsPage = {
  render() {
    return `
      <section id="settings" class="page-section">
        <div class="page-header">
          <h2>Profile &amp; security</h2>
          <p>Update your name, email, and password.</p>
        </div>

        <div class="split-2">
          <!-- Profile card -->
          <div class="card">
            <div class="card-h">
              <h3>Profile</h3>
              <span class="badge gold">Super admin</span>
            </div>
            <form id="profileForm">
              <div class="form-grid">
                <div class="field full">
                  <label>Full name</label>
                  <input id="pf_name" placeholder="Your name" required/>
                </div>
                <div class="field full">
                  <label>Email address</label>
                  <input id="pf_email" type="email" placeholder="you@example.com" required/>
                </div>
              </div>
              <div style="margin-top:18px; display:flex; gap:10px; justify-content:flex-end;">
                <button type="submit" class="btn btn-primary" id="profileSubmit">
                  <i class="fas fa-check"></i> Save profile
                </button>
              </div>
            </form>
          </div>

          <!-- Password card -->
          <div class="card">
            <div class="card-h">
              <h3>Change password</h3>
            </div>
            <form id="passwordForm">
              <div class="form-grid">
                <div class="field full">
                  <label>Current password</label>
                  <input id="pw_current" type="password" required minlength="6" autocomplete="current-password"/>
                </div>
                <div class="field full">
                  <label>New password</label>
                  <input id="pw_new" type="password" required minlength="6" autocomplete="new-password"/>
                </div>
                <div class="field full">
                  <label>Confirm new password</label>
                  <input id="pw_confirm" type="password" required minlength="6" autocomplete="new-password"/>
                </div>
              </div>
              <div style="margin-top:18px; display:flex; gap:10px; justify-content:flex-end;">
                <button type="submit" class="btn btn-primary" id="passwordSubmit">
                  <i class="fas fa-key"></i> Update password
                </button>
              </div>
            </form>
          </div>
        </div>
      </section>
    `;
  },

  ensureMounted() {
    const main = document.getElementById("main-content");
    if (!main || document.getElementById("settings")) return;
    main.insertAdjacentHTML("beforeend", this.render());
    document
      .getElementById("profileForm")
      .addEventListener("submit", (e) => this.submitProfile(e));
    document
      .getElementById("passwordForm")
      .addEventListener("submit", (e) => this.submitPassword(e));
  },

  load() {
    // Hydrate the profile form from the cached user (set by app.js on
    // bootstrap). The backend has no GET /admin/me yet — name/email are
    // available from the JWT-decode flow already.
    const userStr = localStorage.getItem("user");
    if (!userStr) return;
    try {
      const u = JSON.parse(userStr);
      const name = document.getElementById("pf_name");
      const email = document.getElementById("pf_email");
      if (name) name.value = u.name || "";
      if (email) email.value = u.email || "";
    } catch (_) {}
  },

  submitProfile(e) {
    e.preventDefault();
    const name = document.getElementById("pf_name").value.trim();
    const email = document.getElementById("pf_email").value.trim();
    const btn = document.getElementById("profileSubmit");
    if (!name || !email) return Toast.error("Name and email are required.");
    btn.disabled = true;
    btn.innerHTML = '<i class="fas fa-spinner fa-spin"></i> Saving…';
    APIClient.put("/api/v1/system-profile/update", { name, email })
      .then((res) => {
        Toast.success("Profile updated.");
        if (res.user) {
          localStorage.setItem("user", JSON.stringify(res.user));
          if (typeof HeaderComponent !== "undefined")
            HeaderComponent.setUser(res.user);
        }
      })
      .catch((err) => {
        console.error(err);
        Toast.error("Failed to update profile.");
      })
      .finally(() => {
        btn.disabled = false;
        btn.innerHTML = '<i class="fas fa-check"></i> Save profile';
      });
  },

  submitPassword(e) {
    e.preventDefault();
    const cur = document.getElementById("pw_current").value;
    const next = document.getElementById("pw_new").value;
    const conf = document.getElementById("pw_confirm").value;
    const btn = document.getElementById("passwordSubmit");
    if (next !== conf)
      return Toast.error("New password and confirmation do not match.");
    if (next.length < 6)
      return Toast.error("New password must be at least 6 characters.");
    btn.disabled = true;
    btn.innerHTML = '<i class="fas fa-spinner fa-spin"></i> Saving…';
    APIClient.put("/api/v1/system-profile/password", {
      currentPassword: cur,
      newPassword: next,
    })
      .then(() => {
        Toast.success("Password updated.");
        document.getElementById("passwordForm").reset();
      })
      .catch((err) => {
        console.error(err);
        Toast.error("Failed to update password (check current password).");
      })
      .finally(() => {
        btn.disabled = false;
        btn.innerHTML = '<i class="fas fa-key"></i> Update password';
      });
  },
};
