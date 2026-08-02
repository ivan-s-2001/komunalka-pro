import {
  DEFAULT_READINGS,
  METER_SERVICE_IDS,
  SERVICE_CATALOG,
  aggregateAnalytics,
  buildItemsForPeriod,
  buildPaymentMessage,
  calculateState,
  createMonthRecord,
  formatBillingPeriod,
  formatMoney,
  formatNumber,
  formatShortPeriod,
  isBillingPeriod,
  isDecimalInput,
  migrateLegacyState,
  recordToItems,
  resolvePrice,
  shiftBillingPeriod,
  validateItem,
} from "./logic.js";
import { KomunalkaRepository } from "./storage.js";

const LEGACY_STORAGE_KEY = "kom_state_v7";
const LATEST_COMPLETED_PERIOD = getLatestCompletedPeriod();
const MIN_PICKER_YEAR = 2000;
const MONTH_LABELS = ["Січ", "Лют", "Бер", "Кві", "Тра", "Чер", "Лип", "Сер", "Вер", "Жов", "Лис", "Гру"];
const SVG_NAMESPACE = "http://www.w3.org/2000/svg";
const SERVICE_ICON_NAMES = Object.freeze({
  rent: "house",
  apartment_fee: "building",
  hot_water: "shower",
  hot_water_sewerage: "waves",
  cold_water: "droplet",
  electricity: "zap",
  subscription: "receipt",
  heating: "flame",
});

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
  liveBadge: document.querySelector(".live-badge"),
  editingBanner: document.querySelector("#editing-banner"),
  savedBanner: document.querySelector("#saved-banner"),
  message: document.querySelector("#payment-message"),
  copyButton: document.querySelector("#copy-message-button"),
  saveButton: document.querySelector("#save-month-button"),
  newMonthButton: document.querySelector("#new-month-button"),
  cancelEditButton: document.querySelector("#cancel-edit-button"),
  newMonthDialog: document.querySelector("#new-month-dialog"),
  cancelNewMonth: document.querySelector("#cancel-new-month"),
  confirmNewMonth: document.querySelector("#confirm-new-month"),
  historyList: document.querySelector("#history-list"),
  historyEmpty: document.querySelector("#history-empty"),
  historyCount: document.querySelector("#history-count"),
  analyticsContent: document.querySelector("#analytics-content"),
  analyticsEmpty: document.querySelector("#analytics-empty"),
  analyticsYear: document.querySelector("#analytics-year"),
  analyticsPeriod: document.querySelector("#analytics-period"),
  analyticsService: document.querySelector("#analytics-service"),
  analyticsLatestTotal: document.querySelector("#analytics-latest-total"),
  totalChart: document.querySelector("#total-chart"),
  breakdownChart: document.querySelector("#breakdown-chart"),
  usageChart: document.querySelector("#usage-chart"),
  pricingList: document.querySelector("#pricing-list"),
  priceDialog: document.querySelector("#price-dialog"),
  priceForm: document.querySelector("#price-form"),
  priceDialogTitle: document.querySelector("#price-dialog-title"),
  priceServiceName: document.querySelector("#price-service-name"),
  priceValue: document.querySelector("#price-value"),
  priceValueLabel: document.querySelector("#price-value-label"),
  priceError: document.querySelector("#price-error"),
  priceDialogClose: document.querySelector("#price-dialog-close"),
  cancelPrice: document.querySelector("#cancel-price"),
  introDialog: document.querySelector("#intro-dialog"),
  introSlides: [...document.querySelectorAll("[data-intro-slide]")],
  introDots: [...document.querySelectorAll("[data-intro-dot]")],
  introSkipButton: document.querySelector("#intro-skip-button"),
  introPreviousButton: document.querySelector("#intro-previous-button"),
  introNextButton: document.querySelector("#intro-next-button"),
  introFinishButton: document.querySelector("#intro-finish-button"),
  showIntroButton: document.querySelector("#show-intro-button"),
  resetDataDialog: document.querySelector("#reset-data-dialog"),
  openResetDataButton: document.querySelector("#open-reset-data-button"),
  cancelResetDataButton: document.querySelector("#cancel-reset-data-button"),
  confirmResetDataButton: document.querySelector("#confirm-reset-data-button"),
  photoDialog: document.querySelector("#photo-dialog"),
  photoDialogTitle: document.querySelector("#photo-dialog-title"),
  photoDialogImage: document.querySelector("#photo-dialog-image"),
  photoDialogClose: document.querySelector("#photo-dialog-close"),
  toast: document.querySelector("#toast"),
  tabs: [...document.querySelectorAll("[data-tab]")],
  views: [...document.querySelectorAll("[data-view]")],
};

const state = {
  repository: null,
  period: LATEST_COMPLETED_PERIOD,
  pricing: {},
  records: [],
  record: null,
  draft: null,
  items: [],
  calculation: calculateState([]),
  mode: "draft",
  activeTab: "calculation",
  analyticsYear: "",
  analyticsPeriod: "",
  analyticsService: METER_SERVICE_IDS[0],
  priceEditor: null,
  introIndex: 0,
};

let toastTimer = null;
let persistenceTimer = null;
let computedFrame = null;
let pickerYear = Number(state.period.slice(0, 4));
let serviceRenderVersion = 0;
let serviceObjectUrls = [];
let dialogObjectUrl = "";
let renderedModeKey = "";
const serviceViewRefs = new Map();
const deferredViews = {
  history: true,
  analytics: true,
  settings: true,
};

function getLatestCompletedPeriod() {
  const date = new Date();
  date.setDate(1);
  date.setMonth(date.getMonth() - 1);
  return `${date.getFullYear()}-${String(date.getMonth() + 1).padStart(2, "0")}`;
}

function isSelectablePeriod(period) {
  return isBillingPeriod(period) && period <= LATEST_COMPLETED_PERIOD;
}

function createElement(tag, className, text) {
  const element = document.createElement(tag);
  if (className) element.className = className;
  if (text !== undefined) element.textContent = text;
  return element;
}

function updateText(element, value) {
  if (element.textContent !== value) element.textContent = value;
}

function createIcon(name, className = "") {
  const icon = createElement("span", `icon icon--${name}${className ? ` ${className}` : ""}`);
  icon.setAttribute("aria-hidden", "true");
  return icon;
}

function getServiceIconName(serviceId) {
  return SERVICE_ICON_NAMES[serviceId] || "circle-dollar";
}

function createSvgElement(tag, attributes = {}, text = "") {
  const element = document.createElementNS(SVG_NAMESPACE, tag);
  Object.entries(attributes).forEach(([name, value]) => element.setAttribute(name, String(value)));
  if (text) element.textContent = text;
  return element;
}

