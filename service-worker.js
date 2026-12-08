const CACHE='kvartplata-v2-10';
const ASSETS=['./','./index.html','./styles.css','./manifest.webmanifest','./src/main.js','./src/domain/billing.js','./src/domain/state.js','./src/data/repository.js','./src/ui/view.js','./src/ui/share.js','./src/ui/styles.css','./icons/icon-192.png','./icons/icon-512.png',...['house','wallet-cards','calendar-days','chevron-down','pencil','check','history','chart-no-axes-column-increasing','settings','zap','shower-head','droplet','chevron-right'].map(n=>'./icons/ui/'+n+'.svg')];
self.addEventListener('install',e=>e.waitUntil(caches.open(CACHE).then(c=>c.addAll(ASSETS))));
self.addEventListener('activate',e=>e.waitUntil(caches.keys().then(keys=>Promise.all(keys.filter(k=>k.startsWith('kvartplata-v2-')&&k!==CACHE).map(k=>caches.delete(k))))));
self.addEventListener('fetch',e=>{
  if(e.request.method!=='GET'||new URL(e.request.url).origin!==location.origin)return;
  if(e.request.mode==='navigate'){e.respondWith(fetch(e.request).catch(()=>caches.open(CACHE).then(c=>c.match('./index.html'))));return;}
  e.respondWith(caches.open(CACHE).then(c=>c.match(e.request).then(hit=>hit||fetch(e.request))));
});