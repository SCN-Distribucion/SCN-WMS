(()=>{'use strict';
const rt=()=>window.WMS_RUNTIME,db=()=>window.scnSupabase;
const role=()=>String(rt()?.user?.role||'').toUpperCase();
const manager=()=>['ADMIN','SUPERVISOR'].includes(role());
const tech=()=>role()==='SERVICIO_TECNICO';
const panel=document.getElementById('incidencias');if(!panel)return;
let rows=[],lastRole='',loading=false,lastLoad=0;
const el=(tag,text,cls)=>{const x=document.createElement(tag);if(text!=null)x.textContent=String(text);if(cls)x.className=cls;return x};
function notice(s){let x=panel.querySelector('#incidentStatus');if(x)x.textContent=s}
async function load(){if(loading||!db()||!(manager()||tech()))return;loading=true;lastLoad=Date.now();try{
 const query=db().from('seller_visits').select('id,pdv,seller_id,started_at,ended_at,freezer_plate,issue_description,photo_path,review_status,reviewed_at,reviewed_by,status').eq('incident',true).eq('status','CERRADA').order('started_at',{ascending:false}).limit(150);
 const r=await query;if(r.error)throw r.error;rows=(r.data||[]).filter(x=>tech()?x.review_status==='AUTORIZADA':true);draw();
 }catch(e){notice('No se pudieron consultar las incidencias: '+e.message)}finally{loading=false}}
function draw(){panel.replaceChildren();const wrap=el('article',null,'wide-card incident-inbox');wrap.append(el('h2',tech()?'Visitas técnicas autorizadas':'Incidencias comerciales de PDV'));
 const pending=rows.filter(x=>x.review_status==='PENDIENTE').length,authorized=rows.filter(x=>x.review_status==='AUTORIZADA').length;
 const summary=el('p',tech()?`${authorized} solicitudes autorizadas para Servicio Técnico`:`${pending} pendientes · ${authorized} autorizadas`);wrap.append(summary);
 const controls=el('div',null,'incident-toolbar'),refresh=el('button','Actualizar');refresh.type='button';refresh.onclick=load;controls.append(refresh);wrap.append(controls);
 const status=el('p','',null);status.id='incidentStatus';status.setAttribute('role','status');wrap.append(status);
 const list=el('div',null,'incident-list');for(const row of rows){const card=el('article',null,'incident-item');const h=el('h3',`PDV ${row.pdv} · ${row.review_status}`);card.append(h);
 const info=el('p',`Chapa: ${row.freezer_plate||'Sin especificar'} · ${new Date(row.started_at).toLocaleString('es-AR')}`);card.append(info);
 card.append(el('p',row.issue_description||'Sin descripción'));
 if(row.photo_path){const photo=el('button','Ver fotografía');photo.type='button';photo.onclick=async()=>{const r=await db().storage.from('seller-visit-photos').createSignedUrl(row.photo_path,60);if(r.error)notice(r.error.message);else window.open(r.data.signedUrl,'_blank','noopener')};card.append(photo)}
 if(manager()&&row.review_status==='PENDIENTE'){for(const [label,value] of [['Autorizar visita técnica','AUTORIZADA'],['Rechazar solicitud','RECHAZADA']]){const btn=el('button',label);btn.type='button';btn.onclick=async()=>{if(!confirm(value==='AUTORIZADA'?'¿Autorizar la visita técnica?':'¿Rechazar la solicitud?'))return;btn.disabled=true;const r=await db().from('seller_visits').update({review_status:value,reviewed_by:rt().user.id,reviewed_at:new Date().toISOString()}).eq('id',row.id).eq('review_status','PENDIENTE').select().single();if(r.error){notice('Error: '+r.error.message);btn.disabled=false}else{await load();notice('Decisión registrada. '+(value==='AUTORIZADA'?'Servicio Técnico ya puede verla.':'Solicitud rechazada.'))}};card.append(btn)}}
 if(tech()&&row.review_status==='AUTORIZADA')card.append(el('p','Pendiente de coordinación. Esta autorización no crea automáticamente una orden técnica.'));
 list.append(card)}if(!rows.length)list.append(el('p','No hay incidencias disponibles para este perfil.'));wrap.append(list);panel.append(wrap);
 const badge=document.getElementById('incidentBadge');if(badge){const n=tech()?authorized:pending;badge.textContent=String(n);badge.hidden=n===0;}}
function setup(){const r=role();if(!r||!(manager()||tech()))return;const nav=document.querySelector('#sidebar nav');if(!nav)return;
 if(!document.getElementById('incidentNav')){const btn=el('button','🔔 Incidencias PDV');btn.id='incidentNav';btn.type='button';btn.dataset.v='incidencias';const badge=el('span','0');badge.id='incidentBadge';badge.hidden=true;btn.append(badge);nav.append(btn);btn.addEventListener('click',()=>{rt().open('incidencias');load()})}
 if(lastRole!==r){lastRole=r;load()}
 if(panel.classList.contains('on')&&Date.now()-lastLoad>25000)load();
}
setInterval(()=>{setup();if((manager()||tech())&&rt()?.user&&Date.now()-lastLoad>60000)load()},1800);
document.addEventListener('visibilitychange',()=>{if(!document.hidden&&(manager()||tech()))load()});
})();
