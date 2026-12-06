(()=>{'use strict';
const $=s=>document.querySelector(s),$$=s=>[...document.querySelectorAll(s)];let bypass=false;
const defs={deposito:[['entrada','Entrada / salida','📥'],['alta','Alta freezer nuevo','➕'],['ubicaciones','Ubicaciones','📍']],transporte:[['asignar','Asignar viaje','🚚'],['viajes','Historial de viajes','📋']],tecnico:[['gestion','Estado de equipos','🛠'],['checklist','Checklist de reparaciones','✅'],['historial','Historial de reparaciones','📋'],['reclamos','Reclamos e historial','🧾']],base:[['maestro','Base de freezers','🗄'],['clientes','Base de clientes','👥'],['qr','Etiquetas QR','🏷']],usuarios:[['nuevo','Agregar usuario nuevo','➕'],['lista','Usuarios','👥']]};
function removeOldMenus(){$$('.module-landing-v702,#depositoMenu701,#transporteMenu701,#tecnicoMenu701,#baseMenu701,#usuariosMenu701').forEach(x=>x.remove())}
function makeSidebar(){const nav=$('#sidebar nav');if(!nav||$('#subnav-deposito'))return;const r=String(window.WMS_RUNTIME?.currentUser?.role||'').toUpperCase();if(r==='TRANSPORTE')defs.transporte=[['viajes','Mis viajes','🚚']];Object.entries(defs).forEach(([mod,items])=>{const parent=nav.querySelector(`[data-v="${mod}"]`);if(!parent)return;const sub=document.createElement('div');sub.id='subnav-'+mod;sub.className='side-submenu-v703';sub.hidden=true;sub.innerHTML=items.map(x=>`<button type="button" data-submod="${mod}" data-subkey="${x[0]}"><span>${x[2]}</span>${x[1]}</button>`).join('');parent.insertAdjacentElement('afterend',sub)});
 nav.addEventListener('click',e=>{const sub=e.target.closest('[data-submod]');if(sub){e.preventDefault();e.stopPropagation();openSub(sub.dataset.submod,sub.dataset.subkey,sub);return}const parent=e.target.closest('[data-v]');if(!parent||bypass)return;const mod=parent.dataset.v;if(defs[mod]){e.preventDefault();e.stopImmediatePropagation();activateParent(mod);toggle(mod,parent)}},true)}
function toggle(mod,parent){const sub=$('#subnav-'+mod),was=!sub.hidden;$$('.side-submenu-v703').forEach(x=>x.hidden=true);$$('#sidebar nav [data-v]').forEach(x=>x.classList.remove('menu-expanded-v703'));if(!was){sub.hidden=false;parent.classList.add('menu-expanded-v703')}else{activateParent(mod)}}
function activateParent(mod){const b=document.querySelector(`#sidebar [data-v="${mod}"]`);if(!b)return;bypass=true;b.click();bypass=false;$$('.side-submenu-v703 button').forEach(x=>x.classList.remove('on'));}
function hideSectionChildren(s){[...s.children].forEach(x=>x.hidden=true)}
function backBtn(container,mod){if(!container||container.querySelector(':scope > .back-sub-v703'))return;const b=document.createElement('button');b.type='button';b.className='back-sub-v703 ghost';b.textContent='← Volver a opciones de '+label(mod);b.onclick=()=>{hideSectionChildren($('#'+mod));$('#subnav-'+mod).hidden=false;document.querySelector(`#sidebar [data-v="${mod}"]`)?.classList.add('menu-expanded-v703')};container.prepend(b)}
function label(m){return({deposito:'Depósito',transporte:'Transporte',tecnico:'Servicio técnico',base:'Base',usuarios:'Usuarios'})[m]||m}
function openSub(mod,key,btn){activateParent(mod);const s=$('#'+mod);removeOldMenus();hideSectionChildren(s);if(mod==='deposito'){const main=[...s.querySelectorAll(':scope > article')].find(x=>x.id!=='newWrap'&&x.id!=='warehouse677'),nw=$('#newWrap'),w=$('#warehouse677');if(key==='entrada'){if(main){main.hidden=false;backBtn(main,mod)}if(nw)nw.hidden=true;const show=$('#showNew');if(show)show.hidden=true}else if(key==='alta'){if(nw){nw.hidden=false;backBtn(nw,mod)}if(main)main.hidden=true;if(w)w.hidden=true;const show=$('#showNew');if(show)show.hidden=true}else{if(w){w.hidden=false;backBtn(w,mod)}if(main)main.hidden=true;if(nw)nw.hidden=true}}
 if(mod==='transporte'){if(key==='asignar'){[...s.querySelectorAll(':scope > article')].forEach(x=>{x.hidden=false;backBtn(x,mod)})}else{const t=$('#trips');if(t){t.hidden=false;backBtn(t,mod)}}}
 if(mod==='tecnico'){
  const a=s.querySelector(':scope > article:not(#v717Repair)'),ck=$('#v717Repair');
  const form=$('#techForm'),list=$('#claimList'),tools=a?.querySelector('.tools'),head=a?.querySelector('.section-head');
  const repair=key==='checklist'||key==='historial';
  if(a){a.hidden=repair;[...a.children].forEach(x=>x.hidden=true);}
  if(ck){ck.hidden=!repair;const f=$('#v717RepairForm'),hist=$('#v717Repairs'),title=ck.querySelector('h3');
   if(f)f.hidden=key!=='checklist';if(hist)hist.hidden=key!=='historial';if(title)title.hidden=key!=='historial';
   if(repair)backBtn(ck,mod);
  }
  if(a&&!repair){backBtn(a,mod);if(key==='gestion'){
    if(form)form.hidden=false;
  }else{
    if(head)head.hidden=false;if(tools)tools.hidden=false;if(list)list.hidden=false;
  }}
 }
 if(mod==='base'){
  const main=[...s.children].filter(x=>!['clientBaseV710','qrAdminV7','v717Pdv'].includes(x.id));
  const clients=$('#clientBaseV710'),qr=$('#qrAdminV7'),pdv=$('#v717Pdv');
  main.forEach(x=>x.hidden=key!=='maestro');
  if(clients)clients.hidden=key!=='clientes';
  if(qr)qr.hidden=key!=='qr';
  if(pdv)pdv.hidden=true;
  const target=key==='maestro'?main.find(x=>x.classList.contains('tools'))||main[0]:key==='clientes'?clients:qr;
  if(target)backBtn(target,mod);
 }
 if(mod==='usuarios'){const a=s.querySelector(':scope > article');if(a){a.hidden=false;backBtn(a,mod);const add=key==='nuevo';if($('#userForm'))$('#userForm').hidden=!add;if($('#userList'))$('#userList').hidden=add;const h=a.querySelector('h2');if(h)h.textContent=add?'AGREGAR USUARIO NUEVO':'USUARIOS'}}
 btn.classList.add('on');$('#subnav-'+mod).hidden=false;document.querySelector(`#sidebar [data-v="${mod}"]`)?.classList.add('menu-expanded-v703');if(matchMedia('(max-width:780px)').matches)document.body.classList.add('sidebar-collapsed')}
function resetModuleClicks(){const nav=$('#sidebar nav');if(!nav||nav.dataset.reset704)return;nav.dataset.reset704='1';['inicio','historial','trazabilidad'].forEach(mod=>{const b=nav.querySelector(`[data-v="${mod}"]`);b?.addEventListener('click',()=>{$$('.side-submenu-v703').forEach(x=>x.hidden=true);$$('#sidebar nav [data-v]').forEach(x=>x.classList.remove('menu-expanded-v703'))})})}

function setupHistory704(){const sec=$('#historial'),hist=$('#history');if(!sec||!hist||$('#histFilter704'))return;sec.insertAdjacentHTML('afterbegin','<article id="histFilter704" class="wide-card"><div class="section-head"><div><h2>Historial de movimientos</h2><p>Filtrá por fecha, chapa o tipo de movimiento.</p></div></div><div class="filters704"><label>Desde<input id="hf704" type="date"></label><label>Hasta<input id="ht704" type="date"></label><label>Chapa<input id="hp704" placeholder="Ej. 2174986"></label><label>Tipo<select id="hy704"><option value="">Todos</option><option>UBICACION</option><option>DEPOSITO</option><option>ENTREGA</option><option>RETIRO</option><option>CAMBIO</option><option>TECNICO</option></select></label><button type="button" id="ha704">Buscar</button><button type="button" id="hc704" class="ghost">Limpiar</button></div></article>');const apply=()=>{const f=$('#hf704').value,t=$('#ht704').value,p=$('#hp704').value.trim(),y=$('#hy704').value;$$('#history>div').forEach((c,i)=>{const m=window.WMS_RUNTIME?.state?.moves?.[i];if(!m)return;const d=String(m.fecha||'').slice(0,10),text=String(m.tipo||m.detalle||'').toUpperCase();c.hidden=!!((f&&d<f)||(t&&d>t)||(p&&String(m.chapa)!==p)||(y&&!text.includes(y)))})};$('#ha704').onclick=apply;$('#hc704').onclick=()=>{$$('#histFilter704 input,#histFilter704 select').forEach(x=>x.value='');apply()}}
function setupDepositScan704(){}

function boot(){removeOldMenus();makeSidebar();resetModuleClicks();setupHistory704();setupDepositScan704();const wh=$('#warehouse677 h2');if(wh)wh.textContent='Ubicaciones'}
setInterval(()=>{if(window.WMS_RUNTIME?.currentUser)boot()},500);
})();