function updateModalState() {
  const hasOpenModal = [refs.introDialog, refs.periodDialog, refs.newMonthDialog, refs.priceDialog, refs.resetDataDialog, refs.photoDialog]
    .some((modal) => !modal.hidden);
  document.body.classList.toggle("has-open-modal", hasOpenModal);
}

function getModalFocusTargets(modal) {
  return [...modal.querySelectorAll("button:not(:disabled), [href], input:not(:disabled), select:not(:disabled), textarea:not(:disabled), [tabindex]:not([tabindex='-1'])")]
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
  const last = targets.at(-1);
  if (event.shiftKey && document.activeElement === first) {
    event.preventDefault();
    last.focus();
  } else if (!event.shiftKey && document.activeElement === last) {
    event.preventDefault();
    first.focus();
  }
}

function showToast(message, type = "success") {
  window.clearTimeout(toastTimer);
  refs.toast.textContent = message;
  refs.toast.dataset.type = type;
  refs.toast.classList.add("is-visible");
  toastTimer = window.setTimeout(() => refs.toast.classList.remove("is-visible"), 2800);
}

function updateBillingPeriod() {
  const label = formatBillingPeriod(state.period);
  refs.billingMonth.textContent = `Нарахування за ${label}`;
  refs.billingPeriodLabel.textContent = formatBillingPeriod(state.period, true);
  refs.billingPeriodButton.setAttribute("aria-label", `Розрахунковий місяць: ${label.replace(/\.$/, "")}. Змінити`);
}

function readingsFromItems(items, carryForward = false) {
  return Object.fromEntries(
    items
      .filter((item) => item.type === "meter")
      .map((item) => [
        item.id,
        carryForward
          ? { prev: String(item.curr || item.prev || ""), curr: "" }
          : { prev: String(item.prev ?? ""), curr: String(item.curr ?? "") },
      ]),
  );
}

function getPreviousRecord(period) {
  return [...state.records]
    .filter((record) => record.period < period)
    .sort((first, second) => second.period.localeCompare(first.period))[0] || null;
}

function createDraft(period, seedItems = null) {
  let readings;
  if (seedItems) {
    readings = readingsFromItems(seedItems, true);
  } else {
    const previousRecord = getPreviousRecord(period);
    readings = previousRecord
      ? readingsFromItems(recordToItems(previousRecord), true)
      : Object.fromEntries(METER_SERVICE_IDS.map((id) => [id, { ...DEFAULT_READINGS[id] }]));
  }

  return {
    period,
    readings,
    editing: false,
    sourceUpdatedAt: "",
    updatedAt: new Date().toISOString(),
  };
}

function refreshItems() {
  if (state.mode === "saved" && state.record) {
    state.items = recordToItems(state.record);
  } else {
    state.items = buildItemsForPeriod(SERVICE_CATALOG, state.draft?.readings || {}, state.pricing, state.period);
  }
  state.calculation = calculateState(state.items);
}

async function loadPeriod(period, { createIfMissing = true } = {}) {
  if (!isSelectablePeriod(period)) return;
  window.clearTimeout(persistenceTimer);
  persistenceTimer = null;

  state.period = period;
  state.record = state.records.find((record) => record.period === period) || null;
  const existingDraft = await state.repository.getDraft(period);

  if (state.record && existingDraft?.editing) {
    state.mode = "editing";
    state.draft = existingDraft;
  } else if (state.record) {
    state.mode = "saved";
    state.draft = null;
  } else if (existingDraft) {
    state.mode = "draft";
    state.draft = existingDraft;
  } else if (createIfMissing) {
    state.mode = "draft";
    state.draft = createDraft(period);
    await state.repository.putDraft(state.draft);
  }

  await state.repository.setMeta("selectedPeriod", period);
  refreshItems();
  updateBillingPeriod();
  await renderServices();
}

function scheduleDraftSave() {
  if (!state.draft || state.mode === "saved") return;
  window.clearTimeout(persistenceTimer);
  state.draft.updatedAt = new Date().toISOString();
  persistenceTimer = window.setTimeout(async () => {
    persistenceTimer = null;
    try {
      await state.repository.putDraft(state.draft);
    } catch {
      showToast("Не вдалося зберегти чернетку", "error");
    }
  }, 240);
}

async function flushDraftSave() {
  if (!state.draft || state.mode === "saved") return;
  window.clearTimeout(persistenceTimer);
  persistenceTimer = null;
  state.draft.updatedAt = new Date().toISOString();
  await state.repository.putDraft(state.draft);
}

function scheduleComputedUpdate() {
  if (computedFrame !== null) return;
  computedFrame = window.requestAnimationFrame(() => {
    computedFrame = null;
    refreshItems();
    renderComputedValues();
  });
}

function createField({ label, value, serviceId, field, placeholder, readOnly = false }) {
  const wrapper = createElement("label", "field");
  const labelText = createElement("span", "field__label", label);
  const input = createElement("input", "field__input");
  input.type = "text";
  input.inputMode = "decimal";
  input.autocomplete = "off";
  input.spellcheck = false;
  input.value = value ?? "";
  input.placeholder = placeholder || "0";
  input.readOnly = readOnly;
  input.setAttribute("aria-label", label);
  if (!readOnly) {
    input.dataset.serviceId = serviceId;
    input.dataset.field = field;
  } else {
    input.classList.add("field__input--readonly");
  }
  wrapper.append(labelText, input);
  return wrapper;
}

function clearServiceObjectUrls() {
  serviceObjectUrls.forEach((url) => URL.revokeObjectURL(url));
  serviceObjectUrls = [];
}

