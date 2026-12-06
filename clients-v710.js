(()=>{'use strict';
const $=s=>document.querySelector(s),E=v=>String(v??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c])),N=v=>String(v??'').normalize('NFD').replace(/[\u0300-\u036f]/g,'').toLowerCase().trim();
let clients=[...(window.SCN_CLIENTS_MASTER||[])],page=1,query='';const size=40;
window.SCN_CLIENTS={all:()=>clients,byPdv:pdv=>clients.find(x=>String(x.pdv)===String(pdv).trim()),agreementText:c=>`${Math.round(Number(c?.acuerdo||0)*10000)/100}%`};
function mergeRuntime(){const rt=window.WMS_RUNTIME;if(!rt?.state)return;rt.state.clients=clients.map(c=>({pdv:c.pdv,razon:c.razon,direccion:c.direccion,vendedor:c.vendedor,cuit:c.cuit,grupo:c.grupo,canal:c.canal,localidad:c.localidad,email:c.email,piePagina:c.piePagina,acuerdo:c.acuerdo}));rt.save()}
function ensure(){const base=$('#base');if(!base||$('#clientBaseV710'))return;const sec=document.createElement('section');sec.id='clientBaseV710';sec.hidden=true;sec.innerHTML=`<article class="wide-card"><div class="section-head"><div><h2>Base de Clientes</h2><p>PDV, cartera, datos comerciales y acuerdo comercial utilizado en Reclamos.</p></div><span class="status-pill" id="clientCountV710"></span></div><div class="tools"><input id="clientSearchV710" placeholder="Buscar PDV, razón social, CUIT, vendedor o grupo"><button id="clientImportV710" type="button">Importar Excel</button><input id="clientFileV710" type="file" accept=".xlsx,.xls" hidden><button id="clientSyncV710" type="button">Sincronizar Supabase</button></div><div class="table"><table><thead><tr><th>PDV</th><th>Razón social</th><th>CUIT</th><th>Grupo</th><th>Canal</th><th>Dirección</th><th>Localidad</th><th>Vendedor</th><th>Email</th><th>Acuerdo comercial</th></tr></thead><tbody id="clientRowsV710"></tbody></table></div><div id="clientPagesV710" class="pages-v710"></div></article>`;base.appendChild(sec);$('#clientSearchV710').oninput=e=>{query=N(e.target.value);page=1;render()};$('#clientImportV710').onclick=()=>$('#clientFileV710').click();$('#clientFileV710').onchange=importExcel;$('#clientSyncV710').onclick=sync;render();mergeRuntime()}
function filtered(){if(!query)return clients;return clients.filter(c=>[c.pdv,c.razon,c.cuit,c.grupo,c.canal,c.direccion,c.vendedor,c.localidad,c.email].some(v=>N(v).includes(query)))}
function render(){const body=$('#clientRowsV710');if(!body)return;const arr=filtered(),pages=Math.max(1,Math.ceil(arr.length/size));page=Math.min(page,pages);body.innerHTML=arr.slice((page-1)*size,page*size).map(c=>`<tr><td data-label="PDV"><b>${E(c.pdv)}</b></td><td data-label="Razón social">${E(c.razon)}</td><td data-label="CUIT">${E(c.cuit||'-')}</td><td data-label="Grupo">${E(c.grupo||'-')}</td><td data-label="Canal">${E(c.canal||'-')}</td><td data-label="Dirección">${E(c.direccion||'-')}</td><td data-label="Localidad">${E(c.localidad||'-')}</td><td data-label="Vendedor">${E(c.vendedor||'-')}</td><td data-label="Email">${E(c.email||'-')}</td><td data-label="Acuerdo"><b>${Math.round(Number(c.acuerdo||0)*10000)/100}%</b></td></tr>`).join('');$('#clientCountV710').textContent=`${arr.length} clientes`;$('#clientPagesV710').innerHTML=`<button type="button" ${page<=1?'disabled':''} data-cp="-1">Anterior</button><span>Página ${page} de ${pages}</span><button type="button" ${page>=pages?'disabled':''} data-cp="1">Siguiente</button>`;$('#clientPagesV710').onclick=e=>{const b=e.target.closest('[data-cp]');if(b){page+=Number(b.dataset.cp);render()}}}
function mapRow(r){const o={};Object.keys(r).forEach(k=>o[N(k).replace(/\s/g,'')]=r[k]);const val=k=>o[k]??'';const pdv=String(val('pdv')).replace(/\.0$/,'').trim();if(!pdv)return null;let agreement=Number(val('piedepagina')||val('acuerdocomercial')||0);if(agreement>1)agreement/=100;return {cuit:String(val('cuit')).trim(),grupo:String(val('grupoempresarial')).trim(),canal:String(val('canaldistribucion')).trim(),pdv,razon:String(val('razonsocial')).trim(),direccion:String(val('domicilio')).trim(),vendedor:String(val('vendedor')).trim(),localidad:String(val('localidad')).trim(),email:String(val('email')).trim(),acuerdo:agreement,piePagina:agreement}}
async function importExcel(e){const file=e.target.files?.[0];if(!file)return;try{const wb=XLSX.read(await file.arrayBuffer(),{type:'array'}),rows=XLSX.utils.sheet_to_json(wb.Sheets[wb.SheetNames[0]],{defval:''}),mapped=rows.map(mapRow).filter(Boolean);if(!mapped.length)throw new Error('No se encontraron clientes válidos.');const by=new Map(clients.map(x=>[String(x.pdv),x]));mapped.forEach(x=>by.set(String(x.pdv),x));clients=[...by.values()].sort((a,b)=>Number(a.pdv)-Number(b.pdv));window.SCN_CLIENTS_MASTER=clients;mergeRuntime();page=1;query='';$('#clientSearchV710').value='';render();alert(`${mapped.length} clientes importados o actualizados.`)}catch(err){alert('No se pudo importar: '+err.message)}finally{e.target.value=''}}
async function sync(){
 const btn=$('#clientSyncV710'),u=window.WMS_RUNTIME?.user;
 if(u?.role!=='ADMIN'&&u?.role!=='LOGISTICA'){alert('Solo ADMIN o LOGISTICA pueden sincronizar clientes.');return;}
 if(!window.scnSupabase){alert('No hay conexion con Supabase.');return;}
 if(!clients.length){alert('No hay clientes para sincronizar.');return;}
 const ids=clients.map(c=>String(c.pdv||'').trim());
 if(ids.some(x=>!x)||new Set(ids).size!==ids.length){alert('Hay PDV vacios o duplicados. No se sincronizo nada.');return;}
 const missing=clients.filter(c=>!String(c.razon||'').trim());
 if(missing.length){alert('Hay clientes sin razon social. No se sincronizo nada.');return;}
 const withoutCode=clients.filter(c=>!(/\[([0-9]+)\]/.test(String(c.vendedor||''))));
 if(!confirm(`Se enviaran ${clients.length} PDV a client_master. ${withoutCode.length} no tienen codigo de vendedor y quedaran sin cartera asignada. La sincronizacion actualiza registros existentes por PDV, sin borrar otros. ¿Continuar?`))return;
 btn.disabled=true;let sent=0;
 try{
  for(let i=0;i<clients.length;i+=100){
   const chunk=clients.slice(i,i+100).map(c=>({pdv:String(c.pdv).trim(),cuit:c.cuit||null,business_group:c.grupo||null,distribution_channel:c.canal||null,business_name:c.razon,address:c.direccion||null,seller:c.vendedor||null,seller_code:(String(c.vendedor||'').match(/\[([0-9]+)\]/)||[])[1]||null,city:c.localidad||null,email:c.email||null,commercial_agreement:Number(c.acuerdo||0),active:true,updated_at:new Date().toISOString()}));
   btn.textContent=`Sincronizando ${sent}/${clients.length}`;
   const {error}=await window.scnSupabase.from('client_master').upsert(chunk,{onConflict:'pdv'});
   if(error)throw error;sent+=chunk.length;
  }
  const {count,error}=await window.scnSupabase.from('client_master').select('pdv',{count:'exact',head:true});
  if(error)throw error;
  alert(`Sincronizacion completada: ${sent} PDV enviados. Total visible en Supabase: ${count}. Sin codigo comercial en origen: ${withoutCode.length}.`);
 }catch(err){alert(`Sincronizacion interrumpida despues de ${sent} PDV. Los lotes anteriores pueden haberse guardado. Detalle: ${err.message}`)}
 finally{btn.disabled=false;btn.textContent='Sincronizar Supabase'}
}
window.scnOpenClientBaseV710=()=>{ensure();document.querySelectorAll('#base>:not(#clientBaseV710)').forEach(x=>x.hidden=true);$('#clientBaseV710').hidden=false;render()};
window.scnOpenFreezerBaseV710=()=>{ensure();$('#clientBaseV710').hidden=true;document.querySelectorAll('#base>:not(#clientBaseV710)').forEach(x=>x.hidden=false)};
let tries=0,t=setInterval(()=>{tries++;if(window.WMS_RUNTIME?.currentUser){ensure();clearInterval(t)}if(tries>120)clearInterval(t)},250);
})();
