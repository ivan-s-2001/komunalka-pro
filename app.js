import {
  billingPeriodFromLabel,
  buildPaymentMessage,
  calculateState,
  formatBillingPeriod,
  formatMoney,
  formatNumber,
  isBillingPeriod,
  shiftBillingPeriod,
  validateItem,
} from "./logic.js";

const STORAGE_KEY = "kom_state_v7";
const LATEST_COMPLETED_PERIOD = getLatestCompletedPeriod();
const MIN_PICKER_YEAR = 2000;
const MONTH_LABELS = ["Січ", "Лют", "Бер", "Кві", "Тра", "Чер", "Лип", "Сер", "Вер", "Жов", "Лис", "Гру"];

const DEFAULT_STATE = {
  period: LATEST_COMPLETED_PERIOD,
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
  billingPeriodButton: document.querySelector("#billing-period-button"),
  billingPeriodLabel: document.querySelector("#billing-period-label"),
  periodDialog: document.querySelector("#period-dialog"),
  periodMonthGrid: document.querySelector("#period-month-grid"),
  periodYearLabel: document.querySelector("#period-year-label"),
  periodPrevYear: document.querySelector("#period-prev-year"),
  periodNextYear: document.querySelector("#period-next-year"),
  periodLatestButton: document.querySelector("#period-latest-button"),
  periodDialogClose: document.querySelector("#period-dialog-close"),
  total: document.querySelector("#total-value"),
  servicesCount: document.querySelector("#services-count"),
  services: document.querySelector("#services-list"),
  message: document.querySelector("#payment-message"),
  copyButton: document.querySelector("#copy-message-button"),
  saveButton: document.querySelector("#save-month-button"),
  newMonthButton: document.querySelector("#new-month-button"),
  newMonthDialog: document.querySelector("#new-month-dialog"),
  cancelNewMonth: document.querySelector("#cancel-new-month"),
  confirmNewMonth: document.querySelector("#confirm-new-month"),
  historyList: document.querySelector("#history-list"),
  historyEmpty: document.querySelector("#history-empty"),
  historyCount: document.querySelector("#history-count"),
  installButton: document.querySelector("#install-button"),
  toast: document.querySelector("#toast"),
  tabs: [...document.querySelectorAll("[data-tab]")],
  views: [...document.querySelectorAll("[data-view]")],
};

let state = loadState();
let deferredInstallPrompt = null;
let toastTimer = null;
let persistenceTimer = null;
let computedFrame = null;
let pickerYear = Number(state.period.slice(0, 4));

function getLatestCompletedPeriod() {
  const date = new Date();
  date.setDate(1);
  date.setMonth(date.getMonth() - 1);
  return `${date.getFullYear()}-${String(date.getMonth() + 1).padStart(2, "0")}`;
}

function isSelectablePeriod(period) {
  return isBillingPeriod(period) && period <= LATEST_COMPLETED_PERIOD;
}

function cloneDefaultState() {
  return JSON.parse(JSON.stringify(DEFAULT_STATE));
}

function loadState() {
  try {
    const saved = JSON.parse(localStorage.getItem(STORAGE_KEY) || "null");
    if (!saved || !Array.isArray(saved.items)) return cloneDefaultState();

    return {
      period: isSelectablePeriod(saved.period) ? saved.period : LATEST_COMPLETED_PERIOD,
      items: DEFAULT_STATE.items.map((fallback, index) => ({
        ...fallback,
        ...(saved.items[index] || {}),
      })),
      history: Array.isArray(saved.history)
        ? saved.history
            .filter((entry) => entry && entry.month && entry.total && entry.details)
            .map((entry) => ({
              ...entry,
              period: isBillingPeriod(entry.period) ? entry.period : billingPeriodFromLabel(entry.month),
            }))
        : [],
    };
  } catch {
    return cloneDefaultState();
  }
}

function saveState() {
  window.clearTimeout(persistenceTimer);
  persistenceTimer = null;
  try {
    localStorage.setItem(STORAGE_KEY, JSON.stringify(state));
  } catch {
    showToast("Не вдалося зберегти дані на пристрої", "error");
  }
}

function scheduleStateSave() {
  window.clearTimeout(persistenceTimer);
  persistenceTimer = window.setTimeout(saveState, 220);
}

function scheduleComputedUpdate() {
  if (computedFrame !== null) return;
  computedFrame = window.requestAnimationFrame(() => {
    computedFrame = null;
    updateComputedValues();
  });
}

function updateBillingPeriod() {
  const label = formatBillingPeriod(state.period);
  refs.billingMonth.textContent = `Нарахування за ${label}`;
  refs.billingPeriodLabel.textContent = formatBillingPeriod(state.period, true);
  refs.billingPeriodButton.setAttribute("aria-label", `Розрахунковий місяць: ${label.replace(/\.$/, "")}. Змінити`);
}

