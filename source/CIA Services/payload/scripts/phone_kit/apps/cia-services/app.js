(() => {
'use strict';
const data=window.CIA_SERVICES||{items:[]};
document.documentElement.lang='en';
const root=document.getElementById('shop'),phone=window.phone;
const vehicles=data.items.filter(v=>v.pilot);
const sortOrder=['rhino','apc','lazer','buzzard','shamal','nimbus','dodo'];
vehicles.sort((a,b)=>sortOrder.indexOf(a.id)-sortOrder.indexOf(b.id));
const kinds={ground:'Ground',plane:'Plane',jet:'Jet',heli:'Helicopter'};
const shortNames={rhino:'Rhino Tank',lazer:'P-996 LAZER',apc:'APC',buzzard:'Buzzard',shamal:'Shamal',nimbus:'Nimbus',dodo:'Dodo'};
const names={active:'Ready for collection',paying:'Confirming payment…',paid:'Payment confirmed',assigned:'Awaiting collection',relocating:'Changing pickup…',loading:'Preparing vehicle…',pending:'Delivering vehicle…',failed:'Delivery needs attention',uncertain:'Review required'};
const fmt=n=>Number.isFinite(n)?'€'+new Intl.NumberFormat('en-US',{maximumFractionDigits:0}).format(n):'—';
const el=(tag,txt,cls)=>{const n=document.createElement(tag);if(txt!==undefined)n.textContent=txt;if(cls)n.className=cls;return n};
const img=(src,cls)=>{const n=el('img',undefined,cls);n.src=src;n.alt='';return n};
let cooldownEnd=0;
const left=()=>Math.max(0,Math.ceil((cooldownEnd-Date.now())/1000));
const timeText=n=>String(Math.floor(n/60)).padStart(2,'0')+':'+String(n%60).padStart(2,'0');
const clockPending=()=>left()===0&&Number(status?.cooldown)>0;
let locationHint=null;
// Opening screen. The rental status loads behind it, so it adds no other wait.
let splash=document.getElementById('splash');
const endSplash=()=>{const n=splash;if(!n)return;splash=null;n.className='leaving';setTimeout(()=>n.remove(),200)};
if(splash)setTimeout(endSplash,1500);
// A still picture of this screen was up while the page loaded: count that time too.
function shortenSplash(seconds){if(splash&&seconds>0)setTimeout(endSplash,Math.max(400,1500-seconds*1000))}
let nav={page:'home'},status=null,bank=null,busy=false,error='',currentKey='',pendingEvent=null,rev=-1,raw=false,orderSig='',orderBody=null,payTimer=0,requestUncertain=false;
const explicitRaw=phone&&typeof phone.on==='function'&&(('raw' in phone)||/^0\.(?:[3-9]|[1-9]\d)\.|^[1-9]\d*\./.test(String(phone.version||'')));
if(explicitRaw){try{phone.raw=true;raw=phone.raw===true}catch(_){}}
function trace(s){try{if(phone&&phone.log)phone.log('[CIA 1.0.0] '+s)}catch(_){}}
function button(key,label,fn,cls='action'){
 const n=el('button',label,cls);n.type='button';n.dataset.key=key;
 n.onclick=()=>{if(splash||busy||n.disabled)return;currentKey=key;fn()};
 if(raw)n.tabIndex=-1;
 return n
}
// The backend owns the cooldown. Do not send a rent request while it is active.
function rentalControlLabel(old,n){return 'Rent in '+timeText(n)}
function orderBlocked(){return !status||requestUncertain||status.locked||status.canOrder===false}
function refreshRentalControls(){
 const n=left(),old=status?.order,blocked=orderBlocked();
 for(const b of root.querySelectorAll('.vehicle-card')){
  const label=b.querySelector('.card-action');
  if(label){
   const value=!status||clockPending()?'Checking…':n>0?rentalControlLabel(old,n):blocked?'Unavailable':'Rent';
   if(label.textContent!==value)label.textContent=value;
  }
  // Vehicle rows open details only; keep browsing possible during the cooldown.
  // The actual order button on the detail page stays disabled.
  b.classList.toggle('cooling',n>0);
 }
 const pay=root.querySelector('.rent-submit');
 if(pay&&!busy){
  const v=vehicles.find(x=>x.id===nav.id);
  if(v){
   const value=n>0?rentalControlLabel(old,n):clockPending()?'Checking availability…':'Rent for '+fmt(v.price);
   if(pay.textContent!==value)pay.textContent=value;
   const disabled=!!(blocked||n>0||clockPending()||(Number.isFinite(bank)&&bank<v.price));
   if(pay.disabled!==disabled){pay.disabled=disabled;if(raw)select(currentKey)}
   pay.classList.toggle('cooling',n>0);
  }
 }
 const timer=root.querySelector('.cooldown-count');
 if(timer){timer.textContent=n>0?'Next rental in '+timeText(n):'';timer.hidden=n===0}
}
function title(txt,sub){const b=el('section',undefined,'heading');b.append(el('h1',txt));if(sub)b.append(el('p',sub));return b}
function header(){
 const h=el('header');h.append(img('icon.png','seal'));
 const name=el('div',undefined,'brand');name.append(el('strong','CIA Services'));
 const cash=el('div',undefined,'bank');cash.append(el('small','Balance'),el('strong',fmt(bank),'balance'));h.append(name,cash);return h
}
function balance(){const n=root.querySelector('.balance');if(n&&n.textContent!==fmt(bank))n.textContent=fmt(bank)}
function photo(v,cls){
 const wrap=el('div',undefined,'photo '+(cls||'')),src=v.photo||'photos/pilot_'+v.image_slot+'.jpg',im=img(src);
 im.addEventListener('error',()=>{if(v.photo&&v.image_slot!==undefined&&!im.src.endsWith('pilot_'+v.image_slot+'.jpg'))im.src='photos/pilot_'+v.image_slot+'.jpg'});
 wrap.append(im);return wrap
}
function block(label,val){const b=el('div',undefined,'stat');b.append(el('span',label),el('strong',val));return b}
function setPage(n,allowBack=false){if(busy&&!allowBack)return;nav=n;currentKey='';error='';renderPage()}
function back(){
 if(busy)return true;
 if(nav.page==='confirm')setPage({page:'home'},true);
 else if(nav.page==='end-confirm')setPage({page:'order'},true);
 else if(nav.page!=='home')setPage({page:'home'},true);
 else return false;
 return true
}
function buttons(){return [...root.querySelectorAll('button[data-key]')].filter(n=>!n.disabled&&!n.hidden)}
function selected(){
 const bs=buttons();return bs.find(n=>n.dataset.key===currentKey)||bs[0]
}
function select(key,scroll=false){
 const n=buttons().find(x=>x.dataset.key===key)||buttons()[0];if(!n)return;
 currentKey=n.dataset.key;
 if(raw){for(const x of root.querySelectorAll('button[data-key]'))x.classList.toggle('lm-focus',x===n);if(scroll)n.scrollIntoView({block:'nearest',inline:'nearest'})}
}
function move(dir){
 const n=selected();if(!n)return;const bs=buttons(),r=n.getBoundingClientRect(),x=r.left+r.width/2,y=r.top+r.height/2;
 if(nav.page==='home'){
  const i=bs.indexOf(n),step=(dir==='up'||dir==='left')?-1:1;
  if(bs[i+step])select(bs[i+step].dataset.key,true);
  return
 }
 let best=null,score=Infinity;
 for(const other of bs){if(other===n)continue;const q=other.getBoundingClientRect(),dx=q.left+q.width/2-x,dy=q.top+q.height/2-y;
 const axis=dir==='up'?-dy:dir==='down'?dy:dir==='left'?-dx:dx,perp=(dir==='up'||dir==='down')?Math.abs(dx):Math.abs(dy);
 if(axis<3)continue;const s=axis+perp*2.7;if(s<score){score=s;best=other}}
 if(best)select(best.dataset.key,true)
}
function initializeSelection(preferred){
 const n=buttons().find(b=>b.dataset.key===preferred)||buttons()[0];if(!n)return;
 if(raw)select(n.dataset.key);else{n.autofocus=true; /* Phone Kit owns focus; never call focus() on status refresh. */}
}
function footer(){
 const f=el('footer');
 if(nav.page!=='home')f.append(el('span','B / Ctrl  ·  Back'));
 else f.hidden=true;
 return f
}
function orderLabel(){
 return status&&status.order?status.order.name+' · '+(status.order.onboard?'In use':(names[status.order.phase]||status.order.phase)):(left()>0?'Next rental in '+timeText(left()):'No active rental')
}
function renderPage(){
 root.replaceChildren(header());orderBody=null;orderSig='';
 const body=el('section',undefined,'screen '+nav.page);
 if(nav.page==='home'){
  
  const order=button('orders',undefined,()=>openOrders(),'order-entry');
  const details=el('div');details.append(el('strong','My rental'),el('small',orderLabel(),'home-order'));order.append(details,el('span','›','chevron'));
  // No category/detail screen; every vehicle is selectable directly.
  const grid=el('div',undefined,'vehicle-grid');
  for(const v of vehicles){
   const b=button('vehicle-'+v.id,undefined,()=>setPage({page:'confirm',id:v.id}),'vehicle-card');b.dataset.item=v.id;
   const info=el('div',undefined,'vehicle-meta');
   const price=el('div',undefined,'card-price');price.append(el('strong',fmt(v.price)),el('span',undefined,'card-action'));
   const label=el('div',undefined,'model');label.append(el('strong',shortNames[v.id]||v.name),el('small',({apc:'Armored carrier',lazer:'Fighter jet',rhino:'Heavy armor',shamal:'Private jet',nimbus:'Private jet',dodo:'Seaplane',buzzard:'Helicopter'})[v.id]));info.append(label,price);b.append(photo(v),info);grid.append(b)
  }
  body.append(order,grid);
  if(!status?.order&&vehicles.length){currentKey='vehicle-'+vehicles[0].id}
 }else if(nav.page==='confirm'){
  const v=vehicles.find(x=>x.id===nav.id);
  if(!v){nav={page:'home'};renderPage();return}
  const old=status?.order;
  body.append(title('Confirm rental'));
  if(error)body.append(el('p',error,'request-error'));
  body.append(photo(v,'hero'));
  const card=el('div',undefined,'confirmation-card');
  card.append(el('h2',v.name),el('span',kinds[v.kind],'kind-label'));
  const total=el('div',undefined,'total');total.append(el('span','Rental fee'),el('strong',fmt(v.price)));card.append(total);
  body.append(card);
  body.append(el('p','Valid for this game session only.','instruction'));
  if(old)body.append(el('p',old.phase==='active'?'Your current vehicle stays in the world. Only the new rental will be tracked.':'The previous booking will end when the new payment is confirmed. No refund.','replace-note'));
  const actions=el('div',undefined,'confirm-actions');
  if(requestUncertain||!status||(clockPending()&&error)){
   actions.append(button('check','Check rental status',()=>rpc('status')));
  }else if(status.locked||status.canOrder===false){
   actions.append(el('p',status.locked?'Rental requires review.':'Another rental operation is in progress.','instruction'),button('orders','View current rental',openOrders));
  }else{
   const n=left();
   const pay=button('pay',n>0?rentalControlLabel(old,n):'Rent for '+fmt(v.price),()=>rent(v),'action rent-submit');
   pay.disabled=n>0||clockPending()||(Number.isFinite(bank)&&bank<v.price);
   if(!n&&Number.isFinite(bank)&&bank<v.price)actions.append(el('p','Insufficient balance','error'));
   actions.append(pay);
  }
  actions.append(button('cancel-order','Cancel',()=>setPage({page:'home'}),'secondary'));
  body.append(actions);
 }else if(nav.page==='order'||nav.page==='end-confirm'){
  body.append(title(nav.page==='end-confirm'?'End rental':'My rental'));
  orderBody=el('div',undefined,'order-body');body.append(orderBody);
 }
 root.append(body,footer());
 refreshRentalControls();
 if(orderBody)renderOrder(true);
 else initializeSelection(currentKey);
}
function updateHome(){
 const n=root.querySelector('.home-order');const label=orderLabel();if(n&&n.textContent!==label)n.textContent=label
}
function renderOrder(force=false){
 if(!orderBody)return;
 const o=status&&status.order,signature=JSON.stringify([nav.page,status,error,locationHint]);
 if(!force&&orderSig===signature)return;orderSig=signature;
 const previous=raw?currentKey:(document.activeElement&&document.activeElement.dataset&&document.activeElement.dataset.key)||'';
 orderBody.replaceChildren();orderBody.className='order-body';
 if((error||o?.operationError)&&o)orderBody.append(el('p',error||o.operationError,'request-error'));
 if(nav.page==='end-confirm'){
  orderBody.append(el('p',o?.phase==='active'?'The vehicle will remain in the world. CIA Services will stop tracking it. No refund.':'The reservation will end. No refund.','message'),
  button('confirm-end','Confirm end rental',async()=>{const token=nav.token;nav={page:'order'};currentKey='';renderPage();await rpc('endrental','CONFIRM_END_RC16',token)}),
  button('cancel-end','Cancel',()=>setPage({page:'order'}),'secondary'));
 }else if(!o){
  orderBody.className='order-body empty-state';
  const empty=el('div',undefined,'empty');
  empty.append(img('icon.png','empty-icon'),el('h2','No active rental'));
  const detail=error||status?.message;
  if(detail)empty.append(el('p',detail,'message'));
  orderBody.append(empty);
 }else{
  const v=vehicles.find(x=>x.id===o.id);
  if(v)orderBody.append(photo(v,'rental-photo'));
  const card=el('div',undefined,'order-card'),top=el('div',undefined,'order-title');
  const txt=el('div');txt.append(el('h2',o.name),el('span',o.phase==='active'&&o.onboard?'In use':(names[o.phase]||o.phase),'state'));top.append(txt);card.append(top);
  const metrics=el('div',undefined,'metrics');
  if(o.paid)metrics.append(block('Paid',fmt(o.price)));
  if(o.site)metrics.append(block('Pickup',o.site));
  if(metrics.children.length)card.append(metrics);
  if(o.onboard&&o.phase==='active')card.append(el('p',o.marker?(o.markerFailed?'Map marker removal retrying…':'Hiding map marker…'):'Map marker hidden while in use','marker-status'));
  else if(status.mapMode==='off'){
   card.append(el('p','Map markers disabled (diagnostic mode).','instruction'));
   if(locationHint&&locationHint.id===o.id&&locationHint.phase===o.phase&&locationHint.site===o.site)
    card.append(el('p',locationHint.distance+(locationHint.bearing?' '+locationHint.bearing:'')+' away','instruction'));
  }
  else if(o.markerFailed)card.append(el('p',o.oldMarker?'Previous map pin could not be removed. The new rental is unaffected.':'Map marker unavailable. Use Show map pin to retry.','error'));
  else if(o.markerHidden)card.append(el('p',o.marker?'Hiding map pin…':'Map pin hidden','instruction'));
  else if(o.marker)card.append(el('p','Standard pickup marker on map','marker-status'));
  if(o.marker&&!o.markerHidden&&!o.onboard&&o.phase!=='relocating'){
   const hint=locationHint&&locationHint.id===o.id&&locationHint.phase===o.phase&&locationHint.site===o.site?locationHint.distance+(locationHint.bearing?' '+locationHint.bearing:'')+' away · ':'';
   card.append(el('p',hint+'Set your GPS manually on the map.','instruction'));
  }
  else if(status.mapMode!=='off'&&!o.onboard&&!o.marker&&!o.markerHidden&&!o.markerFailed&&o.paid&&o.phase!=='uncertain'&&o.phase!=='failed'&&o.phase!=='relocating')card.append(el('p','Preparing map marker…','instruction'));
  if(status.message&&status.message.includes('No new charge')&&o.phase!=='relocating'&&status.message!==error&&status.message!==o.operationError)card.append(el('p',status.message,'request-error'));
  else if(status.message&&(!status.location||!o.marker)&&status.message!==error&&status.message!==o.operationError&&!['Vehicle ready. End tracking from this app.','Pickup reserved. Collect your vehicle at any time.','Returning vehicle. Please wait.'].includes(status.message))card.append(el('p',status.message,'message'));
  if(o.phase==='active'&&o.trackersClear!==undefined)card.append(el('p',o.trackersClear?'No tracker detected':'Tracker removal unconfirmed',o.trackersClear?'marker-status':'instruction'));
  
  if(o.phase==='assigned')card.append(el('p','Approach to 150–180 m. Stay clear of the pickup area.','instruction'));
  orderBody.append(card);
 }
 // The service stopped itself to protect the player's money and session.
 if(nav.page==='order'&&status?.locked){
  const help=el('div',undefined,'support-note');
  help.append(el('strong','We are sorry, something went wrong'),
   el('p','Close the game, run INSTALL.cmd and choose Create a crash report. Send us the file: we will fix the issue within 24 hours.'));
  orderBody.append(help);
 }
 if(nav.page==='order'){
  const actions=el('div',undefined,'order-actions');
  if(o?.paid&&o.site&&!o.onboard&&!['relocating','uncertain','pending'].includes(o.phase)){
   const diagnostic=status?.mapMode==='off';
   actions.append(button('gps',o.phase==='active'?'Locate vehicle':'Locate pickup',()=>rpc('locate')));
   if(!diagnostic){
    if((o.marker||o.oldMarker)&&!o.markerHidden)actions.append(button('clearmap','Hide map pin',()=>rpc('clearmap'),'secondary'));
    if(o.markerHidden||!o.marker||o.markerFailed)actions.append(button('showmap','Show map pin',()=>rpc('showmap'),'secondary'));
   }
   if(!requestUncertain&&o.canChangePickup)actions.append(button('changepickup','Change pickup (free)',()=>rpc('changepickup',o.site),'secondary'));
  }
  if(!o&&status?.staleMarker&&status.mapMode!=='off')actions.append(button('clearmap','Remove previous map pin',()=>rpc('clearmap'),'secondary'));
  if(!requestUncertain&&o?.phase==='failed')actions.append(button('retry','Retry delivery (free)',()=>rpc('retry'),'secondary'));
  if(!requestUncertain&&o?.canEnd)actions.append(button('end-rental','End rental',()=>setPage({page:'end-confirm',token:o.token}),'secondary'));
  if(left()>0)actions.append(el('p','Next rental in '+timeText(left()),'cooldown-count'));
  if(!status?.locked)actions.append(button('catalogue','Browse vehicles',()=>setPage({page:'home'}),'secondary'));
  if(error||requestUncertain||status?.locked||o?.markerFailed)actions.append(button('refresh','Check rental status',()=>rpc('status'),'secondary'));
  orderBody.append(actions);
 }
 initializeSelection(previous);
}
function confirmSignature(){return JSON.stringify([status?.order?.id,status?.order?.phase,status?.canOrder,status?.locked,!!status,Number(status?.cooldown)>0,bank])}
function accept(r,force=false){
 if(!r||typeof r.state!=='string')return;
 if(r.openedFor)shortenSplash(r.openedFor);
 if(Number.isFinite(r.revision)&&r.revision<rev)return;
 if(Number.isFinite(r.revision))rev=r.revision;
 if(locationHint&&(!r.order||locationHint.id!==r.order.id||locationHint.phase!==r.order.phase||locationHint.site!==r.order.site||r.order.onboard))locationHint=null;
 if(r.location)locationHint=r.location;
 const previousConfirm=confirmSignature();status=r;if(Number.isFinite(r.cooldown))cooldownEnd=Date.now()+r.cooldown*1000;if(typeof r.bank==='number')bank=r.bank;balance();updateHome();refreshRentalControls();
 if(!busy&&nav.page==='order')renderOrder(force);
 if(!busy&&nav.page==='confirm'&&previousConfirm!==confirmSignature())renderPage();
}
async function rpc(fn,...args){
 if(busy)return;busy=true;error='';
 let timeout;
 try{
  if(!phone||typeof phone.call!=='function')throw Error('Bridge unavailable');
  trace('RPC '+fn);
  const r=await Promise.race([
   phone.call('cia.services.'+fn,...args),
   new Promise((_,reject)=>{timeout=setTimeout(()=>reject(Error('Request timed out')),12000)})
  ]);
  if(!r||typeof r.state!=='string')throw Error('Invalid response');
  if(r.state==='error'||r.state==='busy')error=r.message||'Request unavailable.';
  else if(fn==='status')requestUncertain=false;
  trace('REPLY '+fn+' '+r.state+' '+(r.order?.phase||'none')+' '+(r.message||''));
  if(fn==='clearmap'||fn==='changepickup'||fn==='showmap')locationHint=null;
  accept(r);return r
 }catch(e){
  if(fn==='rent'||fn==='endrental')requestUncertain=true;
  error=requestUncertain?'Request not confirmed. Check rental status before trying again.':'Service unavailable. Check rental status.';
  trace(String(e))
 }
 finally{
  if(timeout)clearTimeout(timeout);
  busy=false;
  if(pendingEvent){const r=pendingEvent;pendingEvent=null;accept(r)}
  if(nav.page==='order')renderOrder();
  else if(nav.page==='confirm')renderPage();
  else refreshRentalControls();
 }
}
async function openOrders(){setPage({page:'order'});await rpc('status')}
async function rent(v){
 if(busy||left()>0||clockPending()||orderBlocked()){refreshRentalControls();return;}
 // Send only the new model and quoted price; no replacement or deletion.
 const pay=buttons().find(n=>n.dataset.key==='pay');
 if(pay){pay.textContent='Submitting rental…';pay.disabled=true}
 const r=await rpc('rent',v.id,'CONFIRM_RENT_RC16',v.price);
 if(!r||r.state!=='ok')return; // visible error remains on the confirmation screen
 setPage({page:'order'});
 // One bounded compatibility refresh; never resubmit a rental.
 if(status?.order?.phase==='paying'&&!payTimer){
  payTimer=setTimeout(()=>{payTimer=0;if(nav.page==='order'&&!busy&&status?.order?.phase==='paying')rpc('status')},1600)
 }
}
if(phone&&typeof phone.on==='function'){
 phone.on('cia_services_status',r=>{if(busy)pendingEvent=r;else accept(r)});
 if(raw)phone.on('pad',(key,repeat)=>{
  if(key==='b'&&!repeat){if(!back()&&typeof phone.close==='function')phone.close();return}
  if(splash||busy)return;
  if(['up','down','left','right'].includes(key))move(key);
  else if(key==='a'&&!repeat){const n=selected();if(n)n.click()}
 });
}
if(!raw)addEventListener('phone-back',e=>{if(back())e.preventDefault()});
let lastLeft=left();
let expiryChecked=false;
setInterval(()=>{if(document.hidden)return;const n=left();if(n>0)expiryChecked=false;if(clockPending()&&!busy&&!expiryChecked){expiryChecked=true;rpc('status')}if(n===lastLeft)return;if(nav.page==='home')updateHome();const prev=lastLeft;lastLeft=n;refreshRentalControls();if(n===0&&prev>0){updateHome();if(nav.page==='order'&&!busy)renderOrder(true)}},1000);
renderPage();trace('NAV '+(raw?'raw':'sdk'));
if(phone&&typeof phone.call==='function'){
 Promise.resolve().then(()=>phone.call('money.get')).then(r=>{if(r&&typeof r.bank==='number'&&!status?.order?.paid){bank=r.bank;balance()}}).catch(()=>{});
 rpc('status');
}
})();
