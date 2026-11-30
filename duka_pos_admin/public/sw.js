const CACHE = 'simpleranalytics-v4';
const PRECACHE = [
  '/manifest.webmanifest',
  '/icon.svg',
  '/simpler-analytics-mark.webp',
  '/simpler-analytics-app-icon-192.webp',
  '/simpler-analytics-app-icon.webp',
];

self.addEventListener('install', (event) => {
  event.waitUntil(
    caches.open(CACHE).then((cache) => cache.addAll(PRECACHE)).catch((error) => {
      console.error('Unable to cache public Admin app assets.', error);
    }),
  );
  self.skipWaiting();
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches.keys().then((keys) =>
      Promise.all(keys.filter((k) => k !== CACHE).map((k) => caches.delete(k))),
    ),
  );
  self.clients.claim();
});

self.addEventListener('fetch', (event) => {
  const req = event.request;
  if (req.method !== 'GET') return;
  const url = new URL(req.url);
  if (url.origin !== self.location.origin) return;
  if (req.mode === 'navigate' || url.pathname.startsWith('/api/')) return;
  if (!url.pathname.startsWith('/_next/static/') && !PRECACHE.includes(url.pathname)) return;
  event.respondWith(
    caches.match(req).then((cached) => {
      const network = fetch(req)
        .then((res) => {
          if (res && res.status === 200) {
            const clone = res.clone();
            caches.open(CACHE).then((c) => c.put(req, clone));
          }
          return res;
        })
        .catch(() => cached);
      return cached || network;
    }),
  );
});