async function renderPhotoControl(container, item, version) {
  const scope = state.mode === "saved" ? "record" : "draft";
  let photo = null;
  try {
    photo = await state.repository.getPhoto(state.period, item.id, scope);
  } catch {
    container.append(createElement("p", "photo-error", "Фото тимчасово недоступне"));
    return;
  }
  if (version !== serviceRenderVersion) return;
  container.replaceChildren();

  if (photo?.blob) {
    const previewButton = createElement("button", "photo-preview");
    previewButton.type = "button";
    previewButton.setAttribute("aria-label", `Відкрити фото: ${item.name}`);
    const url = URL.createObjectURL(photo.blob);
    serviceObjectUrls.push(url);
    const image = document.createElement("img");
    image.src = url;
    image.alt = "";
    image.loading = "lazy";
    image.decoding = "async";
    const previewLabel = createElement("span", "photo-preview__label");
    previewLabel.append(createIcon("eye"), document.createTextNode("Переглянути"));
    previewButton.append(image, previewLabel);
    previewButton.addEventListener("click", () => openPhotoDialog(photo, item));
    container.append(previewButton);
  } else {
    const empty = createElement("div", "photo-empty");
    const emptyIcon = createElement("span");
    emptyIcon.append(createIcon("camera"));
    empty.append(emptyIcon, createElement("p", "", "Фото показника не додано"));
    container.append(empty);
  }

  if (state.mode !== "saved") {
    const controls = createElement("div", "photo-actions");
    const input = document.createElement("input");
    input.type = "file";
    input.accept = "image/*";
    input.setAttribute("capture", "environment");
    input.hidden = true;
    input.addEventListener("change", async () => {
      const [file] = input.files || [];
      if (file) await handlePhotoFile(item, file);
      input.value = "";
    });
    const addButton = createElement("button", "mini-button", photo ? "Замінити" : "Додати фото");
    addButton.type = "button";
    addButton.prepend(createIcon(photo ? "image" : "camera"));
    addButton.addEventListener("click", () => input.click());
    controls.append(input, addButton);
    if (photo) {
      const removeButton = createElement("button", "mini-button mini-button--danger", "Видалити");
      removeButton.type = "button";
      removeButton.prepend(createIcon("trash"));
      removeButton.addEventListener("click", () => removePhoto(item));
      controls.append(removeButton);
    }
    container.append(controls);
  }
}

async function renderServices() {
  const version = ++serviceRenderVersion;
  clearServiceObjectUrls();
  serviceViewRefs.clear();

  const fragment = document.createDocumentFragment();
  const photoJobs = [];
  state.items.forEach((item, index) => {
    const card = createElement("article", "service-card");
    card.dataset.index = String(index);
    card.dataset.serviceId = item.id;

    const header = createElement("div", "service-card__header");
    const identity = createElement("div", "service-identity");
    const icon = createElement("span", "service-icon");
    icon.setAttribute("aria-hidden", "true");
    icon.append(createIcon(getServiceIconName(item.id)));
    const meta = createElement("div", "service-meta");
    const title = createElement("h2", "", item.name);
    const typeLabel = item.type === "fixed" ? "Фіксований платіж" : item.type === "linked" ? "Пов’язаний тариф" : "За лічильником";
    meta.append(title, createElement("p", "", typeLabel));
    identity.append(icon, meta);
    const serviceTotal = createElement("strong", "service-total", "0,00 ₴");
    serviceTotal.dataset.role = "service-total";
    header.append(identity, serviceTotal);
    card.append(header);

    const editable = state.mode !== "saved";
    const fields = createElement("div", item.type === "meter" ? "fields-grid fields-grid--meter" : "fields-grid");

    if (item.type === "fixed") {
      fields.append(createField({ label: "Сума, ₴", value: item.sum, serviceId: item.id, field: "sum", readOnly: true }));
    } else if (item.type === "meter") {
      fields.append(
        createField({ label: "Було", value: item.prev, serviceId: item.id, field: "prev", readOnly: !editable }),
        createField({ label: "Стало", value: item.curr, serviceId: item.id, field: "curr", placeholder: "Введіть показник", readOnly: !editable }),
        createField({ label: "Тариф, ₴", value: item.tariff, serviceId: item.id, field: "tariff", readOnly: true }),
      );
    } else {
      fields.append(createField({ label: "Тариф, ₴", value: item.tariff, serviceId: item.id, field: "tariff", readOnly: true }));
      fields.append(createElement("p", "linked-note", "Обсяг автоматично береться з показників гарячої води."));
    }
    card.append(fields);

    let usageValue = null;
    if (item.type !== "fixed") {
      const usage = createElement("div", "usage-row");
      usageValue = createElement("strong", "", "0");
      usageValue.dataset.role = "usage";
      usage.append(createElement("span", "", "Використано"), usageValue);
      card.append(usage);
    }

    if (item.type === "meter") {
      const photoArea = createElement("div", "meter-photo");
      photoArea.append(createElement("p", "photo-loading", "Завантаження фото…"));
      card.append(photoArea);
      photoJobs.push(() => renderPhotoControl(photoArea, item, version));
    }

    const error = createElement("p", "field-error");
    error.dataset.role = "error";
    error.setAttribute("role", "alert");
    card.append(error);
    serviceViewRefs.set(item.id, {
      card,
      error,
      inputs: [...fields.querySelectorAll("input")],
      serviceTotal,
      usage: usageValue,
    });
    fragment.append(card);
  });

  refs.services.replaceChildren(fragment);
  updateText(refs.servicesCount, String(SERVICE_CATALOG.length));
  renderComputedValues();
  await Promise.all(photoJobs.map((renderPhoto) => renderPhoto()));
}

function renderModeControls() {
  const modeKey = `${state.mode}:${state.period}`;
  if (modeKey === renderedModeKey) return;
  renderedModeKey = modeKey;

  refs.editingBanner.hidden = state.mode !== "editing";
  refs.savedBanner.hidden = state.mode !== "saved";
  refs.cancelEditButton.hidden = state.mode !== "editing";
  refs.newMonthButton.hidden = state.mode === "editing";
  const nextPeriod = shiftBillingPeriod(state.period, 1);
  refs.newMonthButton.disabled = !isSelectablePeriod(nextPeriod);
  refs.newMonthButton.title = refs.newMonthButton.disabled ? "Наступний завершений місяць ще недоступний" : "";

  if (state.mode === "saved") {
    refs.saveButton.replaceChildren(createIcon("pencil"), document.createTextNode("Редагувати місяць"));
    updateText(refs.liveBadge, "Збережено");
  } else if (state.mode === "editing") {
    refs.saveButton.replaceChildren(createIcon("check"), document.createTextNode("Оновити місяць"));
    updateText(refs.liveBadge, "Чернетка змін");
  } else {
    refs.saveButton.replaceChildren(createIcon("check"), document.createTextNode("Зберегти місяць"));
    updateText(refs.liveBadge, "Автозбереження");
  }
}

function renderComputedValues() {
  const payableTotal = state.mode === "saved" && state.record
    ? state.record.payableTotal
    : state.calculation.roundedTotal;
  updateText(refs.total, formatMoney(payableTotal));
  const message = state.mode === "saved" && state.record
    ? state.record.message
    : buildPaymentMessage(state.items, state.calculation);
  if (refs.message.value !== message) refs.message.value = message;

  state.calculation.entries.forEach((entry) => {
    const item = state.items[entry.index];
    const view = serviceViewRefs.get(item.id);
    if (!view) return;
    updateText(view.serviceTotal, formatMoney(entry.amount));
    if (view.usage) updateText(view.usage, `${formatNumber(entry.usage)} ${item.unit}`);
    const errorText = state.mode === "saved" ? "" : validateItem(item);
    updateText(view.error, errorText);
    const hasError = Boolean(errorText);
    view.card.classList.toggle("has-error", hasError);
    const ariaInvalid = hasError ? "true" : "false";
    view.inputs.forEach((input) => {
      if (input.getAttribute("aria-invalid") !== ariaInvalid) input.setAttribute("aria-invalid", ariaInvalid);
    });
  });

  renderModeControls();
}

