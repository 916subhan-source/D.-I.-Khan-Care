// Service Worker for D.I. Khan Care PWA & Android TWA (24-Hour React Build UI Cache)
const CACHE_NAME = 'dikhan-care-ui-v11';
const UI_CACHE_TTL_MS = 24 * 60 * 60 * 1000; // 24 hours
const CACHED_AT_HEADER = 'x-sw-cached-at';

const PRECACHE_ASSETS = [
  '/',
  '/index.html',
  '/manifest.json',
  '/favicon-48x48.png',
  '/icon-192.png',
  '/icon-512.png',
  '/logo.png?v=4',
  '/images/private-clinic-consultation.webp',
  '/images/private-clinic-consultation-mobile.webp'
];

const BYPASS_PREFIXES = ['/api', '/downloads', '/admin', '/assistant', '/doctor-portal', '/doctor-login'];
const BYPASS_EXACT = new Set(['/sw.js', '/sitemap.xml', '/robots.txt', '/doctor']);

function shouldBypass(pathname) {
  if (BYPASS_EXACT.has(pathname)) return true;
  return BYPASS_PREFIXES.some((prefix) => pathname === prefix || pathname.startsWith(`${prefix}/`));
}

async function storeWithTimestamp(cache, request, networkResponse) {
  try {
    const body = await networkResponse.clone().arrayBuffer();
    const headers = new Headers(networkResponse.headers);
    headers.set(CACHED_AT_HEADER, String(Date.now()));
    const stamped = new Response(body, {
      status: networkResponse.status,
      statusText: networkResponse.statusText,
      headers
    });
    await cache.put(request, stamped);
  } catch (_) {
    // Best-effort cache write
  }
}

function isFresh(cachedResponse) {
  if (!cachedResponse) return false;
  const rawTs = cachedResponse.headers.get(CACHED_AT_HEADER);
  if (!rawTs) return false;
  const cachedAt = Number(rawTs);
  if (!Number.isFinite(cachedAt)) return false;
  return (Date.now() - cachedAt) < UI_CACHE_TTL_MS;
}

self.addEventListener('install', (event) => {
  event.waitUntil(
    caches.open(CACHE_NAME).then(async (cache) => {
      await Promise.all(
        PRECACHE_ASSETS.map(async (assetUrl) => {
          try {
            const res = await fetch(assetUrl, { cache: 'reload' });
            if (res && res.status === 200) {
              await storeWithTimestamp(cache, assetUrl, res);
            }
          } catch (_) {
            // Skip failed precache item cleanly
          }
        })
      );
    })
  );
  self.skipWaiting();
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches.keys().then((keys) =>
      Promise.all(keys.map((key) => (key !== CACHE_NAME ? caches.delete(key) : Promise.resolve())))
    )
  );
  self.clients.claim();
});

self.addEventListener('fetch', (event) => {
  if (event.request.method !== 'GET') return;

  const url = new URL(event.request.url);
  if (url.origin !== self.location.origin) return;
  if (shouldBypass(url.pathname)) return;

  event.respondWith(
    (async () => {
      const cache = await caches.open(CACHE_NAME);
      const cached = await cache.match(event.request);

      // Serve immediately when within the 24-hour TTL window for smooth zero-wait delivery.
      // For HTML navigations, also revalidate in the background so deployments update automatically.
      if (isFresh(cached)) {
        if (event.request.mode === 'navigate') {
          event.waitUntil(
            fetch(event.request, { cache: 'no-cache' })
              .then((res) => {
                if (res && res.status === 200 && res.type === 'basic') {
                  return storeWithTimestamp(cache, event.request, res);
                }
              })
              .catch(() => { })
          );
        }
        return cached;
      }

      // Expired (>= 24h) or cache miss: fetch fresh from network and reset 24h TTL
      try {
        const networkResponse = await fetch(event.request);
        if (networkResponse && networkResponse.status === 200 && networkResponse.type === 'basic') {
          event.waitUntil(storeWithTimestamp(cache, event.request, networkResponse.clone()));
        }
        return networkResponse;
      } catch (err) {
        if (cached) return cached;
        if (event.request.mode === 'navigate') {
          const shellFallback = await cache.match('/');
          if (shellFallback) return shellFallback;
        }
        throw err;
      }
    })()
  );
});
