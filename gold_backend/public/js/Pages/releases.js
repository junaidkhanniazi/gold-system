// App releases — upload desktop installers + manage published versions.
const ReleasesPage = {
  rows: [],

  render() {
    return `
      <section id="releases" class="page-section">
        <div class="page-header" style="display:flex; justify-content:space-between; align-items:flex-start; gap:12px; flex-wrap:wrap;">
          <div>
            <h2>Desktop releases</h2>
            <p>Upload Windows / macOS / Linux installers. Desktop apps poll the latest version on startup and prompt users to update.</p>
          </div>
          <button class="btn btn-primary" onclick="ReleasesPage.openUpload()">
            <i class="fas fa-upload"></i> New release
          </button>
        </div>

        <div class="table-wrap">
          <div class="table-toolbar">
            <div class="search">
              <i class="fas fa-magnifying-glass"></i>
              <input id="relSearch" placeholder="Search by version or platform…" oninput="ReleasesPage.applyFilter()"/>
            </div>
            <select id="relPlatform" onchange="ReleasesPage.applyFilter()">
              <option value="all">All platforms</option>
              <option value="windows">Windows</option>
              <option value="macos">macOS</option>
              <option value="linux">Linux</option>
            </select>
            <button class="btn btn-ghost btn-sm" onclick="ReleasesPage.load()">
              <i class="fas fa-rotate-right"></i> Refresh
            </button>
          </div>
          <table class="data-table">
            <thead>
              <tr>
                <th style="width:50px;">#</th>
                <th>Platform</th>
                <th>Version</th>
                <th>File</th>
                <th>Size</th>
                <th>Mandatory</th>
                <th>Published</th>
                <th>Released</th>
                <th style="width:180px;">Actions</th>
              </tr>
            </thead>
            <tbody id="relBody">
              <tr><td colspan="9" class="spinner-row"><i class="fas fa-spinner fa-spin"></i> Loading…</td></tr>
            </tbody>
          </table>
        </div>
      </section>
    `;
  },

  ensureMounted() {
    const main = document.getElementById("main-content");
    if (!main || document.getElementById("releases")) return;
    main.insertAdjacentHTML("beforeend", this.render());
  },

  load() {
    APIClient.get("/api/v1/system-releases")
      .then((res) => {
        this.rows = res.data || [];
        this.applyFilter();
      })
      .catch((err) => {
        console.error(err);
        const tb = document.getElementById("relBody");
        if (tb)
          tb.innerHTML = `<tr><td colspan="9" class="empty-state"><i class="fas fa-triangle-exclamation"></i><p>Failed to load releases.</p></td></tr>`;
      });
  },

  applyFilter() {
    const q = (document.getElementById("relSearch")?.value || "")
      .trim()
      .toLowerCase();
    const platform = document.getElementById("relPlatform")?.value || "all";
    const list = this.rows.filter((r) => {
      const matchesQ =
        !q ||
        (r.version || "").toLowerCase().includes(q) ||
        (r.platform || "").toLowerCase().includes(q) ||
        (r.originalName || "").toLowerCase().includes(q);
      const matchesP = platform === "all" || r.platform === platform;
      return matchesQ && matchesP;
    });
    this.renderBody(list);
  },

  fmtBytes(n) {
    n = Number(n || 0);
    if (n < 1024) return `${n} B`;
    if (n < 1024 ** 2) return `${(n / 1024).toFixed(1)} KB`;
    if (n < 1024 ** 3) return `${(n / 1024 ** 2).toFixed(1)} MB`;
    return `${(n / 1024 ** 3).toFixed(2)} GB`;
  },

  renderBody(list) {
    const tbody = document.getElementById("relBody");
    if (!tbody) return;
    if (!list.length) {
      tbody.innerHTML = `<tr><td colspan="9" class="empty-state"><i class="fas fa-box"></i><p>No releases yet.</p></td></tr>`;
      return;
    }
    tbody.innerHTML = list
      .map((r) => {
        const platformIcon = {
          windows: "fa-windows",
          macos: "fa-apple",
          linux: "fa-linux",
        }[r.platform] || "fa-box";
        const mandatoryBadge = r.isMandatory
          ? `<span class="badge danger">Mandatory</span>`
          : `<span class="badge neutral">Optional</span>`;
        const publishedBadge = r.published
          ? `<span class="badge success">Live</span>`
          : `<span class="badge neutral">Staged</span>`;
        return `
          <tr>
            <td>${r.id}</td>
            <td>
              <span class="badge gold"><i class="fab ${platformIcon}" style="margin-right:4px;"></i>${r.platform}</span>
            </td>
            <td><strong>${escapeHtml(r.version)}</strong></td>
            <td title="${escapeAttr(r.originalName)}">
              <a href="${escapeAttr(r.filePath)}" download style="color:var(--gold700); text-decoration:none;">
                <i class="fas fa-download"></i> ${escapeHtml(truncate(r.originalName, 28))}
              </a>
            </td>
            <td>${this.fmtBytes(r.fileSize)}</td>
            <td>${mandatoryBadge}</td>
            <td>${publishedBadge}</td>
            <td>${r.releasedAt ? new Date(r.releasedAt).toLocaleDateString() : "—"}</td>
            <td style="white-space:nowrap;">
              <button class="btn btn-ghost btn-sm" onclick="ReleasesPage.togglePublish(${r.id}, ${r.published ? 0 : 1})">
                <i class="fas ${r.published ? "fa-eye-slash" : "fa-eye"}"></i> ${r.published ? "Unpublish" : "Publish"}
              </button>
              <button class="btn btn-danger btn-sm" onclick="ReleasesPage.confirmDelete(${r.id}, '${escapeAttr(r.version)}')">
                <i class="fas fa-trash"></i>
              </button>
            </td>
          </tr>`;
      })
      .join("");
  },

  openUpload() {
    const overlay = document.createElement("div");
    overlay.className = "modal-overlay";
    overlay.id = "relUploadModal";
    overlay.innerHTML = `
      <div class="modal wide">
        <div class="modal-head">
          <div class="icon-wrap"><i class="fas fa-cloud-arrow-up"></i></div>
          <h3>Upload new release</h3>
          <button class="close" onclick="document.getElementById('relUploadModal').remove()">
            <i class="fas fa-xmark"></i>
          </button>
        </div>
        <div class="modal-body">
          <form id="relForm" enctype="multipart/form-data">
            <div class="form-grid">
              <div class="field">
                <label>Platform *</label>
                <select id="rel_platform" required>
                  <option value="windows">Windows (.exe / .msi)</option>
                  <option value="macos">macOS (.dmg / .pkg)</option>
                  <option value="linux">Linux (.deb / .AppImage)</option>
                </select>
              </div>
              <div class="field">
                <label>Version * (semver)</label>
                <input id="rel_version" placeholder="1.0.0" required pattern="^\\d+\\.\\d+\\.\\d+(-[A-Za-z0-9.-]+)?$"/>
              </div>
              <div class="field full">
                <label>Installer file * (up to 500 MB)</label>
                <input id="rel_file" type="file" required accept=".exe,.msi,.dmg,.pkg,.deb,.rpm,.AppImage,.zip"/>
              </div>
              <div class="field full">
                <label>Release notes / changelog</label>
                <textarea id="rel_notes" rows="4" placeholder="• What's new in this version…&#10;• Bug fixes…"></textarea>
              </div>
              <div class="field">
                <label>Mandatory update?</label>
                <select id="rel_mandatory">
                  <option value="false">No — user can dismiss</option>
                  <option value="true">Yes — force update on launch</option>
                </select>
              </div>
              <div class="field">
                <label>Publish now?</label>
                <select id="rel_published">
                  <option value="true">Yes — live for users</option>
                  <option value="false">No — stage for later</option>
                </select>
              </div>
            </div>
            <div id="relProgress" style="display:none; margin-top:14px;">
              <div style="height:6px; background:var(--surface2); border-radius:8px; overflow:hidden;">
                <div id="relProgressBar" style="height:100%; width:0%; background:linear-gradient(135deg,var(--gold500),var(--gold700)); transition:width .15s;"></div>
              </div>
              <p style="font-size:11px; margin-top:6px; color:var(--text-secondary);" id="relProgressText">Uploading…</p>
            </div>
          </form>
        </div>
        <div class="modal-foot">
          <button class="btn btn-ghost" onclick="document.getElementById('relUploadModal').remove()">Cancel</button>
          <button class="btn btn-primary" id="relSubmit">
            <i class="fas fa-upload"></i> Upload release
          </button>
        </div>
      </div>`;
    document.body.appendChild(overlay);
    document
      .getElementById("relSubmit")
      .addEventListener("click", () => this.submitUpload());
  },

  submitUpload() {
    const fileEl = document.getElementById("rel_file");
    const file = fileEl?.files?.[0];
    if (!file) return Toast.error("Pick an installer file first.");
    const platform = document.getElementById("rel_platform").value;
    const version = document.getElementById("rel_version").value.trim();
    const notes = document.getElementById("rel_notes").value;
    const isMandatory = document.getElementById("rel_mandatory").value;
    const published = document.getElementById("rel_published").value;

    if (!version.match(/^\d+\.\d+\.\d+(-[A-Za-z0-9.-]+)?$/)) {
      return Toast.error("Version must be semver (e.g. 1.0.0).");
    }

    const fd = new FormData();
    fd.append("file", file);
    fd.append("platform", platform);
    fd.append("version", version);
    fd.append("notes", notes);
    fd.append("isMandatory", isMandatory);
    fd.append("published", published);

    const btn = document.getElementById("relSubmit");
    btn.disabled = true;
    btn.innerHTML = '<i class="fas fa-spinner fa-spin"></i> Uploading…';
    document.getElementById("relProgress").style.display = "block";

    // Use XHR so we can show real upload progress (fetch can't do this).
    const xhr = new XMLHttpRequest();
    xhr.open("POST", "/api/v1/system-releases");
    const token = localStorage.getItem("jwt_token");
    if (token) xhr.setRequestHeader("Authorization", `Bearer ${token}`);

    xhr.upload.onprogress = (e) => {
      if (!e.lengthComputable) return;
      const pct = Math.round((e.loaded / e.total) * 100);
      const bar = document.getElementById("relProgressBar");
      const text = document.getElementById("relProgressText");
      if (bar) bar.style.width = pct + "%";
      if (text)
        text.textContent = `Uploading… ${pct}% (${this.fmtBytes(e.loaded)} / ${this.fmtBytes(e.total)})`;
    };
    xhr.onload = () => {
      document.getElementById("relProgress").style.display = "none";
      btn.disabled = false;
      btn.innerHTML = '<i class="fas fa-upload"></i> Upload release';
      try {
        const data = JSON.parse(xhr.responseText || "{}");
        if (xhr.status >= 200 && xhr.status < 300 && data.success) {
          Toast.success("Release uploaded.");
          document.getElementById("relUploadModal")?.remove();
          this.load();
        } else {
          Toast.error(data.error || `Upload failed (HTTP ${xhr.status})`);
        }
      } catch (_) {
        Toast.error(`Upload failed (HTTP ${xhr.status})`);
      }
    };
    xhr.onerror = () => {
      Toast.error("Network error during upload.");
      document.getElementById("relProgress").style.display = "none";
      btn.disabled = false;
      btn.innerHTML = '<i class="fas fa-upload"></i> Upload release';
    };
    xhr.send(fd);
  },

  togglePublish(id, newValue) {
    APIClient.fetch
      ? null
      : null;
    fetch(`/api/v1/system-releases/${id}`, {
      method: "PATCH",
      headers: {
        "Content-Type": "application/json",
        Authorization: `Bearer ${localStorage.getItem("jwt_token") || ""}`,
      },
      body: JSON.stringify({ published: !!newValue }),
    })
      .then((r) => r.json())
      .then((res) => {
        if (res.success) {
          Toast.success(newValue ? "Release published." : "Release unpublished.");
          this.load();
        } else {
          Toast.error(res.error || "Update failed");
        }
      })
      .catch((err) => {
        console.error(err);
        Toast.error("Update failed.");
      });
  },

  confirmDelete(id, version) {
    if (!confirm(`Delete release ${version}? This removes the file from disk.`))
      return;
    APIClient.delete(`/api/v1/system-releases/${id}`)
      .then(() => {
        Toast.success("Release deleted.");
        this.load();
      })
      .catch((err) => {
        console.error(err);
        Toast.error("Failed to delete release.");
      });
  },
};

function truncate(s, n) {
  s = String(s || "");
  return s.length > n ? s.slice(0, n - 1) + "…" : s;
}