function hasValidationErrors() {
  return state.items.some((item) => Boolean(validateItem(item)));
}

async function saveMonth() {
  if (hasValidationErrors()) {
    activateTab("calculation");
    showToast("Перевірте виділені показники", "error");
    return;
  }

  try {
    await flushDraftSave();
    const previousSavedAt = state.mode === "editing" ? state.record?.savedAt : "";
    const record = createMonthRecord({ period: state.period, items: state.items, previousSavedAt });
    const committed = await state.repository.saveRecordFromDraft(record, METER_SERVICE_IDS);
    state.records = state.records.filter((candidate) => candidate.period !== committed.period);
    state.records.push(committed);
    state.record = committed;
    state.draft = null;
    state.mode = "saved";
    deferredViews.history = true;
    deferredViews.analytics = true;
    refreshItems();
    await renderServices();
    showToast(previousSavedAt ? "Місяць оновлено" : "Місяць збережено в історії", "success");
  } catch (error) {
    console.error(error);
    showToast("Не вдалося зберегти місяць", "error");
  }
}

async function beginEdit(record = state.record) {
  if (!record) return;
  try {
    await state.repository.copyRecordPhotosToDraft(record.period, METER_SERVICE_IDS);
    const draft = {
      period: record.period,
      readings: readingsFromItems(recordToItems(record)),
      editing: true,
      sourceUpdatedAt: record.updatedAt,
      updatedAt: new Date().toISOString(),
    };
    await state.repository.putDraft(draft);
    state.period = record.period;
    state.record = record;
    state.draft = draft;
    state.mode = "editing";
    await state.repository.setMeta("selectedPeriod", record.period);
    refreshItems();
    updateBillingPeriod();
    activateTab("calculation");
    await renderServices();
    showToast("Місяць відкрито для редагування", "success");
  } catch (error) {
    console.error(error);
    showToast("Не вдалося відкрити редагування", "error");
  }
}

async function cancelEdit() {
  if (state.mode !== "editing" || !state.record) return;
  try {
    window.clearTimeout(persistenceTimer);
    persistenceTimer = null;
    await state.repository.discardDraft(state.period, METER_SERVICE_IDS);
    state.draft = null;
    state.mode = "saved";
    refreshItems();
    await renderServices();
    showToast("Зміни скасовано", "success");
  } catch {
    showToast("Не вдалося скасувати зміни", "error");
  }
}

async function startNewMonth() {
  const nextPeriod = shiftBillingPeriod(state.period, 1);
  if (!isSelectablePeriod(nextPeriod)) {
    showToast("Наступний завершений місяць ще недоступний", "warning");
    return;
  }

  const existingRecord = state.records.find((record) => record.period === nextPeriod);
  const existingDraft = await state.repository.getDraft(nextPeriod);
  if (!existingRecord && !existingDraft) {
    await state.repository.putDraft(createDraft(nextPeriod, state.items));
  }
  await loadPeriod(nextPeriod);
  showToast(`Відкрито ${formatBillingPeriod(nextPeriod)}`, "success");
}

function closePeriodDialog(restoreFocus = true) {
  refs.periodDialog.hidden = true;
  refs.billingPeriodButton.setAttribute("aria-expanded", "false");
  updateModalState();
  if (restoreFocus) refs.billingPeriodButton.focus({ preventScroll: true });
}

function renderPeriodPicker() {
  if (refs.periodDialog.hidden) return;
  const latestYear = Number(LATEST_COMPLETED_PERIOD.slice(0, 4));
  refs.periodYearLabel.textContent = String(pickerYear);
  refs.periodPrevYear.disabled = pickerYear <= MIN_PICKER_YEAR;
  refs.periodNextYear.disabled = pickerYear >= latestYear;
  refs.periodMonthGrid.replaceChildren();

  MONTH_LABELS.forEach((label, index) => {
    const period = `${pickerYear}-${String(index + 1).padStart(2, "0")}`;
    const button = createElement("button", "month-button", label);
    const isSelected = period === state.period;
    const isSaved = state.records.some((record) => record.period === period);
    button.type = "button";
    button.disabled = !isSelectablePeriod(period);
    button.classList.toggle("is-selected", isSelected);
    button.classList.toggle("is-saved", isSaved);
    button.setAttribute("aria-pressed", String(isSelected));
    button.setAttribute("aria-label", `${formatBillingPeriod(period, true)}${isSaved ? ", збережено" : ""}`);
    button.addEventListener("click", async () => {
      closePeriodDialog(false);
      await loadPeriod(period);
      refs.billingPeriodButton.focus({ preventScroll: true });
      showToast(`Обрано ${formatBillingPeriod(period)}`, "success");
    });
    refs.periodMonthGrid.append(button);
  });
}

function openPeriodDialog() {
  pickerYear = Number(state.period.slice(0, 4));
  refs.billingPeriodButton.setAttribute("aria-expanded", "true");
  refs.periodDialog.hidden = false;
  renderPeriodPicker();
  updateModalState();
  window.requestAnimationFrame(() => refs.periodMonthGrid.querySelector(".is-selected")?.focus());
}

function closeNewMonthDialog(restoreFocus = true) {
  refs.newMonthDialog.hidden = true;
  updateModalState();
  if (restoreFocus) refs.newMonthButton.focus({ preventScroll: true });
}

