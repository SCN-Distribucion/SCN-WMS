(()=>{'use strict';
const rt=()=>window.WMS_RUNTIME,db=()=>window.scnSupabase;
const role=()=>String(rt()?.user?.role||'').toUpperCase();
const manager=()=>['ADMIN','SUPERVISOR'].includes(role());
const tech=()=>role()==='SERVICIO_TECNICO';
const canManage=()=>['ADMIN','SERVICIO_TECNICO'].includes(role());
const panel=document.getElementById('incidencias');if(!panel)return;
let rows=[],cases=new Map(),staff=[],lastRole='',loading=false,lastLoad=0;
const el=(tag,text,cls)=>{const x=document.createElement(tag);if(text!==undefined&&text!==null)x.textContent=String(text);if(cls)x.className=cls;return x};
function notice(s){const x=panel.querySelector('#incidentStatus');if(x)x.textContent=s}
const fmt=v=>v?new Date(v).toLocaleString('es-AR'):'No registrado';
function field(parent,label,value){const p=el('p');p.append(el('strong',label+': '),document.createTextNode(String(value??'No informado')));parent.append(p)}
async function load(){if(loading||!db()||!(manager()||tech()))return;loading=true;lastLoad=Date.now();try{
 const visits=await db().from('seller_visits').select('id,pdv,seller_id,started_at,ended_at,started_gps,ended_gps,freezer_plate,issue_description,photo_path,review_status,reviewed_at,reviewed_by,status').eq('incident',true).eq('status','CERRADA').order('started_at',{ascending:false}).limit(150);
 if(visits.error)throw visits.error;
 const selected=(visits.data||[]).filter(x=>tech()?x.review_status==='AUTORIZADA':true);
 const [details,people]=await Promise.all([
  db().from('wms_technical_visits_v7189').select('*').in('visit_id',selected.length?selected.map(x=>x.id):['00000000-0000-0000-0000-000000000000']),
  canManage()?db().from('profiles').select('id,full_name,role,active').eq('role','SERVICIO_TECNICO').eq('active',true):Promise.resolve({data:[],error:null})]);
 if(details.error)throw details.error;
 cases=new Map((details.data||[]).map(x=>[x.visit_id,x]));staff=people.error?[]:(people.data||[]);
 rows=selected;draw();
 }catch(e){if(!panel.querySelector('#incidentStatus')){panel.replaceChildren(el('p','Error al consultar incidencias: '+e.message))}else notice('Error: '+e.message)}finally{loading=false}}
async function command(visit,action,value,note){const r=await db().rpc('wms_manage_technical_visit_v7189',{p_visit_id:visit,p_action:action,p_value:value,p_note:note||null});if(r.error){notice('No se pudo guardar: '+r.error.message);return false}await load();return true}
function button(text,fn){const b=el('button',text);b.type='button';b.onclick=fn;return b}
function draw(){panel.replaceChildren();const wrap=el('article',null,'wide-card incident-inbox');wrap.append(el('h2',tech()?'Visitas técnicas autorizadas':'Incidencias comerciales de PDV'));
 const pending=rows.filter(x=>x.review_status==='PENDIENTE').length;
 wrap.append(el('p',tech()?`${rows.length} solicitudes autorizadas para Servicio Técnico`:`${pending} pendientes de autorización`));
 wrap.append(button('Actualizar',load));const msg=el('p','');msg.id='incidentStatus';msg.setAttribute('role','status');wrap.append(msg);
 const list=el('div',null,'incident-list');
 for(const v of rows){const c=cases.get(v.id);const card=el('article',null,'incident-item');card.append(el('h3',`PDV ${v.pdv} · ${v.review_status}`));
 field(card,'Chapa',v.freezer_plate||'Sin especificar');field(card,'Falla informada',v.issue_description||'Sin descripción');
 field(card,'Fecha de visita',fmt(v.started_at));
 const more=el('details');const summary=el('summary','Ver ficha completa');more.append(summary);
 field(more,'Razón social',c?.pdv_name);field(more,'Dirección',c?.pdv_address);field(more,'Localidad',c?.pdv_city);
 field(more,'Vendedor',c?.seller_name);field(more,'Inicio de visita',fmt(v.started_at));field(more,'Salida de visita',fmt(v.ended_at));
 field(more,'Supervisor que autorizó',c?.authorizer_name);field(more,'Fecha de autorización',fmt(c?.authorized_at||v.reviewed_at));
 field(more,'Prioridad',c?.priority||'NORMAL');field(more,'Estado técnico',c?.work_status||'Pendiente de autorización');
 field(more,'Técnico asignado',c?.technician_name);field(more,'Fecha programada',fmt(c?.scheduled_at));
 field(more,'Diagnóstico',c?.diagnosis);field(more,'Resultado',c?.result_notes);
 const gps=v.started_gps;if(gps&&Number.isFinite(Number(gps.latitude))&&Number.isFinite(Number(gps.longitude))){const lat=Number(gps.latitude),lon=Number(gps.longitude);field(more,'GPS de ingreso',`${lat.toFixed(6)}, ${lon.toFixed(6)} · Precisión ${gps.accuracy??'?'} m`);const link=el('a','Abrir ubicación en Maps');link.href='https://www.google.com/maps?q='+encodeURIComponent(lat+','+lon);link.target='_blank';link.rel='noopener noreferrer';more.append(link)}
 if(v.photo_path)more.append(button('Ver fotografía',async()=>{const r=await db().storage.from('seller-visit-photos').createSignedUrl(v.photo_path,60);if(r.error)notice(r.error.message);else window.open(r.data.signedUrl,'_blank','noopener')}));
 card.append(more);
 if(manager()&&v.review_status==='PENDIENTE'){for(const [label,status] of [['Autorizar visita técnica','AUTORIZADA'],['Rechazar solicitud','RECHAZADA']])card.append(button(label,async()=>{if(!confirm('¿'+label+'?'))return;const r=await db().from('seller_visits').update({review_status:status,reviewed_by:rt().user.id,reviewed_at:new Date().toISOString()}).eq('id',v.id).eq('review_status','PENDIENTE').select().single();if(r.error)notice(r.error.message);else await load()}))}
 if(c&&manager()){const row=el('div',null,'incident-actions');const label=el('label','Prioridad ');const select=el('select');for(const name of ['URGENTE','NORMAL','BAJA']){const opt=el('option',name);opt.value=name;select.append(opt)}select.value=c.priority;label.append(select);row.append(label,button('Guardar prioridad',()=>command(v.id,'PRIORIDAD',select.value)));card.append(row)}
 if(c&&canManage()&&!['FINALIZADA','NO_REALIZADA'].includes(c.work_status)){
  const controls=el('div',null,'incident-actions');
  const techLabel=el('label','Asignar técnico '),select=el('select');const none=el('option','Seleccionar técnico');none.value='';select.append(none);
  for(const person of staff){const opt=el('option',person.full_name||person.id);opt.value=person.id;select.append(opt)}select.value=c.technician_id||'';techLabel.append(select);controls.append(techLabel,button('Asignar',()=>{if(select.value)command(v.id,'ASIGNAR',select.value);else notice('Seleccioná un técnico')}));
  const dateLabel=el('label','Programar fecha '),date=el('input');date.type='datetime-local';dateLabel.append(date);controls.append(dateLabel,button('Programar',()=>{if(!date.value){notice('Ingresá una fecha');return}command(v.id,'PROGRAMAR',new Date(date.value).toISOString())}));
  controls.append(button('Iniciar trabajo',()=>command(v.id,'ESTADO','EN_CURSO')));
  controls.append(button('Guardar diagnóstico',()=>{const note=prompt('Diagnóstico técnico');if(note?.trim())command(v.id,'DIAGNOSTICO','',note.trim())}));
  for(const [label,status] of [['Finalizar','FINALIZADA'],['No realizada','NO_REALIZADA']])controls.append(button(label,()=>{const note=prompt('Resultado obligatorio');if(note?.trim())command(v.id,'ESTADO',status,note.trim())}));
  card.append(controls)}
 list.append(card)}if(!rows.length)list.append(el('p','No hay incidencias disponibles para este perfil.'));wrap.append(list);panel.append(wrap);
 const badge=document.getElementById('incidentBadge');if(badge){const n=tech()?rows.filter(x=>!['FINALIZADA','NO_REALIZADA'].includes(cases.get(x.id)?.work_status)).length:pending;badge.textContent=String(n);badge.hidden=n===0}}
function setup(){const r=role();if(!r||!(manager()||tech()))return;const nav=document.querySelector('#sidebar nav');if(!nav)return;
 if(!document.getElementById('incidentNav')){const b=button('🔔 Incidencias PDV',()=>{rt().open('incidencias');load()});b.id='incidentNav';b.dataset.v='incidencias';const badge=el('span','0');badge.id='incidentBadge';badge.hidden=true;b.append(badge);nav.append(b)}
 if(lastRole!==r){lastRole=r;load()}
 if(panel.classList.contains('on')&&Date.now()-lastLoad>25000)load()}
setInterval(()=>{setup();if((manager()||tech())&&rt()?.user&&Date.now()-lastLoad>60000)load()},1800);
document.addEventListener('visibilitychange',()=>{if(!document.hidden&&(manager()||tech()))load()});
})();
