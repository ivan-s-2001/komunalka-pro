import {
  buildPaymentMessage,
  calculateState,
  formatMoney,
  formatNumber,
  validateItem,
} from "./logic.js";

const STORAGE_KEY = "kom_state_v7";

const DEFAULT_STATE = {
  items: [
    { name: "Оренда", sum: "6000", type: "fixed", icon: "🏠" },
    { name: "Квартплата", sum: "480", type: "fixed", icon: "🏢" },
    { name: "Гаряча вода", prev: "197", curr: "", tariff: "97.89", type: "meter", icon: "🚿", unit: "куб." },
    { name: "Водовідведення (гаряча вода)", tariff: "14.22", type: "linked", icon: "♨️", unit: "куб.", linkedTo: 2 },
    { name: "Холодна вода", prev: "199", curr: "", tariff: "30.40", type: "meter", icon: "💧", unit: "куб." },
    { name: "Електроенергія", prev: "25409", curr: "", tariff: "4.32", type: "meter", icon: "💡", unit: "кВт" },
    { name: "Абонентське обслуговування", sum: "105.45", type: "fixed", icon: "🧾" },
    { name: "Опалення", sum: "79.29", type: "fixed", icon: "🔥" },
  ],
  history: [],
};

const refs = {
  billingMonth: document.querySelector("#billing-month"),
  total: document.querySelector("#total-value"),
  servicesCount: document.querySelector("#services-count"),
  services: document.querySelector("#services-list"),
  message: document.querySelector("#payment-message"),
  copyButton: document.querySelector("#copy-message-button"),
  saveButton: document.querySelector("#save-month-button"),
  newMonthButton: document.querySelector("#new-month-button"),
  newMonthDialog: document.querySelector("#new-month-dialog"),
  confirmNewMonth: document.querySelector("#confirm-new-month"),
  historyList: document.querySelector("#history-list"),
  historyEmpty: document.querySelector("#history-empty"),
  historyCount: document.querySelector("#history-count"),
  installButton: document.querySelector("#install-button"),
  toast: document.querySelector("#toast"),
  tabs: [...document.querySelectorAll("[data-tab]")],
  views: [...document.querySelectorAll("[data-view]")],
};

const billingDate = new Date();
billingDate.setDate(1);
billingDate.setMonth(billingDate.getMonth() - 1);

const billingMonth = billingDate.toLocaleDateString("uk-UA", {
  month: "long",
  year: "numeric",
});

const billingMonthTitle = billingMonth.charAt(0).toUpperCase() + billingMonth.slice(1);
let state = loadState();
let deferredInstallPrompt = null;
let toastTimer = null;

function cloneDefaultState() {
  return JSON.parse(JSON.stringify(DEFAULT_STATE));
}

function loadState() {
  try {
    const saved = JSON.parse(localStorage.getItem(STORAGE_KEY) || "null");
    if (!saved || !Array.isArray(saved.items)) return cloneDefaultState();

    return {
      items: DEFAULT_STATE.items.map((fallback, index) => ({
        ...fallback,
        ...(saved.items[index] || {}),
      })),
      history: Array.isArray(saved.history)
        ? saved.history.filter((entry) => entry && entry.month && entry.total && entry.details)
        : [],
    };
  } catch {
    return cloneDefaultState();
  }
}

function saveState() {
  try {
    localStorage.setItem(STORAGE_KEY, JSON.stringify(state));
  } catch {
    showToast("Не вдалося зберегти дані на пристрої", "error");
  }
}

function createElement(tag, className, text) {
  const element = document.createElement(tag);
  if (className) element.className = className;
  if (text !== undefined) element.textContent = text;
  return element;
}

function createField({ label, value, index, field, placeholder }) {
  const wrapper = createElement("label", "field");
  const labelText = createElement("span", "field__label", label);
  const input = createElement("input", "field__input");

  input.type = "text";
  input.inputMode = "decimal";
  input.autocomplete = "off";
  input.spellcheck = false;
  input.value = value ?? "";
  input.placeholder = placeholder || "0";
  input.dataset.index = String(index);
  input.dataset.field = field;
  input.setAttribute("aria-label", label);

  wrapper.append(labelText, input);
  return wrapper;
}