function renderHistory() {
  refs.historyList.replaceChildren();
  const records = [...state.records].sort((first, second) => second.period.localeCompare(first.period));
  refs.historyEmpty.hidden = records.length > 0;
  refs.historyList.hidden = records.length === 0;
  refs.historyCount.textContent = pluralizeMonths(records.length);

  records.forEach((record, index) => {
    const article = createElement("article", "history-item");
    const toggle = createElement("button", "history-toggle");
    toggle.type = "button";
    toggle.setAttribute("aria-expanded", "false");
    const left = createElement("span", "history-toggle__left");
    const calendar = createElement("span", "history-calendar");
    calendar.setAttribute("aria-hidden", "true");
    calendar.append(createIcon("calendar-days"));
    const labels = createElement("span", "history-labels");
    const photoCount = record.photoServiceIds?.length || 0;
    labels.append(
      createElement("strong", "", formatBillingPeriod(record.period, true)),
      createElement("small", "", photoCount ? `${photoCount} ${pluralizePhotos(photoCount)}` : "Збережений розрахунок"),
    );
    left.append(calendar, labels);
    const right = createElement("span", "history-toggle__right");
    const chevron = createElement("span", "history-chevron");
    chevron.append(createIcon("chevron-down"));
    right.append(createElement("strong", "", formatMoney(record.payableTotal)), chevron);
    toggle.append(left, right);

    const details = createElement("div", "history-details history-details--structured");
    details.id = `history-details-${index}`;
    details.hidden = true;
    toggle.setAttribute("aria-controls", details.id);
    const rows = createElement("div", "history-service-list");
    record.services.forEach((service) => {
      const row = createElement("div", "history-service-row");
      const label = createElement("span", "history-service-label");
      label.append(createIcon(getServiceIconName(service.id)), document.createTextNode(service.name));
      const amount = createElement("strong", "", formatMoney(service.amount));
      row.append(label, amount);
      if (service.type !== "fixed") {
        row.append(createElement("small", "", `${formatNumber(service.usage)} ${service.unit} × ${formatMoney(service.price)}`));
      }
      rows.append(row);
    });
    const editButton = createElement("button", "button button--secondary history-edit");
    editButton.append(createIcon("pencil"), document.createTextNode("Редагувати місяць"));
    editButton.type = "button";
    editButton.addEventListener("click", () => beginEdit(record));
    details.append(rows, editButton);
    toggle.addEventListener("click", () => {
      const expanded = toggle.getAttribute("aria-expanded") === "true";
      toggle.setAttribute("aria-expanded", String(!expanded));
      details.hidden = expanded;
      article.classList.toggle("is-open", !expanded);
    });
    article.append(toggle, details);
    refs.historyList.append(article);
  });
  deferredViews.history = false;
}

function pluralizeMonths(count) {
  const mod10 = count % 10;
  const mod100 = count % 100;
  if (mod10 === 1 && mod100 !== 11) return `${count} місяць`;
  if (mod10 >= 2 && mod10 <= 4 && (mod100 < 12 || mod100 > 14)) return `${count} місяці`;
  return `${count} місяців`;
}

function pluralizePhotos(count) {
  return count === 1 ? "фото" : "фото";
}

function createChartSvg({ height = 240, title, label }) {
  const svg = createSvgElement("svg", {
    viewBox: `0 0 640 ${height}`,
    role: "img",
    "aria-label": label,
    preserveAspectRatio: "xMidYMid meet",
  });
  svg.append(createSvgElement("title", {}, title));
  return svg;
}

function renderTotalChart(points) {
  refs.totalChart.replaceChildren();
  if (!points.length) return;
  const svg = createChartSvg({
    title: "Загальні витрати за місяцями",
    label: points.map((point) => `${formatBillingPeriod(point.period)}: ${formatMoney(point.value)}`).join("; "),
  });
  const max = Math.max(...points.map((point) => point.value), 1);
  const chartLeft = 32;
  const chartWidth = 576;
  const baseline = 196;
  const slot = chartWidth / points.length;
  svg.append(createSvgElement("line", { x1: chartLeft, y1: baseline, x2: chartLeft + chartWidth, y2: baseline, class: "chart-axis" }));
  points.forEach((point, index) => {
    const height = Math.max(3, (point.value / max) * 142);
    const width = Math.min(38, slot * 0.62);
    const x = chartLeft + slot * index + (slot - width) / 2;
    const y = baseline - height;
    const group = createSvgElement("g", { class: "chart-point", tabindex: "0", role: "button" });
    group.setAttribute("aria-label", `${formatBillingPeriod(point.period)}: ${formatMoney(point.value)}. Показати розподіл.`);
    group.append(
      createSvgElement("rect", { x, y, width, height, rx: 8, class: "chart-bar" }),
      createSvgElement("text", { x: x + width / 2, y: 220, class: "chart-label", "text-anchor": "middle" }, formatShortPeriod(point.period).split(" ")[0]),
    );
    const selectPoint = () => {
      state.analyticsPeriod = point.period;
      refs.analyticsPeriod.value = point.period;
      renderBreakdownChart(state.records.find((record) => record.period === point.period));
    };
    group.addEventListener("click", selectPoint);
    group.addEventListener("keydown", (event) => {
      if (event.key === "Enter" || event.key === " ") {
        event.preventDefault();
        selectPoint();
      }
    });
    svg.append(group);
  });
  refs.totalChart.append(svg);
}

function renderBreakdownChart(record) {
  refs.breakdownChart.replaceChildren();
  if (!record) return;
  const services = record.services || [];
  const height = Math.max(250, services.length * 38 + 18);
  const svg = createChartSvg({
    height,
    title: `Розподіл витрат за ${formatBillingPeriod(record.period)}`,
    label: services.map((service) => `${service.name}: ${formatMoney(service.amount)}`).join("; "),
  });
  const max = Math.max(...services.map((service) => Number(service.amount) || 0), 1);
  services.forEach((service, index) => {
    const y = 12 + index * 38;
    const width = Math.max(2, ((Number(service.amount) || 0) / max) * 330);
    const shortName = service.name.length > 24 ? `${service.name.slice(0, 22)}…` : service.name;
    svg.append(
      createSvgElement("text", { x: 8, y: y + 15, class: "chart-service-label" }, shortName),
      createSvgElement("rect", { x: 245, y, width, height: 20, rx: 7, class: "chart-bar chart-bar--soft" }),
      createSvgElement("text", { x: 630, y: y + 15, class: "chart-value", "text-anchor": "end" }, formatMoney(service.amount)),
    );
  });
  refs.breakdownChart.append(svg);
}

function renderUsageChart(points, service) {
  refs.usageChart.replaceChildren();
  if (!points.length) return;
  const svg = createChartSvg({
    title: `Споживання: ${service.name}`,
    label: points.map((point) => `${formatBillingPeriod(point.period)}: ${formatNumber(point.value)} ${service.unit}`).join("; "),
  });
  const max = Math.max(...points.map((point) => point.value), 1);
  const left = 42;
  const width = 550;
  const baseline = 190;
  const step = points.length > 1 ? width / (points.length - 1) : 0;
  const coordinates = points.map((point, index) => ({
    ...point,
    x: points.length === 1 ? left + width / 2 : left + index * step,
    y: baseline - (point.value / max) * 130,
  }));
  svg.append(
    createSvgElement("line", { x1: left, y1: baseline, x2: left + width, y2: baseline, class: "chart-axis" }),
    createSvgElement("polyline", { points: coordinates.map((point) => `${point.x},${point.y}`).join(" "), class: "chart-line" }),
  );
  coordinates.forEach((point) => {
    svg.append(
      createSvgElement("circle", { cx: point.x, cy: point.y, r: 6, class: "chart-dot" }),
      createSvgElement("text", { x: point.x, y: point.y - 12, class: "chart-value", "text-anchor": "middle" }, formatNumber(point.value)),
      createSvgElement("text", { x: point.x, y: 217, class: "chart-label", "text-anchor": "middle" }, formatShortPeriod(point.period).split(" ")[0]),
    );
  });
  refs.usageChart.append(svg);
}

