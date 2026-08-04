import test from "node:test";
import assert from "node:assert/strict";
import {
  SERVICE_CATALOG,
  aggregateAnalytics,
  billingPeriodFromLabel,
  buildItemsForPeriod,
  buildPaymentMessage,
  calculateState,
  createMonthRecord,
  formatBillingPeriod,
  isDecimalInput,
  isBillingPeriod,
  manualReadingsFromFollowingRecord,
  meterUsage,
  meterServiceIds,
  migrateLegacyState,
  parseDecimal,
  resolvePrice,
  serviceInitial,
  shiftBillingPeriod,
  upsertPriceEntry,
  validateItem,
  validateServiceDefinition,
} from "../logic.js";

const items = [
  { name: "Оренда", sum: "6000", type: "fixed", icon: "🏠" },
  { name: "Квартплата", sum: "480", type: "fixed", icon: "🏢" },
  { name: "Гаряча вода", prev: "197", curr: "199", tariff: "97,89", type: "meter", icon: "🚿", unit: "куб." },
  { name: "Водовідведення", tariff: "14.22", type: "linked", linkedTo: 2, icon: "♨️", unit: "куб." },
  { name: "Холодна вода", prev: "199", curr: "202", tariff: "30.40", type: "meter", icon: "💧", unit: "куб." },
  { name: "Електроенергія", prev: "25409", curr: "25419", tariff: "4.32", type: "meter", icon: "💡", unit: "кВт" },
  { name: "Абонентське обслуговування", sum: "105.45", type: "fixed", icon: "🧾" },
  { name: "Опалення", sum: "79.29", type: "fixed", icon: "🔥" },
];

test("підтримує крапку, кому та пробіли у числах", () => {
  assert.equal(parseDecimal(" 97,89 "), 97.89);
  assert.equal(parseDecimal("30.40"), 30.4);
  assert.equal(parseDecimal("помилка"), 0);
  assert.equal(isDecimalInput("0,75"), true);
  assert.equal(isDecimalInput("12,3,4"), false);
});

test("обирає останнє налаштоване значення ціни для будь-якої чернетки", () => {
  const entries = [
    { effectiveFrom: "2025-01", value: "4.32" },
    { effectiveFrom: "2025-07", value: "5.10" },
    { effectiveFrom: "2026-01", value: "5.50" },
  ];
  assert.deepEqual(resolvePrice(entries, "2025-06"), entries[2]);
  assert.deepEqual(resolvePrice(entries, "2025-07"), entries[2]);
  assert.deepEqual(resolvePrice(entries, "2024-12"), entries[2]);
});

test("зберігає кожну фактичну зміну тарифу, навіть у тому самому місяці", () => {
  const initial = { serviceId: "electricity", entries: [{ effectiveFrom: "2000-01", value: "4.32" }] };
  const changed = upsertPriceEntry(initial, "electricity", "2026-07", "5.10", "2026-07-01T00:00:00.000Z");
  const corrected = upsertPriceEntry(changed, "electricity", "2026-07", "5.25", "2026-07-02T00:00:00.000Z");
  assert.equal(corrected.entries.length, 3);
  assert.equal(corrected.entries.at(-1).value, "5.25");
  assert.equal(resolvePrice(corrected.entries, "2025-01").value, "5.25");
});

test("перевіряє власні категорії та підтримує літеру замість іконки", () => {
  const services = [...SERVICE_CATALOG, { id: "custom-internet", name: "Інтернет", type: "fixed" }];
  assert.equal(serviceInitial(" інтернет "), "І");
  assert.match(validateServiceDefinition({ name: "Інтернет", type: "fixed" }, services).name, /вже існує/);
  assert.deepEqual(validateServiceDefinition({ name: "Газ", type: "meter", unit: "м³" }, services), {});
  assert.ok(meterServiceIds([...services, { id: "custom-gas", name: "Газ", type: "meter", unit: "м³", order: 99 }]).includes("custom-gas"));
});

test("застосовує поточні ціни до фіксованих, лічильникових і пов’язаних послуг", () => {
  const pricing = Object.fromEntries(SERVICE_CATALOG.map((service) => [
    service.id,
    { serviceId: service.id, entries: [{ effectiveFrom: "2000-01", value: service.type === "fixed" ? "100" : "10" }] },
  ]));
  pricing.rent.entries.push({ effectiveFrom: "2025-02", value: "200" });
  const readings = {
    hot_water: { prev: "10", curr: "12" },
    cold_water: { prev: "20", curr: "23" },
    electricity: { prev: "100", curr: "105" },
  };
  const calculatedItems = buildItemsForPeriod(SERVICE_CATALOG, readings, pricing, "2025-02");
  const calculation = calculateState(calculatedItems);
  assert.equal(calculatedItems[0].sum, "200");
  assert.equal(calculation.entries.find((entry) => entry.serviceId === "hot_water_sewerage").usage, 2);
  assert.equal(calculation.entries.find((entry) => entry.serviceId === "electricity").amount, 50);
});

test("ручні значення замінюють поточні суми й тарифи лише в чернетці", () => {
  const pricing = Object.fromEntries(SERVICE_CATALOG.map((service) => [
    service.id,
    { serviceId: service.id, entries: [{ effectiveFrom: "2000-01", value: "10" }] },
  ]));
  const calculatedItems = buildItemsForPeriod(
    SERVICE_CATALOG,
    { electricity: { prev: "100", curr: "102" } },
    pricing,
    "2025-03",
    { rent: "4500", electricity: "7,50" },
  );

  assert.equal(calculatedItems.find((item) => item.id === "rent").sum, "4500");
  assert.equal(calculatedItems.find((item) => item.id === "electricity").tariff, "7,50");
  assert.equal(calculateState(calculatedItems).entries.find((entry) => entry.serviceId === "electricity").amount, 15);
});

