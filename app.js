import {
  DEFAULT_READINGS,
  DEFAULT_PRICES,
  MESSAGE_TEMPLATES,
  SERVICE_CATALOG,
  SERVICE_ICON_EMOJI,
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
  manualReadingsFromFollowingRecord,
  meterServiceIds,
  migrateLegacyState,
  parseDecimal,
  recordToItems,
  resolvePrice,
  serviceInitial,
  shiftBillingPeriod,
  sortServices,
  upsertPriceEntry,
  validateItem,
  validateServiceDefinition,
} from "./logic.js";
import { KomunalkaRepository } from "./storage.js";

const LEGACY_STORAGE_KEY = "kom_state_v7";
const LATEST_COMPLETED_PERIOD = getLatestCompletedPeriod();
const MIN_PICKER_YEAR = 2000;
const MAX_PICKER_YEAR = 9999;
const MONTH_LABELS = ["Січ", "Лют", "Бер", "Кві", "Тра", "Чер", "Лип", "Сер", "Вер", "Жов", "Лис", "Гру"];
const SVG_NAMESPACE = "http://www.w3.org/2000/svg";
const VALID_TABS = new Set(["calculation", "message", "history", "analytics", "settings"]);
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
  periodDialogKicker: document.querySelector("#period-dialog-kicker"),
  periodDialogTitle: document.querySelector("#period-dialog-title"),
  periodDialogLegend: document.querySelector("#period-dialog-legend"),
  periodYearLabel: document.querySelector("#period-year-label"),
  periodPrevYear: document.querySelector("#period-prev-year"),
  periodNextYear: document.querySelector("#period-next-year"),
  periodLatestButton: document.querySelector("#period-latest-button"),
  periodDialogClose: document.querySelector("#period-dialog-close"),
  total: document.querySelector("#total-value"),
  servicesCount: document.querySelector("#services-count"),
  services: document.querySelector("#services-list"),
  editingBanner: document.querySelector("#editing-banner"),
  manualEntryBanner: document.querySelector("#manual-entry-banner"),
  savedBanner: document.querySelector("#saved-banner"),
  message: document.querySelector("#payment-message"),
  messageFormatCurrent: document.querySelector("#message-format-current"),
  messageTemplateOptions: [...document.querySelectorAll("[data-message-template]")],
  messageOutputButtons: [...document.querySelectorAll("[data-message-output]")],
  messageOutputPanels: [...document.querySelectorAll("[data-message-output-panel]")],
  copyButton: document.querySelector("#copy-message-button"),
  paymentImagePreview: document.querySelector("#payment-image-preview"),
  paymentImageLoading: document.querySelector("#payment-image-loading"),
  paymentImageStatus: document.querySelector("#payment-image-status"),
  downloadPaymentImage: document.querySelector("#download-payment-image"),
  sharePaymentImage: document.querySelector("#share-payment-image"),
  saveButton: document.querySelector("#save-month-button"),
  cancelEditButton: document.querySelector("#cancel-edit-button"),
  historyList: document.querySelector("#history-list"),
  historyEmpty: document.querySelector("#history-empty"),
  historyCount: document.querySelector("#history-count"),
  addManualMonthButtons: [...document.querySelectorAll("[data-add-manual-month]")],
  analyticsContent: document.querySelector("#analytics-content"),
  analyticsEmpty: document.querySelector("#analytics-empty"),
  analyticsYearFilter: document.querySelector("#analytics-year-filter"),
  analyticsYear: document.querySelector("#analytics-year"),
  analyticsPeriod: document.querySelector("#analytics-period"),
  analyticsService: document.querySelector("#analytics-service"),
  analyticsLatestTotal: document.querySelector("#analytics-latest-total"),
  totalChart: document.querySelector("#total-chart"),
  breakdownChart: document.querySelector("#breakdown-chart"),
  usageChart: document.querySelector("#usage-chart"),
  pricingList: document.querySelector("#pricing-list"),
  settingsServicesCount: document.querySelector("#settings-services-count"),
  addCategoryButton: document.querySelector("#add-category-button"),
  priceDialog: document.querySelector("#price-dialog"),
  priceForm: document.querySelector("#price-form"),
  priceDialogTitle: document.querySelector("#price-dialog-title"),
  priceServiceName: document.querySelector("#price-service-name"),
  priceValue: document.querySelector("#price-value"),
  priceValueLabel: document.querySelector("#price-value-label"),
  pricePeriodHint: document.querySelector("#price-period-hint"),
  priceError: document.querySelector("#price-error"),
  priceDialogClose: document.querySelector("#price-dialog-close"),
  cancelPrice: document.querySelector("#cancel-price"),
  categoryDialog: document.querySelector("#category-dialog"),
  categoryForm: document.querySelector("#category-form"),
  categoryDialogClose: document.querySelector("#category-dialog-close"),
  categoryName: document.querySelector("#category-name"),
  categoryType: document.querySelector("#category-type"),
  categoryUnitField: document.querySelector("#category-unit-field"),
  categoryUnit: document.querySelector("#category-unit"),
  categoryLinkedField: document.querySelector("#category-linked-field"),
  categoryLinkedTo: document.querySelector("#category-linked-to"),
  categoryIconOptions: [...document.querySelectorAll("[data-icon-choice]")],
  categoryValueLabel: document.querySelector("#category-value-label"),
  categoryValue: document.querySelector("#category-value"),
  categoryError: document.querySelector("#category-error"),
  cancelCategory: document.querySelector("#cancel-category"),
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
  exitDialog: document.querySelector("#exit-dialog"),
  cancelExitButton: document.querySelector("#cancel-exit-button"),
  confirmExitButton: document.querySelector("#confirm-exit-button"),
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
  services: SERVICE_CATALOG.map((service) => ({ ...service })),
  period: LATEST_COMPLETED_PERIOD,
  pricing: {},
  records: [],
  record: null,
  draft: null,
  items: [],
  calculation: calculateState([]),
  mode: "draft",
  activeTab: "calculation",
  messageTemplate: MESSAGE_TEMPLATES[0].id,
  messageOutput: "text",
  analyticsYear: "",
  analyticsPeriod: "",
  analyticsService: "",
  priceEditor: null,
  categoryIcon: "",
  introIndex: 0,
};

let toastTimer = null;
let persistenceTimer = null;
let computedFrame = null;
let pickerYear = Number(state.period.slice(0, 4));
let periodPickerMode = "standard";
let periodDialogReturnFocus = null;
let historyPeriodToExpand = "";
let serviceRenderVersion = 0;
let serviceObjectUrls = [];
let dialogObjectUrl = "";
let renderedModeKey = "";
let navigationReady = false;
let allowExit = false;
let paymentImageBlob = null;
let paymentImageUrl = "";
let paymentImageTimer = null;
let paymentImageRevision = 0;
let renderedPaymentImageRevision = -1;
let paymentImageRenderPromise = null;
const paymentImageIconCache = new Map();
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