function updateModalState() {
  const hasOpenModal = !refs.periodDialog.hidden || !refs.newMonthDialog.hidden;
  document.body.classList.toggle("has-open-modal", hasOpenModal);
}

function closePeriodDialog(restoreFocus = true) {
  refs.periodDialog.hidden = true;
  refs.billingPeriodButton.setAttribute("aria-expanded", "false");
  updateModalState();
  if (restoreFocus) refs.billingPeriodButton.focus({ preventScroll: true });
}

function closeNewMonthDialog(restoreFocus = true) {
  refs.newMonthDialog.hidden = true;
  updateModalState();
  if (restoreFocus) refs.newMonthButton.focus({ preventScroll: true });
}

function getModalFocusTargets(modal) {
  return [...modal.querySelectorAll("button:not(:disabled), [href], input:not(:disabled), textarea:not(:disabled), [tabindex]:not([tabindex='-1'])")]
    .filter((element) => !element.hidden);
}

function handleModalKeyboard(event, modal, closeModal) {
  if (modal.hidden) return;
  if (event.key === "Escape") {
    event.preventDefault();
    closeModal();
    return;
  }
  if (event.key !== "Tab") return;

  const targets = getModalFocusTargets(modal);
  if (!targets.length) return;
  const first = targets[0];
  const last = targets[targets.length - 1];
  if (event.shiftKey && document.activeElement === first) {
    event.preventDefault();
    last.focus();
  } else if (!event.shiftKey && document.activeElement === last) {
    event.preventDefault();
    first.focus();
  }
}

function selectBillingPeriod(period) {
  if (!isSelectablePeriod(period)) return;
  state.period = period;
  saveState();
  updateBillingPeriod();
  closePeriodDialog();
  showToast(`Обрано ${formatBillingPeriod(period)}`, "success");
}

function renderPeriodPicker() {
  const latestYear = Number(LATEST_COMPLETED_PERIOD.slice(0, 4));
  refs.periodYearLabel.textContent = String(pickerYear);
  refs.periodPrevYear.disabled = pickerYear <= MIN_PICKER_YEAR;
  refs.periodNextYear.disabled = pickerYear >= latestYear;
  refs.periodMonthGrid.replaceChildren();

  MONTH_LABELS.forEach((label, index) => {
    const period = `${pickerYear}-${String(index + 1).padStart(2, "0")}`;
    const monthButton = createElement("button", "month-button", label);
    const fullLabel = formatBillingPeriod(period, true);
    const isSelected = period === state.period;
    const isSaved = state.history.some((entry) => entry.period === period);

    monthButton.type = "button";
    monthButton.disabled = !isSelectablePeriod(period);
    monthButton.dataset.period = period;
    monthButton.classList.toggle("is-selected", isSelected);
    monthButton.classList.toggle("is-saved", isSaved);
    monthButton.setAttribute("aria-pressed", String(isSelected));
    monthButton.setAttribute("aria-label", `${fullLabel}${isSaved ? ", збережено" : ""}`);
    monthButton.addEventListener("click", () => selectBillingPeriod(period));
    refs.periodMonthGrid.append(monthButton);
  });
}

function openPeriodDialog() {
  pickerYear = Number(state.period.slice(0, 4));
  renderPeriodPicker();
  refs.billingPeriodButton.setAttribute("aria-expanded", "true");
  refs.periodDialog.hidden = false;
  updateModalState();
  window.requestAnimationFrame(() => refs.periodMonthGrid.querySelector(".is-selected")?.focus());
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
  const nextTotal = formatMoney(calculation.roundedTotal);
  const nextMessage = buildPaymentMessage(state.items, calculation);
  if (refs.total.textContent !== nextTotal) refs.total.textContent = nextTotal;
  if (refs.message.value !== nextMessage) refs.message.value = nextMessage;

  calculation.entries.forEach((entry) => {
    const item = state.items[entry.index];
    const card = refs.services.querySelector(`.service-card[data-index="${entry.index}"]`);
    if (!card) return;

    const serviceTotal = card.querySelector('[data-role="service-total"]');
    const nextServiceTotal = formatMoney(entry.amount);
    if (serviceTotal.textContent !== nextServiceTotal) serviceTotal.textContent = nextServiceTotal;
    const usage = card.querySelector('[data-role="usage"]');
    const nextUsage = `${formatNumber(entry.usage)} ${item.unit}`;
    if (usage && usage.textContent !== nextUsage) usage.textContent = nextUsage;

    const errorText = validateItem(item);
    const error = card.querySelector('[data-role="error"]');
    if (error.textContent !== errorText) error.textContent = errorText;
    card.classList.toggle("has-error", Boolean(errorText));
    const invalid = errorText ? "true" : "false";
    card.querySelectorAll("input").forEach((input) => {
      if (input.getAttribute("aria-invalid") !== invalid) input.setAttribute("aria-invalid", invalid);
    });
  });
}

