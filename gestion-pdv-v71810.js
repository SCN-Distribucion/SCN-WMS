(()=>{'use strict';
const rt=()=>window.WMS_RUNTIME,db=()=>window.scnSupabase;
const norm=x=>String(x??'').normalize('NFD').replace(/[\u0300-\u036f]/g,'').toLowerCase();
let mounted=false,clients=[];
async function setup(){if(mounted||rt()?.user?.role!=='VENDEDOR'||!db())return;
 const form=document.getElementById('v717PdvForm'),section=document.getElementById('gestion_pdv');if(!form||!section)return;
 mounted=true;const input=form.elements.pdv;const submit=form.querySelector('[type="submit"]');submit.disabled=true;
 const label=document.createElement('label');label.textContent='Buscar PDV de mi cartera';const search=document.createElement('input');search.type='search';search.placeholder='Código, razón social, dirección o localidad';search.autocomplete='off';const select=document.createElement('select');select.setAttribute('aria-label','Seleccionar PDV');const msg=document.createElement('p');msg.setAttribute('role','status');label.append(search,select,msg);input.closest('label').before(label);input.readOnly=true;
 const kind=form.elements.kind;[...kind.options].filter(o=>o.textContent.trim()==='ALTA DE CUENTA').forEach(o=>o.remove());
 function fill(){const q=norm(search.value.trim());const found=clients.filter(c=>norm([c.pdv,c.business_name,c.address,c.city].join(' ')).includes(q));select.replaceChildren(new Option('Seleccionar PDV',''));for(const c of found)select.add(new Option(`${c.pdv} · ${c.business_name} · ${c.address||'Sin domicilio'}`,String(c.pdv)));input.value='';msg.textContent=`${found.length} PDV encontrados de ${clients.length}`;}
 search.addEventListener('input',fill);select.addEventListener('change',()=>{input.value=select.value;const c=clients.find(x=>String(x.pdv)===select.value);msg.textContent=c?`${c.business_name} · ${c.address||'Sin domicilio'} · ${c.city||''}`:'Seleccioná un PDV';});
 form.addEventListener('submit',e=>{if(!clients.some(c=>String(c.pdv)===input.value)){e.preventDefault();e.stopImmediatePropagation();msg.textContent='Seleccioná un PDV de tu cartera.';}},true);
 try{const user=rt().user;const profile=await db().from('profiles').select('seller_code').eq('id',user.id).single();if(profile.error)throw profile.error;const code=profile.data?.seller_code;if(!code)throw Error('Falta asignar código de vendedor.');const res=await db().from('client_master').select('pdv,business_name,address,city').eq('seller_code',code).eq('active',true).order('business_name');if(res.error)throw res.error;clients=res.data||[];fill();submit.disabled=false;}catch(e){msg.textContent='No se pudo cargar la cartera: '+e.message;}
}
setInterval(setup,900);
})();