function renderAnalytics() {
  const years = [...new Set(state.records.map((record) => record.period.slice(0, 4)))].sort().reverse();
  refs.analyticsYear.replaceChildren();
  years.forEach((year) => refs.analyticsYear.append(new Option(year, year)));
  if (!years.length) {
    refs.analyticsContent.hidden = true;
    refs.analyticsEmpty.hidden = false;
    deferredViews.analytics = false;
    return;
  }
  refs.analyticsContent.hidden = false;
  refs.analyticsEmpty.hidden = true;
  if (!years.includes(state.analyticsYear)) state.analyticsYear = years[0];
  refs.analyticsYear.value = state.analyticsYear;

  const analytics = aggregateAnalytics(state.records, state.analyticsYear);
  const periods = analytics.records.map((record) => record.period);
  if (!periods.includes(state.analyticsPeriod)) state.analyticsPeriod = periods.at(-1);
  refs.analyticsPeriod.replaceChildren();
  analytics.records.slice().reverse().forEach((record) => {
    refs.analyticsPeriod.append(new Option(formatBillingPeriod(record.period, true), record.period));
  });
  refs.analyticsPeriod.value = state.analyticsPeriod;

  refs.analyticsService.replaceChildren();
  SERVICE_CATALOG.filter((service) => service.type === "meter").forEach((service) => {
    refs.analyticsService.append(new Option(service.name, service.id));
  });
  if (!METER_SERVICE_IDS.includes(state.analyticsService)) state.analyticsService = METER_SERVICE_IDS[0];
  refs.analyticsService.value = state.analyticsService;

  const latest = analytics.records.at(-1);
  refs.analyticsLatestTotal.textContent = latest ? formatMoney(latest.payableTotal) : formatMoney(0);
  renderTotalChart(analytics.totals);
  renderBreakdownChart(analytics.records.find((record) => record.period === state.analyticsPeriod));
  renderUsageChart(
    analytics.usageByService[state.analyticsService] || [],
    SERVICE_CATALOG.find((service) => service.id === state.analyticsService),
  );
  deferredViews.analytics = false;
}

function renderPricing() {
  refs.pricingList.replaceChildren();
  SERVICE_CATALOG.forEach((service) => {
    const pricing = state.pricing[service.id] || { serviceId: service.id, entries: [] };
    const current = resolvePrice(pricing.entries, state.period);
    const card = createElement("article", "pricing-card");
    const header = createElement("div", "pricing-card__header");
    const identity = createElement("div", "service-identity");
    const icon = createElement("span", "service-icon");
    icon.setAttribute("aria-hidden", "true");
    icon.append(createIcon(getServiceIconName(service.id)));
    const meta = createElement("div", "service-meta");
    meta.append(
      createElement("h2", "", service.name),
      createElement("p", "", service.type === "fixed" ? "Фіксована сума" : "Тариф за одиницю"),
    );
    identity.append(icon, meta);
    const activePrice = createElement("div", "active-price");
    activePrice.append(createElement("small", "", "Поточне значення"), createElement("strong", "", formatMoney(current?.value || 0)));
    header.append(identity, activePrice);
    const edit = createElement("button", "mini-button pricing-edit");
    edit.append(createIcon("pencil"), document.createTextNode("Змінити значення"));
    edit.type = "button";
    edit.addEventListener("click", () => openPriceDialog(service.id));
    card.append(header, edit);
    refs.pricingList.append(card);
  });
  deferredViews.settings = false;
}

function openPriceDialog(serviceId) {
  const service = SERVICE_CATALOG.find((candidate) => candidate.id === serviceId);
  const entries = state.pricing[serviceId]?.entries || [];
  const current = resolvePrice(entries, state.period);
  state.priceEditor = { serviceId };
  refs.priceDialogTitle.textContent = service.type === "fixed" ? "Змінити суму" : "Змінити тариф";
  refs.priceServiceName.replaceChildren(createIcon(getServiceIconName(service.id)), document.createTextNode(service.name));
  refs.priceValueLabel.textContent = service.type === "fixed" ? "Сума, ₴" : "Тариф, ₴";
  refs.priceValue.value = current?.value || "";
  refs.priceError.textContent = "";
  refs.priceDialog.hidden = false;
  updateModalState();
  window.requestAnimationFrame(() => refs.priceValue.focus());
}

function closePriceDialog() {
  refs.priceDialog.hidden = true;
  state.priceEditor = null;
  updateModalState();
}

async function savePriceEntry(event) {
  event.preventDefault();
  const editor = state.priceEditor;
  if (!editor) return;
  const value = refs.priceValue.value.trim();
  if (!value || !isDecimalInput(value)) {
    refs.priceError.textContent = "Введіть число, наприклад 125,50";
    return;
  }

  const updated = {
    serviceId: editor.serviceId,
    entries: [{ effectiveFrom: "2000-01", value }],
  };
  try {
    await state.repository.putPricing(updated);
    state.pricing[editor.serviceId] = updated;
    closePriceDialog();
    renderPricing();
    if (state.mode !== "saved") {
      refreshItems();
      await renderServices();
    }
    showToast("Значення оновлено", "success");
  } catch {
    refs.priceError.textContent = "Не вдалося зберегти значення";
  }
}

function loadImage(file) {
  return new Promise((resolve, reject) => {
    const url = URL.createObjectURL(file);
    const image = new Image();
    image.onload = () => {
      URL.revokeObjectURL(url);
      resolve(image);
    };
    image.onerror = () => {
      URL.revokeObjectURL(url);
      reject(new Error("Не вдалося прочитати зображення"));
    };
    image.src = url;
  });
}

function canvasToBlob(canvas) {
  return new Promise((resolve, reject) => {
    canvas.toBlob((blob) => blob ? resolve(blob) : reject(new Error("Не вдалося стиснути фото")), "image/jpeg", 0.82);
  });
}

async function compressPhoto(file) {
  if (!file.type.startsWith("image/")) throw new Error("Оберіть файл зображення");
  if (file.size > 25 * 1024 * 1024) throw new Error("Фото завелике. Максимум — 25 МБ");
  const image = await loadImage(file);
  const scale = Math.min(1, 1600 / Math.max(image.naturalWidth, image.naturalHeight));
  const width = Math.max(1, Math.round(image.naturalWidth * scale));
  const height = Math.max(1, Math.round(image.naturalHeight * scale));
  const canvas = document.createElement("canvas");
  canvas.width = width;
  canvas.height = height;
  const context = canvas.getContext("2d", { alpha: false });
  context.fillStyle = "#ffffff";
  context.fillRect(0, 0, width, height);
  context.drawImage(image, 0, 0, width, height);
  return { blob: await canvasToBlob(canvas), width, height };
}

