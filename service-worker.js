const CACHE_NAME = "komunalka-pro-v31";
const UI_ICONS = [
  "house", "building-2", "shower-head", "waves", "droplet", "zap", "receipt-text", "flame",
  "download", "calendar-days", "chevron-down", "check", "lock", "pencil", "rotate-ccw", "copy",
  "sparkles", "shield-check", "history", "chart-no-axes-column-increasing", "settings", "wallet-cards",
  "circle-alert", "x", "chevron-left", "chevron-right", "camera", "trash-2", "plus", "image", "eye",
  "circle-dollar-sign", "gauge", "cloud-upload",
].map((name) => `./icons/ui/${name}.svg`);
const APP_SHELL = [
  "./",
  "./index.html",
  "./styles.css?v=31",
  "./app.bundle.js?v=31",
  "./logic.js",
  "./storage.js",
  "./manifest.webmanifest",
  "./icons/icon-192.png",
  "./icons/icon-512.png",
  "./icons/apple-touch-icon.png",
  ...UI_ICONS,
];

self.addEventListener("install", (event) => {
  event.waitUntil(caches.open(CACHE_NAME).then((cache) => cache.addAll(APP_SHELL)));
  self.skipWaiting();
});

self.addEventListener("activate", (event) => {
  event.waitUntil(
    caches
      .keys()
      .then((keys) => Promise.all(keys.filter((key) => key !== CACHE_NAME).map((key) => caches.delete(key))))
      .then(() => self.clients.claim()),
  );
});

self.addEventListener("fetch", (event) => {
  const request = event.request;
  if (request.method !== "GET") return;

  const url = new URL(request.url);
  if (url.origin !== self.location.origin) return;

  if (request.mode === "navigate") {
    event.respondWith(
      fetch(request)
        .then((response) => {
          const copy = response.clone();
          caches.open(CACHE_NAME).then((cache) => cache.put("./index.html", copy));
          return response;
        })
        .catch(() => caches.match("./index.html")),
    );
    return;
  }

  event.respondWith(
    caches.match(request).then((cached) => {
      if (cached) return cached;
      return fetch(request).then((response) => {
        if (response.ok) {
          const copy = response.clone();
          caches.open(CACHE_NAME).then((cache) => cache.put(request, copy));
        }
        return response;
      });
    }),
  );
});
