const MONEY_FORMATTER = new Intl.NumberFormat("uk-UA", {
  minimumFractionDigits: 2,
  maximumFractionDigits: 2,
});

const NUMBER_FORMATTER = new Intl.NumberFormat("uk-UA", {
  maximumFractionDigits: 3,
});

const PERIOD_PATTERN = /^(\d{4})-(0[1-9]|1[0-2])$/;
const SERVICE_TYPES = new Set(["fixed", "meter", "linked"]);
export const SERVICE_ICON_EMOJI = Object.freeze({
  house: "🏠",
  building: "🏢",
  shower: "🚿",
  waves: "♨️",
  droplet: "💧",
  zap: "⚡",
  receipt: "🧾",
  flame: "🔥",
  "circle-dollar": "💳",
});
export const MESSAGE_TEMPLATES = Object.freeze([
  { id: "detailed", name: "Детальне", description: "Формули й показники" },
  { id: "compact", name: "Компактне", description: "Коротко в один список" },
  { id: "official", name: "Офіційне", description: "Без емодзі" },
]);
const UKRAINIAN_MONTHS = [
  "січень",
  "лютий",
  "березень",
  "квітень",
  "травень",
  "червень",
  "липень",
  "серпень",
  "вересень",
  "жовтень",
  "листопад",
  "грудень",
];

export const SERVICE_CATALOG = Object.freeze([
  { id: "rent", name: "Оренда", type: "fixed", icon: "🏠", iconKey: "house", order: 0 },
  { id: "apartment_fee", name: "Квартплата", type: "fixed", icon: "🏢", iconKey: "building", order: 1 },
  { id: "hot_water", name: "Гаряча вода", type: "meter", icon: "🚿", iconKey: "shower", unit: "куб.", order: 2 },
  {
    id: "hot_water_sewerage",
    name: "Водовідведення (гаряча вода)",
    type: "linked",
    icon: "♨️",
    iconKey: "waves",
    unit: "куб.",
    linkedTo: "hot_water",
    order: 3,
  },
  { id: "cold_water", name: "Холодна вода", type: "meter", icon: "💧", iconKey: "droplet", unit: "куб.", order: 4 },
  { id: "electricity", name: "Електроенергія", type: "meter", icon: "⚡", iconKey: "zap", unit: "кВт", order: 5 },
  { id: "subscription", name: "Абонентське обслуговування", type: "fixed", icon: "🧾", iconKey: "receipt", order: 6 },
  { id: "heating", name: "Опалення", type: "fixed", icon: "🔥", iconKey: "flame", order: 7 },
]);

export const METER_SERVICE_IDS = Object.freeze(
  SERVICE_CATALOG.filter((service) => service.type === "meter").map((service) => service.id),
);

export const DEFAULT_PRICES = Object.freeze({
  rent: "6000",
  apartment_fee: "480",
  hot_water: "97.89",
  hot_water_sewerage: "14.22",
  cold_water: "30.40",
  electricity: "4.32",
  subscription: "105.45",
  heating: "79.29",
});

export const DEFAULT_READINGS = Object.freeze({
  hot_water: { prev: "197", curr: "" },
  cold_water: { prev: "199", curr: "" },
  electricity: { prev: "25409", curr: "" },
});

export function sortServices(services) {
  return [...(Array.isArray(services) ? services : [])]
    .sort((first, second) => (Number(first.order) || 0) - (Number(second.order) || 0));
}

export function meterServiceIds(services) {
  return sortServices(services).filter((service) => service.type === "meter").map((service) => service.id);
}

export function serviceInitial(name) {
  return String(name ?? "").trim().charAt(0).toLocaleUpperCase("uk-UA") || "?";
}

export function serviceSymbol(service) {
  const icon = String(service?.icon ?? "").trim();
  if (SERVICE_ICON_EMOJI[icon]) return SERVICE_ICON_EMOJI[icon];
  return icon || SERVICE_ICON_EMOJI[service?.iconKey] || serviceInitial(service?.name);
}

export function validateServiceDefinition(candidate, services, currentId = "") {
  const errors = {};
  const name = String(candidate?.name ?? "").trim().replace(/\s+/g, " ");
  const type = String(candidate?.type ?? "");
  const unit = String(candidate?.unit ?? "").trim();
  const linkedTo = String(candidate?.linkedTo ?? "");

  if (!name) errors.name = "Введіть назву категорії";
  else if (name.length > 60) errors.name = "Назва має містити не більше 60 символів";
  else if ((Array.isArray(services) ? services : []).some((service) => (
    service.id !== currentId && String(service.name).localeCompare(name, "uk", { sensitivity: "base" }) === 0
  ))) errors.name = "Категорія з такою назвою вже існує";

  if (!SERVICE_TYPES.has(type)) errors.type = "Оберіть спосіб розрахунку";
  if ((type === "meter" || type === "linked") && !unit) errors.unit = "Вкажіть одиницю виміру";
  if (unit.length > 20) errors.unit = "Одиниця має містити не більше 20 символів";
  if (type === "linked") {
    const source = (Array.isArray(services) ? services : []).find((service) => service.id === linkedTo);
    if (!source || source.type !== "meter" || source.id === currentId) {
      errors.linkedTo = "Оберіть доступний лічильник";
    }
  }
  return errors;
}

