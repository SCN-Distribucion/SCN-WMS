(()=>{'use strict';
const $=s=>document.querySelector(s),rt=()=>window.WMS_RUNTIME,me=()=>rt()?.currentUser||{},role=()=>String(me().role||'').toUpperCase(),N=v=>String(v??'').normalize('NFD').replace(/[\u0300-\u036f]/g,'').trim().toUpperCase();
const STATES=['RECIBIDO NUEVO','EN REVISIÓN','EN REPARACIÓN','DISPONIBLE','BACKUP','RESERVADO PARA VIAJE','EN TRANSPORTE','ENTREGADO','NO REPARABLE'];
window.SCN_WMS_STATES=Object.freeze([...STATES]);
function legacyState(x){const s=N(x.estado);if(s==='RECIBIDO - NUEVO')return 'RECIBIDO NUEVO';if(s==='RECIBIDO')return N(x.tipo)==='BACKUP'?'BACKUP':'EN REVISIÓN';if(s==='EN SERVICIO TECNICO')return 'EN REPARACIÓN';if(s==='REPARADO')return 'DISPONIBLE';if(s==='EN CALLE PARA ENTREGAR')return 'RESERVADO PARA VIAJE';if(s==='EN CALLE PARA RECIBIR')return 'EN TRANSPORTE';return x.estado}
function migrateLocal(){const st=rt()?.state;if(!st?.freezers)return;let changed=false;st.freezers.forEach(x=>{const n=legacyState(x);if(n&&n!==x.estado){x.estado=n;changed=true}});if(changed)rt().save()}
function removeDuplicateQr(){document.querySelectorAll('#scanDeposit704,#scanDeposit701,.global-scan-btn').forEach(x=>x.remove());document.querySelectorAll('[data-act781="scan"],[data-view781="scan"]').forEach(x=>x.remove())}
function cleanBadges(){document.querySelectorAll('.status-pill').forEach(x=>{if(/^V\d/i.test(x.textContent.trim()))x.remove()})}
function loginVersion(){}
function adjustForms(){const mv=$('#moveForm select[name="estado"]');if(mv){mv.innerHTML='<option value="EN REVISIÓN">EN REVISIÓN</option>';mv.disabled=true}const nf=$('#newWrap .notice');if(nf)nf.innerHTML='Estado inicial: <b>RECIBIDO NUEVO</b> · Luego debe pasar por revisión técnica.';const tf=$('#techForm select[name="estado"]');if(tf)tf.innerHTML='<option>EN REPARACIÓN</option><option>DISPONIBLE</option><option>BACKUP</option><option>NO REPARABLE</option>'}
function roleSummary(){const st=rt()?.state;if(!st)return;const c=s=>(st.freezers||[]).filter(x=>N(x.estado)===N(s)).length;window.SCN_WMS_STATUS_COUNTS={revision:c('EN REVISIÓN')+c('RECIBIDO NUEVO'),repair:c('EN REPARACIÓN'),available:c('DISPONIBLE'),backup:c('BACKUP'),reserved:c('RESERVADO PARA VIAJE'),transport:c('EN TRANSPORTE'),delivered:c('ENTREGADO'),dead:c('NO REPARABLE')}}
function boot(){if(!rt()?.currentUser){loginVersion();return}migrateLocal();removeDuplicateQr();cleanBadges();adjustForms();roleSummary()}
setInterval(boot,650);document.addEventListener('DOMContentLoaded',boot);})();
