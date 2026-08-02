const MONEY_FORMATTER = new Intl.NumberFormat("uk-UA", {
  minimumFractionDigits: 2,
  maximumFractionDigits: 2,
});

const NUMBER_FORMATTER = new Intl.NumberFormat("uk-UA", {
  maximumFractionDigits: 3,
});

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

export function calculateState(items) {
  let total = 0;

  const entries = items.map((item, index) => {
    let usage = 0;
    let amount = 0;

    if (item.type === "fixed") {
      amount = parseDecimal(item.sum);
    } else if (item.type === "linked") {
      const source = items[item.linkedTo ?? 2];
      usage = meterUsage(source);
      amount = usage * parseDecimal(item.tariff);
    } else {
      usage = meterUsage(item);
      amount = usage * parseDecimal(item.tariff);
    }

    total += amount;
    return { index, usage, amount };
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

export function buildPaymentMessage(items, calculation) {
  const lines = items.map((item, index) => {
    const entry = calculation.entries[index];
    if (item.type === "fixed") {
      return `${item.icon} ${item.name} — ${formatMoney(entry.amount)}`;
    }

    return `${item.icon} ${item.name} — ${formatNumber(entry.usage)} ${item.unit} × ${formatMoney(parseDecimal(item.tariff))} = ${formatMoney(entry.amount)}`;
  });

  const firstGroup = lines.slice(0, 4).join("\n\n");
  const secondGroup = lines.slice(4).join("\n");
  const reading = (index) => {
    const item = items[index];
    return String(item?.curr ?? "").trim() || String(item?.prev ?? "0");
  };

  return `Вітаю 👋

${firstGroup}

${secondGroup}

📟 Показники лічильників:
🚿 Гаряча вода — ${reading(2)}
💧 Холодна вода — ${reading(4)}
💡 Світло — ${reading(5)}

━━━━━━━━━━━━━━

💰 Разом до сплати: ${formatMoney(calculation.roundedTotal)}`;
}