export function upsertPriceEntry(pricing, serviceId, effectiveFrom, value, updatedAt = new Date().toISOString()) {
  const entries = Array.isArray(pricing?.entries) ? pricing.entries : [];
  const next = entries
    .filter((entry) => isBillingPeriod(entry?.effectiveFrom))
    .map((entry) => ({ ...entry }));
  const latest = [...next].sort((first, second) => (
    first.effectiveFrom.localeCompare(second.effectiveFrom)
    || String(first.updatedAt || "").localeCompare(String(second.updatedAt || ""))
  )).at(-1);
  if (String(latest?.value ?? "") === String(value)) return { serviceId, entries: next };
  next.push({ effectiveFrom, value: String(value), updatedAt });
  next.sort((first, second) => (
    first.effectiveFrom.localeCompare(second.effectiveFrom)
    || String(first.updatedAt || "").localeCompare(String(second.updatedAt || ""))
  ));
  return { serviceId, entries: next };
}

export function isBillingPeriod(value) {
  return PERIOD_PATTERN.test(String(value ?? ""));
}

export function shiftBillingPeriod(period, months) {
  const match = String(period ?? "").match(PERIOD_PATTERN);
  if (!match) return "";

  const date = new Date(Date.UTC(Number(match[1]), Number(match[2]) - 1 + months, 1));
  return `${date.getUTCFullYear()}-${String(date.getUTCMonth() + 1).padStart(2, "0")}`;
}

export function formatBillingPeriod(period, capitalize = false) {
  const match = String(period ?? "").match(PERIOD_PATTERN);
  if (!match) return "";

  const label = new Date(Date.UTC(Number(match[1]), Number(match[2]) - 1, 1)).toLocaleDateString("uk-UA", {
    month: "long",
    year: "numeric",
    timeZone: "UTC",
  });

  return capitalize ? label.charAt(0).toUpperCase() + label.slice(1) : label;
}

export function formatShortPeriod(period) {
  const match = String(period ?? "").match(PERIOD_PATTERN);
  if (!match) return "";
  return `${UKRAINIAN_MONTHS[Number(match[2]) - 1].slice(0, 3)} ${match[1].slice(2)}`;
}

export function billingPeriodFromLabel(label) {
  const normalized = String(label ?? "").trim().toLocaleLowerCase("uk-UA");
  const year = normalized.match(/\b(\d{4})\b/)?.[1];
  const monthIndex = UKRAINIAN_MONTHS.findIndex((month) => normalized.startsWith(month));
  if (!year || monthIndex < 0) return "";
  return `${year}-${String(monthIndex + 1).padStart(2, "0")}`;
}

export function parseDecimal(value) {
  if (typeof value === "number") {
    return Number.isFinite(value) && value >= 0 ? value : 0;
  }

  const normalized = String(value ?? "")
    .trim()
    .replace(/\s+/g, "")
    .replace(",", ".");

  if (!normalized || !/^(?:\d+(?:\.\d*)?|\.\d+)$/.test(normalized)) {
    return 0;
  }

  const number = Number(normalized);
  return Number.isFinite(number) && number >= 0 ? number : 0;
}

export function isDecimalInput(value) {
  const input = String(value ?? "").trim().replace(/\s+/g, "");
  return input === "" || /^(?:\d+(?:[.,]\d*)?|[.,]\d+)$/.test(input);
}

export function meterUsage(item) {
  const previous = parseDecimal(item?.prev);
  const currentText = String(item?.curr ?? "").trim();
  const current = currentText === "" ? previous : parseDecimal(currentText);
  return Math.max(0, current - previous);
}

export function resolvePrice(entries, period) {
  if (!isBillingPeriod(period) || !Array.isArray(entries)) return null;

  return entries
    .filter((entry) => isBillingPeriod(entry?.effectiveFrom))
    .sort((first, second) => (
      first.effectiveFrom.localeCompare(second.effectiveFrom)
      || String(first.updatedAt || "").localeCompare(String(second.updatedAt || ""))
    ))
    .at(-1) || null;
}

