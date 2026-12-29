<!doctype html><html lang="es"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Reservá tu lavado</title>
<script src="https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2.45.4/dist/umd/supabase.js"></script>
<style>
:root{--az:#0a6cff;--bg:#f4f6f8;--card:#fff;--tx:#0d1014;--bd:#d5dae1}
*{box-sizing:border-box}html{scroll-behavior:smooth}body{margin:0;font:16px/1.5 system-ui,sans-serif;background:var(--bg);color:var(--tx)}
nav{position:sticky;top:0;background:#000;padding:12px 16px;display:flex;gap:14px;flex-wrap:wrap;z-index:2}nav a{color:#fff;text-decoration:none}nav b{margin-right:auto}
header{color:#fff;padding:90px 20px;background:linear-gradient(90deg,#000d,#0004),url(foto.jpg) center/cover,#1c222b}header h1{font-size:clamp(2rem,6vw,3.8rem);line-height:1.05;max-width:14ch}
main,.w{max-width:960px;margin:auto;padding:16px}.g{display:grid;gap:12px;grid-template-columns:repeat(auto-fit,minmax(220px,1fr))}
.c{background:var(--card);border:1px solid var(--bd);border-radius:14px;padding:16px;margin-bottom:12px}.c img{width:100%;height:140px;object-fit:cover}
button,.btn{font:inherit;background:var(--az);color:#fff;border:0;border-radius:8px;padding:10px 16px;cursor:pointer;text-decoration:none;display:inline-block;transition:.2s}
button:hover{filter:brightness(1.15)}button:disabled{background:#aab1bb;cursor:not-allowed;text-decoration:line-through}
input,select,textarea{font:inherit;padding:10px;border:1px solid var(--bd);border-radius:8px;width:100%}
.cal{display:grid;grid-template-columns:repeat(7,1fr);gap:4px;text-align:center}.cal button{padding:10px 0}.cal .cerrado{background:#3a4049}.cal .ocupado{background:#c0392b}.sel{outline:3px solid #000}
.row{display:flex;gap:8px;flex-wrap:wrap;align-items:center;margin:8px 0}.row>input,.row>select{width:auto;flex:1;min-width:110px}
.confirmado{border-left:8px solid #1a9e55}.pendiente{border-left:8px solid #f2c200}.en_proceso,.presente{border-left:8px solid var(--az)}.finalizado{border-left:8px solid #888}.cancelado,.ausente{border-left:8px solid #d33}
.bar{background:var(--az);height:10px;border-radius:5px}
</style></head><body>
<nav><b id="marca">💧 Lavadero</b><a href="#servicios">Servicio</a><a href="#reservar">Reservar turno</a><a href="#info">Contacto</a><a href="#admin">Admin</a></nav>
<div id="publico"><header><div class="w"><h1>Lavamos tu auto en tu casa</h1><p>Elegí día y horario, decinos la dirección y vamos.</p><a class="btn" href="#reservar">RESERVAR TURNO</a></div></header>
<main><h2 id="servicios">Nuestro servicio</h2><div id="lista" class="g"></div>
<h2 id="reservar">Reservar turno</h2><p>1. Día · 2. Horario · 3. Tus datos y dirección · 4. Confirmar</p><div id="flujo" class="c"></div>
<div class="c"><h3>Cancelar mi turno</h3><div class="row"><input id="ccod" placeholder="N° de reserva"><input id="ctel" placeholder="Teléfono usado"><button onclick="anular()">Cancelar turno</button></div></div>
<div id="info" class="c"></div></main></div>
<main id="admin" hidden></main>
<script>
// COMPLETAR con los datos de tu proyecto (Settings > API). Usar la clave pública "anon".
const db=supabase.createClient('https://TU-PROYECTO.supabase.co','TU_CLAVE_ANON');
const $=i=>document.getElementById(i),esc=v=>String(v??'').replace(/[&<>"']/g,c=>'&#'+c.charCodeAt(0)+';'),
iso=d=>d.toLocaleDateString('en-CA'),hm=t=>t.slice(0,5),plata=n=>'$'+Number(n).toLocaleString('es-AR');
async function q(p){const{data,error}=await p;if(error){alert(error.message);throw error}return data}
let C,S=[],R={},mesVer=new Date(new Date().setDate(1)),turnos=[];
const serv=id=>S.find(s=>s.id==id);
async function iniciar(){
 C=await q(db.from('config').select().single());S=await q(db.from('servicios').select().order('id'));
 $('marca').textContent='💧 '+C.nombre;
 $('lista').innerHTML=S.filter(s=>s.activo).map(s=>`<div class="c">${s.imagen?`<img src="${esc(s.imagen)}" alt="">`:'🚗'}<h3>${esc(s.nombre)}</h3><p>${esc(s.descripcion)}</p><p>${s.duracion} min, <b>${plata(s.precio)}</b></p><button onclick="elegir(${s.id})">Reservar</button></div>`).join('');
 $('info').innerHTML=`<h3>Horarios y contacto</h3><p>Días: ${C.dias.map(d=>['Dom','Lun','Mar','Mié','Jue','Vie','Sáb'][d]).join(', ')}, de ${hm(C.apertura)} a ${hm(C.cierre)}</p><p>📞 ${esc(C.telefono)}</p>`;
 paso();ruta();
}
function elegir(id){R={servicio_id:id};$('flujo').innerHTML='';paso();location.hash='reservar'}
async function paso(){
 const f=$('flujo');if($('datos'))return;
 R.servicio_id??=S.find(s=>s.activo)?.id;let h='';
 if(R.servicio_id){
  const pedido=JSON.stringify([R,iso(mesVer)]);
  const dias=await q(db.rpc('mes',{desde:iso(mesVer),s:R.servicio_id}));
  const horas=R.fecha?await q(db.rpc('disponibles',{f:R.fecha,s:R.servicio_id})):[];
  if(pedido!==JSON.stringify([R,iso(mesVer)])||$('datos'))return;
  h+=`<div class="row"><button onclick="mover(-1)" aria-label="Mes anterior">‹</button><b>${mesVer.toLocaleDateString('es-AR',{month:'long',year:'numeric'})}</b><button onclick="mover(1)" aria-label="Mes siguiente">›</button></div>
  <div class="cal">${[...'DLMMJVS'].map(x=>`<b>${x}</b>`).join('')}${'<i></i>'.repeat(mesVer.getDay())}${dias.map(d=>{const no=d.fecha<iso(new Date());return`<button class="${no?'':d.estado} ${d.fecha==R.fecha?'sel':''}" ${no||d.estado!='libre'?'disabled':''} onclick="R.fecha='${d.fecha}';R.inicio=null;paso()">${+d.fecha.slice(8)}</button>`}).join('')}</div>
  <p>Azul: disponible. Rojo: completo. Gris oscuro: cerrado.</p>
  <div class="row">${horas.map(x=>`<button class="${x.hora==R.inicio?'sel':''}" ${x.libre?'':'disabled'} onclick="R.inicio='${x.hora}';formulario()">${hm(x.hora)}</button>`).join('')}</div>`;
 }
 f.innerHTML=h;
}
function mover(n){mesVer.setMonth(mesVer.getMonth()+n);paso()}
const campos={nombre:'Nombre y apellido',telefono:'Teléfono',direccion:'Dirección del lavado (calle y número)'};
function formulario(){
 $('flujo').innerHTML=`<form id="datos" onsubmit="resumen(event)"><h3>${R.fecha} a las ${hm(R.inicio)}</h3>${Object.entries(campos).map(([k,t])=>`<p><input name="${k}" type="text" placeholder="${t}" value="${esc(R[k])}" required maxlength="150"></p>`).join('')}<button>Revisar reserva</button> <button type="button" onclick="volver()">Volver</button></form>`;
}
function volver(){$('flujo').innerHTML='';paso()}
function texto(){const s=serv(R.servicio_id);return`${C.nombre}\n${R.codigo?'Reserva N° '+R.codigo+'\n':''}Cliente: ${R.nombre}\nDirección: ${R.direccion}\nServicio: ${s.nombre}\nFecha: ${R.fecha} ${hm(R.inicio)}\nPrecio: ${plata(s.precio)}`}
function resumen(e){e.preventDefault();Object.assign(R,Object.fromEntries(new FormData(e.target)));
 $('flujo').innerHTML=`<h3>Revisá tu turno</h3><p style="white-space:pre-line">${esc(texto())}</p><button onclick="confirmar(this)">CONFIRMAR RESERVA</button> <button onclick="formulario()">Editar datos</button>`}
async function confirmar(b){b.disabled=true;
 try{R.codigo=await q(db.rpc('reservar',{p:R}))}catch{R.inicio=null;volver();return}
 const t=texto();
 $('flujo').innerHTML=`<h3>✅ Reserva registrada</h3><p style="white-space:pre-line">${esc(t)}</p><div class="row"><button id="cop">Copiar datos</button><a class="btn" target="_blank" href="https://wa.me/${C.whatsapp.replace(/\D/g,'')}?text=${encodeURIComponent(t)}">Enviar por WhatsApp</a><a class="btn" download="reserva-${R.codigo}.txt" href="data:text/plain;charset=utf-8,${encodeURIComponent(t)}">Descargar comprobante</a><button onclick="R={};volver()">Nueva reserva</button></div>`;
 $('cop').onclick=()=>navigator.clipboard.writeText(t).then(()=>$('cop').textContent='Copiado');
}
async function anular(){const ok=await q(db.rpc('cancelar',{cod:$('ccod').value,tel:$('ctel').value}));alert(ok?'Turno cancelado':'No encontramos un turno activo con esos datos');paso()}
/* Administración */
async function ruta(){const a=location.hash=='#admin';$('admin').hidden=!a;$('publico').hidden=a;if(!a){paso();return}
 const{data}=await db.auth.getSession();
 if(!data.session){$('admin').innerHTML=`<div class="c"><h2>Ingreso</h2><p><input id="um" type="email" placeholder="Correo"></p><p><input id="up" type="password" placeholder="Contraseña"></p><button onclick="entrar()">Ingresar</button></div>`;return}
 panel()}
async function entrar(){await q(db.auth.signInWithPassword({email:$('um').value,password:$('up').value}));ruta()}
async function salir(){await db.auth.signOut();ruta()}
const inp=(id,v,t='text')=>`<input id="${id}" type="${t}" value="${esc(v)}" aria-label="${id}" placeholder="${id.replace(/\d|_/g,'')}">`;
async function panel(){
 if(!await q(db.rpc('es_admin'))){alert('Sin permiso');return salir()}
 S=await q(db.from('servicios').select().order('id'));const B=await q(db.from('bloqueos').select().order('fecha'));
 $('admin').innerHTML=`<div class="row"><h2>Panel</h2><a class="btn" href="#reservar">Crear turno manual</a><button onclick="salir()">Salir</button></div><div id="stats" class="g"></div>
 <div class="row"><select id="per" onchange="ver()"><option value="hoy">Hoy</option><option value="semana">Semana</option><option value="mes" selected>Mes</option><option value="">Todos</option></select><input type="date" id="dia" onchange="ver()"><select id="est" onchange="ver()"><option value="">Todos los estados</option>${estados('')}</select><input id="bus" placeholder="Nombre o teléfono" oninput="ver()"></div><div id="turnos"></div>
 <details class="c"><summary>Servicio y precio</summary>${S.map(s=>`<div class="row">${inp('nombre'+s.id,s.nombre)}${inp('descripcion'+s.id,s.descripcion)}${inp('imagen'+s.id,s.imagen)}${inp('duracion'+s.id,s.duracion,'number')}${inp('precio'+s.id,s.precio,'number')}<label><input type="checkbox" id="activo${s.id}" style="width:auto" ${s.activo?'checked':''}>visible</label><button onclick="gServ(${s.id})">${s.id?'Guardar':'Agregar'}</button></div>`).join('')}</details>
 <details class="c"><summary>Configuración</summary><p>Días: 0=domingo … 6=sábado. Listas separadas por comas.</p>${Object.keys(C).filter(k=>k!='id').map(k=>`<label>${k}${inp('cf_'+k,C[k])}</label>`).join('')}<button onclick="gConf()">Guardar configuración</button></details>
 <details class="c"><summary>Feriados y bloqueos</summary><div class="row">${inp('bf','','date')}${inp('bd','00:00','time')}${inp('bh','23:59','time')}${inp('motivo','')}<button onclick="bloquear()">Bloquear</button></div>${B.map(b=>`<div class="row">${b.fecha} ${hm(b.desde)}–${hm(b.hasta)} ${esc(b.motivo)}<button onclick="borrar(${b.id})">Quitar</button></div>`).join('')}</details>`;
 cargar()}
const estados=v=>['pendiente','confirmado','presente','en_proceso','finalizado','cancelado','ausente'].map(e=>`<option ${e==v?'selected':''}>${e}</option>`).join('');
async function cargar(){turnos=[];for(let i=0;;i+=1000){const x=await q(db.from('reservas').select().order('fecha').order('inicio').order('id').range(i,i+999));turnos.push(...x);if(x.length<1000)break}ver()}
function ver(){
 const n=new Date(),hoy=iso(n),l=new Date(n);l.setDate(n.getDate()-(n.getDay()+6)%7);const d=new Date(l);d.setDate(l.getDate()+6);
 const en=(t,p)=>!p||(p=='hoy'?t.fecha==hoy:p=='semana'?t.fecha>=iso(l)&&t.fecha<=iso(d):t.fecha.slice(0,7)==hoy.slice(0,7));
 const b=$('bus').value.toLowerCase(),lista=turnos.filter(t=>($('dia').value?t.fecha==$('dia').value:en(t,$('per').value))&&(!$('est').value||t.estado==$('est').value)&&(t.nombre+' '+t.telefono).toLowerCase().includes(b));
 $('turnos').innerHTML=lista.map(t=>`<div class="c ${t.estado}"><b>${t.fecha} ${hm(t.inicio)}</b> ${esc(t.nombre)}, ${esc(t.telefono)}<br>📍 <a target="_blank" href="https://maps.google.com/?q=${encodeURIComponent(t.direccion)}">${esc(t.direccion)}</a><div class="row"><select onchange="cambiar('${t.id}',{estado:this.value})">${estados(t.estado)}</select><input type="date" id="f${t.id}" value="${t.fecha}"><input type="time" id="h${t.id}" value="${hm(t.inicio)}"><button onclick="cambiar('${t.id}',{fecha:$('f${t.id}').value,inicio:$('h${t.id}').value})">Reprogramar</button></div></div>`).join('')||'<p>No hay turnos con esos filtros.</p>';
 const num=f=>turnos.filter(f).length,act=t=>!['cancelado','ausente'].includes(t.estado),
 ing=turnos.filter(t=>en(t,'mes')&&act(t)).reduce((a,t)=>a+Number(t.precio),0),max=Math.max(1,...S.map(s=>num(t=>t.servicio_id==s.id&&act(t))));
 $('stats').innerHTML=[['Hoy',num(t=>en(t,'hoy')&&act(t))],['Semana',num(t=>en(t,'semana')&&act(t))],['Mes',num(t=>en(t,'mes')&&act(t))],['Pendientes',num(t=>t.estado=='pendiente')],['Completados',num(t=>t.estado=='finalizado')],['Cancelados',num(t=>t.estado=='cancelado')],['Ingresos estimados del mes',plata(ing)]].map(([a,v])=>`<div class="c">${a}<h2>${v}</h2></div>`).join('')+`<div class="c">Más solicitados${S.map(s=>{const c=num(t=>t.servicio_id==s.id&&act(t));return`<div>${esc(s.nombre)}: ${c}<div class="bar" style="width:${c/max*100}%"></div></div>`}).join('')}</div>`;
}
async function cambiar(id,v){try{await q(db.from('reservas').update(v).eq('id',id))}finally{cargar()}}
async function gServ(id){const o={};['nombre','descripcion','imagen','duracion','precio'].forEach(k=>o[k]=$(k+id).value);o.activo=$('activo'+id).checked;
 if(!o.nombre||!o.duracion||o.precio==='')return alert('Completá nombre, duración y precio');
 await q(id?db.from('servicios').update(o).eq('id',id):db.from('servicios').insert(o));panel()}
async function gConf(){const o={};for(const k in C)if(k!='id'){const v=$('cf_'+k).value;o[k]=k=='dias'||k=='horarios'?v.split(',').map(x=>x.trim()).filter(Boolean):v}
 await q(db.from('config').update(o).eq('id',1));C=await q(db.from('config').select().single());alert('Guardado')}
async function bloquear(){await q(db.from('bloqueos').insert({fecha:$('bf').value,desde:$('bd').value,hasta:$('bh').value,motivo:$('motivo').value}));panel()}
async function borrar(id){await q(db.from('bloqueos').delete().eq('id',id));panel()}
onhashchange=ruta;
setInterval(()=>{if(!C)return;if($('admin').hidden){if($('flujo').querySelector('.cal')&&document.activeElement.tagName!='SELECT')paso()}else if($('turnos')&&!$('turnos').contains(document.activeElement))cargar()},15000);
iniciar();
</script></body></html>
