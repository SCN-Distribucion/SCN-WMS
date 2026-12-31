/* SCN-WMS V8 - SW de desarrollo. NO cachea HTML, JS, API, Auth ni Supabase. */
const CACHE='scn-wms-v8-assets-20261231';
const ASSETS=['./log-scn.png','./logo-scn.png','./favicon-192.png','./favicon-512.png','./favicon-maskable-512.png'];
self.addEventListener('install',event=>{event.waitUntil(caches.open(CACHE).then(c=>c.addAll(ASSETS)).then(()=>self.skipWaiting()))});
self.addEventListener('activate',event=>{event.waitUntil(caches.keys().then(keys=>Promise.all(keys.filter(k=>k.startsWith('scn-wms-v8-assets-')&&k!==CACHE).map(k=>caches.delete(k)))).then(()=>self.clients.claim()))});
/* Sin fetch handler: la app necesita conexion y las respuestas privadas nunca se almacenan aqui. */