export function buildItemsForPeriod(services, readings, pricing, period, valueOverrides = {}) {
  return sortServices(services).map((service) => {
    const resolved = resolvePrice(pricing?.[service.id]?.entries || [], period) || {
      effectiveFrom: "",
      value: "0",
    };
    const overriddenValue = Object.prototype.hasOwnProperty.call(valueOverrides, service.id)
      ? valueOverrides[service.id]
      : resolved.value;
    const base = { ...service, priceEffectiveFrom: resolved.effectiveFrom };

    if (service.type === "fixed") return { ...base, sum: String(overriddenValue ?? "0") };
    if (service.type === "meter") {
      return {
        ...base,
        prev: String(readings?.[service.id]?.prev ?? ""),
        curr: String(readings?.[service.id]?.curr ?? ""),
        tariff: String(overriddenValue ?? "0"),
      };
    }
    return { ...base, tariff: String(overriddenValue ?? "0") };
  });
}

export function manualReadingsFromFollowingRecord(services, period, followingRecord) {
  const isFollowingMonth = isBillingPeriod(period)
    && shiftBillingPeriod(period, 1) === followingRecord?.period;

  return Object.fromEntries(
    meterServiceIds(services).map((serviceId) => {
      const followingService = isFollowingMonth
        ? followingRecord?.services?.find((service) => service.id === serviceId)
        : null;
      const current = String(followingService?.prev ?? "").trim();
      return [serviceId, { prev: "", curr: current }];
    }),
  );
}

export function calculateState(items) {
  let total = 0;

  const entries = items.map((item, index) => {
    let usage = 0;
    let amount = 0;

    if (item.type === "fixed") {
      amount = parseDecimal(item.sum);
    } else if (item.type === "linked") {
      const source = typeof item.linkedTo === "number"
        ? items[item.linkedTo]
        : items.find((candidate) => candidate.id === item.linkedTo);
      usage = meterUsage(source);
      amount = usage * parseDecimal(item.tariff);
    } else {
      usage = meterUsage(item);
      amount = usage * parseDecimal(item.tariff);
    }

    total += amount;
    return { index, serviceId: item.id, usage, amount };
  });

  return {
    entries,
    total,
    roundedTotal: Math.ceil(total),
  };
}

export function validateItem(item) {
  const fields = item.type === "fixed" ? ["sum"] : ["tariff"];
  if (item.type === "meter") fields.push("prev", "curr");

  if (fields.some((field) => !isDecimalInput(item[field]))) {
    return "Введіть число, наприклад 125,50";
  }

  if (
    item.type === "meter" &&
    String(item.curr ?? "").trim() !== "" &&
    parseDecimal(item.curr) < parseDecimal(item.prev)
  ) {
    return "Поточний показник не може бути меншим за попередній";
  }

  return "";
}

export function formatMoney(value) {
  return `${MONEY_FORMATTER.format(Number(value) || 0)} ₴`;
}

export function formatNumber(value) {
  return NUMBER_FORMATTER.format(Number(value) || 0);
}

export function buildPaymentMessage(items, calculation, template = "detailed") {
  const detailedLines = items.map((item, index) => {
    const entry = calculation.entries[index];
    if (item.type === "fixed") {
      return `${serviceSymbol(item)} ${item.name} — ${formatMoney(entry.amount)}`;
    }

    return `${serviceSymbol(item)} ${item.name} — ${formatNumber(entry.usage)} ${item.unit} × ${formatMoney(parseDecimal(item.tariff))} = ${formatMoney(entry.amount)}`;
  });

  const amountLines = items.map((item, index) => `${item.name} — ${formatMoney(calculation.entries[index].amount)}`);
  const meterItems = items.filter((item) => item.type === "meter");
  const meterReadings = meterItems
    .filter((item) => item.type === "meter")
    .map((item) => {
      const readingName = item.id === "electricity" || item.name === "Електроенергія" ? "Світло" : item.name;
      return `${serviceSymbol(item)} ${readingName} — ${String(item.curr ?? "").trim() || String(item.prev ?? "0")}`;
    });

  if (template === "compact") {
    const compactReadings = meterItems.map((item) => {
      const readingName = item.id === "electricity" || item.name === "Електроенергія" ? "Світло" : item.name;
      return `${readingName}: ${String(item.curr ?? "").trim() || String(item.prev ?? "0")}`;
    });
    return `Комунальні платежі

${amountLines.join("\n")}

Показники: ${compactReadings.join(" · ")}

Разом: ${formatMoney(calculation.roundedTotal)}`;
  }

  if (template === "official") {
    const officialReadings = meterItems.map((item) => {
      const readingName = item.id === "electricity" || item.name === "Електроенергія" ? "Світло" : item.name;
      return `- ${readingName}: ${String(item.curr ?? "").trim() || String(item.prev ?? "0")}`;
    });
    return `НАРАХУВАННЯ

${amountLines.map((line) => `- ${line}`).join("\n")}

ПОКАЗНИКИ ЛІЧИЛЬНИКІВ
${officialReadings.join("\n")}

ДО СПЛАТИ: ${formatMoney(calculation.roundedTotal)}`;
  }

  return `Вітаю 👋

Нарахування:
${detailedLines.join("\n")}

📟 Показники лічильників:
${meterReadings.join("\n")}

━━━━━━━━━━━━━━

💰 Разом до сплати: ${formatMoney(calculation.roundedTotal)}`;
}

