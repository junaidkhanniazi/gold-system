// Minimal toast notification helper.
window.Toast = {
  show(message, type = "success", ms = 3200) {
    const container = document.getElementById("toastContainer");
    if (!container) return;
    const t = document.createElement("div");
    t.className = `toast ${type}`;
    const icon =
      type === "success"
        ? "fa-circle-check"
        : type === "error"
          ? "fa-circle-xmark"
          : type === "warning"
            ? "fa-triangle-exclamation"
            : "fa-circle-info";
    t.innerHTML = `<i class="fas ${icon}"></i><span>${message}</span>`;
    container.appendChild(t);
    setTimeout(() => {
      t.style.opacity = "0";
      t.style.transition = "opacity .25s";
      setTimeout(() => t.remove(), 260);
    }, ms);
  },
  success(m) {
    this.show(m, "success");
  },
  error(m) {
    this.show(m, "error", 4500);
  },
  warning(m) {
    this.show(m, "warning");
  },
};
