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
  const left=grid?((i-1)%2)*155:0,top=grid?Math.floor((i-1)/2)*148+150:i*54;
  return {left,top,width:grid?150:300,height:grid?145:48}
 }
 querySelectorAll(s){if(s==='button[data-key]')return walk(this).filter(n=>n.tagName==='button'&&n.dataset.key);if(s[0]==='.')return walk(this).filter(n=>n.className.split(' ').includes(s.slice(1)));return []}
 querySelector(s){return this.querySelectorAll(s)[0]||null}
}
const walk=n=>[n,...n.children.flatMap(walk)],key=(k)=>walk(root).find(n=>n.dataset.key===k),sel=()=>root.querySelector('.lm-focus')?.dataset.key;
const flush=()=>new Promise(r=>setImmediate(r));
async function run(raw,initialOrder,refusal){
 root=new Node('main');active=null;
 const events={},handlers={};let mapMode="standard";let rentals=0,returns=0,gps=0,closed=false,revision=0,order=initialOrder?{...initialOrder,token:1,canOrder:true,canEnd:true}:null,cooldown=0,attempt=0;
 const doc={documentElement:new Node('html'),getElementById:id=>id==='shop'?root:null,createElement:t=>new Node(t),get activeElement(){return active}};
 function response(){return {mapMode,revision,state:'ok',order,canOrder:!order||order.canOrder!==false,bank:100000,cooldown,locked:false,message:order?.site?'Pickup reserved.':''}}
 const phone={version:raw?'0.3.0':'0.2.0',log(){},on(n,f){handlers[n]=f},close(){closed=true},async call(fn,...args){
  if(fn==='money.get')return {bank:100000};
  if(fn.endsWith('.rent')){
   assert.equal(args[1],'CONFIRM_RENT_RC16');
   assert.equal(args[0],'apc');assert.equal(args[2],2000);
   assert.equal(args.length,3);
   attempt++;
   if(refusal&&attempt===1){
    if(refusal==='transport')throw Error('Bridge timeout');
    return {...response(),state:'error',message:'No compatible pickup. No charge.'};
   }
   rentals++;revision++;
   order={token:2,id:args[0],name:'Hauners APC',phase:'paying',paid:false,price:2000,canOrder:false};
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
 assert.equal(doc.documentElement.lang,'en');assert.equal(root.querySelectorAll('.vehicle-card').length,7);
 assert(root.textContent.includes('€5,000')&&root.textContent.includes('€4,000')&&root.textContent.includes('€3,000')&&root.textContent.includes('€2,000'));
 assert(!root.textContent.includes('location')&&!root.textContent.includes('Commander'));
 assert.equal(phone.raw,raw?true:undefined);
 if(initialOrder){
  key('orders').click();await flush();
  assert(key('gps')&&key('catalogue')&&key('gps').textContent.startsWith('Locate '));assert.equal(gps,0);
  key('gps').click();await flush();assert.equal(gps,1);assert(root.textContent.includes('3.7 km NE away')&&root.textContent.includes('Set your GPS manually'));
  key('catalogue').click();key('vehicle-apc').click();
  assert(root.textContent.includes('Your current vehicle stays in the world')&&root.textContent.includes('Only the new rental will be tracked')&&key('pay'));
 }else if(raw){assert.equal(sel(),'vehicle-rhino');handlers.pad('right',false);assert.equal(sel(),'vehicle-apc');handlers.pad('a',false)}else key('vehicle-apc').click();
 assert(key('pay')&&!key('buy')&&!key('dispatch'));assert(root.textContent.includes('Rental fee')&&root.textContent.includes('€2,000'));
 const pay=key('pay');assert(pay.textContent.includes('Rent for'));pay.click();pay.click();
 assert(pay.textContent.includes('Submitting rental'));await flush();
 if(refusal){
  assert.equal(rentals,0);assert(root.querySelector('.request-error'));assert(root.textContent.includes(refusal==='transport'?'Check rental status':'No charge'));
  if(refusal==='transport'){assert(!key('pay')&&key('check'));key('check').click();await flush()}
  assert(key('pay'));key('pay').click();await flush();
 }
 assert.equal(rentals,1);
 assert(root.textContent.includes('Confirming payment')&&!root.textContent.includes('Replacing rental'));
 revision++;order={token:2,id:'apc',name:'Hauners APC',price:2000,phase:'assigned',site:'Point 09',marker:true,paid:true,canOrder:true,canEnd:true};cooldown=298;handlers.cia_services_status(response());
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
 if(raw){handlers.pad('b',false);assert.equal(root.querySelectorAll('.vehicle-card').length,7);handlers.pad('b',false);assert(closed)}
 else {let prevented=false;events['phone-back']({preventDefault:()=>{prevented=true}});assert(prevented&&root.querySelectorAll('.vehicle-card').length===7)}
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
  return {revision,state:'ok',order,canOrder:true,bank:80000,cooldown,locked:false};
 }};
 if(raw)phone.raw=false;
 const ctx={document:doc,window:{phone},addEventListener(){},Intl,Math,Number,String,Promise,JSON,Date:{now:()=>time},setTimeout:()=>1,clearTimeout(){},setInterval:f=>{tick=f;return 1}};
 vm.createContext(ctx);const base='source/CIA Services/payload/scripts/phone_kit/apps/cia-services/';
 vm.runInContext(fs.readFileSync(base+'catalog.js','utf8'),ctx);vm.runInContext(fs.readFileSync(base+'app.js','utf8'),ctx);await flush();
 assert(root.textContent.includes('Rent in 05:00'));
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
 handlers.pad('a',false);key('vehicle-apc').click();assert.equal(root.querySelectorAll('.vehicle-card').length,7);
 handlers.pad('b',false);assert(closed);
 timers[0].f();timers.at(-1).f();assert(removed);key('vehicle-apc').click();assert(key('pay'));
 console.log('OK opening screen: 1.5 s, status loads behind it, no accidental choice');
}
(async()=>{await testSplash();await testCooldown(false,true);await testCooldown(true,false);await run(true);await run(false);const old={id:'rhino',name:'Hauners Rhino Tank',phase:'active',paid:true,price:5000,site:'Point 09',canOrder:true,canEnd:true,token:1,marker:true};await run(true,old);await run(false,old,'seated');await run(true,old,'transport');console.log('OK live 05:00 countdown, disabled confirmation, automatic unlock, English catalogue, euro labels, two confirmations, read-only location, new rental warning, End rental without deletion, no duplicate charge (raw/SDK)')})().catch(e=>{console.error(e);process.exit(1)});