export function createMonthRecord({
  period,
  items,
  savedAt,
  updatedAt,
  previousSavedAt = "",
  messageTemplate = "detailed",
  manualEntry = false,
}) {
  const calculation = calculateState(items);
  const timestamp = updatedAt || new Date().toISOString();
  const services = items.map((item, index) => {
    const entry = calculation.entries[index];
    return {
      id: item.id,
      name: item.name,
      icon: item.icon,
      iconKey: item.iconKey || "",
      order: Number(item.order) || index,
      custom: Boolean(item.custom),
      type: item.type,
      unit: item.unit || "",
      linkedTo: item.linkedTo || "",
      prev: item.type === "meter" ? String(item.prev ?? "") : "",
      curr: item.type === "meter" ? String(item.curr ?? "") : "",
      usage: entry.usage,
      price: item.type === "fixed" ? String(item.sum ?? "0") : String(item.tariff ?? "0"),
      priceEffectiveFrom: item.priceEffectiveFrom || "",
      amount: entry.amount,
    };
  });

  return {
    period,
    services,
    exactTotal: calculation.total,
    payableTotal: calculation.roundedTotal,
    message: buildPaymentMessage(items, calculation, messageTemplate),
    messageTemplate,
    manualEntry: Boolean(manualEntry),
    photoServiceIds: [],
    savedAt: previousSavedAt || savedAt || timestamp,
    updatedAt: timestamp,
  };
}

export function recordToItems(record) {
  return (record?.services || []).map((service) => ({
    id: service.id,
    name: service.name,
    icon: service.icon,
    iconKey: service.iconKey || "",
    order: Number(service.order) || 0,
    custom: Boolean(service.custom),
    type: service.type,
    unit: service.unit,
    linkedTo: service.linkedTo,
    prev: service.prev,
    curr: service.curr,
    sum: service.type === "fixed" ? String(service.price) : undefined,
    tariff: service.type !== "fixed" ? String(service.price) : undefined,
    priceEffectiveFrom: service.priceEffectiveFrom,
  }));
}

export function aggregateAnalytics(records, year, services = SERVICE_CATALOG) {
  const normalizedYear = String(year ?? "");
  const selectedRecords = (Array.isArray(records) ? records : [])
    .filter((record) => isBillingPeriod(record?.period) && record.period.startsWith(`${normalizedYear}-`))
    .sort((first, second) => first.period.localeCompare(second.period));

  const totals = selectedRecords.map((record) => ({
    period: record.period,
    value: Number(record.payableTotal) || 0,
  }));

  const usageByService = Object.fromEntries(
    meterServiceIds(services).map((serviceId) => [
      serviceId,
      selectedRecords.map((record) => ({
        period: record.period,
        value: Number(record.services?.find((service) => service.id === serviceId)?.usage) || 0,
      })),
    ]),
  );

  return { records: selectedRecords, totals, usageByService };
}

export function migrateLegacyState(legacyState, fallbackPeriod) {
  let saved = legacyState;
  if (typeof legacyState === "string") {
    try {
      saved = JSON.parse(legacyState || "null");
    } catch {
      saved = null;
    }
  }

  const legacyItems = Array.isArray(saved?.items) ? saved.items : [];
  const period = isBillingPeriod(saved?.period) ? saved.period : fallbackPeriod;
  const pricing = {};
  const readings = {};

  SERVICE_CATALOG.forEach((service, index) => {
    const legacyItem = legacyItems[index] || {};
    const candidate = service.type === "fixed" ? legacyItem.sum : legacyItem.tariff;
    const value = isDecimalInput(candidate) && String(candidate ?? "").trim() !== ""
      ? String(candidate)
      : DEFAULT_PRICES[service.id];
    pricing[service.id] = {
      serviceId: service.id,
      entries: [{ effectiveFrom: "2000-01", value }],
    };

    if (service.type === "meter") {
      readings[service.id] = {
        prev: String(legacyItem.prev ?? DEFAULT_READINGS[service.id].prev),
        curr: String(legacyItem.curr ?? DEFAULT_READINGS[service.id].curr),
      };
    }
  });

  return {
    selectedPeriod: period,
    services: SERVICE_CATALOG.map((service) => ({ ...service })),
    pricing,
    draft: {
      period,
      readings,
      editing: false,
      sourceUpdatedAt: "",
      updatedAt: new Date(0).toISOString(),
    },
  };
}
