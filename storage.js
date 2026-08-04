const DATABASE_NAME = "komunalka_pro";
const DATABASE_VERSION = 3;
const STORE_NAMES = ["meta", "services", "pricing", "drafts", "records", "photos"];

function requestResult(request) {
  return new Promise((resolve, reject) => {
    request.addEventListener("success", () => resolve(request.result), { once: true });
    request.addEventListener("error", () => reject(request.error), { once: true });
  });
}

function transactionDone(transaction) {
  return new Promise((resolve, reject) => {
    transaction.addEventListener("complete", () => resolve(), { once: true });
    transaction.addEventListener("abort", () => reject(transaction.error || new Error("Транзакцію скасовано")), { once: true });
    transaction.addEventListener("error", () => reject(transaction.error || new Error("Помилка сховища")), { once: true });
  });
}

function openDatabase() {
  return new Promise((resolve, reject) => {
    if (!("indexedDB" in window)) {
      reject(new Error("Цей браузер не підтримує IndexedDB"));
      return;
    }

    const request = window.indexedDB.open(DATABASE_NAME, DATABASE_VERSION);
    request.addEventListener("upgradeneeded", () => {
      const database = request.result;
      if (!database.objectStoreNames.contains("meta")) database.createObjectStore("meta", { keyPath: "key" });
      if (!database.objectStoreNames.contains("services")) database.createObjectStore("services", { keyPath: "id" });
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
    request.addEventListener("blocked", () => reject(new Error("Оновлення локальної бази заблоковано")), { once: true });
  });
}

function photoKey(period, serviceId, scope) {
  return `${scope}:${period}:${serviceId}`;
}

export class KomunalkaRepository {
  constructor(database) {
    this.database = database;
  }

  static async open() {
    return new KomunalkaRepository(await openDatabase());
  }

  close() {
    this.database.close();
  }

  async isInitialized() {
    return Boolean(await this.getMeta("initialized"));
  }

  async initialize(migration) {
    const transaction = this.database.transaction(["meta", "services", "pricing", "drafts"], "readwrite");
    const meta = transaction.objectStore("meta");
    const services = transaction.objectStore("services");
    const pricing = transaction.objectStore("pricing");
    const drafts = transaction.objectStore("drafts");

    meta.put({ key: "initialized", value: true });
    meta.put({ key: "schemaVersion", value: DATABASE_VERSION });
    meta.put({ key: "selectedPeriod", value: migration.selectedPeriod });
    (migration.services || []).forEach((service) => services.put(service));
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

  async getServices() {
    const transaction = this.database.transaction("services", "readonly");
    return requestResult(transaction.objectStore("services").getAll());
  }

  async replaceServices(records) {
    const transaction = this.database.transaction("services", "readwrite");
    const services = transaction.objectStore("services");
    services.clear();
    records.forEach((record) => services.put(record));
    await transactionDone(transaction);
  }

  async putService(record) {
    const transaction = this.database.transaction("services", "readwrite");
    transaction.objectStore("services").put(record);
    await transactionDone(transaction);
  }

  async addServiceWithPricing(service, pricing) {
    const transaction = this.database.transaction(["services", "pricing"], "readwrite");
    transaction.objectStore("services").put(service);
    transaction.objectStore("pricing").put(pricing);
    await transactionDone(transaction);
  }

  async putPricing(record) {
    const transaction = this.database.transaction("pricing", "readwrite");
    transaction.objectStore("pricing").put(record);
    await transactionDone(transaction);
  }

  async resetAllData() {
    const transaction = this.database.transaction(STORE_NAMES, "readwrite");
    STORE_NAMES.forEach((storeName) => transaction.objectStore(storeName).clear());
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
      updatedAt: new Date().toISOString(),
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
      transaction.addEventListener("abort", () => reject(transaction.error || new Error("Не вдалося зберегти місяць")), { once: true });
      transaction.addEventListener("error", () => reject(transaction.error || new Error("Помилка сховища")), { once: true });
    });
  }
}

export const STORAGE_SCHEMA = Object.freeze({
  databaseName: DATABASE_NAME,
  version: DATABASE_VERSION,
  stores: STORE_NAMES,
});