function renderServices() {
  refs.services.replaceChildren();

  state.items.forEach((item, index) => {
    const card = createElement("article", "service-card");
    card.dataset.index = String(index);

    const header = createElement("div", "service-card__header");
    const identity = createElement("div", "service-identity");
    const icon = createElement("span", "service-icon", item.icon);
    icon.setAttribute("aria-hidden", "true");
    const meta = createElement("div", "service-meta");
    const title = createElement("h2", "", item.name);
    const typeLabel = item.type === "fixed" ? "Фіксований платіж" : item.type === "linked" ? "Пов’язаний тариф" : "За лічильником";
    meta.append(title, createElement("p", "", typeLabel));
    identity.append(icon, meta);

    const serviceTotal = createElement("strong", "service-total", "0,00 ₴");
    serviceTotal.dataset.role = "service-total";
    header.append(identity, serviceTotal);
    card.append(header);

    const fields = createElement("div", item.type === "meter" ? "fields-grid fields-grid--meter" : "fields-grid");

    if (item.type === "fixed") {
      fields.append(createField({ label: "Сума, ₴", value: item.sum, index, field: "sum", placeholder: "0,00" }));
    } else if (item.type === "meter") {
      fields.append(
        createField({ label: "Було", value: item.prev, index, field: "prev", placeholder: "0" }),
        createField({ label: "Стало", value: item.curr, index, field: "curr", placeholder: "Введіть показник" }),
        createField({ label: "Тариф, ₴", value: item.tariff, index, field: "tariff", placeholder: "0,00" }),
      );
    } else {
      fields.append(createField({ label: "Тариф, ₴", value: item.tariff, index, field: "tariff", placeholder: "0,00" }));
      const linkedNote = createElement("p", "linked-note", "Обсяг автоматично береться з показників гарячої води.");
      fields.append(linkedNote);
    }

    card.append(fields);

    if (item.type !== "fixed") {
      const usage = createElement("div", "usage-row");
      usage.innerHTML = '<span>Використано</span><strong data-role="usage">0</strong>';
      card.append(usage);
    }

    const error = createElement("p", "field-error");
    error.dataset.role = "error";
    error.setAttribute("role", "alert");
    card.append(error);
    refs.services.append(card);
  });

  refs.servicesCount.textContent = String(state.items.length);
  updateComputedValues();
}

function updateComputedValues() {
  const calculation = calculateState(state.items);
  refs.total.textContent = formatMoney(calculation.roundedTotal);
  refs.message.value = buildPaymentMessage(state.items, calculation);

  calculation.entries.forEach((entry) => {
    const item = state.items[entry.index];
    const card = refs.services.querySelector(`.service-card[data-index="${entry.index}"]`);
    if (!card) return;

    card.querySelector('[data-role="service-total"]').textContent = formatMoney(entry.amount);
    const usage = card.querySelector('[data-role="usage"]');
    if (usage) usage.textContent = `${formatNumber(entry.usage)} ${item.unit}`;

    const errorText = validateItem(item);
    const error = card.querySelector('[data-role="error"]');
    error.textContent = errorText;
    card.classList.toggle("has-error", Boolean(errorText));
    card.querySelectorAll("input").forEach((input) => input.setAttribute("aria-invalid", errorText ? "true" : "false"));
  });
}

function renderHistory() {
  refs.historyList.replaceChildren();
  const history = [...state.history].reverse();
  refs.historyEmpty.hidden = history.length > 0;
  refs.historyList.hidden = history.length === 0;
  refs.historyCount.textContent = pluralizeMonths(history.length);

  history.forEach((entry, index) => {
    const item = createElement("article", "history-item");
    const toggle = createElement("button", "history-toggle");
    toggle.type = "button";
    toggle.setAttribute("aria-expanded", "false");

    const left = createElement("span", "history-toggle__left");
    const calendar = createElement("span", "history-calendar", "▦");
    calendar.setAttribute("aria-hidden", "true");
    const labels = createElement("span", "history-labels");
    labels.append(createElement("strong", "", entry.month), createElement("small", "", "Збережений розрахунок"));
    left.append(calendar, labels);

    const right = createElement("span", "history-toggle__right");
    right.append(createElement("strong", "", entry.total), createElement("span", "history-chevron", "⌄"));
    toggle.append(left, right);

    const details = createElement("pre", "history-details", entry.details);
    details.id = `history-details-${index}`;
    details.hidden = true;
    toggle.setAttribute("aria-controls", details.id);
    toggle.addEventListener("click", () => {
      const expanded = toggle.getAttribute("aria-expanded") === "true";
      toggle.setAttribute("aria-expanded", String(!expanded));
      details.hidden = expanded;
      item.classList.toggle("is-open", !expanded);
    });

    item.append(toggle, details);
    refs.historyList.append(item);
  });
}

function pluralizeMonths(count) {
  const mod10 = count % 10;
  const mod100 = count % 100;
  if (mod10 === 1 && mod100 !== 11) return `${count} місяць`;
  if (mod10 >= 2 && mod10 <= 4 && (mod100 < 12 || mod100 > 14)) return `${count} місяці`;
  return `${count} місяців`;
}