async function handlePhotoFile(item, file) {
  if (state.mode === "saved") return;
  showToast("Обробляємо фото…", "success");
  try {
    const compressed = await compressPhoto(file);
    await state.repository.putPhoto({
      period: state.period,
      serviceId: item.id,
      scope: "draft",
      ...compressed,
    });
    await renderServices();
    showToast("Фото збережено в чернетці", "success");
  } catch (error) {
    console.error(error);
    showToast(error.name === "QuotaExceededError" ? "На пристрої недостатньо місця" : error.message, "error");
  }
}

async function removePhoto(item) {
  try {
    await state.repository.deletePhoto(state.period, item.id, "draft");
    await renderServices();
    showToast("Фото видалено з чернетки", "success");
  } catch {
    showToast("Не вдалося видалити фото", "error");
  }
}

function openPhotoDialog(photo, item) {
  if (dialogObjectUrl) URL.revokeObjectURL(dialogObjectUrl);
  dialogObjectUrl = URL.createObjectURL(photo.blob);
  refs.photoDialogTitle.textContent = item.name;
  refs.photoDialogImage.src = dialogObjectUrl;
  refs.photoDialogImage.alt = `Фото лічильника: ${item.name}`;
  refs.photoDialog.hidden = false;
  updateModalState();
  window.requestAnimationFrame(() => refs.photoDialogClose.focus());
}

function closePhotoDialog() {
  refs.photoDialog.hidden = true;
  refs.photoDialogImage.removeAttribute("src");
  if (dialogObjectUrl) URL.revokeObjectURL(dialogObjectUrl);
  dialogObjectUrl = "";
  updateModalState();
}

function renderIntroSlide(index) {
  state.introIndex = Math.max(0, Math.min(index, refs.introSlides.length - 1));
  refs.introSlides.forEach((slide, slideIndex) => {
    slide.hidden = slideIndex !== state.introIndex;
  });
  refs.introDots.forEach((dot, dotIndex) => {
    const active = dotIndex === state.introIndex;
    dot.classList.toggle("is-active", active);
    if (active) dot.setAttribute("aria-current", "step");
    else dot.removeAttribute("aria-current");
  });
  const isFirst = state.introIndex === 0;
  const isLast = state.introIndex === refs.introSlides.length - 1;
  refs.introPreviousButton.hidden = isFirst;
  refs.introNextButton.hidden = isLast;
  refs.introFinishButton.hidden = !isLast;
}

function openIntro() {
  renderIntroSlide(0);
  refs.introDialog.hidden = false;
  updateModalState();
  window.requestAnimationFrame(() => refs.introSkipButton.focus());
}

async function closeIntro() {
  refs.introDialog.hidden = true;
  updateModalState();
  try {
    await state.repository?.setMeta("introCompleted", true);
  } catch {
    showToast("Не вдалося зберегти стан презентації", "warning");
  }
}

function openResetDataDialog() {
  refs.resetDataDialog.hidden = false;
  updateModalState();
  window.requestAnimationFrame(() => refs.cancelResetDataButton.focus());
}

function closeResetDataDialog() {
  if (refs.confirmResetDataButton.disabled) return;
  refs.resetDataDialog.hidden = true;
  updateModalState();
  refs.openResetDataButton.focus({ preventScroll: true });
}

