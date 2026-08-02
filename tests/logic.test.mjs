import test from "node:test";
import assert from "node:assert/strict";
import {
  billingPeriodFromLabel,
  buildPaymentMessage,
  calculateState,
  formatBillingPeriod,
  isDecimalInput,
  isBillingPeriod,
  meterUsage,
  parseDecimal,
  shiftBillingPeriod,
  validateItem,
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

test("працює з минулими розрахунковими періодами", () => {
  assert.equal(isBillingPeriod("2025-01"), true);
  assert.equal(isBillingPeriod("2025-13"), false);
  assert.equal(shiftBillingPeriod("2024-12", 1), "2025-01");
  assert.equal(shiftBillingPeriod("2025-01", -1), "2024-12");
  assert.equal(formatBillingPeriod("2025-03", true), "Березень 2025 р.");
  assert.equal(billingPeriodFromLabel("Липень 2026 р."), "2026-07");
});
