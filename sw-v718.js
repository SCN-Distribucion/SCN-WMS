/* Network-first navigation; do not cache authenticated responses or API traffic. */
const CACHE='scn-wms-shell-v718';
self.addEventListener('install',()=>self.skipWaiting());
self.addEventListener('activate',e=>e.waitUntil((async()=>{for(const k of await caches.keys())if(k.startsWith('scn-wms-shell-')&&k!==CACHE)await caches.delete(k);await self.clients.claim()})()));
self.addEventListener('fetch',e=>{const r=e.request;if(r.method!=='GET'||new URL(r.url).origin!==self.location.origin)return; if(r.mode==='navigate')return; const path=new URL(r.url).pathname;if(!/\.(css|js|png|webmanifest)$/.test(path))return; e.respondWith(fetch(r).catch(()=>caches.match(r)));});