test("ручний місяць бере «Стало» лише з «Було» безпосередньо наступного місяця", () => {
  const august = {
    period: "2026-08",
    services: [
      { id: "hot_water", prev: "204" },
      { id: "cold_water", prev: "" },
      { id: "electricity", prev: "26010" },
    ],
  };
  const july = manualReadingsFromFollowingRecord(SERVICE_CATALOG, "2026-07", august);
  const june = manualReadingsFromFollowingRecord(SERVICE_CATALOG, "2026-06", august);

  assert.deepEqual(july.hot_water, { prev: "", curr: "204" });
  assert.deepEqual(july.cold_water, { prev: "", curr: "" });
  assert.deepEqual(july.electricity, { prev: "", curr: "26010" });
  assert.deepEqual(june.electricity, { prev: "", curr: "" });
});

test("збережений місяць залишається незмінним після зміни тарифу", () => {
  const pricing = Object.fromEntries(SERVICE_CATALOG.map((service) => [
    service.id,
    { serviceId: service.id, entries: [{ effectiveFrom: "2000-01", value: service.type === "fixed" ? "100" : "10" }] },
  ]));
  const calculatedItems = buildItemsForPeriod(SERVICE_CATALOG, {
    hot_water: { prev: "10", curr: "11" },
    cold_water: { prev: "20", curr: "21" },
    electricity: { prev: "100", curr: "101" },
  }, pricing, "2025-03");
  const record = createMonthRecord({ period: "2025-03", items: calculatedItems, savedAt: "2025-04-01T00:00:00.000Z" });
  pricing.electricity.entries[0].value = "99";
  assert.equal(record.services.find((service) => service.id === "electricity").price, "10");
  assert.equal(record.services.find((service) => service.id === "electricity").amount, 10);
});

test("позначає запис, створений вручну", () => {
  const record = createMonthRecord({ period: "2025-03", items, manualEntry: true });
  assert.equal(record.manualEntry, true);
  assert.equal(record.services.find((service) => service.name === "Оренда").price, "6000");
});

test("аналітика сортує місяці й зберігає пропуски між ними", () => {
  const records = [
    { period: "2025-03", payableTotal: 300, services: [{ id: "electricity", usage: 12 }] },
    { period: "2024-12", payableTotal: 900, services: [{ id: "electricity", usage: 20 }] },
    { period: "2025-01", payableTotal: 100, services: [{ id: "electricity", usage: 8 }] },
  ];
  const analytics = aggregateAnalytics(records, "2025");
  assert.deepEqual(analytics.totals.map((point) => point.period), ["2025-01", "2025-03"]);
  assert.deepEqual(analytics.usageByService.electricity.map((point) => point.value), [8, 12]);
});

test("міграція переносить чернетку й ціни, але не стару історію", () => {
  const migration = migrateLegacyState({ period: "2025-05", items, history: [{ period: "2025-04" }] }, "2025-06");
  assert.equal(migration.selectedPeriod, "2025-05");
  assert.equal(migration.pricing.hot_water.entries[0].value, "97,89");
  assert.equal(migration.draft.readings.electricity.curr, "25419");
  assert.equal("history" in migration, false);
});

test("порожній поточний показник означає нульове споживання", () => {
  assert.equal(meterUsage({ prev: "120", curr: "" }), 0);
});

test("менший поточний показник не створює від’ємне нарахування", () => {
  const item = { type: "meter", prev: "120", curr: "119", tariff: "10" };
  assert.equal(meterUsage(item), 0);
  assert.match(validateItem(item), /не може бути меншим/);
});

test("правильно рахує фіксовані, лічильникові та пов’язані платежі", () => {
  const calculation = calculateState(items);
  assert.equal(calculation.entries[2].usage, 2);
  assert.equal(calculation.entries[3].usage, 2);
  assert.ok(Math.abs(calculation.total - 7023.36) < 0.000001);
  assert.equal(calculation.roundedTotal, 7024);
});

test("повідомлення містить показники та округлену підсумкову суму", () => {
  const calculation = calculateState(items);
  const message = buildPaymentMessage(items, calculation);
  assert.match(message, /Гаряча вода — 199/);
  assert.match(message, /Холодна вода — 202/);
  assert.match(message, /Світло — 25419/);
  assert.match(message, /Разом до сплати: 7 024,00 ₴/);
});

test("підтримує компактне й офіційне оформлення повідомлення", () => {
  const calculation = calculateState(items);
  const compact = buildPaymentMessage(items, calculation, "compact");
  const official = buildPaymentMessage(items, calculation, "official");
  assert.match(compact, /Показники: Гаряча вода: 199/);
  assert.match(compact, /Разом: 7 024,00 ₴/);
  assert.match(official, /НАРАХУВАННЯ/);
  assert.match(official, /ДО СПЛАТИ: 7 024,00 ₴/);
  assert.doesNotMatch(official, /[👋📟💰🏠🏢🚿♨️💧⚡🧾🔥]/u);
});

test("працює з минулими розрахунковими періодами", () => {
  assert.equal(isBillingPeriod("2025-01"), true);
  assert.equal(isBillingPeriod("2025-13"), false);
  assert.equal(shiftBillingPeriod("2024-12", 1), "2025-01");
  assert.equal(shiftBillingPeriod("2025-01", -1), "2024-12");
  assert.equal(formatBillingPeriod("2025-03", true), "Березень 2025 р.");
  assert.equal(billingPeriodFromLabel("Липень 2026 р."), "2026-07");
});
