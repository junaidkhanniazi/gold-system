// Lightweight fetch wrapper. Same-origin by default — works regardless
// of dev / production host. Auto-redirects to admin_login.html on 401.

const APIClient = {
  baseURL: "", // same origin

  getHeaders() {
    const headers = { "Content-Type": "application/json" };
    const token = localStorage.getItem("jwt_token");
    if (token) headers["Authorization"] = `Bearer ${token}`;
    return headers;
  },

  async handle(response) {
    if (response.status === 401) {
      localStorage.removeItem("jwt_token");
      localStorage.removeItem("user");
      window.location.replace("admin_login.html");
      throw new Error("Session expired");
    }
    let body;
    try {
      body = await response.json();
    } catch (_) {
      body = null;
    }
    if (!response.ok) {
      const msg =
        body?.error || body?.message || `HTTP ${response.status}`;
      const err = new Error(msg);
      err.status = response.status;
      err.body = body;
      throw err;
    }
    return body;
  },

  get(endpoint) {
    return fetch(this.baseURL + endpoint, {
      method: "GET",
      headers: this.getHeaders(),
    }).then((r) => this.handle(r));
  },

  post(endpoint, data) {
    return fetch(this.baseURL + endpoint, {
      method: "POST",
      headers: this.getHeaders(),
      body: JSON.stringify(data || {}),
    }).then((r) => this.handle(r));
  },

  put(endpoint, data) {
    return fetch(this.baseURL + endpoint, {
      method: "PUT",
      headers: this.getHeaders(),
      body: JSON.stringify(data || {}),
    }).then((r) => this.handle(r));
  },

  delete(endpoint) {
    return fetch(this.baseURL + endpoint, {
      method: "DELETE",
      headers: this.getHeaders(),
    }).then((r) => this.handle(r));
  },
};

window.APIClient = APIClient;
