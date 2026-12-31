/* SCN WMS V8 - navegacion visual. Delega clicks al menu existente y respeta visibilidad de rol. */
(()=>{'use strict';
const root=document.getElementById('app'),nav=document.getElementById('v8-bottom-nav');if(!root||!nav)return;
const tabs=[['inicio','⌂','Inicio'],['base','▤','Freezers'],['historial','↔','Movimientos'],['transporte','▣','Viajes']];
function menuButton(id){return document.querySelector('#sidebar nav button[data-v="'+id+'"]')}
function allowed(el){return !!el && getComputedStyle(el).display!=='none' && getComputedStyle(el).visibility!=='hidden' && !el.hidden && !el.disabled}
function sync(){if(root.hidden){nav.hidden=true;return}nav.hidden=false;nav.replaceChildren();
for(const [id,icon,label] of tabs){const source=menuButton(id);if(!allowed(source))continue;const b=document.createElement('button');b.type='button';b.className='v8-tab';b.dataset.target=id;b.setAttribute('aria-label',label);b.innerHTML='<span class="v8-icon" aria-hidden="true">'+icon+'</span><span>'+label+'</span>';b.addEventListener('click',()=>source.click());nav.append(b)}
const more=document.createElement('button');more.type='button';more.className='v8-tab';more.innerHTML='<span class="v8-icon" aria-hidden="true">☰</span><span>Más</span>';more.addEventListener('click',()=>{const toggle=document.getElementById('menuToggle');if(toggle)toggle.click();else document.getElementById('sidebar')?.scrollIntoView()});nav.append(more);
const active=document.querySelector('#sidebar nav button.active, #sidebar nav button[aria-current="page"]');let id=active?.dataset.v;if(!id){id=[...document.querySelectorAll('main section.view')].find(x=>!x.hidden&&getComputedStyle(x).display!=='none')?.id}nav.querySelectorAll('[data-target]').forEach(x=>{if(x.dataset.target===id)x.setAttribute('aria-current','page')})}
const observer=new MutationObserver(()=>{if(!root.hidden)syncSoon()});let pending=false;function syncSoon(){if(pending)return;pending=true;requestAnimationFrame(()=>{pending=false;sync()})}
observer.observe(root,{attributes:true,attributeFilter:['hidden']});const side=document.getElementById('sidebar');if(side){observer.observe(side,{subtree:true,attributes:true,attributeFilter:['class','style','hidden','aria-current']});side.addEventListener('click',syncSoon)}
document.getElementById('logout')?.addEventListener('click',()=>{nav.hidden=true});sync();
})();