(() => {
'use strict';
const data=window.CIA_SERVICES||{items:[]};
document.documentElement.lang='en';
const root=document.getElementById('shop'),phone=window.phone;
const vehicles=data.items.filter(v=>v.pilot);
const sortOrder=['rhino','apc','patriot','stockade','stanier','buffalo','bison','lazer','buzzard','shamal','nimbus','dodo'];
vehicles.sort((a,b)=>sortOrder.indexOf(a.id)-sortOrder.indexOf(b.id));
const kinds={ground:'Ground',plane:'Plane',jet:'Jet',heli:'Helicopter'};
const shortNames={rhino:'Rhino Tank',lazer:'P-996 LAZER',apc:'APC',buzzard:'Buzzard',shamal:'Shamal',nimbus:'Nimbus',dodo:'Dodo',patriot:'Patriot ’92',stockade:'Stockade ’99',stanier:'Stanier G2',buffalo:'Buffalo ’19',bison:'Bison 1800'};
const roles={patriot:'Armored 4x4',stockade:'Armored truck',stanier:'Unmarked police sedan',buffalo:'Unmarked police fast sedan',bison:'Unmarked police pickup',apc:'Armored carrier',lazer:'Fighter jet',rhino:'Heavy armor',shamal:'Private jet',nimbus:'Private jet',dodo:'Seaplane',buzzard:'Helicopter'};
const ABOUT={armored:'Bulletproof body, glass and tires. Explosives still destroy it.',stockade:'Armored as in the game, with tires that do not burst. Explosives still destroy it.',unmarked:'A siren and hidden lights, no light bar, no markings. The horn (L3) switches them on and off. The windows can break.'};
// What the service confirmed on the delivered vehicle.
const ARMOR={full:'Armor fitted: body, glass and tires',noglass:'Body and tires protected. The glass is not bulletproof',partial:'Armor only partly confirmed',standard:'Standard armor, tires do not burst'};
const names={active:'Ready for collection',paying:'Confirming payment…',paid:'Payment confirmed',assigned:'Awaiting collection',relocating:'Changing pickup…',loading:'Preparing vehicle…',pending:'Delivering vehicle…',failed:'Delivery needs attention',uncertain:'Review required'};
const ICONS={suppressed:'M2 10h5v4H2zM7 8h14v8H7zM10 9v6M13 9v6M16 9v6',outfits:'M8 3l4 3 4-3 5 4-3 4-2-1v11H8V10l-2 1-3-4z',crate:'M3 8h17v4h-6l-1 3H9l-2 5H3l2-8H3zM17 8V6',wanted:'M12 3l2.700 5.800 6.300.8-4.600 4.400 1.200 6.300L12 17.200l-5.600 3.100 1.200-6.300L3 9.600l6.300-.8z',extraction:'M3 5h16M11 5v3M5 12a6 4 0 0 1 6-4h2l8 2v2h-6a5 5 0 0 1-5 4H8a3 3 0 0 1-3-4zM8 16v3M13 15v4M5 19h11'};
function icon(name){
 const n=el('span',undefined,'icon');n.innerHTML='<svg viewBox="0 0 24 24" aria-hidden="true"><path d="'+ICONS[name]+'"/></svg>';return n
}
// Fees depend on the balance: only the service knows them.
const priceOf=v=>status?.prices?.[v.id];
const euros=new Intl.NumberFormat('en-US',{maximumFractionDigits:0});
const fmt=n=>Number.isFinite(n)?'€'+euros.format(n):'—';
const el=(tag,txt,cls)=>{const n=document.createElement(tag);if(txt!==undefined)n.textContent=txt;if(cls)n.className=cls;return n};
const img=(src,cls)=>{const n=el('img',undefined,cls);n.src=src;n.alt='';return n};
let cooldownEnd=0;
const left=()=>Math.max(0,Math.ceil((cooldownEnd-Date.now())/1000));
const timeText=n=>String(Math.floor(n/60)).padStart(2,'0')+':'+String(n%60).padStart(2,'0');
// Wanted level service: stars, fee and wait come from the service only.
let wantedEnd=0;
const wantedLeft=()=>Math.max(0,Math.ceil((wantedEnd-Date.now())/1000));
// Without stars, the police may still remember a face, an outfit or a vehicle.
const policeKnow=()=>Array.isArray(status?.wanted?.known)?status.wanted.known:[];
function wantedLabel(){
 const w=status?.wanted,n=wantedLeft();
 if(!w)return 'Checking…';
 if(w.busy)return 'In progress…';
 if(n>0)return 'Available in '+timeText(n);
 if(!Number.isFinite(w.stars))return 'Unavailable for now';
 return w.stars>0?'★'.repeat(w.stars)+' wanted':policeKnow().length?'Still recognised':'Not wanted';
}
function wantedReady(){const w=status?.wanted;return !!(w&&!w.busy&&(w.stars>0||policeKnow().length)&&w.fee&&!status.locked&&status.order?.phase!=='paying'&&wantedLeft()===0&&!(Number.isFinite(bank)&&bank<w.fee))}
// Emergency extraction: everything shown comes from the service.
let extractionEnd=0;
const extractionLeft=()=>Math.max(0,Math.ceil((extractionEnd-Date.now())/1000));
function extractionLabel(){
 const x=status?.extraction,n=extractionLeft();
 if(!status)return 'Checking…';
 if(!x)return 'Unavailable';
 if(x.busy)return x.text||'In progress…';
 return n>0?'Available in '+timeText(n):'Ready';
}
function extractionReady(){const x=status?.extraction;return !!(x&&!x.busy&&x.fee&&x.gps&&!x.gps.near&&!status.locked&&status.order?.phase!=='paying'&&extractionLeft()===0&&!(Number.isFinite(bank)&&bank<x.fee))}
// Two crates, weapons and outfits: each has its own state, fee and wait.
const crateEnds={crate:0,outfits:0};
const crateLeft=k=>Math.max(0,Math.ceil((crateEnds[k]-Date.now())/1000));
function crateLabel(k){
 const c=status?.[k],n=crateLeft(k);
 if(!status)return 'Checking…';
 if(!c)return 'Unavailable';
 if(c.busy)return c.text||'In progress…';
 if(c.left?.length)return c.taking?(k==='outfits'?'Changing…':'Taking the weapons…'):c.distance>=10?'Waiting '+c.distance+' m '+c.bearing+' of you':'Waiting next to you';
 return n>0?'Available in '+timeText(n):'50 to 80 m from you';
}
// The crate shown on the open page.
const here=()=>nav.outfits?'outfits':'crate';
function crateReady(){const c=status?.[here()];return !!(c&&!c.busy&&c.fee&&!status.locked&&status.order?.phase!=='paying'&&crateLeft(here())===0&&!(Number.isFinite(bank)&&bank<c.fee))}
// The extraction stops at its fifth fee; everything else has two more.
// A service button that cannot be used is grey and says why.
function serviceText(s,wait,ready,text){
 if(ready)return text;
 if(!s)return status?'Unavailable':'Checking…';
 if(s.busy)return 'In progress…';
 if(wait>0)return 'Available in '+timeText(wait);
 if(s===status.wanted&&s.stars===0&&!policeKnow().length)return 'No stars to clear';
 if(!s.fee)return 'Balance unavailable';
 if(Number.isFinite(bank)&&bank<s.fee)return 'Insufficient balance';
 if(status.order?.phase==='paying')return 'Another payment is in progress';
 if(s===status.extraction&&!s.gps)return 'Set a GPS point on the map';
 if(s===status.extraction&&s.gps.near)return 'GPS point too close (200 m min.)';
 return 'Unavailable for now'
}
const wantedText=()=>serviceText(status?.wanted,wantedLeft(),wantedReady(),'Clear it for '+fmt(status?.wanted?.fee));
const extractionText=()=>serviceText(status?.extraction,extractionLeft(),extractionReady(),'Call for '+fmt(status?.extraction?.fee));
const crateText=()=>serviceText(status?.[here()],crateLeft(here()),crateReady(),(status?.[here()]?.left?.length?'New crate for ':'Deliver for ')+fmt(status?.[here()]?.fee));
// On the home page: what is worn, unless the crate itself has news.
function outfitLabel(){const c=status?.outfits;return status?.clothes?.wearing&&!c?.busy&&!c?.left?.length&&!crateLeft('outfits')?'Wearing: '+status.clothes.wearing:crateLabel('outfits')}
function setText(n,t){if(n&&!busy&&n.textContent!==t)n.textContent=t}
function refreshCrate(){
 setText(root.querySelector('.crate-submit'),crateText());setText(root.querySelector('.wanted-submit'),wantedText());setText(root.querySelector('.extraction-submit'),extractionText());
 for(const k of ['crate','outfits']){
  const on=nav.page==='home'?k:here();if(on!==k)continue;
  const line=root.querySelector(nav.page==='home'?'.'+k+'-state':'.crate-state');if(line){const t=k==='outfits'&&nav.page==='home'?outfitLabel():crateLabel(k);if(line.textContent!==t)line.textContent=t}
  const cost=root.querySelector(nav.page==='home'?'.'+k+'-fee':'.crate-fee');if(cost){const t=fmt(status?.[k]?.fee);if(cost.textContent!==t)cost.textContent=t}
 }
 const pay=root.querySelector('.crate-submit');
 if(pay&&!busy){const off=!crateReady();if(pay.disabled!==off){pay.disabled=off;if(raw)select(currentKey)}}
}
function refreshWanted(){
 refreshCrate();
 const line=root.querySelector('.extraction-state');if(line){const t=extractionLabel();if(line.textContent!==t)line.textContent=t}
 const cost=root.querySelector('.extraction-fee');if(cost){const t=fmt(status?.extraction?.fee);if(cost.textContent!==t)cost.textContent=t}
 const call=root.querySelector('.extraction-submit');
 if(call&&!busy){const off=!extractionReady();if(call.disabled!==off){call.disabled=off;if(raw)select(currentKey)}}
 const small=root.querySelector('.wanted-state');if(small){const t=wantedLabel();if(small.textContent!==t)small.textContent=t}
 const fee=root.querySelector('.wanted-fee');if(fee){const t=fmt(status?.wanted?.fee);if(fee.textContent!==t)fee.textContent=t}
 const pay=root.querySelector('.wanted-submit');
 if(pay&&!busy){const off=!wantedReady();if(pay.disabled!==off){pay.disabled=off;if(raw)select(currentKey)}}
}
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
function trace(s){try{if(phone&&phone.log)phone.log('[CIA 1.2.0] '+s)}catch(_){}}
function button(key,label,fn,cls='action'){
 const n=el('button',label,cls);n.type='button';n.dataset.key=key;
 n.onclick=()=>{if(splash||busy||n.disabled)return;currentKey=key;fn()};
 if(raw)n.tabIndex=-1;
 return n
}
// The backend owns the cooldown. Do not send a rent request while it is active.
function rentalControlLabel(old,n){return 'Rent in '+timeText(n)}
function orderBlocked(){return !status||requestUncertain||status.locked||status.canOrder===false}
function fleetLabel(){
 const n=left();
 return !status||clockPending()?'Checking…':n>0?'Next rental in '+timeText(n):orderBlocked()?'Unavailable':vehicles.length+' available'
}
function lowestFee(){const p=vehicles.map(priceOf).filter(Number.isFinite);return p.length?Math.min(...p):undefined}
function put(cls,value){const n=root.querySelector(cls);if(n&&n.textContent!==value)n.textContent=value}
function refreshRentalControls(){
 const n=left(),old=status?.order,blocked=orderBlocked();
 put('.fleet-state',fleetLabel());put('.fleet-fee',fmt(lowestFee()));
 for(const b of root.querySelectorAll('.vehicle-card')){
  const fee=b.querySelector('.fee');
  if(fee){const value=fmt(priceOf({id:b.dataset.item}));if(fee.textContent!==value)fee.textContent=value}
  // Vehicle rows open details only; keep browsing possible during the cooldown.
  // The actual order button on the detail page stays disabled.
  b.classList.toggle('cooling',n>0);
 }
 const pay=root.querySelector('.rent-submit');
 if(pay&&!busy){
  const v=vehicles.find(x=>x.id===nav.id);
  if(v){
   const value=n>0?rentalControlLabel(old,n):clockPending()?'Checking availability…':'Rent for '+fmt(priceOf(v));
   if(pay.textContent!==value)pay.textContent=value;
   const disabled=!!(blocked||n>0||clockPending()||!priceOf(v)||(Number.isFinite(bank)&&bank<priceOf(v)));
   if(pay.disabled!==disabled){pay.disabled=disabled;if(raw)select(currentKey)}
   pay.classList.toggle('cooling',n>0);
  }
 }
 refreshWanted();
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
 if(nav.page==='confirm')setPage({page:'vehicles',from:nav.id},true);
 else if(nav.page==='end-confirm')setPage({page:'order'},true);
 else if(nav.page==='crate'&&(nav.kit||nav.more))setPage(nav.kit?{page:'crate',outfits:nav.outfits,more:!!status?.[here()]?.left?.length}:{page:'crate',outfits:nav.outfits},true);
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
 if(raw){for(const x of root.querySelectorAll('button[data-key]'))x.classList.toggle('lm-focus',x===n);if(scroll)reveal(n)}
}
// The buttons at the bottom of a long page stay in view, over the text: a selected line must
// stop above them, not behind them. The line after it, and the one before, are shown whole too
// when there is room, so the list never looks cut. The first and last ones reach both ends.
function reveal(n){
 const page=root.querySelector('.screen');if(!page)return;
 const bar=page.querySelector('.confirm-actions:not(.flow)'),view=page.getBoundingClientRect(),gap=8;
 const controls=bar?new Set(bar.querySelectorAll('button')):null;
 const inBar=x=>controls!==null&&controls.has(x),selectedInBar=inBar(n);
 const q=n.getBoundingClientRect(),barRect=bar&&bar.getBoundingClientRect();
 if(selectedInBar&&barRect.height<view.height*.6)return;
 const bottom=bar&&!selectedInBar?Math.min(view.bottom,barRect.top):view.bottom;
 const room=bottom-view.top-2*gap;
 let nextBottom=Infinity,previousTop=-Infinity;
 for(const x of buttons()){
  if(x===n||inBar(x)!==selectedInBar)continue;
  const r=x.getBoundingClientRect();
  if(r.top>=q.bottom-1)nextBottom=Math.min(nextBottom,r.bottom);
  if(r.bottom<=q.top+1)previousTop=Math.max(previousTop,r.top);
 }
 let low=q.bottom,high=q.top;
 if(nextBottom-high<=room)low=nextBottom;
 if(low-previousTop<=room)high=previousTop;
 if(previousTop===-Infinity&&page.scrollTop+low-view.top<=bottom-view.top)page.scrollTop=0;
 else if(nextBottom===Infinity&&!bar)page.scrollTop=page.scrollHeight;
 else if(low>bottom-gap)page.scrollTop+=Math.min(low-bottom+gap,high-view.top-gap);
 else if(high<view.top+gap)page.scrollTop+=high-view.top-gap;
}
function move(dir){
 const n=selected();if(!n)return;const bs=buttons(),r=n.getBoundingClientRect(),x=r.left+r.width/2,y=r.top+r.height/2;
 // One column: in order, also through lines that are behind the buttons at the bottom.
 if(!root.querySelector('.vehicle-grid')&&!root.querySelector('.weapon-grid')){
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
 if(raw)select(n.dataset.key,true);else{n.autofocus=true; /* Phone Kit owns focus; never call focus() on status refresh. */}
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
function orderState(o){return o.phase==='active'&&o.onboard?'In use':(names[o.phase]||o.phase)}
function service(key,name,state,fee,fn){
 const b=button(key,undefined,fn,'service'),text=el('div',undefined,'entry-text');
 text.append(el('strong',name),el('small',state,key+'-state'));
 b.append(icon(key),text,el('strong',fmt(fee),key+'-fee'));return b
}
function facts(rows){
 const box=el('div',undefined,'facts');
 for(const [name,value] of rows){const line=el('p');line.append(el('span',name),el('strong',value));box.append(line)}
 return box
}
function homeSignature(){const o=status?.order;return JSON.stringify([o?.id,o?.name,o?.phase,!!o?.onboard,o?.site,status?.update?.latest,!!status?.outfits,status?.clothes?.wearing])}
let shownPage='';
function renderPage(){
 const name=JSON.stringify(nav),at=shownPage===name?root.querySelector('.screen')?.scrollTop||0:0;
 root.replaceChildren(header());orderBody=null;orderSig='';
 const body=el('section',undefined,'screen '+nav.page);
 if(nav.page==='home'){
  
  const o=status?.order,mine=o&&vehicles.find(v=>v.id===o.id);
  const order=button('orders',undefined,()=>openOrders(),o?'rental live':'rental');
  if(o){
   if(mine)order.append(photo(mine));
   const text=el('div',undefined,'entry-text');text.append(el('small',orderState(o),'live-state'),el('strong',o.name));
   if(o.site)text.append(el('small',(o.near?'Delivery: ':'Pickup: ')+o.site));order.append(text);
  }else order.append(el('strong','My rental'),el('small',orderLabel(),'home-order'));
  order.append(el('span','›','chevron'));
  const all=button('vehicles',undefined,()=>setPage({page:'vehicles'}),'fleet');
  if(vehicles.length)all.append(photo(vehicles[0]));
  const bar=el('div',undefined,'fleet-bar'),about=el('div',undefined,'entry-text'),from=el('div',undefined,'from');
  about.append(el('strong','Vehicles'),el('small',fleetLabel(),'fleet-state'));
  from.append(el('small','from'),el('strong',fmt(lowestFee()),'fleet-fee'));bar.append(about,from);all.append(bar);
  if(status?.update){
   const news=el('div',undefined,'update-note');
   news.append(el('strong','Update '+status.update.latest+' is available'),el('small',status.update.at));body.append(news);
  }
  body.append(order,all);
  const list=el('div',undefined,'services');
  list.append(service('crate','Weapons crate',crateLabel('crate'),status?.crate?.fee,()=>{setPage({page:'crate'});rpc('status')}),
   ...(status?.outfits?[service('outfits','Outfit crate',outfitLabel(),status.outfits.fee,()=>{setPage({page:'crate',outfits:true});rpc('status')})]:[]),
   service('wanted','Clear wanted level',wantedLabel(),status?.wanted?.fee,()=>{setPage({page:'wanted'});rpc('status')}),
   service('extraction','Extraction',extractionLabel(),status?.extraction?.fee,()=>{setPage({page:'extraction'});rpc('status')}));
  body.append(list);
  if(!currentKey)currentKey=o?'orders':'vehicles';
 }else if(nav.page==='vehicles'){
  body.append(title('Vehicles'),el('p',fleetLabel(),'fleet-state'));
  for(const [name,fits] of [['Military',v=>v.kind==='ground'&&v.category==='military'],['Armored',v=>v.category==='armored'],['Unmarked police',v=>v.category==='unmarked'],['Air',v=>v.kind!=='ground']]){
   const grid=el('div',undefined,'vehicle-grid');
   for(const v of vehicles.filter(fits)){
    const b=button('vehicle-'+v.id,undefined,()=>setPage({page:'confirm',id:v.id}),'vehicle-card');b.dataset.item=v.id;
    const info=el('div',undefined,'model');info.append(el('strong',shortNames[v.id]||v.name),el('strong',fmt(priceOf(v)),'fee'));
    b.append(photo(v),info);grid.append(b)
   }
   if(grid.children.length)body.append(el('h2',name,'group'),grid);
  }
  if(!currentKey&&nav.from)currentKey='vehicle-'+nav.from;
 }else if(nav.page==='wanted'){
  const w=status?.wanted;
  body.append(title('Clear wanted level'));
  if(error)body.append(el('p',error,'request-error'));
  else if(w?.message)body.append(el('p',w.message,w.failed?'request-error':'marker-status'));
  const card=el('div',undefined,'confirmation-card');
  card.append(el('h2',wantedLabel(),'wanted-state'));
  if(policeKnow().length)card.append(el('p','The police know your '+policeKnow().join(', ')+'.','instruction'));
  const total=el('div',undefined,'total');total.append(el('span','Service fee'),el('strong',fmt(w?.fee),'wanted-fee'));card.append(total);
  if(status?.feeLevel)card.append(el('p','Fee level '+status.feeLevel+' of '+status.feeLevels+', based on your balance.','instruction'));
  body.append(card,facts([['Payment','Once the police forgot you'],['Next use','After 10 minutes']]),el('p','The Agency clears your stars and makes the police forget your face, outfit and vehicle. The red gun icon only means your weapon is visible: put it away.','instruction'));
  if(w?.fee&&Number.isFinite(bank)&&bank<w.fee)body.append(el('p','Insufficient balance','error'));
  const actions=el('div',undefined,'confirm-actions');
  const go=button('wanted-pay',wantedText(),clearWanted,'action wanted-submit');go.disabled=!wantedReady();
  actions.append(go,button('cancel-wanted','Back',()=>setPage({page:'home'}),'secondary'));body.append(actions);
 }else if(nav.page==='extraction'){
  const x=status?.extraction;
  body.append(title('Emergency extraction'));
  if(error)body.append(el('p',error,'request-error'));
  else if(x?.message)body.append(el('p',x.message,x.failed?'request-error':'marker-status'));
  const card=el('div',undefined,'confirmation-card');
  card.append(el('h2',extractionLabel(),'extraction-state'));
  if(x?.to)card.append(el('p','Destination: '+x.to,'instruction'));
  const total=el('div',undefined,'total');total.append(el('span','Service fee'),el('strong',fmt(x?.fee),'extraction-fee'));card.append(total);
  if(status?.feeLevel)card.append(el('p','Fee level '+status.feeLevel+' of '+status.feeLevels+', based on your balance.','instruction'));
  if(x?.busy)body.append(card,el('p',x.hover?'No room to land here. The helicopter hovers: get under it, in the open, and board.':'Follow the CIA marker to the landing place. When the helicopter is on the ground, board.','instruction'));
  else body.append(card,facts([['Call from','Anywhere outdoors, on foot'],['Destination',!x?.gps?'None: set a GPS point on the map':x.gps.near?'Your GPS point, too close':'Your GPS point, '+(x.gps.m<1000?x.gps.m+' m':(x.gps.m/1000).toFixed(1)+' km')],['Payment','After the flight'],['Next use','After 10 minutes']]));
  if(!x?.busy&&x?.fee&&Number.isFinite(bank)&&bank<x.fee)body.append(el('p','Insufficient balance','error'));
  const actions=el('div',undefined,'confirm-actions');
  if(!x?.busy){const go=button('extraction-call',extractionText(),callExtraction,'action extraction-submit');go.disabled=!extractionReady();actions.append(go)}
  if(x?.canBoard)actions.append(button('extraction-board',x.hover?'Board (under the helicopter)':'Board (next to the helicopter)',()=>rpc('board')));
  if(x?.canCancel)actions.append(button('extraction-cancel','Cancel extraction (free)',()=>rpc('recall'),'secondary'));
  actions.append(button('cancel-extraction','Back',()=>setPage({page:'home'}),'secondary'));body.append(actions);
 }else if(nav.page==='crate'){
  const c=status?.[here()];
  if(c?.busy&&(nav.kit||nav.more))nav={page:'crate',outfits:nav.outfits};
  const wear=status?.clothes,own=nav.outfits&&wear?.wearing;
  body.append(title(nav.outfits?'Outfit crate':'Weapons crate'));
  if(error)body.append(el('p',error,'request-error'));
  else if(c?.message){
   if(!nav.outfits&&!c.failed&&c.ffSuppressed===true){
    const receipt=el('div',undefined,'ff-receipt');
    receipt.append(icon('suppressed'),el('strong','FF-SR · Suppressor fitted at pickup'));
    body.append(receipt);
   }
   body.append(el('p',c.message,c.failed?'request-error':'marker-status'));
  }
  const card=el('div',undefined,'confirmation-card'),kits=c?.kits||[],kit=kits.find(k=>k.id===nav.kit),waiting=!!c?.left?.length;
  card.append(el('h2',crateLabel(here()),'crate-state'));
  if(waiting)card.append(el('p',(c.kit||'Crate')+', still inside: '+c.left.join(', '),'instruction'));
  else if(own&&!kit)card.append(el('p','Wearing: '+wear.wearing,'instruction'));
  else if(kit)card.append(el('p',kit.name+': '+kit.items.join(', ')+'.','instruction'));
  const total=el('div',undefined,'total');total.append(el('span','Delivery fee'),el('strong',fmt(c?.fee),'crate-fee'));card.append(total);
  if(status?.feeLevel&&!waiting)card.append(el('p','Fee level '+status.feeLevel+' of '+status.feeLevels+', based on your balance.','instruction'));
  body.append(card);
  if(nav.outfits&&wear?.message&&!error&&!c?.busy)body.append(el('p',wear.message,wear.failed?'request-error':'marker-status'));
  const actions=el('div',undefined,'confirm-actions');
  if(waiting&&!kit&&!nav.more){
   body.append(el('p',c.choose?.length?'Your weapon wheel holds 2 long weapons and 2 handguns. If it is full, taking one here drops one of yours on the ground.':'Stand next to the crate and press E, or Y / Triangle, to open it.','instruction'));
   if(!c.taking){
    if(c.choose?.length){
     const grid=el('div',undefined,'weapon-grid');
     for(const [i,name] of c.choose.entries())grid.append(button('crate-take-'+i,'Take '+name,()=>rpc('takeweapons',name)));
     actions.append(grid);
    }else actions.append(button('crate-take',c.choose?'Take the rest (next to the crate)':'Open the crate (stand next to it)',()=>rpc(nav.outfits?'takeoutfit':'takeweapons')));
   }
  }
  if(!c?.busy&&!kit){
   // A crate still waiting comes first: a new one is one press further.
   if(waiting&&!nav.more)actions.append(button('crate-new','Order another crate',()=>setPage({page:'crate',outfits:nav.outfits,more:true}),'secondary'));
   else{
    const list=el('div',undefined,'kit-list');
    for(const k of kits){const b=button('kit-'+k.id,'',()=>setPage({page:'crate',outfits:nav.outfits,kit:k.id}),'kit');b.append(el('strong',k.name),el('span',k.items.join(', ')));list.append(b)}
    // Back comes after the last kit instead of covering the list.
    body.append(list);actions.className+=' flow';
   }
  }
  if(kit&&!c?.busy){
   if(!error&&!c?.message)body.append(facts([['Order from','On foot or driving'],['Payment','Once the crate is there'],...(nav.outfits?[['Your clothes','Kept, free to get back']]:[['Your weapons','Only swapped if you ask'],['Ammunition','The most you can carry']]),...(kit.quiet?[['Suppressors','Fitted if the game allows it']]:[]),['Next use','After 5 minutes']]));
   if(waiting)body.append(el('p','The crate already waiting is left behind.','instruction'));
   if(c?.fee&&Number.isFinite(bank)&&bank<c.fee)body.append(el('p','Insufficient balance','error'));
   const go=button('crate-order',crateText(),orderCrate,'action crate-submit');go.disabled=!crateReady();actions.append(go)
  }
  if(c?.busy&&c.cancel)actions.append(button('crate-cancel','Cancel delivery (free)',()=>rpc(nav.outfits?'canceloutfit':'cancelcrate')));
  if(own&&!kit&&!wear.busy)actions.append(button('own-clothes','Wear my own clothes (free)',()=>rpc('ownclothes'),'secondary'));
  actions.append(button('cancel-crate','Back',()=>setPage(nav.kit&&!c?.busy?{page:'crate',outfits:nav.outfits,more:!!c?.left?.length}:{page:'home'}),'secondary'));body.append(actions);
 }else if(nav.page==='confirm'){
  const v=vehicles.find(x=>x.id===nav.id);
  if(!v){nav={page:'home'};renderPage();return}
  const old=status?.order;
    body.append(photo(v,'hero'));
  if(error)body.append(el('p',error,'request-error'));
  const card=el('div',undefined,'confirmation-card');
  card.append(el('h1',v.name),el('span',roles[v.id]||kinds[v.kind],'kind-label'));
  const total=el('div',undefined,'total');total.append(el('span','Rental fee'),el('strong',fmt(priceOf(v))));card.append(total);
  if(status?.feeLevel)card.append(el('p','Fee level '+status.feeLevel+' of '+status.feeLevels+', based on your balance.','instruction'));
  else if(status)card.append(el('p','Balance unavailable. No vehicle can be rented for now.','instruction'));
  body.append(card);
  if(ABOUT[v.id]||ABOUT[v.category])body.append(el('p',ABOUT[v.id]||ABOUT[v.category],'instruction'));
  if(v.category==='armored'||v.category==='unmarked')body.append(el('p','Delivered next to you, at a free place. Stay outdoors, on foot or stopped.','instruction'));
  body.append(el('p','Valid for this game session only.','instruction'));
  if(old)body.append(el('p',old.phase==='active'?'Your current vehicle stays in the world. Only the new rental will be tracked.':'The previous booking will end when the new payment is confirmed. No refund.','replace-note'));
  const actions=el('div',undefined,'confirm-actions');
  if(requestUncertain||!status||(clockPending()&&error)){
   actions.append(button('check','Check rental status',()=>rpc('status')));
  }else if(status.locked||status.canOrder===false){
   actions.append(el('p',status.locked?'Rental requires review.':'Another rental operation is in progress.','instruction'),button('orders','View current rental',openOrders));
  }else{
   const n=left();
   const pay=button('pay',n>0?rentalControlLabel(old,n):'Rent for '+fmt(priceOf(v)),()=>rent(v),'action rent-submit');
   pay.disabled=n>0||clockPending()||!priceOf(v)||(Number.isFinite(bank)&&bank<priceOf(v));
   if(!n&&Number.isFinite(bank)&&bank<priceOf(v))actions.append(el('p','Insufficient balance','error'));
   actions.append(pay);
  }
  actions.append(button('cancel-order','Cancel',back,'secondary'));
  body.append(actions);
 }else if(nav.page==='order'||nav.page==='end-confirm'){
  body.append(title(nav.page==='end-confirm'?'End rental':'My rental'));
  orderBody=el('div',undefined,'order-body');body.append(orderBody);
 }
 root.append(body,footer());
 // News from the service redraws the page: it stays where the player had scrolled it.
 shownPage=JSON.stringify(nav);body.scrollTop=at;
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
  const txt=el('div');txt.append(el('h2',o.name),el('span',o.phase==='active'&&o.onboard?'In use':(o.near&&o.phase==='assigned'?'On its way to you…':names[o.phase]||o.phase),'state'));top.append(txt);card.append(top);
  const metrics=el('div',undefined,'metrics');
  if(o.paid)metrics.append(block('Paid',fmt(o.price)));
  if(o.site)metrics.append(block(o.near?'Delivery':'Pickup',o.site));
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
  else if(status.mapMode!=='off'&&(!o.near||o.phase==='active')&&!o.onboard&&!o.marker&&!o.markerHidden&&!o.markerFailed&&o.paid&&o.phase!=='uncertain'&&o.phase!=='failed'&&o.phase!=='relocating')card.append(el('p','Preparing map marker…','instruction'));
  if(status.message&&status.message.includes('No new charge')&&o.phase!=='relocating'&&status.message!==error&&status.message!==o.operationError)card.append(el('p',status.message,'request-error'));
  else if(status.message&&(!status.location||!o.marker)&&status.message!==error&&status.message!==o.operationError&&!['Vehicle ready. End tracking from this app.','Pickup reserved. Collect your vehicle at any time.','Returning vehicle. Please wait.'].includes(status.message))card.append(el('p',status.message,'message'));
  if(o.phase==='active'&&o.trackersClear!==undefined)card.append(el('p',o.trackersClear?'No tracker detected':'Tracker removal unconfirmed',o.trackersClear?'marker-status':'instruction'));
  if(o.phase==='active'&&o.siren)card.append(el('p',o.siren==='fitted'?'Siren ready: use the horn (L3)':'The game refused the siren on this car',o.siren==='fitted'?'marker-status':'instruction'));
  if(o.phase==='active'&&ARMOR[o.armor]){const weak=!!o.weak;card.append(el('p',weak&&o.armor!=='partial'?'Body and tires protected':ARMOR[o.armor],o.armor==='full'||o.armor==='standard'?'marker-status':'instruction'));if(weak)card.append(el('p',(o.armor==='full'?'Bulletproof glass fitted, but it can break.':'No bulletproof glass: windows can break.'),'instruction'))}
  
  if(o.phase==='assigned'&&!o.near)card.append(el('p','Approach to 150–180 m. Stay clear of the pickup area.','instruction'));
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
  if(o?.paid&&o.site&&!o.onboard&&(!o.near||o.phase==='active')&&!['relocating','uncertain','pending'].includes(o.phase)){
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
  if(!status?.locked)actions.append(button('catalogue','Browse vehicles',()=>setPage({page:'vehicles'}),'secondary'));
  if(error||requestUncertain||status?.locked||o?.markerFailed)actions.append(button('refresh','Check rental status',()=>rpc('status'),'secondary'));
  orderBody.append(actions);
 }
 initializeSelection(previous);
}
function wantedSignature(){return JSON.stringify([status?.wanted?.stars,policeKnow().join(),status?.wanted?.fee,status?.wanted?.busy,status?.wanted?.message,status?.locked,status?.order?.phase,Number(status?.wanted?.cooldown)>0,bank])}
function extractionSignature(){const x=status?.extraction;return JSON.stringify([!!x?.gps,x?.gps?.near,x?.gps?.m,x?.stage,x?.hover,x?.busy,x?.fee,x?.to,x?.message,x?.canBoard,x?.canCancel,Number(x?.cooldown)>0,status?.locked,status?.order?.phase,bank])}
function crateSignature(){const c=status?.[here()];return JSON.stringify([status?.clothes,c?.busy,c?.cancel,c?.text,c?.fee,c?.message,c?.ffSuppressed,c?.left,c?.choose,c?.taking,Number(c?.cooldown)>0,status?.locked,status?.order?.phase,bank])}
function confirmSignature(){return JSON.stringify([status?.order?.id,status?.order?.phase,status?.canOrder,status?.locked,!!status,Number(status?.cooldown)>0,bank,status?.feeLevel])}
function accept(r,force=false){
 if(!r||typeof r.state!=='string')return;
 if(r.openedFor)shortenSplash(r.openedFor);
 if(Number.isFinite(r.revision)&&r.revision<rev)return;
 if(Number.isFinite(r.revision))rev=r.revision;
 if(locationHint&&(!r.order||locationHint.id!==r.order.id||locationHint.phase!==r.order.phase||locationHint.site!==r.order.site||r.order.onboard))locationHint=null;
 if(r.location)locationHint=r.location;
 const first=!status;
 // Only the visible screen can need a redraw for this snapshot.
 const signature=nav.page==='home'?homeSignature:busy?null:
  nav.page==='confirm'?confirmSignature:nav.page==='wanted'?wantedSignature:
  nav.page==='extraction'?extractionSignature:nav.page==='crate'?crateSignature:null;
 const prior=signature&&signature();
 status=r;
 if(Number.isFinite(r.extraction?.cooldown))extractionEnd=Date.now()+r.extraction.cooldown*1000;
 for(const k in crateEnds)if(Number.isFinite(r[k]?.cooldown))crateEnds[k]=Date.now()+r[k].cooldown*1000;
 if(Number.isFinite(r.wanted?.cooldown))wantedEnd=Date.now()+r.wanted.cooldown*1000;
 if(Number.isFinite(r.cooldown))cooldownEnd=Date.now()+r.cooldown*1000;if(typeof r.bank==='number')bank=r.bank;balance();updateHome();refreshRentalControls();
 if(nav.page==='home'&&prior!==homeSignature()){const key=raw?currentKey:document.activeElement?.dataset?.key||'';currentKey=first?'':key;renderPage()}
 if(!busy&&nav.page==='order')renderOrder(force);
 if(nav.page!=='home'&&signature&&prior!==signature())renderPage();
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
  else if(nav.page==='confirm'||nav.page==='wanted'||nav.page==='extraction'||nav.page==='crate')renderPage();
  else refreshRentalControls();
 }
}
// Never retried: the service answers once and the page follows its status.
async function clearWanted(){if(busy||!wantedReady())return;await rpc('wanted','CONFIRM_WANTED',status.wanted.fee)}
async function callExtraction(){if(busy||!extractionReady())return;await rpc('extraction','CONFIRM_EXTRACTION',status.extraction.fee)}
async function orderCrate(){if(busy||!crateReady())return;const kit=nav.kit;if(!kit)return;await rpc(nav.outfits?'outfit':'crate','CONFIRM_CRATE',status[here()].fee,kit)}
async function openOrders(){setPage({page:'order'});await rpc('status')}
async function rent(v){
 if(busy||left()>0||clockPending()||orderBlocked()){refreshRentalControls();return;}
 // Send only the new model and quoted price; no replacement or deletion.
 const pay=buttons().find(n=>n.dataset.key==='pay');
 if(pay){pay.textContent='Submitting rental…';pay.disabled=true}
 const r=await rpc('rent',v.id,'CONFIRM_RENT_RC16',priceOf(v));
 if(!r||r.state!=='ok')return; // visible error remains on the confirmation screen
 setPage({page:'order'});
 // One bounded compatibility refresh; never resubmit a rental.
 if(status?.order?.phase==='paying'&&!payTimer){
  payTimer=setTimeout(()=>{payTimer=0;if(nav.page==='order'&&!busy&&status?.order?.phase==='paying')rpc('status')},1600)
 }
}
// Asks GitHub for the latest official release, at most once an hour. Only its tag is
// read; the service compares it. No connection: nothing is shown and nothing else changes.
async function checkUpdate(){
 if(typeof fetch!=='function')return;
 let stop;
 try{
  let old=null;try{old=JSON.parse(localStorage.getItem('cia_update'))}catch(_){}
  const age=Date.now()-Number(old?.at);
  let tag=typeof old?.tag==='string'?old.tag:'';
  if(!(age>=0&&age<3600000)){
   const keep=()=>{try{localStorage.setItem('cia_update',JSON.stringify({at:Date.now(),tag}))}catch(_){}};
   keep();
   const abort=new AbortController();stop=setTimeout(()=>abort.abort(),8000);
   const r=await fetch('https://api.github.com/repos/Donutake/cia-services/releases/latest',{signal:abort.signal,credentials:'omit',referrerPolicy:'no-referrer',cache:'no-store'});
   if(!r.ok)throw Error('HTTP '+r.status);
   const found=(await r.json())?.tag_name;
   if(typeof found!=='string'||found.length>24)throw Error('No version');
   tag=found;keep();
  }
  if(tag)await phone.call('cia.services.latest',tag);
 }catch(e){trace('UPDATE CHECK '+String(e))}
 finally{clearTimeout(stop)}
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
setInterval(()=>{if(document.hidden)return;refreshWanted();const n=left();if(n>0)expiryChecked=false;if(clockPending()&&!busy&&!expiryChecked){expiryChecked=true;rpc('status')}if(n===lastLeft)return;if(nav.page==='home')updateHome();const prev=lastLeft;lastLeft=n;refreshRentalControls();if(n===0&&prev>0){updateHome();if(nav.page==='order'&&!busy)renderOrder(true)}},1000);
renderPage();trace('NAV '+(raw?'raw':'sdk'));
if(phone&&typeof phone.call==='function'){
 Promise.resolve().then(()=>phone.call('money.get')).then(r=>{if(r&&typeof r.bank==='number'&&!status?.order?.paid){bank=r.bank;balance()}}).catch(()=>{});
 rpc('status');
 checkUpdate();
}
})();
