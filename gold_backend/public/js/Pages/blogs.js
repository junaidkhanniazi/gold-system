// Blog posts — admin CRUD with markdown editor + live server-side preview.
const BlogsPage = {
  rows: [],
  editing: null, // current blog object when editing
  previewTimer: null,

  // ── escape helpers (page-local, no conflict with other pages) ─────────
  esc(s) {
    return String(s == null ? "" : s)
      .replace(/&/g, "&amp;")
      .replace(/</g, "&lt;")
      .replace(/>/g, "&gt;")
      .replace(/"/g, "&quot;")
      .replace(/'/g, "&#39;");
  },
  attr(s) {
    return this.esc(s);
  },
  trunc(s, n) {
    s = String(s || "");
    return s.length > n ? s.slice(0, n - 1) + "…" : s;
  },
  fmtDate(d) {
    if (!d) return "—";
    return new Date(d).toLocaleDateString();
  },

  // ── shell ─────────────────────────────────────────────────────────────
  render() {
    return `
      <section id="blogs" class="page-section">
        <div class="page-header" style="display:flex; justify-content:space-between; align-items:flex-start; gap:12px; flex-wrap:wrap;">
          <div>
            <h2>Blog posts</h2>
            <p>Long-form SEO content for the public marketing site. Published posts appear under <code>/blogs</code> and in the dynamic sitemap automatically.</p>
          </div>
          <button class="btn btn-primary" onclick="BlogsPage.openEditor()">
            <i class="fas fa-feather"></i> New post
          </button>
        </div>

        <div class="table-wrap">
          <div class="table-toolbar">
            <div class="search">
              <i class="fas fa-magnifying-glass"></i>
              <input id="blogSearch" placeholder="Search by title, slug or keyword…" oninput="BlogsPage.applyFilter()"/>
            </div>
            <select id="blogStatus" onchange="BlogsPage.applyFilter()">
              <option value="all">All statuses</option>
              <option value="published">Published</option>
              <option value="draft">Draft</option>
            </select>
            <button class="btn btn-ghost btn-sm" onclick="BlogsPage.load()">
              <i class="fas fa-rotate-right"></i> Refresh
            </button>
          </div>
          <table class="data-table">
            <thead>
              <tr>
                <th style="width:78px;">Cover</th>
                <th>Title</th>
                <th>Status</th>
                <th>Focus keyword</th>
                <th>Read</th>
                <th>Views</th>
                <th>Published</th>
                <th style="width:220px;">Actions</th>
              </tr>
            </thead>
            <tbody id="blogBody">
              <tr><td colspan="8" class="spinner-row"><i class="fas fa-spinner fa-spin"></i> Loading…</td></tr>
            </tbody>
          </table>
        </div>
      </section>
    `;
  },

  ensureMounted() {
    const main = document.getElementById("main-content");
    if (!main || document.getElementById("blogs")) return;
    main.insertAdjacentHTML("beforeend", this.render());
  },

  // ── data ──────────────────────────────────────────────────────────────
  load() {
    APIClient.get("/api/v1/admin/blogs")
      .then((res) => {
        this.rows = res.data || [];
        this.applyFilter();
      })
      .catch((err) => {
        console.error(err);
        const tb = document.getElementById("blogBody");
        if (tb)
          tb.innerHTML = `<tr><td colspan="8" class="empty-state"><i class="fas fa-triangle-exclamation"></i><p>Failed to load blogs.</p></td></tr>`;
      });
  },

  applyFilter() {
    const q = (document.getElementById("blogSearch")?.value || "")
      .trim()
      .toLowerCase();
    const status = document.getElementById("blogStatus")?.value || "all";
    const list = this.rows.filter((r) => {
      const matchesQ =
        !q ||
        (r.title || "").toLowerCase().includes(q) ||
        (r.slug || "").toLowerCase().includes(q) ||
        (r.focusKeyword || "").toLowerCase().includes(q) ||
        (r.tags || "").toLowerCase().includes(q);
      const matchesS = status === "all" || r.status === status;
      return matchesQ && matchesS;
    });
    this.renderBody(list);
  },

  renderBody(list) {
    const tbody = document.getElementById("blogBody");
    if (!tbody) return;
    if (!list.length) {
      tbody.innerHTML = `<tr><td colspan="8" class="empty-state"><i class="fas fa-feather"></i><p>No posts yet.</p></td></tr>`;
      return;
    }
    tbody.innerHTML = list
      .map((b) => {
        const cover = b.coverImage || `/blog-assets/heroes/${b.slug}.svg`;
        const statusBadge =
          b.status === "published"
            ? `<span class="badge success">Published</span>`
            : `<span class="badge neutral">Draft</span>`;
        return `
          <tr>
            <td>
              <img src="${this.attr(cover)}" alt=""
                style="width:64px; height:42px; object-fit:cover; border-radius:6px; background:#0F0F0F;"/>
            </td>
            <td>
              <div style="font-weight:600; color:var(--text-primary);">${this.esc(this.trunc(b.title, 60))}</div>
              <div style="font-size:11.5px; color:var(--text-secondary); margin-top:3px;">
                <code>/blogs/${this.esc(b.slug)}</code>
              </div>
            </td>
            <td>${statusBadge}</td>
            <td>${b.focusKeyword ? `<span class="badge gold">${this.esc(b.focusKeyword)}</span>` : "<span style='color:var(--text-secondary)'>—</span>"}</td>
            <td>${b.readingMinutes || 1} min</td>
            <td>${b.viewCount || 0}</td>
            <td>${this.fmtDate(b.publishedAt)}</td>
            <td style="white-space:nowrap;">
              <a class="btn btn-ghost btn-sm" href="/blogs/${this.attr(b.slug)}" target="_blank" rel="noopener" title="Open public page">
                <i class="fas fa-arrow-up-right-from-square"></i>
              </a>
              <button class="btn btn-ghost btn-sm" onclick="BlogsPage.openEditor(${b.id})">
                <i class="fas fa-pen"></i> Edit
              </button>
              <button class="btn btn-danger btn-sm" onclick="BlogsPage.confirmDelete(${b.id}, '${this.attr(b.title).replace(/'/g, "\\'")}')">
                <i class="fas fa-trash"></i>
              </button>
            </td>
          </tr>`;
      })
      .join("");
  },

  // ── editor ────────────────────────────────────────────────────────────
  openEditor(id = null) {
    const blog = id
      ? this.rows.find((r) => r.id === id) || { id }
      : {
          title: "",
          slug: "",
          excerpt: "",
          content: "",
          coverImage: "",
          coverImageAlt: "",
          seoTitle: "",
          seoDescription: "",
          focusKeyword: "",
          tags: "",
          authorName: "GOFTECH Editorial",
          status: "draft",
        };

    // If editing, fetch full body fresh.
    if (id) {
      APIClient.get(`/api/v1/admin/blogs/${id}`)
        .then((res) => {
          this.editing = res.data;
          this._showEditor();
        })
        .catch((err) => {
          console.error(err);
          Toast.error("Failed to load blog.");
        });
    } else {
      this.editing = blog;
      this._showEditor();
    }
  },

  _showEditor() {
    const b = this.editing;
    const overlay = document.createElement("div");
    overlay.className = "modal-overlay";
    overlay.id = "blogEditModal";
    overlay.innerHTML = `
      <div class="modal wide" style="max-width:1180px;">
        <div class="modal-head">
          <div class="icon-wrap"><i class="fas fa-feather"></i></div>
          <h3>${b.id ? "Edit post" : "New post"}</h3>
          <button class="close" onclick="BlogsPage.closeEditor()">
            <i class="fas fa-xmark"></i>
          </button>
        </div>
        <div class="modal-body" style="max-height:78vh; overflow:auto;">
          <div style="display:grid; grid-template-columns: minmax(0,1fr) 320px; gap:18px;">
            <!-- LEFT: main content -->
            <div>
              <div class="field">
                <label>Title *</label>
                <input id="b_title" maxlength="220" value="${this.attr(b.title)}" placeholder="Best Jewellery POS Software in Pakistan (2026 Complete Guide)" oninput="BlogsPage.onTitleInput()"/>
              </div>
              <div class="field">
                <label>Slug (URL) <span style="color:var(--text-secondary); font-weight:400; font-size:11px;">— auto-generated from title; leave blank to keep current</span></label>
                <input id="b_slug" maxlength="180" value="${this.attr(b.slug)}" placeholder="best-jewellery-pos-software-pakistan-2026"/>
              </div>
              <div class="field">
                <label>Excerpt <span id="b_excerptCount" style="color:var(--text-secondary); font-weight:400; font-size:11px;"></span></label>
                <textarea id="b_excerpt" maxlength="320" rows="3"
                  oninput="BlogsPage.updateCount('b_excerpt','b_excerptCount',320)"
                  placeholder="A 1-2 sentence summary that shows up on the blog list and in social previews.">${this.esc(b.excerpt || "")}</textarea>
              </div>

              <div class="field">
                <label>Content (Markdown) *</label>
                <div style="display:grid; grid-template-columns: 1fr 1fr; gap:12px;">
                  <textarea id="b_content" rows="22" style="font-family: 'SF Mono', Menlo, monospace; font-size:13px;"
                    oninput="BlogsPage.schedulePreview()">${this.esc(b.content || "")}</textarea>
                  <div id="b_preview" class="blog-preview-pane"
                    style="border:1px solid var(--border); border-radius:10px; padding:14px 16px; background:#FAFAF8; max-height:540px; overflow:auto; font-size:14px; line-height:1.6;">
                    <div style="color:var(--text-secondary); font-style:italic; text-align:center; padding:40px 0;">
                      <i class="fas fa-eye"></i><br/>Live preview will appear here.
                    </div>
                  </div>
                </div>
                <div style="font-size:11px; color:var(--text-secondary); margin-top:6px;">
                  Markdown supports <code>## Headings</code>, <code>**bold**</code>, lists, tables, links, blockquotes and code.
                </div>
              </div>
            </div>

            <!-- RIGHT: sidebar (cover, SEO, meta) -->
            <div>
              <div class="field">
                <label>Status</label>
                <select id="b_status">
                  <option value="draft" ${b.status !== "published" ? "selected" : ""}>Draft (not public)</option>
                  <option value="published" ${b.status === "published" ? "selected" : ""}>Published (live on /blogs)</option>
                </select>
              </div>

              <div class="field">
                <label>Cover image</label>
                <div id="b_coverPreview" style="aspect-ratio:16/9; background:#0F0F0F; border-radius:10px; overflow:hidden; margin-bottom:8px; position:relative;">
                  ${
                    b.coverImage
                      ? `<img src="${this.attr(b.coverImage)}" alt="" style="width:100%; height:100%; object-fit:cover;"/>`
                      : `<div style="position:absolute; inset:0; display:flex; align-items:center; justify-content:center; color:#876F3A; font-size:11px; letter-spacing:.1em; text-transform:uppercase;">No cover yet</div>`
                  }
                </div>
                <div style="display:flex; gap:6px; flex-wrap:wrap;">
                  <button type="button" class="btn btn-ghost btn-sm" onclick="document.getElementById('b_coverFile').click()">
                    <i class="fas fa-upload"></i> Upload
                  </button>
                  <button type="button" class="btn btn-ghost btn-sm" onclick="BlogsPage.useBundledCover()">
                    <i class="fas fa-image"></i> Use bundled hero
                  </button>
                  <input id="b_coverFile" type="file" accept="image/png,image/jpeg,image/webp,image/svg+xml" style="display:none;" onchange="BlogsPage.uploadCover(event)"/>
                </div>
                <input id="b_coverImage" type="hidden" value="${this.attr(b.coverImage || "")}"/>
              </div>

              <div class="field">
                <label>Cover alt text</label>
                <input id="b_coverImageAlt" maxlength="220" value="${this.attr(b.coverImageAlt || "")}" placeholder="Describe the cover image for screen readers + SEO"/>
              </div>

              <hr style="border:none; border-top:1px solid var(--border); margin: 16px 0;"/>

              <div class="field">
                <label>SEO title <span id="b_seoTitleCount" style="color:var(--text-secondary); font-weight:400; font-size:11px;"></span></label>
                <input id="b_seoTitle" maxlength="180" value="${this.attr(b.seoTitle || "")}"
                  oninput="BlogsPage.updateCount('b_seoTitle','b_seoTitleCount',60)"
                  placeholder="60 char target — defaults to title"/>
              </div>
              <div class="field">
                <label>SEO meta description <span id="b_seoDescCount" style="color:var(--text-secondary); font-weight:400; font-size:11px;"></span></label>
                <textarea id="b_seoDescription" maxlength="320" rows="3"
                  oninput="BlogsPage.updateCount('b_seoDescription','b_seoDescCount',160)"
                  placeholder="160 char target — defaults to excerpt">${this.esc(b.seoDescription || "")}</textarea>
              </div>
              <div class="field">
                <label>Focus keyword</label>
                <input id="b_focusKeyword" maxlength="120" value="${this.attr(b.focusKeyword || "")}" placeholder="e.g. best jewellery pos software pakistan"/>
              </div>
              <div class="field">
                <label>Tags (comma-separated)</label>
                <input id="b_tags" maxlength="320" value="${this.attr(b.tags || "")}" placeholder="jewellery POS, gold shop, Pakistan"/>
              </div>
              <div class="field">
                <label>Author</label>
                <input id="b_authorName" maxlength="120" value="${this.attr(b.authorName || "GOFTECH Editorial")}"/>
              </div>
            </div>
          </div>
        </div>
        <div class="modal-foot">
          <button class="btn btn-ghost" onclick="BlogsPage.closeEditor()">Cancel</button>
          <button class="btn btn-primary" onclick="BlogsPage.save()">
            <i class="fas fa-floppy-disk"></i> Save post
          </button>
        </div>
      </div>`;
    document.body.appendChild(overlay);
    // Trigger live preview + counters on open.
    this.updateCount("b_excerpt", "b_excerptCount", 320);
    this.updateCount("b_seoTitle", "b_seoTitleCount", 60);
    this.updateCount("b_seoDescription", "b_seoDescCount", 160);
    this.renderPreview();
  },

  closeEditor() {
    const m = document.getElementById("blogEditModal");
    if (m) m.remove();
    this.editing = null;
    if (this.previewTimer) clearTimeout(this.previewTimer);
  },

  updateCount(inputId, counterId, target) {
    const el = document.getElementById(inputId);
    const c = document.getElementById(counterId);
    if (!el || !c) return;
    const len = (el.value || "").length;
    const over = len > target;
    c.textContent = `${len}/${target}`;
    c.style.color = over ? "#B45309" : "var(--text-secondary)";
  },

  onTitleInput() {
    const title = document.getElementById("b_title")?.value || "";
    const slugEl = document.getElementById("b_slug");
    if (!slugEl) return;
    // Only auto-fill slug if it's empty (don't stomp manual edits).
    if (!slugEl.value.trim()) {
      slugEl.placeholder = this.slugify(title);
    }
  },

  slugify(s) {
    return String(s || "")
      .toLowerCase()
      .replace(/[^a-z0-9\s-]/g, "")
      .trim()
      .replace(/\s+/g, "-")
      .replace(/-+/g, "-")
      .slice(0, 180);
  },

  schedulePreview() {
    if (this.previewTimer) clearTimeout(this.previewTimer);
    this.previewTimer = setTimeout(() => this.renderPreview(), 350);
  },

  renderPreview() {
    const content = document.getElementById("b_content")?.value || "";
    const pane = document.getElementById("b_preview");
    if (!pane) return;
    if (!content.trim()) {
      pane.innerHTML = `<div style="color:var(--text-secondary); font-style:italic; text-align:center; padding:40px 0;">
        <i class="fas fa-eye"></i><br/>Live preview will appear here.
      </div>`;
      return;
    }
    APIClient.post("/api/v1/admin/blogs/preview", { content })
      .then((res) => {
        pane.innerHTML = `<div class="blog-preview-body">${res.html || ""}</div>`;
      })
      .catch(() => {
        pane.innerHTML = `<div style="color:#B91C1C;">Preview failed.</div>`;
      });
  },

  useBundledCover() {
    const slug = (
      document.getElementById("b_slug")?.value ||
      this.slugify(document.getElementById("b_title")?.value || "")
    ).trim();
    if (!slug) {
      Toast.error("Set the slug first to pick a bundled hero.");
      return;
    }
    const url = `/blog-assets/heroes/${slug}.svg`;
    document.getElementById("b_coverImage").value = url;
    const preview = document.getElementById("b_coverPreview");
    if (preview)
      preview.innerHTML = `<img src="${this.attr(url)}" alt="" style="width:100%; height:100%; object-fit:cover;"/>`;
    Toast.success("Using bundled hero. Make sure /public/blog-assets/heroes/" + slug + ".svg exists.");
  },

  uploadCover(e) {
    const file = e.target.files?.[0];
    if (!file) return;
    if (!this.editing?.id) {
      Toast.error("Save the post first, then upload a cover.");
      e.target.value = "";
      return;
    }
    const fd = new FormData();
    fd.append("file", file);
    const xhr = new XMLHttpRequest();
    xhr.open("POST", `/api/v1/admin/blogs/${this.editing.id}/cover`);
    const token = localStorage.getItem("jwt_token");
    if (token) xhr.setRequestHeader("Authorization", `Bearer ${token}`);
    xhr.onload = () => {
      try {
        const data = JSON.parse(xhr.responseText || "{}");
        if (xhr.status >= 200 && xhr.status < 300 && data.success) {
          document.getElementById("b_coverImage").value = data.url;
          const preview = document.getElementById("b_coverPreview");
          if (preview)
            preview.innerHTML = `<img src="${this.attr(data.url)}" alt="" style="width:100%; height:100%; object-fit:cover;"/>`;
          Toast.success("Cover uploaded.");
        } else {
          Toast.error(data.error || `Upload failed (HTTP ${xhr.status})`);
        }
      } catch (_) {
        Toast.error(`Upload failed (HTTP ${xhr.status})`);
      }
    };
    xhr.onerror = () => Toast.error("Network error during upload.");
    xhr.send(fd);
  },

  save() {
    const payload = {
      title: document.getElementById("b_title")?.value || "",
      slug: document.getElementById("b_slug")?.value || "",
      excerpt: document.getElementById("b_excerpt")?.value || "",
      content: document.getElementById("b_content")?.value || "",
      coverImage: document.getElementById("b_coverImage")?.value || "",
      coverImageAlt: document.getElementById("b_coverImageAlt")?.value || "",
      seoTitle: document.getElementById("b_seoTitle")?.value || "",
      seoDescription: document.getElementById("b_seoDescription")?.value || "",
      focusKeyword: document.getElementById("b_focusKeyword")?.value || "",
      tags: document.getElementById("b_tags")?.value || "",
      authorName: document.getElementById("b_authorName")?.value || "",
      status: document.getElementById("b_status")?.value || "draft",
    };
    if (!payload.title.trim()) return Toast.error("Title is required.");
    if (!payload.content.trim()) return Toast.error("Content is required.");

    const isEdit = !!this.editing?.id;
    const req = isEdit
      ? APIClient.put(`/api/v1/admin/blogs/${this.editing.id}`, payload)
      : APIClient.post("/api/v1/admin/blogs", payload);

    req
      .then(() => {
        Toast.success(isEdit ? "Post updated." : "Post created.");
        this.closeEditor();
        this.load();
      })
      .catch((err) => {
        console.error(err);
        Toast.error(err.message || "Save failed.");
      });
  },

  confirmDelete(id, title) {
    if (!confirm(`Delete "${title}"? This cannot be undone.`)) return;
    APIClient.delete(`/api/v1/admin/blogs/${id}`)
      .then(() => {
        Toast.success("Post deleted.");
        this.load();
      })
      .catch((err) => {
        console.error(err);
        Toast.error("Failed to delete post.");
      });
  },
};

// Tiny stylesheet for the markdown preview pane so it actually looks like a blog.
(function injectBlogPreviewStyles() {
  if (document.getElementById("blog-preview-styles")) return;
  const s = document.createElement("style");
  s.id = "blog-preview-styles";
  s.textContent = `
    .blog-preview-body h2 { font-family: "Playfair Display", Georgia, serif; font-size: 22px; margin: 20px 0 8px; color:#0F0F0F; }
    .blog-preview-body h3 { font-size: 17px; margin: 18px 0 6px; color:#1A1A1A; font-weight:700; }
    .blog-preview-body p { margin: 0 0 12px; color:#262626; }
    .blog-preview-body ul, .blog-preview-body ol { margin: 0 0 14px 20px; }
    .blog-preview-body ul li { list-style: disc; }
    .blog-preview-body ol li { list-style: decimal; }
    .blog-preview-body blockquote {
      border-left: 3px solid #C6A769; background:#FAF6EC; padding: 10px 14px;
      margin: 14px 0; border-radius: 0 8px 8px 0; color:#5A4A2A; font-style: italic;
    }
    .blog-preview-body a { color:#876F3A; text-decoration: underline; }
    .blog-preview-body strong { color:#0F0F0F; }
    .blog-preview-body table { width:100%; border-collapse: collapse; margin: 14px 0; font-size: 12.5px; }
    .blog-preview-body th, .blog-preview-body td { border: 1px solid #E5E2DA; padding: 8px 10px; text-align:left; }
    .blog-preview-body th { background:#F8F4E8; }
    .blog-preview-body code { background:#F1ECDE; padding: 1px 5px; border-radius: 4px; font-size: .9em; }
    .blog-preview-body pre { background:#0F0F0F; color:#E4D4A8; padding: 12px; border-radius: 8px; overflow-x:auto; }
  `;
  document.head.appendChild(s);
})();
