(() => {
  // logic.js
  var MONEY_FORMATTER = new Intl.NumberFormat("uk-UA", {
    minimumFractionDigits: 2,
    maximumFractionDigits: 2
  });
  var NUMBER_FORMATTER = new Intl.NumberFormat("uk-UA", {
    maximumFractionDigits: 3
  });
  var PERIOD_PATTERN = /^(\d{4})-(0[1-9]|1[0-2])$/;
  var UKRAINIAN_MONTHS = [
    "\u0441\u0456\u0447\u0435\u043D\u044C",
    "\u043B\u044E\u0442\u0438\u0439",
    "\u0431\u0435\u0440\u0435\u0437\u0435\u043D\u044C",
    "\u043A\u0432\u0456\u0442\u0435\u043D\u044C",
    "\u0442\u0440\u0430\u0432\u0435\u043D\u044C",
    "\u0447\u0435\u0440\u0432\u0435\u043D\u044C",
    "\u043B\u0438\u043F\u0435\u043D\u044C",
    "\u0441\u0435\u0440\u043F\u0435\u043D\u044C",
    "\u0432\u0435\u0440\u0435\u0441\u0435\u043D\u044C",
    "\u0436\u043E\u0432\u0442\u0435\u043D\u044C",
    "\u043B\u0438\u0441\u0442\u043E\u043F\u0430\u0434",
    "\u0433\u0440\u0443\u0434\u0435\u043D\u044C"
  ];
  var SERVICE_CATALOG = Object.freeze([
    { id: "rent", name: "\u041E\u0440\u0435\u043D\u0434\u0430", type: "fixed", icon: "\u{1F3E0}" },
    { id: "apartment_fee", name: "\u041A\u0432\u0430\u0440\u0442\u043F\u043B\u0430\u0442\u0430", type: "fixed", icon: "\u{1F3E2}" },
    { id: "hot_water", name: "\u0413\u0430\u0440\u044F\u0447\u0430 \u0432\u043E\u0434\u0430", type: "meter", icon: "\u{1F6BF}", unit: "\u043A\u0443\u0431." },
    {
      id: "hot_water_sewerage",
      name: "\u0412\u043E\u0434\u043E\u0432\u0456\u0434\u0432\u0435\u0434\u0435\u043D\u043D\u044F (\u0433\u0430\u0440\u044F\u0447\u0430 \u0432\u043E\u0434\u0430)",
      type: "linked",
      icon: "\u2668\uFE0F",
      unit: "\u043A\u0443\u0431.",
      linkedTo: "hot_water"
    },
    { id: "cold_water", name: "\u0425\u043E\u043B\u043E\u0434\u043D\u0430 \u0432\u043E\u0434\u0430", type: "meter", icon: "\u{1F4A7}", unit: "\u043A\u0443\u0431." },
    { id: "electricity", name: "\u0415\u043B\u0435\u043A\u0442\u0440\u043E\u0435\u043D\u0435\u0440\u0433\u0456\u044F", type: "meter", icon: "\u{1F4A1}", unit: "\u043A\u0412\u0442" },
    { id: "subscription", name: "\u0410\u0431\u043E\u043D\u0435\u043D\u0442\u0441\u044C\u043A\u0435 \u043E\u0431\u0441\u043B\u0443\u0433\u043E\u0432\u0443\u0432\u0430\u043D\u043D\u044F", type: "fixed", icon: "\u{1F9FE}" },
    { id: "heating", name: "\u041E\u043F\u0430\u043B\u0435\u043D\u043D\u044F", type: "fixed", icon: "\u{1F525}" }
  ]);
  var METER_SERVICE_IDS = Object.freeze(
    SERVICE_CATALOG.filter((service) => service.type === "meter").map((service) => service.id)
  );
  var DEFAULT_PRICES = Object.freeze({
    rent: "6000",
    apartment_fee: "480",
    hot_water: "97.89",
    hot_water_sewerage: "14.22",
    cold_water: "30.40",
    electricity: "4.32",
    subscription: "105.45",
    heating: "79.29"
  });
  var DEFAULT_READINGS = Object.freeze({
    hot_water: { prev: "197", curr: "" },
    cold_water: { prev: "199", curr: "" },
    electricity: { prev: "25409", curr: "" }
  });
  function isBillingPeriod(value) {
    return PERIOD_PATTERN.test(String(value ?? ""));
  }
  function shiftBillingPeriod(period, months) {
    const match = String(period ?? "").match(PERIOD_PATTERN);
    if (!match) return "";
    const date = new Date(Date.UTC(Number(match[1]), Number(match[2]) - 1 + months, 1));
    return `${date.getUTCFullYear()}-${String(date.getUTCMonth() + 1).padStart(2, "0")}`;
  }
  function formatBillingPeriod(period, capitalize = false) {
    const match = String(period ?? "").match(PERIOD_PATTERN);
    if (!match) return "";
    const label = new Date(Date.UTC(Number(match[1]), Number(match[2]) - 1, 1)).toLocaleDateString("uk-UA", {
      month: "long",
      year: "numeric",
      timeZone: "UTC"
    });
    return capitalize ? label.charAt(0).toUpperCase() + label.slice(1) : label;
  }
  function formatShortPeriod(period) {
    const match = String(period ?? "").match(PERIOD_PATTERN);
    if (!match) return "";
    return `${UKRAINIAN_MONTHS[Number(match[2]) - 1].slice(0, 3)} ${match[1].slice(2)}`;
  }
  function parseDecimal(value) {
    if (typeof value === "number") {
      return Number.isFinite(value) && value >= 0 ? value : 0;
    }
    const normalized = String(value ?? "").trim().replace(/\s+/g, "").replace(",", ".");
    if (!normalized || !/^(?:\d+(?:\.\d*)?|\.\d+)$/.test(normalized)) {
      return 0;
    }
    const number = Number(normalized);
    return Number.isFinite(number) && number >= 0 ? number : 0;
  }
  function isDecimalInput(value) {
    const input = String(value ?? "").trim().replace(/\s+/g, "");
    return input === "" || /^(?:\d+(?:[.,]\d*)?|[.,]\d+)$/.test(input);
  }
  function meterUsage(item) {
    const previous = parseDecimal(item?.prev);
    const currentText = String(item?.curr ?? "").trim();
    const current = currentText === "" ? previous : parseDecimal(currentText);
    return Math.max(0, current - previous);
  }
  function resolvePrice(entries, period) {
    if (!isBillingPeriod(period) || !Array.isArray(entries)) return null;
    return entries.filter((entry) => isBillingPeriod(entry?.effectiveFrom) && entry.effectiveFrom <= period).sort((first, second) => first.effectiveFrom.localeCompare(second.effectiveFrom)).at(-1) || null;
  }
  function buildItemsForPeriod(services, readings, pricing, period) {
    return services.map((service) => {
      const resolved = resolvePrice(pricing?.[service.id]?.entries || [], period) || {
        effectiveFrom: "",
        value: "0"
      };
      const base = { ...service, priceEffectiveFrom: resolved.effectiveFrom };
      if (service.type === "fixed") return { ...base, sum: String(resolved.value ?? "0") };
      if (service.type === "meter") {
        return {
          ...base,
          prev: String(readings?.[service.id]?.prev ?? ""),
          curr: String(readings?.[service.id]?.curr ?? ""),
          tariff: String(resolved.value ?? "0")
        };
      }
      return { ...base, tariff: String(resolved.value ?? "0") };
    });
  }
  function calculateState(items) {
    let total = 0;
    const entries = items.map((item, index) => {
      let usage = 0;
      let amount = 0;
      if (item.type === "fixed") {
        amount = parseDecimal(item.sum);
      } else if (item.type === "linked") {
        const source = typeof item.linkedTo === "number" ? items[item.linkedTo] : items.find((candidate) => candidate.id === item.linkedTo);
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
      roundedTotal: Math.ceil(total)
    };
  }
  function validateItem(item) {
    const fields = item.type === "fixed" ? ["sum"] : ["tariff"];
    if (item.type === "meter") fields.push("prev", "curr");
    if (fields.some((field) => !isDecimalInput(item[field]))) {
      return "\u0412\u0432\u0435\u0434\u0456\u0442\u044C \u0447\u0438\u0441\u043B\u043E, \u043D\u0430\u043F\u0440\u0438\u043A\u043B\u0430\u0434 125,50";
    }
    if (item.type === "meter" && String(item.curr ?? "").trim() !== "" && parseDecimal(item.curr) < parseDecimal(item.prev)) {
      return "\u041F\u043E\u0442\u043E\u0447\u043D\u0438\u0439 \u043F\u043E\u043A\u0430\u0437\u043D\u0438\u043A \u043D\u0435 \u043C\u043E\u0436\u0435 \u0431\u0443\u0442\u0438 \u043C\u0435\u043D\u0448\u0438\u043C \u0437\u0430 \u043F\u043E\u043F\u0435\u0440\u0435\u0434\u043D\u0456\u0439";
    }
    return "";
  }
  function formatMoney(value) {
    return `${MONEY_FORMATTER.format(Number(value) || 0)} \u20B4`;
  }
  function formatNumber(value) {
    return NUMBER_FORMATTER.format(Number(value) || 0);
  }
  function buildPaymentMessage(items, calculation) {
    const lines = items.map((item, index) => {
      const entry = calculation.entries[index];
      if (item.type === "fixed") {
        return `${item.icon} ${item.name} \u2014 ${formatMoney(entry.amount)}`;
      }
      return `${item.icon} ${item.name} \u2014 ${formatNumber(entry.usage)} ${item.unit} \xD7 ${formatMoney(parseDecimal(item.tariff))} = ${formatMoney(entry.amount)}`;
    });
    const meterReadings = items.filter((item) => item.type === "meter").map((item) => {
      const readingName = item.id === "electricity" || item.name === "\u0415\u043B\u0435\u043A\u0442\u0440\u043E\u0435\u043D\u0435\u0440\u0433\u0456\u044F" ? "\u0421\u0432\u0456\u0442\u043B\u043E" : item.name;
      return `${item.icon} ${readingName} \u2014 ${String(item.curr ?? "").trim() || String(item.prev ?? "0")}`;
    }).join("\n");
    return `\u0412\u0456\u0442\u0430\u044E \u{1F44B}

${lines.slice(0, 4).join("\n\n")}

${lines.slice(4).join("\n")}

\u{1F4DF} \u041F\u043E\u043A\u0430\u0437\u043D\u0438\u043A\u0438 \u043B\u0456\u0447\u0438\u043B\u044C\u043D\u0438\u043A\u0456\u0432:
${meterReadings}

\u2501\u2501\u2501\u2501\u2501\u2501\u2501\u2501\u2501\u2501\u2501\u2501\u2501\u2501

\u{1F4B0} \u0420\u0430\u0437\u043E\u043C \u0434\u043E \u0441\u043F\u043B\u0430\u0442\u0438: ${formatMoney(calculation.roundedTotal)}`;
  }
  function createMonthRecord({ period, items, savedAt, updatedAt, previousSavedAt = "" }) {
    const calculation = calculateState(items);
    const timestamp = updatedAt || (/* @__PURE__ */ new Date()).toISOString();
    const services = items.map((item, index) => {
      const entry = calculation.entries[index];
      return {
        id: item.id,
        name: item.name,
        icon: item.icon,
        type: item.type,
        unit: item.unit || "",
        linkedTo: item.linkedTo || "",
        prev: item.type === "meter" ? String(item.prev ?? "") : "",
        curr: item.type === "meter" ? String(item.curr ?? "") : "",
        usage: entry.usage,
        price: item.type === "fixed" ? String(item.sum ?? "0") : String(item.tariff ?? "0"),
        priceEffectiveFrom: item.priceEffectiveFrom || "",
        amount: entry.amount
      };
    });
    return {
      period,
      services,
      exactTotal: calculation.total,
      payableTotal: calculation.roundedTotal,
      message: buildPaymentMessage(items, calculation),
      photoServiceIds: [],
      savedAt: previousSavedAt || savedAt || timestamp,
      updatedAt: timestamp
    };
  }
  function recordToItems(record) {
    return (record?.services || []).map((service) => ({
      id: service.id,
      name: service.name,
      icon: service.icon,
      type: service.type,
      unit: service.unit,
      linkedTo: service.linkedTo,
      prev: service.prev,
      curr: service.curr,
      sum: service.type === "fixed" ? String(service.price) : void 0,
      tariff: service.type !== "fixed" ? String(service.price) : void 0,
      priceEffectiveFrom: service.priceEffectiveFrom
    }));
  }
  function aggregateAnalytics(records, year) {
    const normalizedYear = String(year ?? "");
    const selectedRecords = (Array.isArray(records) ? records : []).filter((record) => isBillingPeriod(record?.period) && record.period.startsWith(`${normalizedYear}-`)).sort((first, second) => first.period.localeCompare(second.period));
    const totals = selectedRecords.map((record) => ({
      period: record.period,
      value: Number(record.payableTotal) || 0
    }));
    const usageByService = Object.fromEntries(
      METER_SERVICE_IDS.map((serviceId) => [
        serviceId,
        selectedRecords.map((record) => ({
          period: record.period,
          value: Number(record.services?.find((service) => service.id === serviceId)?.usage) || 0
        }))
      ])
    );
    return { records: selectedRecords, totals, usageByService };
  }
  function migrateLegacyState(legacyState, fallbackPeriod) {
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
      const value = isDecimalInput(candidate) && String(candidate ?? "").trim() !== "" ? String(candidate) : DEFAULT_PRICES[service.id];
      pricing[service.id] = {
        serviceId: service.id,
        entries: [{ effectiveFrom: "2000-01", value }]
      };
      if (service.type === "meter") {
        readings[service.id] = {
          prev: String(legacyItem.prev ?? DEFAULT_READINGS[service.id].prev),
          curr: String(legacyItem.curr ?? DEFAULT_READINGS[service.id].curr)
        };
      }
    });
    return {
      selectedPeriod: period,
      pricing,
      draft: {
        period,
        readings,
        editing: false,
        sourceUpdatedAt: "",
        updatedAt: (/* @__PURE__ */ new Date(0)).toISOString()
      }
    };
  }

  // storage.js
  var DATABASE_NAME = "komunalka_pro";
  var DATABASE_VERSION = 1;
  var STORE_NAMES = ["meta", "pricing", "drafts", "records", "photos"];
  function requestResult(request) {
    return new Promise((resolve, reject) => {
      request.addEventListener("success", () => resolve(request.result), { once: true });
      request.addEventListener("error", () => reject(request.error), { once: true });
    });
  }
  function transactionDone(transaction) {
    return new Promise((resolve, reject) => {
      transaction.addEventListener("complete", () => resolve(), { once: true });
      transaction.addEventListener("abort", () => reject(transaction.error || new Error("\u0422\u0440\u0430\u043D\u0437\u0430\u043A\u0446\u0456\u044E \u0441\u043A\u0430\u0441\u043E\u0432\u0430\u043D\u043E")), { once: true });
      transaction.addEventListener("error", () => reject(transaction.error || new Error("\u041F\u043E\u043C\u0438\u043B\u043A\u0430 \u0441\u0445\u043E\u0432\u0438\u0449\u0430")), { once: true });
    });
  }
  function openDatabase() {
    return new Promise((resolve, reject) => {
      if (!("indexedDB" in window)) {
        reject(new Error("\u0426\u0435\u0439 \u0431\u0440\u0430\u0443\u0437\u0435\u0440 \u043D\u0435 \u043F\u0456\u0434\u0442\u0440\u0438\u043C\u0443\u0454 IndexedDB"));
        return;
      }
      const request = window.indexedDB.open(DATABASE_NAME, DATABASE_VERSION);
      request.addEventListener("upgradeneeded", () => {
        const database = request.result;
        if (!database.objectStoreNames.contains("meta")) database.createObjectStore("meta", { keyPath: "key" });
        if (!database.objectStoreNames.contains("pricing")) database.createObjectStore("pricing", { keyPath: "serviceId" });
        if (!database.objectStoreNames.contains("drafts")) database.createObjectStore("drafts", { keyPath: "period" });
        if (!database.objectStoreNames.contains("records")) database.createObjectStore("records", { keyPath: "period" });
        if (!database.objectStoreNames.contains("photos")) {
          const photos = database.createObjectStore("photos", { keyPath: "key" });
          photos.createIndex("periodScope", ["period", "scope"], { unique: false });
        }
      });
      request.addEventListener("success", () => resolve(request.result), { once: true });
      request.addEventListener("error", () => reject(request.error), { once: true });
      request.addEventListener("blocked", () => reject(new Error("\u041E\u043D\u043E\u0432\u043B\u0435\u043D\u043D\u044F \u043B\u043E\u043A\u0430\u043B\u044C\u043D\u043E\u0457 \u0431\u0430\u0437\u0438 \u0437\u0430\u0431\u043B\u043E\u043A\u043E\u0432\u0430\u043D\u043E")), { once: true });
    });
  }
  function photoKey(period, serviceId, scope) {
    return `${scope}:${period}:${serviceId}`;
  }
  var KomunalkaRepository = class _KomunalkaRepository {
    constructor(database) {
      this.database = database;
    }
    static async open() {
      return new _KomunalkaRepository(await openDatabase());
    }
    close() {
      this.database.close();
    }
    async isInitialized() {
      return Boolean(await this.getMeta("initialized"));
    }
    async initialize(migration) {
      const transaction = this.database.transaction(["meta", "pricing", "drafts"], "readwrite");
      const meta = transaction.objectStore("meta");
      const pricing = transaction.objectStore("pricing");
      const drafts = transaction.objectStore("drafts");
      meta.put({ key: "initialized", value: true });
      meta.put({ key: "schemaVersion", value: DATABASE_VERSION });
      meta.put({ key: "selectedPeriod", value: migration.selectedPeriod });
      Object.values(migration.pricing).forEach((record) => pricing.put(record));
      drafts.put(migration.draft);
      await transactionDone(transaction);
    }
    async getMeta(key) {
      const transaction = this.database.transaction("meta", "readonly");
      const record = await requestResult(transaction.objectStore("meta").get(key));
      return record?.value;
    }
    async setMeta(key, value) {
      const transaction = this.database.transaction("meta", "readwrite");
      transaction.objectStore("meta").put({ key, value });
      await transactionDone(transaction);
    }
    async getPricing() {
      const transaction = this.database.transaction("pricing", "readonly");
      const records = await requestResult(transaction.objectStore("pricing").getAll());
      return Object.fromEntries(records.map((record) => [record.serviceId, record]));
    }
    async putPricing(record) {
      const transaction = this.database.transaction("pricing", "readwrite");
      transaction.objectStore("pricing").put(record);
      await transactionDone(transaction);
    }
    async getDraft(period) {
      const transaction = this.database.transaction("drafts", "readonly");
      return requestResult(transaction.objectStore("drafts").get(period));
    }
    async putDraft(draft) {
      const transaction = this.database.transaction("drafts", "readwrite");
      transaction.objectStore("drafts").put(draft);
      await transactionDone(transaction);
    }
    async getRecord(period) {
      const transaction = this.database.transaction("records", "readonly");
      return requestResult(transaction.objectStore("records").get(period));
    }
    async getRecords() {
      const transaction = this.database.transaction("records", "readonly");
      return requestResult(transaction.objectStore("records").getAll());
    }
    async getPhoto(period, serviceId, scope) {
      const transaction = this.database.transaction("photos", "readonly");
      return requestResult(transaction.objectStore("photos").get(photoKey(period, serviceId, scope)));
    }
    async putPhoto({ period, serviceId, scope, blob, width, height }) {
      const transaction = this.database.transaction("photos", "readwrite");
      transaction.objectStore("photos").put({
        key: photoKey(period, serviceId, scope),
        period,
        serviceId,
        scope,
        blob,
        width,
        height,
        updatedAt: (/* @__PURE__ */ new Date()).toISOString()
      });
      await transactionDone(transaction);
    }
    async deletePhoto(period, serviceId, scope) {
      const transaction = this.database.transaction("photos", "readwrite");
      transaction.objectStore("photos").delete(photoKey(period, serviceId, scope));
      await transactionDone(transaction);
    }
    async copyRecordPhotosToDraft(period, serviceIds) {
      const transaction = this.database.transaction("photos", "readwrite");
      const photos = transaction.objectStore("photos");
      serviceIds.forEach((serviceId) => {
        const request = photos.get(photoKey(period, serviceId, "record"));
        request.addEventListener("success", () => {
          const existing = request.result;
          const draftKey = photoKey(period, serviceId, "draft");
          if (existing) {
            photos.put({ ...existing, key: draftKey, scope: "draft" });
          } else {
            photos.delete(draftKey);
          }
        });
      });
      await transactionDone(transaction);
    }
    async discardDraft(period, serviceIds) {
      const transaction = this.database.transaction(["drafts", "photos"], "readwrite");
      transaction.objectStore("drafts").delete(period);
      const photos = transaction.objectStore("photos");
      serviceIds.forEach((serviceId) => photos.delete(photoKey(period, serviceId, "draft")));
      await transactionDone(transaction);
    }
    saveRecordFromDraft(record, serviceIds) {
      return new Promise((resolve, reject) => {
        const transaction = this.database.transaction(["records", "drafts", "photos"], "readwrite");
        const records = transaction.objectStore("records");
        const drafts = transaction.objectStore("drafts");
        const photos = transaction.objectStore("photos");
        const photoServiceIds = [];
        let pending = serviceIds.length;
        let committedRecord = null;
        const finish = () => {
          committedRecord = { ...record, photoServiceIds };
          records.put(committedRecord);
          drafts.delete(record.period);
        };
        if (pending === 0) finish();
        serviceIds.forEach((serviceId) => {
          const request = photos.get(photoKey(record.period, serviceId, "draft"));
          request.addEventListener("success", () => {
            const draftPhoto = request.result;
            const recordKey = photoKey(record.period, serviceId, "record");
            if (draftPhoto) {
              photos.put({ ...draftPhoto, key: recordKey, scope: "record" });
              photoServiceIds.push(serviceId);
            } else {
              photos.delete(recordKey);
            }
            photos.delete(photoKey(record.period, serviceId, "draft"));
            pending -= 1;
            if (pending === 0) finish();
          });
          request.addEventListener("error", () => transaction.abort());
        });
        transaction.addEventListener("complete", () => resolve(committedRecord), { once: true });
        transaction.addEventListener("abort", () => reject(transaction.error || new Error("\u041D\u0435 \u0432\u0434\u0430\u043B\u043E\u0441\u044F \u0437\u0431\u0435\u0440\u0435\u0433\u0442\u0438 \u043C\u0456\u0441\u044F\u0446\u044C")), { once: true });
        transaction.addEventListener("error", () => reject(transaction.error || new Error("\u041F\u043E\u043C\u0438\u043B\u043A\u0430 \u0441\u0445\u043E\u0432\u0438\u0449\u0430")), { once: true });
      });
    }
  };
  var STORAGE_SCHEMA = Object.freeze({
    databaseName: DATABASE_NAME,
    version: DATABASE_VERSION,
    stores: STORE_NAMES
  });

  // app.js
  var LEGACY_STORAGE_KEY = "kom_state_v7";
  var LATEST_COMPLETED_PERIOD = getLatestCompletedPeriod();
  var MIN_PICKER_YEAR = 2e3;
  var MONTH_LABELS = ["\u0421\u0456\u0447", "\u041B\u044E\u0442", "\u0411\u0435\u0440", "\u041A\u0432\u0456", "\u0422\u0440\u0430", "\u0427\u0435\u0440", "\u041B\u0438\u043F", "\u0421\u0435\u0440", "\u0412\u0435\u0440", "\u0416\u043E\u0432", "\u041B\u0438\u0441", "\u0413\u0440\u0443"];
  var SVG_NAMESPACE = "http://www.w3.org/2000/svg";
  var SERVICE_ICON_NAMES = Object.freeze({
    rent: "house",
    apartment_fee: "building",
    hot_water: "shower",
    hot_water_sewerage: "waves",
    cold_water: "droplet",
    electricity: "zap",
    subscription: "receipt",
    heating: "flame"
  });
  var refs = {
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
    pricePeriod: document.querySelector("#price-period"),
    priceValue: document.querySelector("#price-value"),
    priceValueLabel: document.querySelector("#price-value-label"),
    priceError: document.querySelector("#price-error"),
    priceDialogClose: document.querySelector("#price-dialog-close"),
    cancelPrice: document.querySelector("#cancel-price"),
    photoDialog: document.querySelector("#photo-dialog"),
    photoDialogTitle: document.querySelector("#photo-dialog-title"),
    photoDialogImage: document.querySelector("#photo-dialog-image"),
    photoDialogClose: document.querySelector("#photo-dialog-close"),
    installButton: document.querySelector("#install-button"),
    toast: document.querySelector("#toast"),
    tabs: [...document.querySelectorAll("[data-tab]")],
    views: [...document.querySelectorAll("[data-view]")]
  };
  var state = {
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
    priceEditor: null
  };
  var deferredInstallPrompt = null;
  var toastTimer = null;
  var persistenceTimer = null;
  var computedFrame = null;
  var pickerYear = Number(state.period.slice(0, 4));
  var serviceRenderVersion = 0;
  var serviceObjectUrls = [];
  var dialogObjectUrl = "";
  function getLatestCompletedPeriod() {
    const date = /* @__PURE__ */ new Date();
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
    if (text !== void 0) element.textContent = text;
    return element;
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
    const hasOpenModal = [refs.periodDialog, refs.newMonthDialog, refs.priceDialog, refs.photoDialog].some((modal) => !modal.hidden);
    document.body.classList.toggle("has-open-modal", hasOpenModal);
  }
  function getModalFocusTargets(modal) {
    return [...modal.querySelectorAll("button:not(:disabled), [href], input:not(:disabled), select:not(:disabled), textarea:not(:disabled), [tabindex]:not([tabindex='-1'])")].filter((element) => !element.hidden);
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
    refs.billingMonth.textContent = `\u041D\u0430\u0440\u0430\u0445\u0443\u0432\u0430\u043D\u043D\u044F \u0437\u0430 ${label}`;
    refs.billingPeriodLabel.textContent = formatBillingPeriod(state.period, true);
    refs.billingPeriodButton.setAttribute("aria-label", `\u0420\u043E\u0437\u0440\u0430\u0445\u0443\u043D\u043A\u043E\u0432\u0438\u0439 \u043C\u0456\u0441\u044F\u0446\u044C: ${label.replace(/\.$/, "")}. \u0417\u043C\u0456\u043D\u0438\u0442\u0438`);
  }
  function readingsFromItems(items, carryForward = false) {
    return Object.fromEntries(
      items.filter((item) => item.type === "meter").map((item) => [
        item.id,
        carryForward ? { prev: String(item.curr || item.prev || ""), curr: "" } : { prev: String(item.prev ?? ""), curr: String(item.curr ?? "") }
      ])
    );
  }
  function getPreviousRecord(period) {
    return [...state.records].filter((record) => record.period < period).sort((first, second) => second.period.localeCompare(first.period))[0] || null;
  }
  function createDraft(period, seedItems = null) {
    let readings;
    if (seedItems) {
      readings = readingsFromItems(seedItems, true);
    } else {
      const previousRecord = getPreviousRecord(period);
      readings = previousRecord ? readingsFromItems(recordToItems(previousRecord), true) : Object.fromEntries(METER_SERVICE_IDS.map((id) => [id, { ...DEFAULT_READINGS[id] }]));
    }
    return {
      period,
      readings,
      editing: false,
      sourceUpdatedAt: "",
      updatedAt: (/* @__PURE__ */ new Date()).toISOString()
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
    renderComputedValues();
  }
  function scheduleDraftSave() {
    if (!state.draft || state.mode === "saved") return;
    window.clearTimeout(persistenceTimer);
    state.draft.updatedAt = (/* @__PURE__ */ new Date()).toISOString();
    persistenceTimer = window.setTimeout(async () => {
      persistenceTimer = null;
      try {
        await state.repository.putDraft(state.draft);
      } catch {
        showToast("\u041D\u0435 \u0432\u0434\u0430\u043B\u043E\u0441\u044F \u0437\u0431\u0435\u0440\u0435\u0433\u0442\u0438 \u0447\u0435\u0440\u043D\u0435\u0442\u043A\u0443", "error");
      }
    }, 240);
  }
  async function flushDraftSave() {
    if (!state.draft || state.mode === "saved") return;
    window.clearTimeout(persistenceTimer);
    persistenceTimer = null;
    state.draft.updatedAt = (/* @__PURE__ */ new Date()).toISOString();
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
      container.append(createElement("p", "photo-error", "\u0424\u043E\u0442\u043E \u0442\u0438\u043C\u0447\u0430\u0441\u043E\u0432\u043E \u043D\u0435\u0434\u043E\u0441\u0442\u0443\u043F\u043D\u0435"));
      return;
    }
    if (version !== serviceRenderVersion) return;
    container.replaceChildren();
    if (photo?.blob) {
      const previewButton = createElement("button", "photo-preview");
      previewButton.type = "button";
      previewButton.setAttribute("aria-label", `\u0412\u0456\u0434\u043A\u0440\u0438\u0442\u0438 \u0444\u043E\u0442\u043E: ${item.name}`);
      const url = URL.createObjectURL(photo.blob);
      serviceObjectUrls.push(url);
      const image = document.createElement("img");
      image.src = url;
      image.alt = "";
      const previewLabel = createElement("span", "photo-preview__label");
      previewLabel.append(createIcon("eye"), document.createTextNode("\u041F\u0435\u0440\u0435\u0433\u043B\u044F\u043D\u0443\u0442\u0438"));
      previewButton.append(image, previewLabel);
      previewButton.addEventListener("click", () => openPhotoDialog(photo, item));
      container.append(previewButton);
    } else {
      const empty = createElement("div", "photo-empty");
      const emptyIcon = createElement("span");
      emptyIcon.append(createIcon("camera"));
      empty.append(emptyIcon, createElement("p", "", "\u0424\u043E\u0442\u043E \u043F\u043E\u043A\u0430\u0437\u043D\u0438\u043A\u0430 \u043D\u0435 \u0434\u043E\u0434\u0430\u043D\u043E"));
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
      const addButton = createElement("button", "mini-button", photo ? "\u0417\u0430\u043C\u0456\u043D\u0438\u0442\u0438" : "\u0414\u043E\u0434\u0430\u0442\u0438 \u0444\u043E\u0442\u043E");
      addButton.type = "button";
      addButton.prepend(createIcon(photo ? "image" : "camera"));
      addButton.addEventListener("click", () => input.click());
      controls.append(input, addButton);
      if (photo) {
        const removeButton = createElement("button", "mini-button mini-button--danger", "\u0412\u0438\u0434\u0430\u043B\u0438\u0442\u0438");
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
    refs.services.replaceChildren();
    const photoPromises = [];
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
      const typeLabel = item.type === "fixed" ? "\u0424\u0456\u043A\u0441\u043E\u0432\u0430\u043D\u0438\u0439 \u043F\u043B\u0430\u0442\u0456\u0436" : item.type === "linked" ? "\u041F\u043E\u0432\u2019\u044F\u0437\u0430\u043D\u0438\u0439 \u0442\u0430\u0440\u0438\u0444" : "\u0417\u0430 \u043B\u0456\u0447\u0438\u043B\u044C\u043D\u0438\u043A\u043E\u043C";
      meta.append(title, createElement("p", "", typeLabel));
      identity.append(icon, meta);
      const serviceTotal = createElement("strong", "service-total", "0,00 \u20B4");
      serviceTotal.dataset.role = "service-total";
      header.append(identity, serviceTotal);
      card.append(header);
      const editable = state.mode !== "saved";
      const fields = createElement("div", item.type === "meter" ? "fields-grid fields-grid--meter" : "fields-grid");
      const effectiveLabel = item.priceEffectiveFrom ? `\u0434\u0456\u0454 \u0437 ${formatBillingPeriod(item.priceEffectiveFrom)}` : "\u043D\u0435 \u0437\u0430\u0434\u0430\u043D\u043E";
      if (item.type === "fixed") {
        fields.append(createField({ label: `\u0421\u0443\u043C\u0430, \u20B4 \xB7 ${effectiveLabel}`, value: item.sum, serviceId: item.id, field: "sum", readOnly: true }));
      } else if (item.type === "meter") {
        fields.append(
          createField({ label: "\u0411\u0443\u043B\u043E", value: item.prev, serviceId: item.id, field: "prev", readOnly: !editable }),
          createField({ label: "\u0421\u0442\u0430\u043B\u043E", value: item.curr, serviceId: item.id, field: "curr", placeholder: "\u0412\u0432\u0435\u0434\u0456\u0442\u044C \u043F\u043E\u043A\u0430\u0437\u043D\u0438\u043A", readOnly: !editable }),
          createField({ label: `\u0422\u0430\u0440\u0438\u0444, \u20B4 \xB7 ${effectiveLabel}`, value: item.tariff, serviceId: item.id, field: "tariff", readOnly: true })
        );
      } else {
        fields.append(createField({ label: `\u0422\u0430\u0440\u0438\u0444, \u20B4 \xB7 ${effectiveLabel}`, value: item.tariff, serviceId: item.id, field: "tariff", readOnly: true }));
        fields.append(createElement("p", "linked-note", "\u041E\u0431\u0441\u044F\u0433 \u0430\u0432\u0442\u043E\u043C\u0430\u0442\u0438\u0447\u043D\u043E \u0431\u0435\u0440\u0435\u0442\u044C\u0441\u044F \u0437 \u043F\u043E\u043A\u0430\u0437\u043D\u0438\u043A\u0456\u0432 \u0433\u0430\u0440\u044F\u0447\u043E\u0457 \u0432\u043E\u0434\u0438."));
      }
      card.append(fields);
      if (item.type !== "fixed") {
        const usage = createElement("div", "usage-row");
        const usageValue = createElement("strong", "", "0");
        usageValue.dataset.role = "usage";
        usage.append(createElement("span", "", "\u0412\u0438\u043A\u043E\u0440\u0438\u0441\u0442\u0430\u043D\u043E"), usageValue);
        card.append(usage);
      }
      if (item.type === "meter") {
        const photoArea = createElement("div", "meter-photo");
        photoArea.append(createElement("p", "photo-loading", "\u0417\u0430\u0432\u0430\u043D\u0442\u0430\u0436\u0435\u043D\u043D\u044F \u0444\u043E\u0442\u043E\u2026"));
        card.append(photoArea);
        photoPromises.push(renderPhotoControl(photoArea, item, version));
      }
      const error = createElement("p", "field-error");
      error.dataset.role = "error";
      error.setAttribute("role", "alert");
      card.append(error);
      refs.services.append(card);
    });
    refs.servicesCount.textContent = String(SERVICE_CATALOG.length);
    renderComputedValues();
    await Promise.all(photoPromises);
  }
  function renderComputedValues() {
    state.calculation = calculateState(state.items);
    const payableTotal = state.mode === "saved" && state.record ? state.record.payableTotal : state.calculation.roundedTotal;
    refs.total.textContent = formatMoney(payableTotal);
    const message = state.mode === "saved" && state.record ? state.record.message : buildPaymentMessage(state.items, state.calculation);
    if (refs.message.value !== message) refs.message.value = message;
    state.calculation.entries.forEach((entry) => {
      const item = state.items[entry.index];
      const card = refs.services.querySelector(`.service-card[data-service-id="${item.id}"]`);
      if (!card) return;
      const serviceTotal = card.querySelector('[data-role="service-total"]');
      serviceTotal.textContent = formatMoney(entry.amount);
      const usage = card.querySelector('[data-role="usage"]');
      if (usage) usage.textContent = `${formatNumber(entry.usage)} ${item.unit}`;
      const errorText = state.mode === "saved" ? "" : validateItem(item);
      const error = card.querySelector('[data-role="error"]');
      error.textContent = errorText;
      card.classList.toggle("has-error", Boolean(errorText));
      card.querySelectorAll("input").forEach((input) => input.setAttribute("aria-invalid", errorText ? "true" : "false"));
    });
    refs.editingBanner.hidden = state.mode !== "editing";
    refs.savedBanner.hidden = state.mode !== "saved";
    refs.cancelEditButton.hidden = state.mode !== "editing";
    refs.newMonthButton.hidden = state.mode === "editing";
    const nextPeriod = shiftBillingPeriod(state.period, 1);
    refs.newMonthButton.disabled = !isSelectablePeriod(nextPeriod);
    refs.newMonthButton.title = refs.newMonthButton.disabled ? "\u041D\u0430\u0441\u0442\u0443\u043F\u043D\u0438\u0439 \u0437\u0430\u0432\u0435\u0440\u0448\u0435\u043D\u0438\u0439 \u043C\u0456\u0441\u044F\u0446\u044C \u0449\u0435 \u043D\u0435\u0434\u043E\u0441\u0442\u0443\u043F\u043D\u0438\u0439" : "";
    if (state.mode === "saved") {
      refs.saveButton.replaceChildren(createIcon("pencil"), document.createTextNode("\u0420\u0435\u0434\u0430\u0433\u0443\u0432\u0430\u0442\u0438 \u043C\u0456\u0441\u044F\u0446\u044C"));
      refs.liveBadge.textContent = "\u0417\u0431\u0435\u0440\u0435\u0436\u0435\u043D\u043E";
    } else if (state.mode === "editing") {
      refs.saveButton.replaceChildren(createIcon("check"), document.createTextNode("\u041E\u043D\u043E\u0432\u0438\u0442\u0438 \u043C\u0456\u0441\u044F\u0446\u044C"));
      refs.liveBadge.textContent = "\u0427\u0435\u0440\u043D\u0435\u0442\u043A\u0430 \u0437\u043C\u0456\u043D";
    } else {
      refs.saveButton.replaceChildren(createIcon("check"), document.createTextNode("\u0417\u0431\u0435\u0440\u0435\u0433\u0442\u0438 \u043C\u0456\u0441\u044F\u0446\u044C"));
      refs.liveBadge.textContent = "\u0410\u0432\u0442\u043E\u0437\u0431\u0435\u0440\u0435\u0436\u0435\u043D\u043D\u044F";
    }
  }
  function hasValidationErrors() {
    return state.items.some((item) => Boolean(validateItem(item)));
  }
  async function saveMonth() {
    if (hasValidationErrors()) {
      activateTab("calculation");
      showToast("\u041F\u0435\u0440\u0435\u0432\u0456\u0440\u0442\u0435 \u0432\u0438\u0434\u0456\u043B\u0435\u043D\u0456 \u043F\u043E\u043A\u0430\u0437\u043D\u0438\u043A\u0438", "error");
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
      refreshItems();
      await renderServices();
      renderHistory();
      renderAnalytics();
      renderPeriodPicker();
      showToast(previousSavedAt ? "\u041C\u0456\u0441\u044F\u0446\u044C \u043E\u043D\u043E\u0432\u043B\u0435\u043D\u043E" : "\u041C\u0456\u0441\u044F\u0446\u044C \u0437\u0431\u0435\u0440\u0435\u0436\u0435\u043D\u043E \u0432 \u0456\u0441\u0442\u043E\u0440\u0456\u0457", "success");
    } catch (error) {
      console.error(error);
      showToast("\u041D\u0435 \u0432\u0434\u0430\u043B\u043E\u0441\u044F \u0437\u0431\u0435\u0440\u0435\u0433\u0442\u0438 \u043C\u0456\u0441\u044F\u0446\u044C", "error");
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
        updatedAt: (/* @__PURE__ */ new Date()).toISOString()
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
      showToast("\u041C\u0456\u0441\u044F\u0446\u044C \u0432\u0456\u0434\u043A\u0440\u0438\u0442\u043E \u0434\u043B\u044F \u0440\u0435\u0434\u0430\u0433\u0443\u0432\u0430\u043D\u043D\u044F", "success");
    } catch (error) {
      console.error(error);
      showToast("\u041D\u0435 \u0432\u0434\u0430\u043B\u043E\u0441\u044F \u0432\u0456\u0434\u043A\u0440\u0438\u0442\u0438 \u0440\u0435\u0434\u0430\u0433\u0443\u0432\u0430\u043D\u043D\u044F", "error");
    }
  }
  async function cancelEdit() {
    if (state.mode !== "editing" || !state.record) return;
    try {
      await state.repository.discardDraft(state.period, METER_SERVICE_IDS);
      state.draft = null;
      state.mode = "saved";
      refreshItems();
      await renderServices();
      showToast("\u0417\u043C\u0456\u043D\u0438 \u0441\u043A\u0430\u0441\u043E\u0432\u0430\u043D\u043E", "success");
    } catch {
      showToast("\u041D\u0435 \u0432\u0434\u0430\u043B\u043E\u0441\u044F \u0441\u043A\u0430\u0441\u0443\u0432\u0430\u0442\u0438 \u0437\u043C\u0456\u043D\u0438", "error");
    }
  }
  async function startNewMonth() {
    const nextPeriod = shiftBillingPeriod(state.period, 1);
    if (!isSelectablePeriod(nextPeriod)) {
      showToast("\u041D\u0430\u0441\u0442\u0443\u043F\u043D\u0438\u0439 \u0437\u0430\u0432\u0435\u0440\u0448\u0435\u043D\u0438\u0439 \u043C\u0456\u0441\u044F\u0446\u044C \u0449\u0435 \u043D\u0435\u0434\u043E\u0441\u0442\u0443\u043F\u043D\u0438\u0439", "warning");
      return;
    }
    const existingRecord = state.records.find((record) => record.period === nextPeriod);
    const existingDraft = await state.repository.getDraft(nextPeriod);
    if (!existingRecord && !existingDraft) {
      await state.repository.putDraft(createDraft(nextPeriod, state.items));
    }
    await loadPeriod(nextPeriod);
    showToast(`\u0412\u0456\u0434\u043A\u0440\u0438\u0442\u043E ${formatBillingPeriod(nextPeriod)}`, "success");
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
      button.setAttribute("aria-label", `${formatBillingPeriod(period, true)}${isSaved ? ", \u0437\u0431\u0435\u0440\u0435\u0436\u0435\u043D\u043E" : ""}`);
      button.addEventListener("click", async () => {
        closePeriodDialog(false);
        await loadPeriod(period);
        refs.billingPeriodButton.focus({ preventScroll: true });
        showToast(`\u041E\u0431\u0440\u0430\u043D\u043E ${formatBillingPeriod(period)}`, "success");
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
        createElement("small", "", photoCount ? `${photoCount} ${pluralizePhotos(photoCount)}` : "\u0417\u0431\u0435\u0440\u0435\u0436\u0435\u043D\u0438\u0439 \u0440\u043E\u0437\u0440\u0430\u0445\u0443\u043D\u043E\u043A")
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
          row.append(createElement("small", "", `${formatNumber(service.usage)} ${service.unit} \xD7 ${formatMoney(service.price)}`));
        }
        rows.append(row);
      });
      const editButton = createElement("button", "button button--secondary history-edit");
      editButton.append(createIcon("pencil"), document.createTextNode("\u0420\u0435\u0434\u0430\u0433\u0443\u0432\u0430\u0442\u0438 \u043C\u0456\u0441\u044F\u0446\u044C"));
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
  }
  function pluralizeMonths(count) {
    const mod10 = count % 10;
    const mod100 = count % 100;
    if (mod10 === 1 && mod100 !== 11) return `${count} \u043C\u0456\u0441\u044F\u0446\u044C`;
    if (mod10 >= 2 && mod10 <= 4 && (mod100 < 12 || mod100 > 14)) return `${count} \u043C\u0456\u0441\u044F\u0446\u0456`;
    return `${count} \u043C\u0456\u0441\u044F\u0446\u0456\u0432`;
  }
  function pluralizePhotos(count) {
    return count === 1 ? "\u0444\u043E\u0442\u043E" : "\u0444\u043E\u0442\u043E";
  }
  function createChartSvg({ height = 240, title, label }) {
    const svg = createSvgElement("svg", {
      viewBox: `0 0 640 ${height}`,
      role: "img",
      "aria-label": label,
      preserveAspectRatio: "xMidYMid meet"
    });
    svg.append(createSvgElement("title", {}, title));
    return svg;
  }
  function renderTotalChart(points) {
    refs.totalChart.replaceChildren();
    if (!points.length) return;
    const svg = createChartSvg({
      title: "\u0417\u0430\u0433\u0430\u043B\u044C\u043D\u0456 \u0432\u0438\u0442\u0440\u0430\u0442\u0438 \u0437\u0430 \u043C\u0456\u0441\u044F\u0446\u044F\u043C\u0438",
      label: points.map((point) => `${formatBillingPeriod(point.period)}: ${formatMoney(point.value)}`).join("; ")
    });
    const max = Math.max(...points.map((point) => point.value), 1);
    const chartLeft = 32;
    const chartWidth = 576;
    const baseline = 196;
    const slot = chartWidth / points.length;
    svg.append(createSvgElement("line", { x1: chartLeft, y1: baseline, x2: chartLeft + chartWidth, y2: baseline, class: "chart-axis" }));
    points.forEach((point, index) => {
      const height = Math.max(3, point.value / max * 142);
      const width = Math.min(38, slot * 0.62);
      const x = chartLeft + slot * index + (slot - width) / 2;
      const y = baseline - height;
      const group = createSvgElement("g", { class: "chart-point", tabindex: "0", role: "button" });
      group.setAttribute("aria-label", `${formatBillingPeriod(point.period)}: ${formatMoney(point.value)}. \u041F\u043E\u043A\u0430\u0437\u0430\u0442\u0438 \u0440\u043E\u0437\u043F\u043E\u0434\u0456\u043B.`);
      group.append(
        createSvgElement("rect", { x, y, width, height, rx: 8, class: "chart-bar" }),
        createSvgElement("text", { x: x + width / 2, y: 220, class: "chart-label", "text-anchor": "middle" }, formatShortPeriod(point.period).split(" ")[0])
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
      title: `\u0420\u043E\u0437\u043F\u043E\u0434\u0456\u043B \u0432\u0438\u0442\u0440\u0430\u0442 \u0437\u0430 ${formatBillingPeriod(record.period)}`,
      label: services.map((service) => `${service.name}: ${formatMoney(service.amount)}`).join("; ")
    });
    const max = Math.max(...services.map((service) => Number(service.amount) || 0), 1);
    services.forEach((service, index) => {
      const y = 12 + index * 38;
      const width = Math.max(2, (Number(service.amount) || 0) / max * 330);
      const shortName = service.name.length > 24 ? `${service.name.slice(0, 22)}\u2026` : service.name;
      svg.append(
        createSvgElement("text", { x: 8, y: y + 15, class: "chart-service-label" }, shortName),
        createSvgElement("rect", { x: 245, y, width, height: 20, rx: 7, class: "chart-bar chart-bar--soft" }),
        createSvgElement("text", { x: 630, y: y + 15, class: "chart-value", "text-anchor": "end" }, formatMoney(service.amount))
      );
    });
    refs.breakdownChart.append(svg);
  }
  function renderUsageChart(points, service) {
    refs.usageChart.replaceChildren();
    if (!points.length) return;
    const svg = createChartSvg({
      title: `\u0421\u043F\u043E\u0436\u0438\u0432\u0430\u043D\u043D\u044F: ${service.name}`,
      label: points.map((point) => `${formatBillingPeriod(point.period)}: ${formatNumber(point.value)} ${service.unit}`).join("; ")
    });
    const max = Math.max(...points.map((point) => point.value), 1);
    const left = 42;
    const width = 550;
    const baseline = 190;
    const step = points.length > 1 ? width / (points.length - 1) : 0;
    const coordinates = points.map((point, index) => ({
      ...point,
      x: points.length === 1 ? left + width / 2 : left + index * step,
      y: baseline - point.value / max * 130
    }));
    svg.append(
      createSvgElement("line", { x1: left, y1: baseline, x2: left + width, y2: baseline, class: "chart-axis" }),
      createSvgElement("polyline", { points: coordinates.map((point) => `${point.x},${point.y}`).join(" "), class: "chart-line" })
    );
    coordinates.forEach((point) => {
      svg.append(
        createSvgElement("circle", { cx: point.x, cy: point.y, r: 6, class: "chart-dot" }),
        createSvgElement("text", { x: point.x, y: point.y - 12, class: "chart-value", "text-anchor": "middle" }, formatNumber(point.value)),
        createSvgElement("text", { x: point.x, y: 217, class: "chart-label", "text-anchor": "middle" }, formatShortPeriod(point.period).split(" ")[0])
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
      SERVICE_CATALOG.find((service) => service.id === state.analyticsService)
    );
  }
  function renderPricing() {
    refs.pricingList.replaceChildren();
    SERVICE_CATALOG.forEach((service) => {
      const pricing = state.pricing[service.id] || { serviceId: service.id, entries: [] };
      const entries = [...pricing.entries].sort((first, second) => second.effectiveFrom.localeCompare(first.effectiveFrom));
      const active = resolvePrice(pricing.entries, state.period);
      const card = createElement("article", "pricing-card");
      const header = createElement("div", "pricing-card__header");
      const identity = createElement("div", "service-identity");
      const icon = createElement("span", "service-icon");
      icon.setAttribute("aria-hidden", "true");
      icon.append(createIcon(getServiceIconName(service.id)));
      const meta = createElement("div", "service-meta");
      meta.append(
        createElement("h2", "", service.name),
        createElement("p", "", service.type === "fixed" ? "\u0406\u0441\u0442\u043E\u0440\u0456\u044F \u0444\u0456\u043A\u0441\u043E\u0432\u0430\u043D\u0438\u0445 \u0441\u0443\u043C" : "\u0406\u0441\u0442\u043E\u0440\u0456\u044F \u0442\u0430\u0440\u0438\u0444\u0456\u0432")
      );
      identity.append(icon, meta);
      const activePrice = createElement("div", "active-price");
      activePrice.append(createElement("small", "", "\u0414\u043B\u044F \u043E\u0431\u0440\u0430\u043D\u043E\u0433\u043E \u043C\u0456\u0441\u044F\u0446\u044F"), createElement("strong", "", formatMoney(active?.value || 0)));
      header.append(identity, activePrice);
      const list = createElement("div", "price-history");
      entries.forEach((entry) => {
        const row = createElement("div", "price-row");
        const label = createElement("div", "");
        label.append(createElement("strong", "", formatMoney(entry.value)), createElement("small", "", `\u0437 ${formatBillingPeriod(entry.effectiveFrom)}`));
        const actions = createElement("div", "price-row__actions");
        const edit = createElement("button", "icon-button");
        edit.append(createIcon("pencil"));
        edit.type = "button";
        edit.setAttribute("aria-label", `\u0420\u0435\u0434\u0430\u0433\u0443\u0432\u0430\u0442\u0438 \u0446\u0456\u043D\u0443 ${formatBillingPeriod(entry.effectiveFrom)}`);
        edit.addEventListener("click", () => openPriceDialog(service.id, entry.effectiveFrom));
        const remove = createElement("button", "icon-button icon-button--danger");
        remove.append(createIcon("trash"));
        remove.type = "button";
        remove.disabled = entries.length === 1;
        remove.setAttribute("aria-label", `\u0412\u0438\u0434\u0430\u043B\u0438\u0442\u0438 \u0446\u0456\u043D\u0443 ${formatBillingPeriod(entry.effectiveFrom)}`);
        remove.addEventListener("click", () => deletePriceEntry(service.id, entry.effectiveFrom));
        actions.append(edit, remove);
        row.append(label, actions);
        list.append(row);
      });
      const add = createElement("button", "mini-button pricing-add");
      add.append(createIcon("plus"), document.createTextNode("\u0414\u043E\u0434\u0430\u0442\u0438 \u043D\u043E\u0432\u0435 \u0437\u043D\u0430\u0447\u0435\u043D\u043D\u044F"));
      add.type = "button";
      add.addEventListener("click", () => openPriceDialog(service.id));
      card.append(header, list, add);
      refs.pricingList.append(card);
    });
  }
  function openPriceDialog(serviceId, effectiveFrom = "") {
    const service = SERVICE_CATALOG.find((candidate) => candidate.id === serviceId);
    const entries = state.pricing[serviceId]?.entries || [];
    const existing = entries.find((entry) => entry.effectiveFrom === effectiveFrom);
    state.priceEditor = { serviceId, originalPeriod: effectiveFrom };
    refs.priceDialogTitle.textContent = existing ? "\u0420\u0435\u0434\u0430\u0433\u0443\u0432\u0430\u0442\u0438 \u0437\u043D\u0430\u0447\u0435\u043D\u043D\u044F" : "\u0414\u043E\u0434\u0430\u0442\u0438 \u0437\u043D\u0430\u0447\u0435\u043D\u043D\u044F";
    refs.priceServiceName.replaceChildren(createIcon(getServiceIconName(service.id)), document.createTextNode(service.name));
    refs.priceValueLabel.textContent = service.type === "fixed" ? "\u0421\u0443\u043C\u0430, \u20B4" : "\u0422\u0430\u0440\u0438\u0444, \u20B4";
    refs.pricePeriod.value = existing?.effectiveFrom || state.period;
    refs.priceValue.value = existing?.value || "";
    refs.priceError.textContent = "";
    refs.priceDialog.hidden = false;
    updateModalState();
    window.requestAnimationFrame(() => refs.pricePeriod.focus());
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
    const period = refs.pricePeriod.value;
    const value = refs.priceValue.value.trim();
    const pricing = state.pricing[editor.serviceId];
    if (!isBillingPeriod(period)) {
      refs.priceError.textContent = "\u041E\u0431\u0435\u0440\u0456\u0442\u044C \u043A\u043E\u0440\u0435\u043A\u0442\u043D\u0438\u0439 \u043C\u0456\u0441\u044F\u0446\u044C";
      return;
    }
    if (!value || !isDecimalInput(value)) {
      refs.priceError.textContent = "\u0412\u0432\u0435\u0434\u0456\u0442\u044C \u0447\u0438\u0441\u043B\u043E, \u043D\u0430\u043F\u0440\u0438\u043A\u043B\u0430\u0434 125,50";
      return;
    }
    if (pricing.entries.some((entry) => entry.effectiveFrom === period && entry.effectiveFrom !== editor.originalPeriod)) {
      refs.priceError.textContent = "\u0414\u043B\u044F \u0446\u044C\u043E\u0433\u043E \u043C\u0456\u0441\u044F\u0446\u044F \u0432\u0436\u0435 \u0454 \u0437\u043D\u0430\u0447\u0435\u043D\u043D\u044F";
      return;
    }
    const entries = pricing.entries.filter((entry) => entry.effectiveFrom !== editor.originalPeriod).concat({ effectiveFrom: period, value }).sort((first, second) => first.effectiveFrom.localeCompare(second.effectiveFrom));
    const updated = { serviceId: editor.serviceId, entries };
    try {
      await state.repository.putPricing(updated);
      state.pricing[editor.serviceId] = updated;
      closePriceDialog();
      renderPricing();
      if (state.mode !== "saved") {
        refreshItems();
        await renderServices();
      }
      showToast("\u0406\u0441\u0442\u043E\u0440\u0456\u044E \u0446\u0456\u043D \u043E\u043D\u043E\u0432\u043B\u0435\u043D\u043E", "success");
    } catch {
      refs.priceError.textContent = "\u041D\u0435 \u0432\u0434\u0430\u043B\u043E\u0441\u044F \u0437\u0431\u0435\u0440\u0435\u0433\u0442\u0438 \u0437\u043D\u0430\u0447\u0435\u043D\u043D\u044F";
    }
  }
  async function deletePriceEntry(serviceId, effectiveFrom) {
    const pricing = state.pricing[serviceId];
    if (!pricing || pricing.entries.length <= 1) return;
    if (!window.confirm(`\u0412\u0438\u0434\u0430\u043B\u0438\u0442\u0438 \u0446\u0456\u043D\u0443, \u0449\u043E \u0434\u0456\u0454 \u0437 ${formatBillingPeriod(effectiveFrom)}?`)) return;
    const updated = {
      serviceId,
      entries: pricing.entries.filter((entry) => entry.effectiveFrom !== effectiveFrom)
    };
    try {
      await state.repository.putPricing(updated);
      state.pricing[serviceId] = updated;
      renderPricing();
      if (state.mode !== "saved") {
        refreshItems();
        await renderServices();
      }
      showToast("\u0417\u043D\u0430\u0447\u0435\u043D\u043D\u044F \u0432\u0438\u0434\u0430\u043B\u0435\u043D\u043E", "success");
    } catch {
      showToast("\u041D\u0435 \u0432\u0434\u0430\u043B\u043E\u0441\u044F \u0432\u0438\u0434\u0430\u043B\u0438\u0442\u0438 \u0437\u043D\u0430\u0447\u0435\u043D\u043D\u044F", "error");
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
        reject(new Error("\u041D\u0435 \u0432\u0434\u0430\u043B\u043E\u0441\u044F \u043F\u0440\u043E\u0447\u0438\u0442\u0430\u0442\u0438 \u0437\u043E\u0431\u0440\u0430\u0436\u0435\u043D\u043D\u044F"));
      };
      image.src = url;
    });
  }
  function canvasToBlob(canvas) {
    return new Promise((resolve, reject) => {
      canvas.toBlob((blob) => blob ? resolve(blob) : reject(new Error("\u041D\u0435 \u0432\u0434\u0430\u043B\u043E\u0441\u044F \u0441\u0442\u0438\u0441\u043D\u0443\u0442\u0438 \u0444\u043E\u0442\u043E")), "image/jpeg", 0.82);
    });
  }
  async function compressPhoto(file) {
    if (!file.type.startsWith("image/")) throw new Error("\u041E\u0431\u0435\u0440\u0456\u0442\u044C \u0444\u0430\u0439\u043B \u0437\u043E\u0431\u0440\u0430\u0436\u0435\u043D\u043D\u044F");
    if (file.size > 25 * 1024 * 1024) throw new Error("\u0424\u043E\u0442\u043E \u0437\u0430\u0432\u0435\u043B\u0438\u043A\u0435. \u041C\u0430\u043A\u0441\u0438\u043C\u0443\u043C \u2014 25 \u041C\u0411");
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
    showToast("\u041E\u0431\u0440\u043E\u0431\u043B\u044F\u0454\u043C\u043E \u0444\u043E\u0442\u043E\u2026", "success");
    try {
      const compressed = await compressPhoto(file);
      await state.repository.putPhoto({
        period: state.period,
        serviceId: item.id,
        scope: "draft",
        ...compressed
      });
      await renderServices();
      showToast("\u0424\u043E\u0442\u043E \u0437\u0431\u0435\u0440\u0435\u0436\u0435\u043D\u043E \u0432 \u0447\u0435\u0440\u043D\u0435\u0442\u0446\u0456", "success");
    } catch (error) {
      console.error(error);
      showToast(error.name === "QuotaExceededError" ? "\u041D\u0430 \u043F\u0440\u0438\u0441\u0442\u0440\u043E\u0457 \u043D\u0435\u0434\u043E\u0441\u0442\u0430\u0442\u043D\u044C\u043E \u043C\u0456\u0441\u0446\u044F" : error.message, "error");
    }
  }
  async function removePhoto(item) {
    try {
      await state.repository.deletePhoto(state.period, item.id, "draft");
      await renderServices();
      showToast("\u0424\u043E\u0442\u043E \u0432\u0438\u0434\u0430\u043B\u0435\u043D\u043E \u0437 \u0447\u0435\u0440\u043D\u0435\u0442\u043A\u0438", "success");
    } catch {
      showToast("\u041D\u0435 \u0432\u0434\u0430\u043B\u043E\u0441\u044F \u0432\u0438\u0434\u0430\u043B\u0438\u0442\u0438 \u0444\u043E\u0442\u043E", "error");
    }
  }
  function openPhotoDialog(photo, item) {
    if (dialogObjectUrl) URL.revokeObjectURL(dialogObjectUrl);
    dialogObjectUrl = URL.createObjectURL(photo.blob);
    refs.photoDialogTitle.textContent = item.name;
    refs.photoDialogImage.src = dialogObjectUrl;
    refs.photoDialogImage.alt = `\u0424\u043E\u0442\u043E \u043B\u0456\u0447\u0438\u043B\u044C\u043D\u0438\u043A\u0430: ${item.name}`;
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
    showToast(copied ? "\u041F\u043E\u0432\u0456\u0434\u043E\u043C\u043B\u0435\u043D\u043D\u044F \u0441\u043A\u043E\u043F\u0456\u0439\u043E\u0432\u0430\u043D\u043E" : "\u041D\u0435 \u0432\u0434\u0430\u043B\u043E\u0441\u044F \u0441\u043A\u043E\u043F\u0456\u044E\u0432\u0430\u0442\u0438", copied ? "success" : "error");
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
    if (name === "history") renderHistory();
    if (name === "analytics") renderAnalytics();
    if (name === "settings") renderPricing();
    window.scrollTo(0, 0);
  }
  function showFatalError() {
    refs.services.replaceChildren();
    const fatal = createElement("div", "empty-state");
    const fatalIcon = createElement("div", "empty-state__icon");
    fatalIcon.append(createIcon("circle-alert"));
    fatal.append(
      fatalIcon,
      createElement("h2", "", "\u041D\u0435 \u0432\u0434\u0430\u043B\u043E\u0441\u044F \u0432\u0456\u0434\u043A\u0440\u0438\u0442\u0438 \u043B\u043E\u043A\u0430\u043B\u044C\u043D\u0456 \u0434\u0430\u043D\u0456"),
      createElement("p", "", "\u041F\u0435\u0440\u0435\u0437\u0430\u0432\u0430\u043D\u0442\u0430\u0436\u0442\u0435 \u0441\u0442\u043E\u0440\u0456\u043D\u043A\u0443 \u0430\u0431\u043E \u043F\u0435\u0440\u0435\u0432\u0456\u0440\u0442\u0435, \u0447\u0438 \u0431\u0440\u0430\u0443\u0437\u0435\u0440 \u0434\u043E\u0437\u0432\u043E\u043B\u044F\u0454 \u043B\u043E\u043A\u0430\u043B\u044C\u043D\u0435 \u0441\u0445\u043E\u0432\u0438\u0449\u0435.")
    );
    refs.services.append(fatal);
    refs.saveButton.disabled = true;
    refs.newMonthButton.disabled = true;
  }
  async function initialize() {
    try {
      state.repository = await KomunalkaRepository.open();
      if (!await state.repository.isInitialized()) {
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
      renderHistory();
      renderAnalytics();
      renderPricing();
    } catch (error) {
      console.error(error);
      showFatalError();
      showToast("\u041B\u043E\u043A\u0430\u043B\u044C\u043D\u0435 \u0441\u0445\u043E\u0432\u0438\u0449\u0435 \u043D\u0435\u0434\u043E\u0441\u0442\u0443\u043F\u043D\u0435", "error");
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
      SERVICE_CATALOG.find((service) => service.id === state.analyticsService)
    );
  });
  refs.priceForm.addEventListener("submit", savePriceEntry);
  refs.priceDialogClose.addEventListener("click", closePriceDialog);
  refs.cancelPrice.addEventListener("click", closePriceDialog);
  refs.priceDialog.addEventListener("click", (event) => {
    if (event.target === refs.priceDialog) closePriceDialog();
  });
  refs.priceDialog.addEventListener("keydown", (event) => handleModalKeyboard(event, refs.priceDialog, closePriceDialog));
  refs.photoDialogClose.addEventListener("click", closePhotoDialog);
  refs.photoDialog.addEventListener("click", (event) => {
    if (event.target === refs.photoDialog) closePhotoDialog();
  });
  refs.photoDialog.addEventListener("keydown", (event) => handleModalKeyboard(event, refs.photoDialog, closePhotoDialog));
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
    showToast("\u041A\u043E\u043C\u0443\u043D\u0430\u043B\u043A\u0430 Pro \u0432\u0441\u0442\u0430\u043D\u043E\u0432\u043B\u0435\u043D\u0430", "success");
  });
  if (window.matchMedia("(display-mode: standalone)").matches) refs.installButton.hidden = true;
  if ("serviceWorker" in navigator && window.location.protocol !== "file:") {
    const hadController = Boolean(navigator.serviceWorker.controller);
    let reloading = false;
    navigator.serviceWorker.addEventListener("controllerchange", () => {
      if (!hadController || reloading) return;
      reloading = true;
      window.location.reload();
    });
    window.addEventListener("load", () => {
      navigator.serviceWorker.register("./service-worker.js?v=12", { updateViaCache: "none" }).catch(() => {
        showToast("\u041E\u0444\u043B\u0430\u0439\u043D-\u0440\u0435\u0436\u0438\u043C \u0442\u0438\u043C\u0447\u0430\u0441\u043E\u0432\u043E \u043D\u0435\u0434\u043E\u0441\u0442\u0443\u043F\u043D\u0438\u0439", "warning");
      });
    });
  }
  window.addEventListener("pagehide", () => {
    if (state.draft && state.repository) state.repository.putDraft(state.draft).catch(() => {
    });
    clearServiceObjectUrls();
    if (dialogObjectUrl) URL.revokeObjectURL(dialogObjectUrl);
  });
  document.addEventListener("visibilitychange", () => {
    if (document.visibilityState === "hidden" && state.draft && state.repository) state.repository.putDraft(state.draft).catch(() => {
    });
  });
  updateBillingPeriod();
  initialize();
})();