function normalizeServices(records) {
  const source = Array.isArray(records) && records.length ? records : SERVICE_CATALOG;
  return sortServices(source.map((service, index) => {
    const legacyIconKey = SERVICE_ICON_EMOJI[service.icon] ? service.icon : "";
    const defaultService = SERVICE_CATALOG.find((candidate) => candidate.id === service.id);
    const iconKey = service.iconKey || legacyIconKey || defaultService?.iconKey || "";
    const icon = legacyIconKey ? SERVICE_ICON_EMOJI[legacyIconKey] : (service.icon || SERVICE_ICON_EMOJI[iconKey] || "");
    return {
      ...service,
      name: String(service.name || defaultService?.name || "Категорія").trim(),
      icon,
      iconKey,
      order: Number.isFinite(Number(service.order)) ? Number(service.order) : index,
      custom: Boolean(service.custom || !defaultService),
    };
  }));
}

function currentMeterServiceIds() {
  return meterServiceIds(state.services);
}

function getService(serviceId) {
  return state.services.find((service) => service.id === serviceId);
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

function getServiceIconName(serviceOrId) {
  const service = typeof serviceOrId === "string" ? getService(serviceOrId) : serviceOrId;
  return service?.iconKey || SERVICE_ICON_NAMES[service?.id || serviceOrId] || "";
}

function createServiceVisual(service) {
  const visual = createElement("span", "service-icon");
  visual.setAttribute("aria-hidden", "true");
  const iconName = getServiceIconName(service);
  if (iconName) visual.append(createIcon(iconName));
  else visual.append(createElement("span", "service-initial", serviceInitial(service?.name)));
  return visual;
}

function createSvgElement(tag, attributes = {}, text = "") {
  const element = document.createElementNS(SVG_NAMESPACE, tag);
  Object.entries(attributes).forEach(([name, value]) => element.setAttribute(name, String(value)));
  if (text) element.textContent = text;
  return element;
}

function updateModalState() {
  const hasOpenModal = [refs.introDialog, refs.periodDialog, refs.priceDialog, refs.categoryDialog, refs.resetDataDialog, refs.exitDialog, refs.photoDialog]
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

function valueOverridesFromItems(items) {
  return Object.fromEntries(
    items.map((item) => [item.id, String(item.type === "fixed" ? item.sum ?? "" : item.tariff ?? "")]),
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
      : Object.fromEntries(currentMeterServiceIds().map((id) => [id, { ...(DEFAULT_READINGS[id] || { prev: "", curr: "" }) }]));
  }

  return {
    period,
    readings,
    editing: false,
    sourceUpdatedAt: "",
    updatedAt: new Date().toISOString(),
  };
}

function createManualDraft(period, existingDraft = null) {
  const followingPeriod = shiftBillingPeriod(period, 1);
  const followingRecord = state.records.find((record) => record.period === followingPeriod) || null;
  const readings = existingDraft?.readings || manualReadingsFromFollowingRecord(state.services, period, followingRecord);
  const defaultItems = buildItemsForPeriod(state.services, readings, state.pricing, period);

  return {
    ...existingDraft,
    period,
    readings,
    values: {
      ...valueOverridesFromItems(defaultItems),
      ...(existingDraft?.values || {}),
    },
    manualEntry: true,
    editing: false,
    sourceUpdatedAt: "",
    updatedAt: new Date().toISOString(),
  };
}

function refreshItems() {
  if (state.mode === "saved" && state.record) {
    state.items = recordToItems(state.record);
  } else {
    state.items = buildItemsForPeriod(
      state.services,
      state.draft?.readings || {},
      state.pricing,
      state.period,
      state.draft?.manualEntry ? state.draft.values || {} : {},
    );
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

async function startManualMonth(period) {
  if (!isBillingPeriod(period) || Number(period.slice(0, 4)) < MIN_PICKER_YEAR) return;
  if (state.records.some((record) => record.period === period)) {
    showToast("Цей місяць уже збережено", "warning");
    return;
  }

  try {
    window.clearTimeout(persistenceTimer);
    persistenceTimer = null;
    const existingDraft = await state.repository.getDraft(period);
    const draft = createManualDraft(period, existingDraft);
    await state.repository.putDraft(draft);
    await state.repository.setMeta("selectedPeriod", period);
    state.period = period;
    state.record = null;
    state.draft = draft;
    state.mode = "draft";
    refreshItems();
    updateBillingPeriod();
    activateTab("calculation");
    await renderServices();
    showToast(`Додайте дані за ${formatBillingPeriod(period)}`, "success");
    window.requestAnimationFrame(() => refs.services.querySelector("input:not([readonly])")?.focus({ preventScroll: true }));
  } catch (error) {
    console.error(error);
    showToast("Не вдалося створити ручний місяць", "error");
  }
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

function flushComputedUpdate() {
  if (computedFrame !== null) {
    window.cancelAnimationFrame(computedFrame);
    computedFrame = null;
  }
  refreshItems();
  renderComputedValues();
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
    const icon = createServiceVisual(item);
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
    const manualValuesEditable = editable && Boolean(state.draft?.manualEntry);
    const fields = createElement("div", item.type === "meter" ? "fields-grid fields-grid--meter" : "fields-grid");

    if (item.type === "fixed") {
      fields.append(createField({ label: "Сума, ₴", value: item.sum, serviceId: item.id, field: "sum", readOnly: !manualValuesEditable }));
    } else if (item.type === "meter") {
      fields.append(
        createField({ label: "Було", value: item.prev, serviceId: item.id, field: "prev", readOnly: !editable }),
        createField({ label: "Стало", value: item.curr, serviceId: item.id, field: "curr", placeholder: "Введіть показник", readOnly: !editable }),
        createField({ label: "Тариф, ₴", value: item.tariff, serviceId: item.id, field: "tariff", readOnly: !manualValuesEditable }),
      );
    } else {
      fields.append(createField({ label: "Тариф, ₴", value: item.tariff, serviceId: item.id, field: "tariff", readOnly: !manualValuesEditable }));
      const sourceName = state.services.find((service) => service.id === item.linkedTo)?.name || "пов’язаного лічильника";
      fields.append(createElement("p", "linked-note", `Обсяг автоматично береться з показників: ${sourceName}.`));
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
  updateText(refs.servicesCount, String(state.services.length));
  updateText(refs.settingsServicesCount, `${state.services.length} категорій`);
  renderComputedValues();
  await Promise.all(photoJobs.map((renderPhoto) => renderPhoto()));
}

function renderModeControls() {
  const manualEntry = Boolean(state.draft?.manualEntry || state.record?.manualEntry);
  const modeKey = `${state.mode}:${state.period}:${manualEntry}`;
  if (modeKey === renderedModeKey) return;
  renderedModeKey = modeKey;

  refs.editingBanner.hidden = state.mode !== "editing" || manualEntry;
  refs.manualEntryBanner.hidden = !manualEntry || state.mode === "saved";
  refs.savedBanner.hidden = state.mode !== "saved";
  refs.cancelEditButton.hidden = state.mode !== "editing";

  if (state.mode === "saved") {
    refs.saveButton.replaceChildren(createIcon("pencil"), document.createTextNode("Редагувати місяць"));
  } else if (state.mode === "editing") {
    refs.saveButton.replaceChildren(createIcon("check"), document.createTextNode("Оновити місяць"));
  } else {
    refs.saveButton.replaceChildren(createIcon("check"), document.createTextNode("Зберегти в історію"));
  }
}

function renderComputedValues() {
  const payableTotal = state.mode === "saved" && state.record
    ? state.record.payableTotal
    : state.calculation.roundedTotal;
  updateText(refs.total, formatMoney(payableTotal));
  const message = buildPaymentMessage(state.items, state.calculation, state.messageTemplate);
  if (refs.message.value !== message) refs.message.value = message;
  invalidatePaymentImage();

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
  flushComputedUpdate();
  if (hasValidationErrors()) {
    activateTab("calculation");
    showToast("Перевірте виділені показники", "error");
    return;
  }

  try {
    await flushDraftSave();
    const previousSavedAt = state.mode === "editing" ? state.record?.savedAt : "";
    const manualEntry = Boolean(state.draft?.manualEntry || state.record?.manualEntry);
    const record = createMonthRecord({
      period: state.period,
      items: state.items,
      previousSavedAt,
      messageTemplate: state.messageTemplate,
      manualEntry,
    });
    const committed = await state.repository.saveRecordFromDraft(record, currentMeterServiceIds());
    state.records = state.records.filter((candidate) => candidate.period !== committed.period);
    state.records.push(committed);
    state.record = committed;
    state.draft = null;
    state.mode = "saved";
    deferredViews.history = true;
    deferredViews.analytics = true;
    refreshItems();
    await renderServices();
    if (manualEntry) {
      historyPeriodToExpand = committed.period;
      activateTab("history");
    }
    showToast(previousSavedAt ? "Місяць оновлено" : "Місяць збережено в історії", "success");
  } catch (error) {
    console.error(error);
    showToast("Не вдалося зберегти місяць", "error");
  }
}

async function beginEdit(record = state.record) {
  if (!record) return;
  try {
    await state.repository.copyRecordPhotosToDraft(record.period, currentMeterServiceIds());
    const recordItems = recordToItems(record);
    const manualEntry = Boolean(record.manualEntry);
    const draft = {
      period: record.period,
      readings: readingsFromItems(recordItems),
      values: manualEntry ? valueOverridesFromItems(recordItems) : {},
      manualEntry,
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
    await state.repository.discardDraft(state.period, currentMeterServiceIds());
    state.draft = null;
    state.mode = "saved";
    refreshItems();
    await renderServices();
    showToast("Зміни скасовано", "success");
  } catch {
    showToast("Не вдалося скасувати зміни", "error");
  }
}

function closePeriodDialog(restoreFocus = true) {
  refs.periodDialog.hidden = true;
  refs.billingPeriodButton.setAttribute("aria-expanded", "false");
  updateModalState();
  if (restoreFocus) (periodDialogReturnFocus || refs.billingPeriodButton).focus({ preventScroll: true });
  periodDialogReturnFocus = null;
}

function renderPeriodPicker() {
  if (refs.periodDialog.hidden) return;
  const latestYear = Number(LATEST_COMPLETED_PERIOD.slice(0, 4));
  const manualMode = periodPickerMode === "manual";
  refs.periodYearLabel.textContent = String(pickerYear);
  refs.periodPrevYear.disabled = pickerYear <= MIN_PICKER_YEAR;
  refs.periodNextYear.disabled = pickerYear >= (manualMode ? MAX_PICKER_YEAR : latestYear);
  refs.periodDialogKicker.textContent = manualMode ? "Ручне додавання" : "Розрахунковий період";
  refs.periodDialogTitle.textContent = manualMode ? "Додати місяць" : "Оберіть місяць";
  refs.periodDialogLegend.textContent = manualMode
    ? "Крапка позначає вже збережений місяць"
    : "Крапка позначає збережений місяць";
  refs.periodLatestButton.hidden = manualMode;
  refs.periodMonthGrid.replaceChildren();

  MONTH_LABELS.forEach((label, index) => {
    const period = `${pickerYear}-${String(index + 1).padStart(2, "0")}`;
    const button = createElement("button", "month-button", label);
    const isSelected = period === state.period;
    const isSaved = state.records.some((record) => record.period === period);
    button.type = "button";
    button.disabled = manualMode ? isSaved : !isSelectablePeriod(period);
    button.classList.toggle("is-selected", isSelected && !manualMode);
    button.classList.toggle("is-saved", isSaved);
    button.setAttribute("aria-pressed", String(isSelected && !manualMode));
    button.setAttribute(
      "aria-label",
      `${formatBillingPeriod(period, true)}${isSaved ? manualMode ? ", уже збережено" : ", збережено" : ""}`,
    );
    button.addEventListener("click", async () => {
      closePeriodDialog(false);
      if (manualMode) {
        await startManualMonth(period);
      } else {
        await loadPeriod(period);
        refs.billingPeriodButton.focus({ preventScroll: true });
        showToast(`Обрано ${formatBillingPeriod(period)}`, "success");
      }
    });
    refs.periodMonthGrid.append(button);
  });
}

function openPeriodDialog(trigger = refs.billingPeriodButton) {
  periodPickerMode = "standard";
  periodDialogReturnFocus = trigger;
  pickerYear = Number(state.period.slice(0, 4));
  refs.billingPeriodButton.setAttribute("aria-expanded", "true");
  refs.periodDialog.hidden = false;
  renderPeriodPicker();
  updateModalState();
  window.requestAnimationFrame(() => refs.periodMonthGrid.querySelector(".is-selected")?.focus());
}

function openManualPeriodDialog(trigger) {
  periodPickerMode = "manual";
  periodDialogReturnFocus = trigger;
  pickerYear = Math.min(MAX_PICKER_YEAR, Math.max(MIN_PICKER_YEAR, new Date().getFullYear()));
  refs.periodDialog.hidden = false;
  renderPeriodPicker();
  updateModalState();
  window.requestAnimationFrame(() => refs.periodMonthGrid.querySelector(".month-button:not(:disabled)")?.focus());
}

function renderHistory() {
  refs.historyList.replaceChildren();
  const records = [...state.records].sort((first, second) => second.period.localeCompare(first.period));
  refs.historyEmpty.hidden = records.length > 0;
  refs.historyList.hidden = records.length === 0;
  refs.historyCount.textContent = pluralizeMonths(records.length);

  records.forEach((record, index) => {
    const article = createElement("article", "history-item");
    const shouldExpand = record.period === historyPeriodToExpand;
    article.dataset.historyPeriod = record.period;
    const toggle = createElement("button", "history-toggle");
    toggle.type = "button";
    toggle.setAttribute("aria-expanded", String(shouldExpand));
    const left = createElement("span", "history-toggle__left");
    const calendar = createElement("span", "history-calendar");
    calendar.setAttribute("aria-hidden", "true");
    calendar.append(createIcon("calendar-days"));
    const labels = createElement("span", "history-labels");
    const photoCount = record.photoServiceIds?.length || 0;
    const recordDescription = record.manualEntry
      ? photoCount ? `Додано вручну · ${photoCount} ${pluralizePhotos(photoCount)}` : "Додано вручну"
      : photoCount ? `${photoCount} ${pluralizePhotos(photoCount)}` : "Збережений розрахунок";
    labels.append(
      createElement("strong", "", formatBillingPeriod(record.period, true)),
      createElement("small", "", recordDescription),
    );
    left.append(calendar, labels);
    const right = createElement("span", "history-toggle__right");
    const chevron = createElement("span", "history-chevron");
    chevron.append(createIcon("chevron-down"));
    right.append(createElement("strong", "", formatMoney(record.payableTotal)), chevron);
    toggle.append(left, right);

    const details = createElement("div", "history-details history-details--structured");
    details.id = `history-details-${index}`;
    details.hidden = !shouldExpand;
    toggle.setAttribute("aria-controls", details.id);
    const rows = createElement("div", "history-service-list");
    record.services.forEach((service) => {
      const row = createElement("div", "history-service-row");
      const label = createElement("span", "history-service-label");
      const historyIconName = getServiceIconName(service);
      label.append(
        historyIconName ? createIcon(historyIconName) : createElement("span", "history-service-initial", serviceInitial(service.name)),
        document.createTextNode(service.name),
      );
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
    article.classList.toggle("is-open", shouldExpand);
    article.append(toggle, details);
    refs.historyList.append(article);
  });
  const expandedPeriod = historyPeriodToExpand;
  historyPeriodToExpand = "";
  if (expandedPeriod) {
    window.requestAnimationFrame(() => {
      refs.historyList.querySelector(`[data-history-period="${expandedPeriod}"]`)?.scrollIntoView({ behavior: "smooth", block: "start" });
    });
  }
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
    refs.analyticsYearFilter.hidden = true;
    deferredViews.analytics = false;
    return;
  }
  refs.analyticsContent.hidden = false;
  refs.analyticsEmpty.hidden = true;
  refs.analyticsYearFilter.hidden = false;
  if (!years.includes(state.analyticsYear)) state.analyticsYear = years[0];
  refs.analyticsYear.value = state.analyticsYear;

  const analytics = aggregateAnalytics(state.records, state.analyticsYear, state.services);
  const periods = analytics.records.map((record) => record.period);
  if (!periods.includes(state.analyticsPeriod)) state.analyticsPeriod = periods.at(-1);
  refs.analyticsPeriod.replaceChildren();
  analytics.records.slice().reverse().forEach((record) => {
    refs.analyticsPeriod.append(new Option(formatBillingPeriod(record.period, true), record.period));
  });
  refs.analyticsPeriod.value = state.analyticsPeriod;

  refs.analyticsService.replaceChildren();
  state.services.filter((service) => service.type === "meter").forEach((service) => {
    refs.analyticsService.append(new Option(service.name, service.id));
  });
  const meterIds = currentMeterServiceIds();
  if (!meterIds.includes(state.analyticsService)) state.analyticsService = meterIds[0] || "";
  refs.analyticsService.value = state.analyticsService;

  const latest = analytics.records.at(-1);
  refs.analyticsLatestTotal.textContent = latest ? formatMoney(latest.payableTotal) : formatMoney(0);
  renderTotalChart(analytics.totals);
  renderBreakdownChart(analytics.records.find((record) => record.period === state.analyticsPeriod));
  renderUsageChart(
    analytics.usageByService[state.analyticsService] || [],
    state.services.find((service) => service.id === state.analyticsService),
  );
  deferredViews.analytics = false;
}

function formatPriceChangeTime(value) {
  const date = new Date(value);
  if (!value || Number.isNaN(date.getTime())) return "";
  return date.toLocaleString("uk-UA", {
    day: "2-digit",
    month: "2-digit",
    year: "numeric",
    hour: "2-digit",
    minute: "2-digit",
  });
}

function renderPricing() {
  refs.pricingList.replaceChildren();
  state.services.forEach((service, index) => {
    const pricing = state.pricing[service.id] || { serviceId: service.id, entries: [] };
    const current = resolvePrice(pricing.entries, state.period);
    const card = createElement("article", "pricing-card");
    const main = createElement("div", "pricing-card__main");
    const header = createElement("div", "pricing-card__header");
    const identity = createElement("div", "service-identity");
    const icon = createServiceVisual(service);
    const meta = createElement("div", "service-meta");
    meta.append(
      createElement("h2", "", service.name),
      createElement("p", "", service.type === "fixed" ? "Фіксована сума" : service.type === "linked" ? "Пов’язаний тариф" : "Тариф за одиницю"),
    );
    identity.append(icon, meta);
    const activePrice = createElement("div", "active-price");
    activePrice.append(createElement("small", "", "Зараз"), createElement("strong", "", formatMoney(current?.value || 0)));
    header.append(identity, activePrice);

    const actions = createElement("div", "pricing-card__actions");
    const edit = createElement("button", "mini-button pricing-edit");
    edit.append(createIcon("pencil"), document.createTextNode("Змінити"));
    edit.type = "button";
    edit.setAttribute("aria-label", `Змінити значення: ${service.name}`);
    edit.addEventListener("click", () => openPriceDialog(service.id));

    const historyEntries = [...pricing.entries]
      .filter((entry) => isBillingPeriod(entry?.effectiveFrom))
      .sort((first, second) => (
        second.effectiveFrom.localeCompare(first.effectiveFrom)
        || String(second.updatedAt || "").localeCompare(String(first.updatedAt || ""))
      ));
    const historyToggle = createElement("button", "mini-button pricing-history-toggle");
    historyToggle.type = "button";
    historyToggle.append(createIcon("history"), document.createTextNode(`Історія · ${historyEntries.length}`));
    historyToggle.setAttribute("aria-expanded", "false");
    const history = createElement("div", "price-history");
    history.id = `price-history-${index}`;
    history.hidden = true;
    historyToggle.setAttribute("aria-controls", history.id);
    historyEntries.forEach((entry, entryIndex) => {
      const row = createElement("div", "price-row");
      const copy = createElement("span");
      const periodLabel = entry.effectiveFrom === "2000-01"
        ? "Початкове значення"
        : formatBillingPeriod(entry.effectiveFrom, true);
      const changedAt = formatPriceChangeTime(entry.updatedAt);
      const details = [periodLabel, changedAt ? `змінено ${changedAt}` : "", entryIndex === 0 ? "поточне" : ""]
        .filter(Boolean)
        .join(" · ");
      copy.append(
        createElement("strong", "", formatMoney(entry.value)),
        createElement("small", "", details),
      );
      row.append(copy);
      history.append(row);
    });
    historyToggle.addEventListener("click", () => {
      const expanded = historyToggle.getAttribute("aria-expanded") === "true";
      historyToggle.setAttribute("aria-expanded", String(!expanded));
      history.hidden = expanded;
    });
    actions.append(edit, historyToggle);
    main.append(header, actions);
    card.append(main, history);
    refs.pricingList.append(card);
  });
  updateText(refs.settingsServicesCount, `${state.services.length} категорій`);
  deferredViews.settings = false;
}

function openPriceDialog(serviceId) {
  const service = getService(serviceId);
  if (!service) return;
  const entries = state.pricing[serviceId]?.entries || [];
  const current = resolvePrice(entries, state.period);
  state.priceEditor = { serviceId };
  refs.priceDialogTitle.textContent = service.type === "fixed" ? "Змінити суму" : "Змінити тариф";
  const iconName = getServiceIconName(service);
  refs.priceServiceName.replaceChildren(
    iconName ? createIcon(iconName) : createElement("span", "dialog-service-initial", serviceInitial(service.name)),
    document.createTextNode(service.name),
  );
  refs.pricePeriodHint.textContent = `Нове значення буде додано до історії за ${formatBillingPeriod(state.period)}`;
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

  const updated = upsertPriceEntry(state.pricing[editor.serviceId], editor.serviceId, state.period, value);
  try {
    await state.repository.putPricing(updated);
    state.pricing[editor.serviceId] = updated;
    closePriceDialog();
    renderPricing();
    if (state.mode !== "saved") {
      refreshItems();
      await renderServices();
    }
    showToast("Значення оновлено й додано до історії", "success");
  } catch {
    refs.priceError.textContent = "Не вдалося зберегти значення";
  }
}

function selectCategoryIcon(iconKey) {
  state.categoryIcon = iconKey;
  refs.categoryIconOptions.forEach((button) => {
    button.setAttribute("aria-pressed", String(button.dataset.iconChoice === iconKey));
  });
}

function updateCategoryFields() {
  const type = refs.categoryType.value;
  const needsUnit = type === "meter" || type === "linked";
  refs.categoryUnitField.hidden = !needsUnit;
  refs.categoryLinkedField.hidden = type !== "linked";
  refs.categoryValueLabel.textContent = type === "fixed" ? "Початкова сума, ₴" : "Початковий тариф, ₴";
  refs.categoryLinkedTo.replaceChildren();
  currentMeterServiceIds().forEach((serviceId) => {
    const service = getService(serviceId);
    refs.categoryLinkedTo.append(new Option(service.name, service.id));
  });
}

function openCategoryDialog() {
  refs.categoryForm.reset();
  refs.categoryError.textContent = "";
  selectCategoryIcon("");
  updateCategoryFields();
  refs.categoryDialog.hidden = false;
  updateModalState();
  window.requestAnimationFrame(() => refs.categoryName.focus());
}

function closeCategoryDialog(restoreFocus = true) {
  refs.categoryDialog.hidden = true;
  refs.categoryError.textContent = "";
  updateModalState();
  if (restoreFocus) refs.addCategoryButton.focus({ preventScroll: true });
}

function createCategoryId() {
  const suffix = globalThis.crypto?.randomUUID?.() || `${Date.now()}-${Math.random().toString(16).slice(2)}`;
  return `custom-${suffix}`;
}

async function saveCategory(event) {
  event.preventDefault();
  const type = refs.categoryType.value;
  const candidate = {
    name: refs.categoryName.value,
    type,
    unit: refs.categoryUnit.value,
    linkedTo: refs.categoryLinkedTo.value,
  };
  const errors = validateServiceDefinition(candidate, state.services);
  const value = refs.categoryValue.value.trim();
  if (!value || !isDecimalInput(value)) errors.value = "Введіть суму або тариф, наприклад 125,50";
  const firstError = Object.values(errors)[0];
  if (firstError) {
    refs.categoryError.textContent = firstError;
    return;
  }

  const service = {
    id: createCategoryId(),
    name: candidate.name.trim().replace(/\s+/g, " "),
    type,
    unit: type === "fixed" ? "" : candidate.unit.trim(),
    linkedTo: type === "linked" ? candidate.linkedTo : "",
    iconKey: state.categoryIcon,
    icon: SERVICE_ICON_EMOJI[state.categoryIcon] || "",
    order: state.services.reduce((maximum, item) => Math.max(maximum, Number(item.order) || 0), -1) + 1,
    custom: true,
  };
  const pricing = upsertPriceEntry(null, service.id, state.period, value);

  try {
    await state.repository.addServiceWithPricing(service, pricing);
    state.services = sortServices([...state.services, service]);
    state.pricing[service.id] = pricing;
    if (state.draft && service.type === "meter") {
      state.draft.readings[service.id] = { prev: "", curr: "" };
      scheduleDraftSave();
    }
    deferredViews.analytics = true;
    refreshItems();
    await renderServices();
    renderPricing();
    closeCategoryDialog(false);
    showToast(`Категорію «${service.name}» додано`, "success");
  } catch (error) {
    console.error(error);
    refs.categoryError.textContent = "Не вдалося зберегти категорію";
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

function paymentImageTheme(template) {
  if (template === "official") {
    return {
      backgroundStart: "#eef3f8",
      backgroundEnd: "#dfe8f2",
      surface: "#ffffff",
      surfaceSoft: "#f4f7fb",
      text: "#15243a",
      muted: "#66758a",
      accent: "#245fc7",
      border: "#d5dfeb",
      symbolBackground: "#e8f0ff",
      symbolText: "#245fc7",
      dark: false,
    };
  }
  if (template === "compact") {
    return {
      backgroundStart: "#1959ca",
      backgroundEnd: "#08224f",
      surface: "rgba(255,255,255,0.12)",
      surfaceSoft: "rgba(255,255,255,0.08)",
      text: "#f8fbff",
      muted: "#b9d3f5",
      accent: "#8ac8ff",
      border: "rgba(255,255,255,0.18)",
      symbolBackground: "rgba(255,255,255,0.15)",
      symbolText: "#ffffff",
      dark: true,
    };
  }
  return {
    backgroundStart: "#123d8f",
    backgroundEnd: "#06162f",
    surface: "rgba(255,255,255,0.11)",
    surfaceSoft: "rgba(111,174,255,0.12)",
    text: "#f8fbff",
    muted: "#aac8ee",
    accent: "#80c5ff",
    border: "rgba(255,255,255,0.17)",
    symbolBackground: "rgba(128,197,255,0.16)",
    symbolText: "#ffffff",
    dark: true,
  };
}

function canvasRoundedRect(context, x, y, width, height, radius) {
  const safeRadius = Math.min(radius, width / 2, height / 2);
  context.beginPath();
  context.moveTo(x + safeRadius, y);
  context.lineTo(x + width - safeRadius, y);
  context.quadraticCurveTo(x + width, y, x + width, y + safeRadius);
  context.lineTo(x + width, y + height - safeRadius);
  context.quadraticCurveTo(x + width, y + height, x + width - safeRadius, y + height);
  context.lineTo(x + safeRadius, y + height);
  context.quadraticCurveTo(x, y + height, x, y + height - safeRadius);
  context.lineTo(x, y + safeRadius);
  context.quadraticCurveTo(x, y, x + safeRadius, y);
  context.closePath();
}

function fillCanvasRoundedRect(context, x, y, width, height, radius, fill, stroke = "") {
  canvasRoundedRect(context, x, y, width, height, radius);
  context.fillStyle = fill;
  context.fill();
  if (stroke) {
    context.strokeStyle = stroke;
    context.lineWidth = 2;
    context.stroke();
  }
}

function fittedCanvasText(context, text, maxWidth) {
  const source = String(text ?? "");
  if (context.measureText(source).width <= maxWidth) return source;
  let output = source;
  while (output.length > 1 && context.measureText(`${output}…`).width > maxWidth) output = output.slice(0, -1);
  return `${output.trimEnd()}…`;
}

function loadPaymentImageIcon(iconName, color) {
  const cacheKey = `${iconName}:${color}`;
  if (paymentImageIconCache.has(cacheKey)) return paymentImageIconCache.get(cacheKey);
  const promise = fetch(`./icons/ui/${iconName}.svg`)
    .then((response) => {
      if (!response.ok) throw new Error(`Icon ${iconName} is unavailable`);
      return response.text();
    })
    .then((source) => new Promise((resolve, reject) => {
      const image = new Image();
      image.onload = () => resolve(image);
      image.onerror = reject;
      image.src = `data:image/svg+xml;charset=utf-8,${encodeURIComponent(source.replaceAll("currentColor", color))}`;
    }))
    .catch((error) => {
      paymentImageIconCache.delete(cacheKey);
      throw error;
    });
  paymentImageIconCache.set(cacheKey, promise);
  return promise;
}

async function loadPaymentImageIcons(theme) {
  if (state.messageTemplate === "official") return new Map();
  const iconNames = [...new Set(state.items.map((item) => getServiceIconName(item)).filter(Boolean))];
  const entries = await Promise.all(iconNames.map(async (iconName) => {
    try {
      return [iconName, await loadPaymentImageIcon(iconName, theme.symbolText)];
    } catch {
      return [iconName, null];
    }
  }));
  return new Map(entries.filter(([, image]) => image));
}

function paymentImageDetail(item, entry) {
  if (item.type === "fixed") return "Фіксований платіж";
  const unit = item.unit || "од.";
  return `${formatNumber(entry.usage)} ${unit} × ${formatMoney(parseDecimal(item.tariff))}`;
}

function createPaymentImageCanvas(iconImages = new Map()) {
  const template = state.messageTemplate;
  const detailed = template === "detailed";
  const official = template === "official";
  const theme = paymentImageTheme(template);
  const meterItems = state.items.filter((item) => item.type === "meter");
  const rowHeight = detailed ? 110 : 86;
  const readingsHeight = meterItems.length ? 92 + meterItems.length * 56 : 0;
  const width = 1080;
  const height = Math.max(1280, 345 + state.items.length * rowHeight + readingsHeight + 150);
  const canvas = document.createElement("canvas");
  canvas.width = width;
  canvas.height = height;
  const context = canvas.getContext("2d");
  const background = context.createLinearGradient(0, 0, width, height);
  background.addColorStop(0, theme.backgroundStart);
  background.addColorStop(1, theme.backgroundEnd);
  context.fillStyle = background;
  context.fillRect(0, 0, width, height);

  if (!official) {
    const glow = context.createRadialGradient(890, 120, 0, 890, 120, 420);
    glow.addColorStop(0, "rgba(117,200,255,0.28)");
    glow.addColorStop(1, "rgba(117,200,255,0)");
    context.fillStyle = glow;
    context.fillRect(0, 0, width, 620);
  }

  context.textAlign = "center";
  context.textBaseline = "middle";
  context.fillStyle = theme.muted;
  context.font = "800 22px system-ui, -apple-system, sans-serif";
  context.fillText("РОЗРАХУНКОВИЙ ПЕРІОД", width / 2, 54);
  context.fillStyle = theme.text;
  context.font = "850 34px system-ui, -apple-system, sans-serif";
  context.fillText(formatBillingPeriod(state.period, true), width / 2, 99);

  context.fillStyle = theme.muted;
  context.font = "700 24px system-ui, -apple-system, sans-serif";
  context.fillText(official ? "ЗАГАЛЬНА СУМА ДО СПЛАТИ" : "Разом до сплати", width / 2, 170);
  context.fillStyle = theme.text;
  context.font = "900 74px system-ui, -apple-system, sans-serif";
  context.fillText(formatMoney(state.calculation.roundedTotal), width / 2, 235);
  context.fillStyle = theme.muted;
  context.font = "650 23px system-ui, -apple-system, sans-serif";
  context.fillText(`${state.items.length} послуг`, width / 2, 294);

  let y = 345;
  state.items.forEach((item, index) => {
    const entry = state.calculation.entries[index];
    const cardHeight = rowHeight - 12;
    fillCanvasRoundedRect(context, 62, y, 956, cardHeight, official ? 16 : 24, theme.surface, theme.border);
    const iconBoxSize = detailed ? 66 : 54;
    const iconBoxX = 84;
    const iconBoxY = y + (cardHeight - iconBoxSize) / 2;
    const iconCenterX = iconBoxX + iconBoxSize / 2;
    const iconCenterY = iconBoxY + iconBoxSize / 2;
    const contentX = official ? 88 : iconBoxX + iconBoxSize + 20;
    if (!official) {
      fillCanvasRoundedRect(context, iconBoxX, iconBoxY, iconBoxSize, iconBoxSize, detailed ? 19 : 16, theme.symbolBackground, theme.border);
      context.fillStyle = theme.symbolText;
      context.textAlign = "center";
      context.textBaseline = "middle";
      const iconName = getServiceIconName(item);
      const iconImage = iconImages.get(iconName);
      if (iconImage) {
        const iconSize = detailed ? 38 : 32;
        context.drawImage(iconImage, iconCenterX - iconSize / 2, iconCenterY - iconSize / 2, iconSize, iconSize);
      } else {
        context.font = `800 ${detailed ? 29 : 25}px system-ui, -apple-system, sans-serif`;
        context.fillText(serviceInitial(item.name), iconCenterX, iconCenterY + 1);
      }
    }
    const nameTextY = detailed ? y + 36 : y + cardHeight / 2;
    const amountTextY = y + cardHeight / 2;
    context.textAlign = "left";
    context.textBaseline = "middle";
    context.fillStyle = theme.text;
    context.font = "800 29px system-ui, -apple-system, sans-serif";
    const amount = formatMoney(entry.amount);
    context.textAlign = "right";
    context.fillText(amount, 986, amountTextY);
    const amountWidth = context.measureText(amount).width;
    context.textAlign = "left";
    context.fillText(fittedCanvasText(context, item.name, 986 - amountWidth - contentX - 30), contentX, nameTextY);
    if (detailed) {
      context.fillStyle = theme.muted;
      context.font = "600 22px system-ui, -apple-system, sans-serif";
      context.fillText(fittedCanvasText(context, paymentImageDetail(item, entry), 780), contentX, y + 72);
    }
    y += rowHeight;
  });

  if (meterItems.length) {
    y += 18;
    context.fillStyle = theme.muted;
    context.font = "800 23px system-ui, -apple-system, sans-serif";
    context.textAlign = "center";
    context.textBaseline = "middle";
    context.fillText(official ? "ПОКАЗНИКИ ЛІЧИЛЬНИКІВ" : "Показники лічильників", width / 2, y + 22);
    y += 52;
    meterItems.forEach((item) => {
      const readingName = item.id === "electricity" || item.name === "Електроенергія" ? "Світло" : item.name;
      const reading = String(item.curr ?? "").trim() || String(item.prev ?? "").trim() || "—";
      context.fillStyle = theme.text;
      context.font = "650 25px system-ui, -apple-system, sans-serif";
      context.textAlign = "left";
      context.textBaseline = "middle";
      context.fillText(fittedCanvasText(context, readingName, 650), 72, y + 25);
      context.textAlign = "right";
      context.font = "800 27px system-ui, -apple-system, sans-serif";
      context.fillText(reading, 1008, y + 25);
      context.strokeStyle = theme.border;
      context.lineWidth = 2;
      context.beginPath();
      context.moveTo(70, y + 50);
      context.lineTo(1010, y + 50);
      context.stroke();
      y += 56;
    });
  }

  context.textAlign = "center";
  context.textBaseline = "middle";
  context.fillStyle = theme.muted;
  context.font = "600 21px system-ui, -apple-system, sans-serif";
  context.fillText(`Створено локально • ${state.period} • дані нікуди не надсилаються`, width / 2, height - 64);
  return canvas;
}

function canvasToPngBlob(canvas) {
  return new Promise((resolve, reject) => {
    canvas.toBlob((blob) => blob ? resolve(blob) : reject(new Error("Canvas export failed")), "image/png");
  });
}

function paymentImageFileName() {
  return `komunalka-${state.period}-${state.messageTemplate}.png`;
}

function invalidatePaymentImage() {
  paymentImageRevision += 1;
  paymentImageBlob = null;
  refs.downloadPaymentImage.disabled = true;
  refs.sharePaymentImage.disabled = true;
  refs.paymentImageStatus.setAttribute("aria-label", "Зображення оновлюється");
  if (state.activeTab === "message" && state.messageOutput === "image") schedulePaymentImageRender();
}

function schedulePaymentImageRender() {
  window.clearTimeout(paymentImageTimer);
  paymentImageTimer = window.setTimeout(() => {
    paymentImageTimer = null;
    ensurePaymentImageBlob().catch((error) => {
      console.error(error);
      showToast("Не вдалося створити зображення", "error");
    });
  }, 120);
}

async function renderPaymentImage(revision) {
  refs.paymentImageLoading.hidden = false;
  refs.paymentImageStatus.setAttribute("aria-label", "Зображення формується");
  if (document.fonts?.ready) await document.fonts.ready;
  const iconImages = await loadPaymentImageIcons(paymentImageTheme(state.messageTemplate));
  if (revision !== paymentImageRevision) return null;
  const canvas = createPaymentImageCanvas(iconImages);
  const blob = await canvasToPngBlob(canvas);
  if (revision !== paymentImageRevision) return null;

  if (paymentImageUrl) URL.revokeObjectURL(paymentImageUrl);
  paymentImageBlob = blob;
  paymentImageUrl = URL.createObjectURL(blob);
  renderedPaymentImageRevision = revision;
  refs.paymentImagePreview.src = paymentImageUrl;
  refs.paymentImagePreview.alt = `Картка нарахувань за ${formatBillingPeriod(state.period)} на суму ${formatMoney(state.calculation.roundedTotal)}`;
  refs.paymentImagePreview.hidden = false;
  refs.paymentImageLoading.hidden = true;
  refs.paymentImageStatus.setAttribute("aria-label", "Зображення готове");
  refs.downloadPaymentImage.disabled = false;
  refs.sharePaymentImage.disabled = false;
  return blob;
}

async function ensurePaymentImageBlob() {
  window.clearTimeout(paymentImageTimer);
  paymentImageTimer = null;
  while (!paymentImageBlob || renderedPaymentImageRevision !== paymentImageRevision) {
    if (!paymentImageRenderPromise) {
      const revision = paymentImageRevision;
      paymentImageRenderPromise = renderPaymentImage(revision).finally(() => {
        paymentImageRenderPromise = null;
      });
    }
    await paymentImageRenderPromise;
  }
  return paymentImageBlob;
}

async function downloadPaymentImage() {
  try {
    const blob = await ensurePaymentImageBlob();
    const downloadUrl = URL.createObjectURL(blob);
    const link = createElement("a");
    link.href = downloadUrl;
    link.download = paymentImageFileName();
    document.body.append(link);
    link.click();
    link.remove();
    window.setTimeout(() => URL.revokeObjectURL(downloadUrl), 1000);
    showToast("PNG збережено", "success");
  } catch (error) {
    console.error(error);
    showToast("Не вдалося зберегти PNG", "error");
  }
}

async function sharePaymentImage() {
  try {
    const blob = await ensurePaymentImageBlob();
    const file = new File([blob], paymentImageFileName(), { type: "image/png" });
    const shareData = {
      files: [file],
      title: `Комунальні нарахування — ${formatBillingPeriod(state.period, true)}`,
      text: `Разом до сплати: ${formatMoney(state.calculation.roundedTotal)}`,
    };
    if (!navigator.share || (navigator.canShare && !navigator.canShare({ files: [file] }))) {
      showToast("Системне поширення недоступне — збережіть PNG", "warning");
      return;
    }
    await navigator.share(shareData);
  } catch (error) {
    if (error?.name !== "AbortError") {
      console.error(error);
      showToast("Не вдалося поділитися зображенням", "error");
    }
  }
}

function activateTab(name, { persist = true, scroll = true, updateHistory = true } = {}) {
  if (!VALID_TABS.has(name)) name = "calculation";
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
  if (name === "message" && state.messageOutput === "image") schedulePaymentImageRender();
  if (persist && state.repository) state.repository.setMeta("activeTab", name).catch(() => {});
  if (updateHistory && navigationReady && history.state?.komunalkaGuard) {
    history.replaceState({ ...history.state, tab: name }, document.title, window.location.href);
  }
  if (scroll) window.scrollTo(0, 0);
}

function selectMessageOutput(output, { persist = true } = {}) {
  state.messageOutput = output === "image" ? "image" : "text";
  refs.messageOutputButtons.forEach((button) => {
    const isActive = button.dataset.messageOutput === state.messageOutput;
    button.classList.toggle("is-active", isActive);
    button.setAttribute("aria-checked", String(isActive));
  });
  refs.messageOutputPanels.forEach((panel) => {
    panel.hidden = panel.dataset.messageOutputPanel !== state.messageOutput;
  });
  if (persist && state.repository) state.repository.setMeta("messageOutput", state.messageOutput).catch(() => {});
  if (state.messageOutput === "image") schedulePaymentImageRender();
}

function selectMessageTemplate(templateId, { persist = true } = {}) {
  const template = MESSAGE_TEMPLATES.find((candidate) => candidate.id === templateId) || MESSAGE_TEMPLATES[0];
  state.messageTemplate = template.id;
  refs.messageFormatCurrent.textContent = template.name;
  refs.messageTemplateOptions.forEach((button) => {
    const isActive = button.dataset.messageTemplate === template.id;
    button.classList.toggle("is-active", isActive);
    button.setAttribute("aria-checked", String(isActive));
  });
  if (persist && state.repository) state.repository.setMeta("messageTemplate", template.id).catch(() => {});
  renderComputedValues();
}

function openExitDialog() {
  refs.exitDialog.hidden = false;
  updateModalState();
  window.requestAnimationFrame(() => refs.cancelExitButton.focus());
}

function closeExitDialog() {
  refs.exitDialog.hidden = true;
  updateModalState();
}

function setupBackNavigation() {
  if (!history.state?.komunalkaGuard) {
    history.replaceState({ komunalkaRoot: true }, document.title, window.location.href);
    history.pushState({ komunalkaGuard: true, tab: state.activeTab }, document.title, window.location.href);
  } else {
    history.replaceState({ ...history.state, tab: state.activeTab }, document.title, window.location.href);
  }
  navigationReady = true;
}

function handleBackNavigation() {
  if (allowExit) {
    allowExit = false;
    history.back();
    return;
  }

  if (state.activeTab !== "calculation") {
    activateTab("calculation", { updateHistory: false });
    history.pushState({ komunalkaGuard: true, tab: "calculation" }, document.title, window.location.href);
    showToast("Повернуто до розрахунку", "success");
    return;
  }

  openExitDialog();
  history.pushState({ komunalkaGuard: true, tab: "calculation" }, document.title, window.location.href);
}

function confirmExit() {
  allowExit = true;
  closeExitDialog();
  history.back();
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

    const storedServices = await state.repository.getServices();
    state.services = normalizeServices(storedServices);
    if (!storedServices.length || JSON.stringify(storedServices) !== JSON.stringify(state.services)) {
      await state.repository.replaceServices(state.services);
    }
    state.pricing = await state.repository.getPricing();
    for (const service of state.services) {
      if (state.pricing[service.id]?.entries?.length) continue;
      const initialPricing = upsertPriceEntry(null, service.id, "2000-01", DEFAULT_PRICES[service.id] || "0");
      await state.repository.putPricing(initialPricing);
      state.pricing[service.id] = initialPricing;
    }
    state.records = await state.repository.getRecords();
    const storedPeriod = await state.repository.getMeta("selectedPeriod");
    const storedTab = await state.repository.getMeta("activeTab");
    const storedMessageTemplate = await state.repository.getMeta("messageTemplate");
    const storedMessageOutput = await state.repository.getMeta("messageOutput");
    state.period = isSelectablePeriod(storedPeriod) ? storedPeriod : LATEST_COMPLETED_PERIOD;
    state.messageTemplate = MESSAGE_TEMPLATES.some((template) => template.id === storedMessageTemplate)
      ? storedMessageTemplate
      : MESSAGE_TEMPLATES[0].id;
    state.messageOutput = storedMessageOutput === "image" ? "image" : "text";
    state.analyticsYear = state.records.map((record) => record.period.slice(0, 4)).sort().at(-1) || state.period.slice(0, 4);
    await loadPeriod(state.period);
    selectMessageTemplate(state.messageTemplate, { persist: false });
    selectMessageOutput(state.messageOutput, { persist: false });
    activateTab(VALID_TABS.has(storedTab) ? storedTab : "calculation", { persist: false, scroll: false, updateHistory: false });
    setupBackNavigation();
    if (!(await state.repository.getMeta("introCompleted"))) openIntro();
  } catch (error) {
    console.error(error);
    showFatalError();
    showToast("Локальне сховище недоступне", "error");
  }
}

refs.billingPeriodButton.addEventListener("click", () => openPeriodDialog(refs.billingPeriodButton));
refs.addManualMonthButtons.forEach((button) => {
  button.addEventListener("click", () => openManualPeriodDialog(button));
});
refs.periodPrevYear.addEventListener("click", () => {
  if (pickerYear > MIN_PICKER_YEAR) {
    pickerYear -= 1;
    renderPeriodPicker();
  }
});
refs.periodNextYear.addEventListener("click", () => {
  const latestYear = Number(LATEST_COMPLETED_PERIOD.slice(0, 4));
  const maximumYear = periodPickerMode === "manual" ? MAX_PICKER_YEAR : latestYear;
  if (pickerYear < maximumYear) {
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
  if (field === "prev" || field === "curr") {
    if (!state.draft.readings[serviceId]) return;
    state.draft.readings[serviceId][field] = input.value;
  } else if ((field === "sum" || field === "tariff") && state.draft.manualEntry) {
    state.draft.values ||= {};
    state.draft.values[serviceId] = input.value;
  } else {
    return;
  }
  scheduleDraftSave();
  scheduleComputedUpdate();
});

refs.tabs.forEach((tab) => tab.addEventListener("click", () => activateTab(tab.dataset.tab)));
document.querySelectorAll("[data-go-to]").forEach((button) => button.addEventListener("click", () => activateTab(button.dataset.goTo)));
refs.copyButton.addEventListener("click", copyMessage);
refs.messageOutputButtons.forEach((button) => button.addEventListener("click", () => selectMessageOutput(button.dataset.messageOutput)));
refs.messageTemplateOptions.forEach((button) => button.addEventListener("click", () => selectMessageTemplate(button.dataset.messageTemplate)));
refs.downloadPaymentImage.addEventListener("click", downloadPaymentImage);
refs.sharePaymentImage.addEventListener("click", sharePaymentImage);
refs.saveButton.addEventListener("click", () => state.mode === "saved" ? beginEdit() : saveMonth());
refs.cancelEditButton.addEventListener("click", cancelEdit);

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
  const analytics = aggregateAnalytics(state.records, state.analyticsYear, state.services);
  renderUsageChart(
    analytics.usageByService[state.analyticsService] || [],
    state.services.find((service) => service.id === state.analyticsService),
  );
});

refs.priceForm.addEventListener("submit", savePriceEntry);
refs.priceDialogClose.addEventListener("click", closePriceDialog);
refs.cancelPrice.addEventListener("click", closePriceDialog);
refs.priceDialog.addEventListener("click", (event) => {
  if (event.target === refs.priceDialog) closePriceDialog();
});
refs.priceDialog.addEventListener("keydown", (event) => handleModalKeyboard(event, refs.priceDialog, closePriceDialog));

refs.addCategoryButton.addEventListener("click", openCategoryDialog);
refs.categoryType.addEventListener("change", updateCategoryFields);
refs.categoryIconOptions.forEach((button) => {
  button.addEventListener("click", () => selectCategoryIcon(button.dataset.iconChoice));
});
refs.categoryForm.addEventListener("submit", saveCategory);
refs.categoryDialogClose.addEventListener("click", () => closeCategoryDialog());
refs.cancelCategory.addEventListener("click", () => closeCategoryDialog());
refs.categoryDialog.addEventListener("click", (event) => {
  if (event.target === refs.categoryDialog) closeCategoryDialog();
});
refs.categoryDialog.addEventListener("keydown", (event) => handleModalKeyboard(event, refs.categoryDialog, closeCategoryDialog));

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

refs.cancelExitButton.addEventListener("click", closeExitDialog);
refs.confirmExitButton.addEventListener("click", confirmExit);
refs.exitDialog.addEventListener("keydown", (event) => handleModalKeyboard(event, refs.exitDialog, closeExitDialog));
window.addEventListener("popstate", handleBackNavigation);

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
    navigator.serviceWorker.register("./service-worker.js?v=31", { updateViaCache: "none" }).catch(() => {
      showToast("Офлайн-режим тимчасово недоступний", "warning");
    });
  });
}

window.addEventListener("pagehide", () => {
  if (state.draft && state.repository) state.repository.putDraft(state.draft).catch(() => {});
  clearServiceObjectUrls();
  if (dialogObjectUrl) URL.revokeObjectURL(dialogObjectUrl);
  if (paymentImageUrl) URL.revokeObjectURL(paymentImageUrl);
});
document.addEventListener("visibilitychange", () => {
  if (document.visibilityState === "hidden" && state.draft && state.repository) state.repository.putDraft(state.draft).catch(() => {});
});

updateBillingPeriod();
initialize();
