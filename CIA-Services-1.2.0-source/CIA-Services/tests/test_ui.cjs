const fs=require('fs'),vm=require('vm'),assert=require('assert');
let root,active;
class Node{
 constructor(tag){this.tagName=tag;this.children=[];this.style={};this.dataset={};this.className='';this._text='';this.disabled=false;this.hidden=false;this.events={};this.classList={toggle:(c,on)=>{let a=this.className.split(' ').filter(x=>x&&x!==c);if(on)a.push(c);this.className=a.join(' ')}}}
 set textContent(x){this._text=String(x);this.children=[]}
 get textContent(){return this._text+' '+this.children.map(x=>x.textContent).join(' ')}
 get lastChild(){return this.children.at(-1)}
 append(...nodes){this.children.push(...nodes)}
 replaceChildren(...nodes){this.children=nodes}
 addEventListener(k,f){this.events[k]=f}
 click(){if(!this.disabled){active=this;this.onclick?.()}}
 scrollIntoView(){}
 getBoundingClientRect(){
  const nodes=walk(root).filter(n=>n.tagName==='button'&&n.dataset.key);const i=nodes.indexOf(this);
  const grid=this.className.includes('vehicle-card');
  const left=grid?(i%2)*155:0,top=grid?Math.floor(i/2)*148+150:i*54;
  return {left,top,width:grid?150:300,height:grid?145:48}
 }
 querySelectorAll(s){if(s==='button[data-key]')return walk(this).filter(n=>n.tagName==='button'&&n.dataset.key);if(s[0]==='.')return walk(this).filter(n=>n.className.split(' ').includes(s.slice(1)));return []}
 querySelector(s){return this.querySelectorAll(s)[0]||null}
}
const walk=n=>[n,...n.children.flatMap(walk)],key=(k)=>walk(root).find(n=>n.dataset.key===k),sel=()=>root.querySelector('.lm-focus')?.dataset.key;
const openFleet=()=>{if(!root.querySelector('.vehicle-card'))key('vehicles').click()};
const flush=()=>new Promise(r=>setImmediate(r));
async function run(raw,initialOrder,refusal){
 root=new Node('main');active=null;
 let fees={prices:{rhino:6000,lazer:5000,buzzard:4000,apc:3000,shamal:3000,nimbus:3000,dodo:3000},feeLevel:3,feeLevels:8,};
 const events={},handlers={};let mapMode="standard";let rentals=0,returns=0,gps=0,closed=false,revision=0,order=initialOrder?{...initialOrder,token:1,canOrder:true,canEnd:true}:null,cooldown=0,attempt=0;
 const doc={documentElement:new Node('html'),getElementById:id=>id==='shop'?root:null,createElement:t=>new Node(t),get activeElement(){return active}};
 function response(){return {mapMode,revision,...fees,state:'ok',order,canOrder:!order||order.canOrder!==false,bank:100000,cooldown,locked:false,message:order?.site?'Pickup reserved.':''}}
 const phone={version:raw?'0.3.0':'0.2.0',log(){},on(n,f){handlers[n]=f},close(){closed=true},async call(fn,...args){
  if(fn==='money.get')return {bank:100000};
  if(fn.endsWith('.rent')){
   assert.equal(args[1],'CONFIRM_RENT_RC16');
   assert.equal(args[0],'apc');assert.equal(args[2],fees.prices.apc);
   assert.equal(args.length,3);
   attempt++;
   if(refusal&&attempt===1){
    if(refusal==='transport')throw Error('Bridge timeout');
    if(refusal==='fee')fees={prices:{...fees.prices,apc:4000},feeLevel:4,feeLevels:8};
    return {...response(),state:'error',message:'No compatible pickup. No charge.'};
   }
   rentals++;revision++;
   order={token:2,id:args[0],name:'Hauners APC',phase:'paying',paid:false,price:3000,canOrder:false};
  }
  if(fn.endsWith('.dispatch'))throw Error('Extra action forbidden');
  if(fn.endsWith('.clearmap')){assert.equal(mapMode,'standard');order={...order,marker:false,markerHidden:true,gpsSet:false};revision++;}
  if(fn.endsWith('.showmap')){assert.equal(mapMode,'standard');order={...order,marker:true,markerHidden:false};revision++;}
  if(fn.endsWith('.changepickup')){assert.equal(args[0],order.site);order={...order,site:'Point 10',marker:true};revision++;}

  if(fn.endsWith('.gps'))throw Error('Forbidden native GPS RPC');
  if(fn.endsWith('.locate')){gps++;assert(order?.paid);return {...response(),location:{id:order.id,phase:order.phase,site:order.site,distance:'3.7 km',bearing:'NE',marker:mapMode==='standard'},message:'Follow the pickup pin. Set GPS manually on the map. 3.7 km NE.'}}
  if(fn.endsWith('.return'))throw Error('Legacy deletion forbidden');
  if(fn.endsWith('.endrental')){assert(args[0]==='CONFIRM_END_RC16'&&args[1]===order.token);returns++;revision++;order=null}
  return response()
 }};
 if(raw)phone.raw=false;
 const ctx={document:doc,window:{phone},addEventListener:(k,f)=>events[k]=f,Intl,Math,Number,String,Promise,JSON,Date,setTimeout:()=>1,clearTimeout:()=>{},setInterval:()=>1};
 vm.createContext(ctx);const base='source/CIA Services/payload/scripts/phone_kit/apps/cia-services/';
 vm.runInContext(fs.readFileSync(base+'catalog.js','utf8'),ctx);vm.runInContext(fs.readFileSync(base+'app.js','utf8'),ctx);await flush();
 assert.equal(doc.documentElement.lang,'en');assert(!root.querySelector('.vehicle-card')&&key('crate')&&key('vehicles').textContent.includes('€3,000'));
 openFleet();assert.equal(root.querySelectorAll('.vehicle-card').length,12);assert.deepEqual(root.querySelectorAll('.group').map(n=>n.textContent.trim()),['Military','Armored','Unmarked police','Air']);
 assert(root.textContent.includes('€6,000')&&root.textContent.includes('€5,000')&&root.textContent.includes('€4,000')&&root.textContent.includes('€3,000'));
 assert(!root.textContent.includes('location')&&!root.textContent.includes('Commander'));
 assert.equal(phone.raw,raw?true:undefined);
 if(initialOrder){
  if(raw)handlers.pad('b',false);else events['phone-back']({preventDefault(){}});
  assert(key('orders').textContent.includes(initialOrder.name)&&key('orders').textContent.includes('Point 09'));
  key('orders').click();await flush();
  assert(key('gps')&&key('catalogue')&&key('gps').textContent.startsWith('Locate '));assert.equal(gps,0);
  key('gps').click();await flush();assert.equal(gps,1);assert(root.textContent.includes('3.7 km NE away')&&root.textContent.includes('Set your GPS manually'));
  key('catalogue').click();key('vehicle-apc').click();
  assert(root.textContent.includes('Your current vehicle stays in the world')&&root.textContent.includes('Only the new rental will be tracked')&&key('pay'));
 }else if(raw){assert.equal(sel(),'vehicle-rhino');handlers.pad('right',false);assert.equal(sel(),'vehicle-apc');handlers.pad('a',false)}else key('vehicle-apc').click();
 assert(key('pay')&&!key('buy')&&!key('dispatch'));assert(root.textContent.includes('Rental fee')&&root.textContent.includes('€3,000')&&root.textContent.includes('Fee level 3 of 8'));
 const pay=key('pay');assert(pay.textContent.includes('Rent for'));pay.click();pay.click();
 assert(pay.textContent.includes('Submitting rental'));await flush();
 if(refusal){
  assert.equal(rentals,0);assert(root.querySelector('.request-error'));assert(root.textContent.includes(refusal==='transport'?'Check rental status':'No charge'));
  if(refusal==='transport'){assert(!key('pay')&&key('check'));key('check').click();await flush()}
  assert(key('pay')&&!key('pay').disabled);if(refusal==='fee')assert(key('pay').textContent.includes('Rent for €4,000')&&root.textContent.includes('Fee level 4 of 8'));
  key('pay').click();await flush();
 }
 assert.equal(rentals,1);
 assert(root.textContent.includes('Confirming payment')&&!root.textContent.includes('Replacing rental'));
 revision++;order={token:2,id:'apc',name:'Hauners APC',price:3000,phase:'assigned',site:'Point 09',marker:true,paid:true,canOrder:true,canEnd:true};cooldown=298;handlers.cia_services_status(response());
 assert(key('gps')&&!key('dispatch')&&!key('recalculate'));assert(root.textContent.includes('Standard pickup marker on map')&&root.textContent.includes('Point 09'));assert(root.querySelector('.cooldown-count'));
 const beforeGPS=gps;key('gps').click();await flush();assert.equal(gps,beforeGPS+1);
 assert(key('clearmap'));key('clearmap').click();await flush();assert(key('showmap')&&root.textContent.includes('Map pin hidden'));
 key('showmap').click();await flush();assert(key('clearmap')&&!key('showmap'));
 order={...order,canChangePickup:true};revision++;handlers.cia_services_status(response());assert(key('changepickup'));
 key('changepickup').click();await flush();assert(root.textContent.includes('Point 10')&&rentals===1);

 mapMode='off';revision++;order={...order,marker:false};handlers.cia_services_status(response());
 assert(root.textContent.includes('Map markers disabled')&&!root.textContent.includes('Preparing map marker'));
 key('gps').click();await flush();assert(root.textContent.includes('3.7 km NE away'));
 mapMode='standard';revision++;order={...order,marker:true};handlers.cia_services_status(response());

 revision++;order={...order,phase:'active',onboard:true,marker:false,trackersClear:true};handlers.cia_services_status(response());
 assert(!key('gps')&&key('end-rental')&&root.textContent.includes('Map marker hidden while in use')&&root.textContent.includes('No tracker detected'));
 revision++;order={...order,onboard:false,marker:true,operationError:'Delivery needs attention. No new charge.'};handlers.cia_services_status(response());
 assert(key('gps')&&key('end-rental')&&root.querySelector('.request-error'));
 key('end-rental').click();assert(key('confirm-end')&&root.textContent.includes('vehicle will remain in the world'));
 key('cancel-end').click();assert(key('end-rental'));key('end-rental').click();key('confirm-end').click();await flush();assert.equal(returns,1);assert(!key('end-rental'));
 if(raw){handlers.pad('b',false);assert(key('vehicles')&&key('orders'));handlers.pad('b',false);assert(closed)}
 else {let prevented=false;events['phone-back']({preventDefault:()=>{prevented=true}});assert(prevented&&key('vehicles')&&key('orders'))}
}
async function testCooldown(old,raw){
 root=new Node('main');active=null;
 let time=1000000,tick,requests=0,revision=1;
 const handlers={},order=old?{id:'rhino',name:'Hauners Rhino Tank',phase:'active',paid:true,price:5000,site:'Point 05',canOrder:true,canEnd:true,token:1,marker:true}:null;
 const doc={documentElement:new Node('html'),getElementById:id=>id==='shop'?root:null,createElement:t=>new Node(t),get activeElement(){return active}};
 let cooldown=300;
 const phone={version:raw?'0.3.0':'0.2.0',on(n,f){handlers[n]=f},log(){},async call(fn,...a){
  if(fn==='money.get')return {bank:80000};
  if(fn.endsWith('.rent')){requests++;assert.equal(a.length,3);return {revision:++revision,state:'ok',order:{id:'apc',phase:'paying',canOrder:false},cooldown:0,bank:80000};}
  return {revision,prices:{rhino:6000,lazer:5000,buzzard:4000,apc:3000,shamal:3000,nimbus:3000,dodo:3000},feeLevel:3,feeLevels:8,state:'ok',order,canOrder:true,bank:80000,cooldown,locked:false};
 }};
 if(raw)phone.raw=false;
 const ctx={document:doc,window:{phone},addEventListener(){},Intl,Math,Number,String,Promise,JSON,Date:{now:()=>time},setTimeout:()=>1,clearTimeout(){},setInterval:f=>{tick=f;return 1}};
 vm.createContext(ctx);const base='source/CIA Services/payload/scripts/phone_kit/apps/cia-services/';
 vm.runInContext(fs.readFileSync(base+'catalog.js','utf8'),ctx);vm.runInContext(fs.readFileSync(base+'app.js','utf8'),ctx);await flush();
 assert(key('vehicles').textContent.includes('Next rental in 05:00'));openFleet();
 const card=key('vehicle-apc');card.click();
 const pay=key('pay');assert(pay.disabled&&pay.textContent.includes('05:00'));
 pay.click();await flush();assert.equal(requests,0);
 // Opening another page or staying on the confirmation page does not reset time.
 time+=1000;tick();assert.equal(key('pay'),pay);assert(pay.textContent.includes('04:59')&&pay.disabled);
 time+=298000;tick();assert(pay.textContent.includes('00:01')&&pay.disabled);
 cooldown=0;time+=1000;tick();await flush();const unlocked=key('pay');assert(!unlocked.disabled&&unlocked.textContent.includes('Rent for'));
 unlocked.click();await flush();assert.equal(requests,1);
}
// The opening screen lasts 1.5 s, takes no key but Back, and never delays the status.
async function testSplash(){
 root=new Node('main');active=null;const splash=new Node('div'),timers=[],handlers={},calls=[];let removed=false,closed=false;splash.remove=()=>{removed=true};
 const doc={documentElement:new Node('html'),getElementById:id=>id==='shop'?root:splash,createElement:t=>new Node(t),get activeElement(){return active}};
 const phone={version:'0.3.0',raw:false,on(n,f){handlers[n]=f},log(){},close(){closed=true},async call(fn){calls.push(fn);return fn==='money.get'?{bank:1}:{revision:1,state:'ok',order:null,canOrder:true,bank:1,cooldown:0,openedFor:.9}}};
 const ctx={document:doc,window:{phone},addEventListener(){},Intl,Math,Number,String,Promise,JSON,Date,setTimeout:(f,ms)=>timers.push({f,ms}),clearTimeout(){},setInterval:()=>1};
 vm.createContext(ctx);const base='source/CIA Services/payload/scripts/phone_kit/apps/cia-services/';
 vm.runInContext(fs.readFileSync(base+'catalog.js','utf8'),ctx);vm.runInContext(fs.readFileSync(base+'app.js','utf8'),ctx);await flush();
 assert(calls.includes('cia.services.status'));assert.equal(timers[0].ms,1500);assert(timers.some(t=>Math.round(t.ms)===600),'time already waited counts');
 handlers.pad('a',false);key('vehicles').click();assert(!root.querySelector('.vehicle-card')&&key('vehicles'));
 handlers.pad('b',false);assert(closed);
 timers[0].f();timers.at(-1).f();assert(removed);openFleet();key('vehicle-apc').click();assert(key('pay'));
 console.log('OK opening screen: 1.5 s, status loads behind it, no accidental choice');
}
// Balance unknown: no fee is invented and nothing can be ordered.
async function testNoFee(){
 root=new Node('main');active=null;let rents=0;const handlers={};
 const doc={documentElement:new Node('html'),getElementById:id=>id==='shop'?root:null,createElement:t=>new Node(t),get activeElement(){return active}};
 const phone={version:'0.3.0',raw:false,on(n,f){handlers[n]=f},log(){},async call(fn){if(fn.endsWith('.rent'))rents++;return fn==='money.get'?{}:{revision:1,state:'ok',order:null,canOrder:true,cooldown:0}}};
 const ctx={document:doc,window:{phone},addEventListener(){},Intl,Math,Number,String,Promise,JSON,Date,setTimeout:()=>1,clearTimeout(){},setInterval:()=>1};
 vm.createContext(ctx);const base='source/CIA Services/payload/scripts/phone_kit/apps/cia-services/';
 vm.runInContext(fs.readFileSync(base+'catalog.js','utf8'),ctx);vm.runInContext(fs.readFileSync(base+'app.js','utf8'),ctx);await flush();
 openFleet();key('vehicle-apc').click();assert(key('pay').disabled&&root.textContent.includes('Balance unavailable')&&!root.textContent.includes('undefined'));key('pay').click();await flush();assert.equal(rents,0);
 handlers.cia_services_status({revision:2,state:'ok',order:null,canOrder:true,cooldown:0,bank:9000,feeLevel:1,feeLevels:8,prices:{apc:1500}});
 assert(!key('pay').disabled&&key('pay').textContent.includes('Rent for €1,500'));
 console.log('OK fees come from the service only; unknown balance blocks the order');
}
// Wanted level, crate and extraction: stars, fee and wait come from the service; one request per press.
async function testServices(){
 root=new Node('main');active=null;const sent=[],handlers={};let tick,time=1e6,rev=1;
 let wanted={stars:0,fee:7000,cooldown:0,busy:false},order=null,extraction,crate,outfits,clothes;
 const doc={documentElement:new Node('html'),getElementById:id=>id==='shop'?root:null,createElement:t=>new Node(t),get activeElement(){return active}};
 const answer=()=>({revision:++rev,state:'ok',order,canOrder:true,cooldown:0,bank:80000,feeLevel:3,feeLevels:8,prices:{apc:3000},wanted,extraction,crate,outfits,clothes});
 const phone={version:'0.3.0',raw:false,on(n,f){handlers[n]=f},log(){},async call(fn,...a){if(fn==='money.get')return {};if(!fn.endsWith('.status'))sent.push([fn,...a]);if(fn.endsWith('.wanted'))wanted={...wanted,busy:true};return answer()}};
 const ctx={document:doc,window:{phone},addEventListener(){},Intl,Math,Number,String,Promise,JSON,Date:{now:()=>time},setTimeout:()=>1,clearTimeout(){},setInterval:f=>{tick=f;return 1}};
 vm.createContext(ctx);const base='source/CIA Services/payload/scripts/phone_kit/apps/cia-services/';
 vm.runInContext(fs.readFileSync(base+'catalog.js','utf8'),ctx);vm.runInContext(fs.readFileSync(base+'app.js','utf8'),ctx);await flush();
 assert(key('wanted').textContent.includes('Not wanted')&&key('wanted').textContent.includes('€7,000'));
 key('wanted').click();await flush();assert(root.textContent.includes('Fee level 3 of 8'));handlers.cia_services_status({...answer(),bank:1200000,feeLevel:8});assert(root.textContent.includes('Fee level 8 of 8'));handlers.cia_services_status({...answer(),wanted:{...wanted,known:['outfit','vehicle']}});assert(root.textContent.includes('Still recognised')&&root.textContent.includes('know your outfit, vehicle')&&!key('wanted-pay').disabled);handlers.cia_services_status(answer());assert(key('wanted-pay').disabled&&key('wanted-pay').textContent.trim()==='No stars to clear');
 wanted={...wanted,stars:3};handlers.cia_services_status(answer());assert(root.textContent.includes('★★★ wanted')&&!key('wanted-pay').disabled);
 key('wanted-pay').click();await flush();assert.deepEqual(sent,[['cia.services.wanted','CONFIRM_WANTED',7000]]);assert(key('wanted-pay').disabled);
 wanted={stars:0,fee:7000,cooldown:600,busy:false,message:'Wanted level cleared. Fee: 7000.'};handlers.cia_services_status(answer());
 assert(root.textContent.includes('Wanted level cleared')&&root.textContent.includes('Available in 10:00')&&key('wanted-pay').disabled);
 time+=60000;tick();assert(root.textContent.includes('Available in 09:00')&&key('wanted-pay').textContent.trim()==='Available in 09:00');
 key('cancel-wanted').click();assert(key('wanted').textContent.includes('Available in 09:00'));
 assert(key('crate').textContent.includes('Unavailable'));
 crate={fee:1200,cooldown:0,busy:false,kits:[{id:'explosives',name:'Explosives',items:['GLR40','H-AT RPG']},{id:'stealth',name:'Stealth',quiet:true,items:['Duke 556','Laird 350']}]};handlers.cia_services_status(answer());
 assert(key('crate').textContent.includes('€1,200')&&key('crate').textContent.includes('50 to 80 m'));
 key('crate').click();await flush();
 crate={...crate,message:'All weapons taken.',ffSuppressed:true};handlers.cia_services_status(answer());assert(root.querySelector('.ff-receipt'));
 crate={...crate,ffSuppressed:false};handlers.cia_services_status(answer());assert(!root.querySelector('.ff-receipt'));
 crate={...crate,message:undefined};handlers.cia_services_status(answer());assert(root.textContent.includes('Fee level 3 of 8')&&root.textContent.includes('Duke 556, Laird 350')&&!key('crate-take')&&!key('crate-order'));key('kit-explosives').click();assert(root.textContent.includes('Explosives: GLR40, H-AT RPG')&&!root.textContent.includes('Suppressors'));key('cancel-crate').click();key('kit-stealth').click();assert(root.textContent.includes('Suppressors'));key('crate-order').click();await flush();
 assert.deepEqual(sent.at(-1),['cia.services.crate','CONFIRM_CRATE',1200,'stealth']);
 crate={...crate,message:'No clear place around you. No charge.',failed:true};handlers.cia_services_status(answer());assert(root.textContent.includes('No clear place')&&!root.textContent.includes('Payment')&&key('crate-order')&&key('cancel-crate'),'a message replaces the facts, both buttons stay');
 crate={...crate,message:undefined,failed:false};
 crate={...crate,busy:true,text:'Delivering the crate…'};handlers.cia_services_status(answer());assert(!key('crate-order')&&root.textContent.includes('Delivering the crate'));
 crate={...crate,cancel:true,text:'On its way: slow down to get it'};handlers.cia_services_status(answer());assert(root.textContent.includes('slow down'));key('crate-cancel').click();await flush();assert.equal(sent.at(-1)[0],'cia.services.cancelcrate');
 crate={...crate,cancel:false,busy:false,cooldown:300,kit:'Stealth',left:['Duke 556'],distance:60,bearing:'NE',message:'Weapons crate delivered 60 m NE of you. Fee: 1200.'};handlers.cia_services_status(answer());
 assert(root.textContent.includes('Stealth, still inside: Duke 556')&&root.textContent.includes('Waiting 60 m NE of you'));key('crate-new').click();assert(key('kit-stealth')&&!key('crate-new'));key('kit-stealth').click();assert(key('crate-order').disabled&&root.textContent.includes('left behind'));key('cancel-crate').click();key('cancel-crate').click();key('crate').click();await flush();
 key('crate-take').click();await flush();assert.equal(sent.at(-1)[0],'cia.services.takeweapons');crate={...crate,choose:['Duke 556']};handlers.cia_services_status(answer());key('crate-take-0').click();await flush();assert.deepEqual(sent.at(-1),['cia.services.takeweapons','Duke 556']);
 crate={...crate,left:undefined,message:'All weapons taken.'};handlers.cia_services_status(answer());assert(!key('crate-take')&&root.textContent.includes('Available in 05:00'));
 key('cancel-crate').click();
 {const kept=crate;crate={...kept,busy:false,cooldown:0,left:undefined,kit:undefined,message:undefined};outfits={fee:1000,cooldown:0,busy:false,kits:[{id:'police',name:'Police',items:['Officer uniform']}]};clothes={busy:false};handlers.cia_services_status(answer());
 assert(key('outfits').textContent.includes('€1,000'));key('outfits').click();await flush();assert(root.textContent.includes('Outfit crate')&&!key('kit-stealth')&&!key('own-clothes'));
 key('kit-police').click();assert(root.textContent.includes('Kept, free to get back')&&key('crate-order').textContent.includes('€1,000'));key('crate-order').click();await flush();assert.deepEqual(sent.at(-1),['cia.services.outfit','CONFIRM_CRATE',1000,'police']);
 // Each crate has its own wait: one on its way or used does not stop the other.
 outfits={...outfits,cooldown:240,left:['Officer uniform'],kit:'Police',distance:60,bearing:'N'};handlers.cia_services_status(answer());assert(root.textContent.includes('Available in 04:00'));key('cancel-crate').click();key('cancel-crate').click();key('outfits').click();await flush();key('crate-take').click();await flush();assert.equal(sent.at(-1)[0],'cia.services.takeoutfit');key('cancel-crate').click();key('crate').click();await flush();key('kit-stealth').click();assert(!key('crate-order').disabled&&!root.textContent.includes('Available in'));key('cancel-crate').click();key('cancel-crate').click();outfits={...outfits,cooldown:0,left:undefined};handlers.cia_services_status(answer());key('outfits').click();await flush();key('kit-police').click();

 key('cancel-crate').click();clothes={wearing:'Police',busy:false};handlers.cia_services_status(answer());assert(root.textContent.includes('Wearing: Police'));key('own-clothes').click();await flush();assert.equal(sent.at(-1)[0],'cia.services.ownclothes');
 clothes={busy:false,message:'You are wearing your own clothes again.'};handlers.cia_services_status(answer());assert(!key('own-clothes')&&root.textContent.includes('own clothes again'));key('cancel-crate').click();assert(key('outfits')&&key('crate').textContent.includes('Weapons'));crate=kept;clothes=undefined;outfits=undefined;handlers.cia_services_status(answer())}
 assert(key('extraction').textContent.includes('Unavailable'));
 extraction={fee:7000,cooldown:0,busy:false,canBoard:false,canCancel:false};handlers.cia_services_status(answer());
 key('extraction').click();await flush();assert(key('extraction-call').disabled&&key('extraction-call').textContent.includes('Set a GPS point')&&root.textContent.includes('None: set a GPS point'));
 extraction={...extraction,gps:{m:90,near:true}};handlers.cia_services_status(answer());assert(key('extraction-call').disabled&&key('extraction-call').textContent.includes('too close'));
 extraction={...extraction,gps:{m:3240,near:false}};handlers.cia_services_status(answer());assert(!key('extraction-call').disabled&&root.textContent.includes('Your GPS point, 3.2 km'));
 key('cancel-extraction').click();await flush();
 assert(key('extraction').textContent.includes('Ready')&&key('extraction').textContent.includes('€7,000'));
 key('extraction').click();await flush();key('extraction-call').click();await flush();
 assert.deepEqual(sent.at(-1),['cia.services.extraction','CONFIRM_EXTRACTION',7000]);
 extraction={...extraction,busy:true,stage:'board',text:'Helicopter waiting for you',to:'your GPS point',canBoard:true,canCancel:true};handlers.cia_services_status(answer());
 assert(!key('extraction-call')&&root.textContent.includes('Destination: your GPS point'));
 key('extraction-board').click();await flush();assert.equal(sent.at(-1)[0],'cia.services.board');
 key('extraction-cancel').click();await flush();assert.equal(sent.at(-1)[0],'cia.services.recall');
 extraction={fee:7000,cooldown:600,busy:false,message:'Extraction complete. Fee: 7000.'};handlers.cia_services_status(answer());
 assert(root.textContent.includes('Extraction complete')&&root.textContent.includes('Available in 10:00')&&key('extraction-call').disabled);
 console.log('OK wanted level, weapons crate and extraction screens');
}
// Home: every service in one press; Back returns to where the player was; the rental card follows the service.
async function testHome(){
 root=new Node('main');active=null;const handlers={};let order=null,rev=1;
 const doc={documentElement:new Node('html'),getElementById:id=>id==='shop'?root:null,createElement:t=>new Node(t),get activeElement(){return active}};
 const answer=()=>({revision:++rev,state:'ok',order,canOrder:true,cooldown:0,bank:80000,feeLevel:3,feeLevels:8,prices:{rhino:6000,apc:3000},wanted:{stars:2,fee:7000,cooldown:0},extraction:{fee:5000,cooldown:0},crate:{fee:1200,cooldown:0,kits:[{id:'stealth',name:'Stealth',quiet:true,items:['Duke 556','Laird 350']}]}});
 const phone={version:'0.3.0',raw:false,on(n,f){handlers[n]=f},log(){},async call(fn){return fn==='money.get'?{}:answer()}};
 const ctx={document:doc,window:{phone},addEventListener(){},Intl,Math,Number,String,Promise,JSON,Date,setTimeout:()=>1,clearTimeout(){},setInterval:()=>1};
 vm.createContext(ctx);const base='source/CIA Services/payload/scripts/phone_kit/apps/cia-services/';
 vm.runInContext(fs.readFileSync(base+'catalog.js','utf8'),ctx);vm.runInContext(fs.readFileSync(base+'app.js','utf8'),ctx);await flush();
 const press=k=>handlers.pad(k,false);
 assert.equal(sel(),'vehicles');assert(key('crate').textContent.includes('€1,200'));
 const seen=[sel()];for(let i=0;i<3;i++){press('down');seen.push(sel())}
 assert.deepEqual(seen,['vehicles','crate','wanted','extraction']);press('down');assert.equal(sel(),'extraction');
 for(let i=0;i<4;i++)press('up');assert.equal(sel(),'orders');
 press('down');press('a');press('right');assert.equal(sel(),'vehicle-apc');press('a');assert(key('pay'));
 press('b');assert(!key('vehicle-landstalker'));key('vehicle-stanier').click();assert(root.textContent.includes('Unmarked police sedan')&&root.textContent.includes('no markings')&&root.textContent.includes('The windows can break')&&root.textContent.includes('horn (L3)'));press('b');key('vehicle-apc').click();assert(!root.textContent.includes('windows can break'));
 press('b');assert.equal(sel(),'vehicle-apc');press('b');assert(key('crate'));
 press('down');press('a');await flush();assert(root.textContent.includes('Stealth')&&root.textContent.includes('Duke 556, Laird 350'));press('b');assert(key('crate'));
 press('down');assert.equal(sel(),'crate');
 order={token:1,id:'apc',name:'Hauners APC',phase:'assigned',paid:true,price:3000,site:'Point 05'};handlers.cia_services_status(answer());
 assert.equal(sel(),'crate','the choice does not jump when the rental changes');
 assert(key('orders').textContent.includes('Awaiting collection')&&key('orders').textContent.includes('Pickup: Point 05'));
 order={token:2,id:'stanier',name:'Vapid Stanier G2',phase:'assigned',paid:true,price:3000,site:'Near you',near:true};handlers.cia_services_status(answer());key('orders').click();await flush();
 assert(root.textContent.includes('On its way to you')&&root.textContent.includes('Delivery')&&!root.textContent.includes('Approach to 150'));
 order={...order,phase:'active',armor:'full',weak:true,siren:'fitted'};handlers.cia_services_status(answer());assert(root.textContent.includes('Body and tires protected')&&root.textContent.includes('Siren ready: use the horn (L3)'));
 order={...order,siren:'none'};handlers.cia_services_status(answer());assert(root.textContent.includes('refused the siren'));
 order={...order,id:'patriot',weak:false,siren:undefined};handlers.cia_services_status(answer());assert(root.textContent.includes('Armor fitted: body, glass and tires')&&!root.textContent.includes('can break'));
 console.log('OK home page, Back path and live rental card');
}
async function testUpdate(){
 const base='source/CIA Services/payload/scripts/phone_kit/apps/cia-services/',store={};let time=1e9,asked=0,reply=()=>({ok:true,json:async()=>({tag_name:'v1.2.0'})});
 async function open(extra={}){
  root=new Node('main');active=null;const sent=[],handlers={};let update,rev=1;
  const doc={documentElement:new Node('html'),getElementById:id=>id==='shop'?root:null,createElement:t=>new Node(t),get activeElement(){return active}};
  const answer=()=>({revision:++rev,state:'ok',order:null,canOrder:true,cooldown:0,bank:80000,prices:{apc:3000},update});
  const phone={version:'0.3.0',raw:false,on(n,f){handlers[n]=f},log(){},async call(fn,...a){if(fn==='money.get')return {};if(fn.endsWith('.latest')){sent.push(a[0]);return {state:'ok'}}return answer()}};
  const ctx={document:doc,window:{phone},addEventListener(){},Intl,Math,Number,String,Promise,JSON,Error,AbortController,Date:{now:()=>time},setTimeout:()=>1,clearTimeout(){},setInterval:()=>1,
   localStorage:{getItem:k=>store[k]??null,setItem:(k,v)=>{store[k]=v}},
   fetch:async url=>{asked++;assert.equal(url,'https://api.github.com/repos/Donutake/cia-services/releases/latest');return reply()},...extra};
  vm.createContext(ctx);for(const f of ['catalog.js','app.js'])vm.runInContext(fs.readFileSync(base+f,'utf8'),ctx);for(let i=0;i<5;i++)await flush();
  return {sent,show(u){update=u;handlers.cia_services_status(answer())}};
 }
 let p=await open();assert.deepEqual(p.sent,['v1.2.0']);assert(!root.querySelector('.update-note'));
 p.show({latest:'1.2.0',at:'github.com/Donutake/cia-services'});assert(root.querySelector('.update-note').textContent.includes('Update 1.2.0 is available')&&key('vehicles'));
 p.show(undefined);assert(!root.querySelector('.update-note'));
 p=await open();assert.equal(asked,1,'at most once an hour');assert.deepEqual(p.sent,['v1.2.0']);
 time+=3600001;reply=()=>{throw Error('offline')};p=await open();assert.equal(asked,2);assert.deepEqual(p.sent,[]);assert(key('vehicles')&&!root.querySelector('.request-error'));
 await open();assert.equal(asked,2,'a failure waits too');
 for(const bad of [{ok:false,status:403},{ok:true,json:async()=>({})},{ok:true,json:async()=>({tag_name:'x'.repeat(99)})}]){time+=3600001;reply=()=>bad;p=await open();assert.deepEqual(p.sent,[])}
 time+=3600001;reply=()=>({ok:true,json:async()=>({tag_name:'v1.2.0'})});p=await open({localStorage:undefined});assert.deepEqual(p.sent,['v1.2.0']);
 console.log('OK update check: hourly, silent when offline, note on the home page');
}
(async()=>{await testUpdate();await testHome();await testSplash();await testServices();await testNoFee();await run(true,undefined,'fee');await testCooldown(false,true);await testCooldown(true,false);await run(true);await run(false);const old={id:'rhino',name:'Hauners Rhino Tank',phase:'active',paid:true,price:5000,site:'Point 09',canOrder:true,canEnd:true,token:1,marker:true};await run(true,old);await run(false,old,'seated');await run(true,old,'transport');console.log('OK live 05:00 countdown, disabled confirmation, automatic unlock, English catalogue, euro labels, two confirmations, read-only location, new rental warning, End rental without deletion, no duplicate charge (raw/SDK)')})().catch(e=>{console.error(e);process.exit(1)});
