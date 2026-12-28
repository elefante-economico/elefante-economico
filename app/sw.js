// Permite abrir la app sin conexión. Siempre intenta primero la red, para que
// los artículos nuevos aparezcan enseguida, y si no hay red usa la última copia.
const CAJA = 'elefante-v1';
const BASE = ['./', 'app.css', 'app.js', 'manifest.webmanifest', 'logo.svg', 'icono.svg', '../posts/indice.json'];
const EXTRA = ['../enciclopedia/', '../../juegos/'];
const ESPERA = 4000;

self.addEventListener('install', e => e.waitUntil((async () => {
  const c = await caches.open(CAJA);
  await c.addAll(BASE);
  await Promise.allSettled(EXTRA.map(u => c.add(u)));
  await self.skipWaiting();
})()));

self.addEventListener('activate', e => e.waitUntil((async () => {
  for (const k of await caches.keys()) if (k.startsWith('elefante-') && k !== CAJA) await caches.delete(k);
  await self.clients.claim();
})()));

self.addEventListener('fetch', e => {
  const u = new URL(e.request.url);
  if (e.request.method !== 'GET' || u.origin !== location.origin) return;
  e.respondWith((async () => {
    const c = await caches.open(CAJA);
    const red = fetch(e.request).then(r => { if (r.ok) c.put(e.request, r.clone()); return r; });
    const guardada = await c.match(e.request, { ignoreSearch: true });
    if (!guardada) return red;
    red.catch(() => {});
    return Promise.race([red.then(r => r.ok ? r : guardada), new Promise(r => setTimeout(r, ESPERA, guardada))]).catch(() => guardada);
  })());
});