async function resetAllData() {
  const defaultLabel = refs.confirmResetDataButton.textContent;
  refs.confirmResetDataButton.disabled = true;
  refs.cancelResetDataButton.disabled = true;
  refs.confirmResetDataButton.textContent = "Видалення…";
  window.clearTimeout(persistenceTimer);
  persistenceTimer = null;
  state.draft = null;

  try {
    await state.repository.resetAllData();
    try {
      localStorage.removeItem(LEGACY_STORAGE_KEY);
    } catch {
      // IndexedDB є основним сховищем; його вже успішно очищено.
    }
    state.repository.close();
    window.location.reload();
  } catch (error) {
    console.error(error);
    refs.confirmResetDataButton.disabled = false;
    refs.cancelResetDataButton.disabled = false;
    refs.confirmResetDataButton.textContent = defaultLabel;
    showToast("Не вдалося скинути дані", "error");
  }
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

function activateTab(name) {
  state.activeTab = name;
  refs.tabs.forEach((tab) => {
    const active = tab.dataset.tab === name;
    tab.classList.toggle("is-active", active);
    tab.setAttribute("aria-selected", String(active));
  });
  refs.views.forEach((view) => {
    view.hidden = view.dataset.view !== name;
  });
  if (name === "history" && deferredViews.history) renderHistory();
  if (name === "analytics" && deferredViews.analytics) renderAnalytics();
  if (name === "settings" && deferredViews.settings) renderPricing();
  window.scrollTo(0, 0);
}

function showFatalError() {
  refs.services.replaceChildren();
  const fatal = createElement("div", "empty-state");
  const fatalIcon = createElement("div", "empty-state__icon");
  fatalIcon.append(createIcon("circle-alert"));
  fatal.append(
    fatalIcon,
    createElement("h2", "", "Не вдалося відкрити локальні дані"),
    createElement("p", "", "Перезавантажте сторінку або перевірте, чи браузер дозволяє локальне сховище."),
  );
  refs.services.append(fatal);
  refs.saveButton.disabled = true;
  refs.newMonthButton.disabled = true;
}

async function initialize() {
  try {
    state.repository = await KomunalkaRepository.open();
    if (!(await state.repository.isInitialized())) {
      let legacy = null;
      try {
        legacy = localStorage.getItem(LEGACY_STORAGE_KEY);
      } catch {
        legacy = null;
      }
      const migration = migrateLegacyState(legacy, LATEST_COMPLETED_PERIOD);
      if (!isSelectablePeriod(migration.selectedPeriod)) {
        migration.selectedPeriod = LATEST_COMPLETED_PERIOD;
        migration.draft.period = LATEST_COMPLETED_PERIOD;
      }
      await state.repository.initialize(migration);
    }

    state.pricing = await state.repository.getPricing();
    state.records = await state.repository.getRecords();
    const storedPeriod = await state.repository.getMeta("selectedPeriod");
    state.period = isSelectablePeriod(storedPeriod) ? storedPeriod : LATEST_COMPLETED_PERIOD;
    state.analyticsYear = state.records.map((record) => record.period.slice(0, 4)).sort().at(-1) || state.period.slice(0, 4);
    await loadPeriod(state.period);
    if (!(await state.repository.getMeta("introCompleted"))) openIntro();
  } catch (error) {
    console.error(error);
    showFatalError();
    showToast("Локальне сховище недоступне", "error");
  }
}

refs.billingPeriodButton.addEventListener("click", openPeriodDialog);
refs.periodPrevYear.addEventListener("click", () => {
  if (pickerYear > MIN_PICKER_YEAR) {
    pickerYear -= 1;
    renderPeriodPicker();
  }
});
refs.periodNextYear.addEventListener("click", () => {
  const latestYear = Number(LATEST_COMPLETED_PERIOD.slice(0, 4));
  if (pickerYear < latestYear) {
    pickerYear += 1;
    renderPeriodPicker();
  }
});
refs.periodLatestButton.addEventListener("click", async () => {
  closePeriodDialog(false);
  await loadPeriod(LATEST_COMPLETED_PERIOD);
  refs.billingPeriodButton.focus({ preventScroll: true });
});
refs.periodDialogClose.addEventListener("click", () => closePeriodDialog());
refs.periodDialog.addEventListener("click", (event) => {
  if (event.target === refs.periodDialog) closePeriodDialog();
});
refs.periodDialog.addEventListener("keydown", (event) => handleModalKeyboard(event, refs.periodDialog, closePeriodDialog));

refs.services.addEventListener("input", (event) => {
  const input = event.target.closest("[data-service-id][data-field]");
  if (!input || !state.draft) return;
  const serviceId = input.dataset.serviceId;
  const field = input.dataset.field;
  if (!state.draft.readings[serviceId]) return;
  state.draft.readings[serviceId][field] = input.value;
  scheduleDraftSave();
  scheduleComputedUpdate();
});

refs.tabs.forEach((tab) => tab.addEventListener("click", () => activateTab(tab.dataset.tab)));
document.querySelectorAll("[data-go-to]").forEach((button) => button.addEventListener("click", () => activateTab(button.dataset.goTo)));
refs.copyButton.addEventListener("click", copyMessage);
refs.saveButton.addEventListener("click", () => state.mode === "saved" ? beginEdit() : saveMonth());
refs.cancelEditButton.addEventListener("click", cancelEdit);
refs.newMonthButton.addEventListener("click", () => {
  if (refs.newMonthButton.disabled) return;
  refs.newMonthDialog.hidden = false;
  updateModalState();
  window.requestAnimationFrame(() => refs.cancelNewMonth.focus());
});
refs.confirmNewMonth.addEventListener("click", async () => {
  closeNewMonthDialog(false);
  await startNewMonth();
});
refs.cancelNewMonth.addEventListener("click", () => closeNewMonthDialog());
refs.newMonthDialog.addEventListener("click", (event) => {
  if (event.target === refs.newMonthDialog) closeNewMonthDialog();
});
refs.newMonthDialog.addEventListener("keydown", (event) => handleModalKeyboard(event, refs.newMonthDialog, closeNewMonthDialog));

refs.analyticsYear.addEventListener("change", () => {
  state.analyticsYear = refs.analyticsYear.value;
  state.analyticsPeriod = "";
  renderAnalytics();
});
refs.analyticsPeriod.addEventListener("change", () => {
  state.analyticsPeriod = refs.analyticsPeriod.value;
  renderBreakdownChart(state.records.find((record) => record.period === state.analyticsPeriod));
});
refs.analyticsService.addEventListener("change", () => {
  state.analyticsService = refs.analyticsService.value;
  const analytics = aggregateAnalytics(state.records, state.analyticsYear);
  renderUsageChart(
    analytics.usageByService[state.analyticsService] || [],
    SERVICE_CATALOG.find((service) => service.id === state.analyticsService),
  );
});

refs.priceForm.addEventListener("submit", savePriceEntry);
refs.priceDialogClose.addEventListener("click", closePriceDialog);
refs.cancelPrice.addEventListener("click", closePriceDialog);
refs.priceDialog.addEventListener("click", (event) => {
  if (event.target === refs.priceDialog) closePriceDialog();
});
refs.priceDialog.addEventListener("keydown", (event) => handleModalKeyboard(event, refs.priceDialog, closePriceDialog));

refs.showIntroButton.addEventListener("click", openIntro);
refs.introSkipButton.addEventListener("click", closeIntro);
refs.introPreviousButton.addEventListener("click", () => renderIntroSlide(state.introIndex - 1));
refs.introNextButton.addEventListener("click", () => renderIntroSlide(state.introIndex + 1));
refs.introFinishButton.addEventListener("click", closeIntro);
refs.introDots.forEach((dot) => dot.addEventListener("click", () => renderIntroSlide(Number(dot.dataset.introDot))));
refs.introDialog.addEventListener("click", (event) => {
  if (event.target === refs.introDialog) closeIntro();
});
refs.introDialog.addEventListener("keydown", (event) => handleModalKeyboard(event, refs.introDialog, closeIntro));

refs.openResetDataButton.addEventListener("click", openResetDataDialog);
refs.cancelResetDataButton.addEventListener("click", closeResetDataDialog);
refs.confirmResetDataButton.addEventListener("click", resetAllData);
refs.resetDataDialog.addEventListener("click", (event) => {
  if (event.target === refs.resetDataDialog) closeResetDataDialog();
});
refs.resetDataDialog.addEventListener("keydown", (event) => handleModalKeyboard(event, refs.resetDataDialog, closeResetDataDialog));

refs.photoDialogClose.addEventListener("click", closePhotoDialog);
refs.photoDialog.addEventListener("click", (event) => {
  if (event.target === refs.photoDialog) closePhotoDialog();
});
refs.photoDialog.addEventListener("keydown", (event) => handleModalKeyboard(event, refs.photoDialog, closePhotoDialog));

if ("serviceWorker" in navigator && window.location.protocol !== "file:") {
  const hadController = Boolean(navigator.serviceWorker.controller);
  let reloading = false;
  navigator.serviceWorker.addEventListener("controllerchange", () => {
    if (!hadController || reloading) return;
    reloading = true;
    window.location.reload();
  });
  window.addEventListener("load", () => {
    navigator.serviceWorker.register("./service-worker.js?v=16", { updateViaCache: "none" }).catch(() => {
      showToast("Офлайн-режим тимчасово недоступний", "warning");
    });
  });
}

window.addEventListener("pagehide", () => {
  if (state.draft && state.repository) state.repository.putDraft(state.draft).catch(() => {});
  clearServiceObjectUrls();
  if (dialogObjectUrl) URL.revokeObjectURL(dialogObjectUrl);
});
document.addEventListener("visibilitychange", () => {
  if (document.visibilityState === "hidden" && state.draft && state.repository) state.repository.putDraft(state.draft).catch(() => {});
});

updateBillingPeriod();
initialize();