function renderHistory() {
  refs.historyList.replaceChildren();
  const history = [...state.history].sort((first, second) => {
    const byPeriod = String(second.period || "").localeCompare(String(first.period || ""));
    if (byPeriod !== 0) return byPeriod;
    return String(second.savedAt || "").localeCompare(String(first.savedAt || ""));
  });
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
  window.scrollTo(0, 0);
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

  if (state.history.some((entry) => entry.period === state.period)) {
    showToast("Цей місяць уже збережено", "warning");
    return;
  }

  const calculation = calculateState(state.items);
  state.history.push({
    period: state.period,
    month: formatBillingPeriod(state.period, true),
    total: formatMoney(calculation.roundedTotal),
    details: buildPaymentMessage(state.items, calculation),
    savedAt: new Date().toISOString(),
  });
  saveState();
  renderHistory();
  showToast("Місяць збережено в історії", "success");
}

function startNewMonth() {
  const nextPeriod = shiftBillingPeriod(state.period, 1);
  const canMoveForward = isSelectablePeriod(nextPeriod);
  state.items = state.items.map((item) =>
    item.type === "meter"
      ? { ...item, prev: String(item.curr || item.prev), curr: "" }
      : item,
  );
  if (canMoveForward) state.period = nextPeriod;
  saveState();
  updateBillingPeriod();
  renderServices();
  showToast(
    canMoveForward
      ? `Створено ${formatBillingPeriod(state.period)}`
      : "Показники перенесено для нового розрахунку",
    "success",
  );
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

updateBillingPeriod();

refs.billingPeriodButton.addEventListener("click", openPeriodDialog);
refs.periodPrevYear.addEventListener("click", () => {
  if (pickerYear <= MIN_PICKER_YEAR) return;
  pickerYear -= 1;
  renderPeriodPicker();
});
refs.periodNextYear.addEventListener("click", () => {
  const latestYear = Number(LATEST_COMPLETED_PERIOD.slice(0, 4));
  if (pickerYear >= latestYear) return;
  pickerYear += 1;
  renderPeriodPicker();
});
refs.periodLatestButton.addEventListener("click", () => selectBillingPeriod(LATEST_COMPLETED_PERIOD));
refs.periodDialogClose.addEventListener("click", () => closePeriodDialog());
refs.periodDialog.addEventListener("click", (event) => {
  if (event.target === refs.periodDialog) closePeriodDialog();
});
refs.periodDialog.addEventListener("keydown", (event) =>
  handleModalKeyboard(event, refs.periodDialog, closePeriodDialog),
);

refs.services.addEventListener("input", (event) => {
  const input = event.target.closest("[data-index][data-field]");
  if (!input) return;

  const index = Number(input.dataset.index);
  const field = input.dataset.field;
  state.items[index][field] = input.value;
  scheduleStateSave();
  scheduleComputedUpdate();
});

refs.tabs.forEach((tab) => tab.addEventListener("click", () => activateTab(tab.dataset.tab)));
document.querySelectorAll("[data-go-to]").forEach((button) =>
  button.addEventListener("click", () => activateTab(button.dataset.goTo)),
);

refs.copyButton.addEventListener("click", copyMessage);
refs.saveButton.addEventListener("click", saveMonth);
refs.newMonthButton.addEventListener("click", () => {
  refs.newMonthDialog.hidden = false;
  updateModalState();
  window.requestAnimationFrame(() => refs.cancelNewMonth.focus());
});

refs.confirmNewMonth.addEventListener("click", () => {
  closeNewMonthDialog(false);
  startNewMonth();
  refs.newMonthButton.focus({ preventScroll: true });
});

refs.cancelNewMonth.addEventListener("click", () => closeNewMonthDialog());
refs.newMonthDialog.addEventListener("click", (event) => {
  if (event.target === refs.newMonthDialog) closeNewMonthDialog();
});
refs.newMonthDialog.addEventListener("keydown", (event) =>
  handleModalKeyboard(event, refs.newMonthDialog, closeNewMonthDialog),
);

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
  const hadServiceWorkerController = Boolean(navigator.serviceWorker.controller);
  let reloadingForServiceWorkerUpdate = false;

  navigator.serviceWorker.addEventListener("controllerchange", () => {
    if (!hadServiceWorkerController || reloadingForServiceWorkerUpdate) return;
    reloadingForServiceWorkerUpdate = true;
    window.location.reload();
  });

  window.addEventListener("load", () => {
    navigator.serviceWorker.register("./service-worker.js?v=4", { updateViaCache: "none" }).catch(() => {
      showToast("Офлайн-режим тимчасово недоступний", "warning");
    });
  });
}

window.addEventListener("pagehide", saveState);
document.addEventListener("visibilitychange", () => {
  if (document.visibilityState === "hidden") saveState();
});

renderServices();
renderHistory();