function activateTab(name) {
  refs.tabs.forEach((tab) => {
    const active = tab.dataset.tab === name;
    tab.classList.toggle("is-active", active);
    tab.setAttribute("aria-selected", String(active));
  });

  refs.views.forEach((view) => {
    view.hidden = view.dataset.view !== name;
  });

  if (name === "history") renderHistory();
  window.scrollTo({ top: 0, behavior: "smooth" });
}

function hasValidationErrors() {
  return state.items.some((item) => Boolean(validateItem(item)));
}

function saveMonth() {
  if (hasValidationErrors()) {
    activateTab("calculation");
    showToast("Перевірте виділені показники", "error");
    return;
  }

  if (
    state.history.some(
      (entry) => entry.month.toLocaleLowerCase("uk-UA") === billingMonth.toLocaleLowerCase("uk-UA"),
    )
  ) {
    showToast("Цей місяць уже збережено", "warning");
    return;
  }

  const calculation = calculateState(state.items);
  state.history.push({
    month: billingMonthTitle,
    total: formatMoney(calculation.roundedTotal),
    details: buildPaymentMessage(state.items, calculation),
    savedAt: new Date().toISOString(),
  });
  saveState();
  renderHistory();
  showToast("Місяць збережено в історії", "success");
}

function startNewMonth() {
  state.items = state.items.map((item) =>
    item.type === "meter"
      ? { ...item, prev: String(item.curr || item.prev), curr: "" }
      : item,
  );
  saveState();
  renderServices();
  showToast("Новий місяць готовий", "success");
}

async function copyMessage() {
  const text = refs.message.value;
  let copied = false;

  try {
    if (navigator.clipboard && window.isSecureContext) {
      await navigator.clipboard.writeText(text);
      copied = true;
    }
  } catch {
    copied = false;
  }

  if (!copied) {
    refs.message.focus();
    refs.message.select();
    copied = document.execCommand("copy");
    window.getSelection()?.removeAllRanges();
  }

  showToast(copied ? "Повідомлення скопійовано" : "Не вдалося скопіювати", copied ? "success" : "error");
}

function showToast(message, type = "success") {
  window.clearTimeout(toastTimer);
  refs.toast.textContent = message;
  refs.toast.dataset.type = type;
  refs.toast.classList.add("is-visible");
  toastTimer = window.setTimeout(() => refs.toast.classList.remove("is-visible"), 2600);
}

refs.billingMonth.textContent = `Нарахування за ${billingMonth}`;

refs.services.addEventListener("input", (event) => {
  const input = event.target.closest("[data-index][data-field]");
  if (!input) return;

  const index = Number(input.dataset.index);
  const field = input.dataset.field;
  state.items[index][field] = input.value;
  saveState();
  updateComputedValues();
});

refs.tabs.forEach((tab) => tab.addEventListener("click", () => activateTab(tab.dataset.tab)));
document.querySelectorAll("[data-go-to]").forEach((button) =>
  button.addEventListener("click", () => activateTab(button.dataset.goTo)),
);

refs.copyButton.addEventListener("click", copyMessage);
refs.saveButton.addEventListener("click", saveMonth);
refs.newMonthButton.addEventListener("click", () => {
  if (typeof refs.newMonthDialog.showModal === "function") {
    refs.newMonthDialog.showModal();
  } else if (window.confirm("Почати новий місяць? Поточні показники стануть попередніми.")) {
    startNewMonth();
  }
});

refs.confirmNewMonth.addEventListener("click", () => {
  startNewMonth();
});

refs.newMonthDialog.addEventListener("click", (event) => {
  if (event.target === refs.newMonthDialog) refs.newMonthDialog.close("cancel");
});

window.addEventListener("beforeinstallprompt", (event) => {
  event.preventDefault();
  deferredInstallPrompt = event;
  refs.installButton.hidden = false;
});

refs.installButton.addEventListener("click", async () => {
  if (!deferredInstallPrompt) return;
  deferredInstallPrompt.prompt();
  await deferredInstallPrompt.userChoice;
  deferredInstallPrompt = null;
  refs.installButton.hidden = true;
});

window.addEventListener("appinstalled", () => {
  deferredInstallPrompt = null;
  refs.installButton.hidden = true;
  showToast("Комуналка Pro встановлена", "success");
});

if (window.matchMedia("(display-mode: standalone)").matches) {
  refs.installButton.hidden = true;
}

if ("serviceWorker" in navigator) {
  window.addEventListener("load", () => {
    navigator.serviceWorker.register("./service-worker.js").catch(() => {
      showToast("Офлайн-режим тимчасово недоступний", "warning");
    });
  });
}

renderServices();
renderHistory();
