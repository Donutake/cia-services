math.atan2=math.atan2 or math.atan
local file=os.getenv("CIA_SERVICE") or "source/CIA Services/payload/scripts/cia_services.luau"
local sites=assert(loadfile("source/CIA Services/payload/scripts/lib/cia_services_sites.luau"))()
-- The general tests use bare points; the surveyed places have their own test.
local surveyed={}
-- They also need five air points; the real rule for planes is tested further down.
local planes={}
for _,s in ipairs(sites)do planes[s.id]=s.plane;if s.id=="p11"or s.id=="p14"then s.plane=true;s.jet=true end end
for _,s in ipairs(sites)do surveyed[s.id]={places=s.places,points=s.points,corners=s.corners};s.places=nil;s.points=nil;s.corners=nil end
local function eq(a,b)return math.abs(a-b)<0.00001 end
local function pad_at(x,y)for _,s in ipairs(sites)do if eq(x,s.x) and eq(y,s.y)then return s end end error("Unsurveyed position")end
local function zone_at(x,y)local b,d=nil,130;for _,s in ipairs(sites)do local n=math.sqrt((x-s.x)^2+(y-s.y)^2);if n<d then b,d=s,n end end;return assert(b,"Outside every zone")end
local function pad_name(n)for _,s in ipairs(sites)do if s.name==n then return s end end error("Unknown site")end
local function fence(q)local r={};for i=0,71 do r[#r+1]={x=q.x+7*math.cos(i*math.pi/36),y=q.y+7*math.sin(i*math.pi/36),r=.4,top=9}end return r end
local function dist(x,y,a,b)return math.sqrt((x-a)^2+(y-b)^2)end
local p=sites[11]
local price={rhino=5000,lazer=4000,buzzard=3000,shamal=2000,nimbus=2000,apc=2000,dodo=2000}
local total_forbidden=0
local function harness(opts)
 local made=(opts or {}).made or {}
 opts=opts or {}
 local x,y,z=opts.x or p.x+160,opts.y or p.y,opts.z or p.z
 local time,bank=10000,opts.bank or 1000000
 local bus,frames={},{};local toasts={};local store=opts.store or {};local events,logs={},{}
 local tick,handler,reply,unload
 local cars,blips,spawn_queue={}, {}, {}
 local created,debits,successful,removed,map_count,marker_id=0,0,0,0,0,100
 local marker_remove_delay={}
 local requested,scan,active_car,aboard=nil,{},nil,nil
 local occupied,mission,manual_gps=false,false,nil
 local pending_charge,delay=nil,0
 local ghost=nil;local shot,probes={},0;local refuse=opts.refuse or 0
 local refusals,busy,native_count,resolves,stale_seat=opts.marker_refusals or 0,opts.queue_busy or 0,0,0,0
 buffer={create=function(n)return{}end,readf32=function(b,n)return b[n]or 0 end,fromstring=function(s)return{payload=s}end,tostring=function(b)return b.payload end,readstring=function(b)return b.s or""end,writei32=function(b,n,v)b[n]=v end,readi32=function(b,n)return b[n]end}
 local function create(h,a,b,c,d)
  assert(h==requested)
  assert(store.vip_delivery_purchase_v7.phase=="pending")
  local pad=zone_at(a,b);for _,w in ipairs(opts.places or{})do if w.x==a and w.y==b then pad=w end end;assert(eq(c,pad.z)and(opts.free_heading or eq(d,pad.heading)))
  for _,v in pairs(cars)do assert(dist(a,b,v.x,v.y)>1,"created on old vehicle")end
  created=created+1
  local id=string.format("%016d",created)
  cars[id]={model=h,x=a,y=b,z=c,dead=false,tracker=opts.tracker or 0}
  active_car=id
  return id
 end
 local native={
  ["PLAYER::GET_PLAYER_PED"]=function()return "ped"end,
  ["ENTITY::DOES_ENTITY_EXIST"]=function(h)if h=="ambient000000000"then return not ghost.gone end return h=="ped"or cars[h]~=nil end,
  ["ENTITY::IS_ENTITY_A_VEHICLE"]=function(h)return cars[h]~=nil end,
  ["ENTITY::IS_ENTITY_DEAD"]=function(h)return cars[h]and cars[h].dead or false end,
  ["ENTITY::GET_ENTITY_MODEL"]=function(h)if h=="ambient000000000"then return "0xABC"end assert(cars[h]);return cars[h].model end,
  ["ENTITY::GET_ENTITY_HEADING"]=function()return 1 end,
  ["ENTITY::GET_ENTITY_COORDS"]=function(h)if h=="ped"then return x,y,z end if h=="ambient000000000"then return ghost.x+(ghost.dx or 0),ghost.y,ghost.z+(ghost.dz or 0)end local c=assert(cars[h]);return c.x,c.y,c.z end,
  ["PED::IS_PED_IN_ANY_VEHICLE"]=function(h,a,b,c)assert(h=="ped"and a==true and b==false and c==false);return aboard~=nil end,
  ["PED::IS_PED_IN_VEHICLE"]=function(h,v,a,b,c)if not cars[v]then stale_seat=stale_seat+1 end;assert(h=="ped"and a==false and b==false and c==false);return aboard==v end,
  ["VISE::_IS_MISSION_ACTIVE"]=function()return mission end,
  ["STREAMING::IS_MODEL_VALID"]=function()return not opts.invalid_model end,
  ["STREAMING::IS_MODEL_A_VEHICLE"]=function()return true end,
  ["STREAMING::REQUEST_MODEL"]=function(h)requested=h end,
  ["STREAMING::HAS_MODEL_LOADED"]=function(h)return requested==h end,
  ["STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED"]=function(h)if requested==h then requested=nil end end,
  ["VISE::_CREATE_VEHICLE"]=function(h,a,b,c,d)if refuse>0 then refuse=refuse-1;return -1 end;if busy>0 then busy=busy-1;return 0 end;create(h,a,b,c,d);return 1 end,
  ["VISE::_CREATE_VEHICLE_TRACKED"]=function(h,a,b,c,d)create(h,a,b,c,d);return 5 end,
  ["VISE::_CREATE_RESULT"]=function(i)assert(i==5);return 2,active_car end,
  ["VISE::_CREATE_RELEASE"]=function()end,
  ["INTERIOR::GET_INTERIOR_AT_COORDS"]=function(a,b,c)local pt=zone_at(a,b);return pt.interior end,
  ["MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD"]=function(a,b,c,g,n)local pt=zone_at(a,b);assert(pt.corners or opts.free_heading or eq(c,pt.survey_z+2));g[0]=pt.ground+(opts.slope and dist(a,b,pt.x,pt.y)>1 and opts.slope(a,b)or 0);n[8]=pt.normal;return true end,
  ["SHAPETEST::START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE"]=function(x1,y1,z1,x2,y2,z2,flags,ped,o)
   assert(flags==-1 and ped=="ped"and o==4);if opts.probe=="error"then error("probe")end;if opts.probe=="dead"then shot={}return 1 end
   if opts.probe=="refused"then return 0 end
   local list={};for _,w in ipairs(opts.walls or{})do list[#list+1]=w end
   for h,v in pairs(cars)do list[#list+1]={x=v.x,y=v.y,r=2.5,top=v.z+2,id=h}end
   local best,g=nil,zone_at(x1,y1).ground
   for _,w in ipairs(list)do
    local dx,dy=x2-x1,y2-y1;local l=dx*dx+dy*dy
    local k=l>0 and math.max(0,math.min(1,((w.x-x1)*dx+(w.y-y1)*dy)/l))or 0
    if dist(x1+k*dx,y1+k*dy,w.x,w.y)<=w.r then
     if l==0 then if not best or w.top>best.z then best={z=w.top,id=w.id}end elseif z1<=w.top and z1>=(w.low or -99)and(not best or k<best.k)then best={z=z1,id=w.id,k=k}end
    end
   end
   if z1~=z2 and x1==x2 then best=best or{z=g}end
   shot=best or{};probes=probes+1;return 7
  end,
  ["SHAPETEST::GET_SHAPE_TEST_RESULT"]=function(id,hit,at,n,e,f)assert(f==false);hit[0]=shot.z and 1 or 0;at[8]=shot.z;e.s=shot.id;return 2 end,
  ["ITEMSETS::CREATE_ITEMSET"]=function()return "0x0000000000000001"end,
  ["ITEMSETS::IS_ITEMSET_VALID"]=function()return true end,
  ["ENTITY::_GET_ENTITIES_NEAR_POINT"]=function(a,b,c,r)
   scan={}
   for h,v in pairs(cars)do if dist(a,b,v.x,v.y)<=r and math.abs(c-v.z)<=r then scan[#scan+1]=h end end
   if occupied==true or occupied and dist(a,b,occupied.x,occupied.y)<(occupied.r or 1)then local id="ambient000000000";if occupied==true or not occupied.item then scan[#scan+1]="ambient"else ghost=occupied;scan[#scan+1]=id end end
   return #scan
  end,
  ["ITEMSETS::GET_ITEMSET_SIZE"]=function()return #scan end,
  ["ITEMSETS::GET_INDEXED_ITEM_IN_ITEMSET"]=function(i)return scan[i+1]end,
  ["MISC::_GET_ENTITY_FROM_ITEM"]=function(i)return i end,
  ["ITEMSETS::DESTROY_ITEMSET"]=function()scan={}end,
  ["VISE::_BANK_DEBIT"]=function(n)
   assert(n==store.vip_delivery_purchase_v7.amount and store.vip_delivery_purchase_v7.phase=="paying")
   debits=debits+1
   if opts.reject_at==debits then return 0 end
   if not opts.no_book then delay=2;pending_charge=n end
   successful=successful+1
   return opts.bool_debit and 1 or n
  end,
  ["VISE::_GET_BANK_BALANCE"]=function()return bank end,
  ["VISE::_ADD_CASH"]=function(bucket,delta)assert(delta==0);return bank end,
  ["MAP::BLIP_ADD_FOR_COORDS"]=function(style,a,b,c)
   assert(style==(opts.logo and not opts.logo_fail and 0x4D53544C or 0x1857A152) and store.vip_delivery_purchase_v7.paid)
   assert(next(blips)==nil,"more than one tracked pin")
   marker_id=marker_id+1;blips[marker_id]={x=a,y=b,z=c};return marker_id
  end,
  ["MAP::DOES_BLIP_EXIST"]=function(id)return blips[id]~=nil end,
  ["MAP::GET_BLIP_COORDS"]=function(id)local q=blips[id];if q then return q.x,q.y,q.z end;return 0,0,0 end,
  ["MAP::REMOVE_BLIP"]=function(b)
   local id=b[0];assert(blips[id])
   if opts.marker_remove_fail then return end
   if refusals>0 then refusals=refusals-1;return end
   if opts.marker_queued then marker_remove_delay[id]=marker_remove_delay[id]or 3;return end
   blips[id]=nil;removed=removed+1;b[0]=0
  end,
  ["VEHICLE::_GET_CURRENT_MOD_ITEM_IN_SLOT_ON_VEHICLE"]=function(h,slot)assert(slot==0x8C570222);return assert(cars[h]).tracker end,
  ["VEHICLE::_IS_MOD_INSTALLED_ON_VEHICLE"]=function(h,hash)return assert(cars[h]).tracker==hash end,
  ["VEHICLE::_REMOVE_MOD_ITEM_FROM_VEHICLE"]=function(h,hash)local c=assert(cars[h]);if c.tracker==hash or hash==0x8C570222 then c.tracker=0 end end,
  ["VEHICLE::_SET_VEHICLE_ALARM_TIME"]=function(h,a)assert(cars[h]and a==0)end
 }
 for _,n in ipairs({"VEHICLE::SET_VEHICLE_IS_STOLEN","VEHICLE::SET_VEHICLE_IS_WANTED","VEHICLE::SET_VEHICLE_INFLUENCES_WANTED_LEVEL","VEHICLE::SET_VEHICLE_ALARM"})do native[n]=function(h,v)assert(cars[h]and v==false)end end
 if opts.probe=="missing"then native["SHAPETEST::GET_SHAPE_TEST_RESULT"]=nil end
 if opts.classic~=false then native["VISE::_CREATE_VEHICLE_TRACKED"]=nil;native["VISE::_CREATE_RESULT"]=nil;native["VISE::_CREATE_RELEASE"]=nil end
 package.loaded.game_ui={hud={show=function(k,_,b)assert(k=="tip")toasts[#toasts+1]=b or"" return 1 end},map=setmetatable({},{__index=function()error("Custom map forbidden")end})}
 if opts.logo then
  package.loaded.game_ui.map={
   row=function(n,o)assert(o.label=="CIA Services"and o.image);if opts.logo_fail then return nil,"off"end;made.row=(made.row or 0)+1;return 77 end,
   sprite=function()if opts.logo_fail then return nil,"not_supported"end;made.sprite=(made.sprite or 0)+1;return 9 end,
   style=function(_,o)assert(o.sprite==9 and o.category==77 and o.parent==0xFA79D23F);return 0x4D53544C end}
  native["MAP::_BLIP_SET_TEXT_BY_HASH"]=function(id,h)assert(blips[id]and h==55);made.text=(made.text or 0)+1 end
 end
 package.loaded.cia_services_sites=sites;package.loaded.cia_services_map_profile=opts.map_off and "off"or opts.logo and "logo"or"standard"
 vise={
  log=function(v)logs[#logs+1]=v end,on_tick=function(f)tick=f end,on_unload=function(f)unload=f end,time={now=function()return time end},
  events={on=function(e,f)if e=="phone_kit.call"then handler=f else bus[e]=f end end,emit=function(e,r)if e=="phone_kit.host"then frames[#frames+1]=r;bus[e](r)elseif e=="phone_kit.to_page"then events[#events+1]=r.v else reply=r.v end end},
  gameui=opts.logo and {text_key=function()return 55 end}or nil,
  native={available=function()return true end,resolve=function(n)resolves=resolves+1;return native[n]and"0x1"or nil end,handle_valid=function(h)return h=="ped"or type(h)=="string"and #h==16 end,
   call=function(n,s,...)
    native_count=native_count+1
    if n:find("WAYPOINT")or n:find("DELETE_ENTITY")or n:find("DELETE_VEHICLE")or n:find("MISSION_ENTITY")then total_forbidden=total_forbidden+1;error("Forbidden native "..n)end
    if n:sub(1,5)=="MAP::"then assert(not opts.map_off);map_count=map_count+1 end
    if n=="PED::IS_PED_IN_ANY_VEHICLE"then assert(s=="h,b,b,b->b")elseif n=="PED::IS_PED_IN_VEHICLE"then assert(s=="h,h,b,b,b->b")end
    assert(native[n],n);return native[n](...)
   end},
  storage={get=function(k)return store[k]end,set=function(k,v)if opts.no_storage then return false end;store[k]=v;return true end}
 }
 assert(loadfile(file))()
 local function step(n)
  for _=1,n do
   time=time+.25
   for id,d in pairs(marker_remove_delay)do if d<=1 then marker_remove_delay[id]=nil;blips[id]=nil;removed=removed+1 else marker_remove_delay[id]=d-1 end end
   if delay>0 then delay=delay-1;if delay==0 then bank=bank-pending_charge end end
   tick(.25)
  end
 end
 step(28)
 local t={}
 t.rpc=function(fn,...)reply=nil;handler({id=1,app="cia-services",fn="cia.services."..fn,args={...}});step(1);return assert(reply,fn)end
 t.rent=function(id)return t.rpc("rent",id,"CONFIRM_RENT_RC16",price[id])end
 t.step=step;t.move=function(a,b,c)x,y,z=a,b,c end;t.approach=function(q)t.move(q.x+160,q.y,q.z)end
 t.status=function()return t.rpc("status")end;t.wait=function()step(1250);assert(t.status().cooldown==0)end
 t.deliver=function()local q=pad_name(assert(t.status().order.site));t.approach(q);step(100);assert(t.status().order.phase=="active","Delivery phase "..tostring(t.status().order.phase).."\n"..table.concat(logs,"\n"));return q,active_car end
 t.aboard=function(v)aboard=v end;t.occ=function(v)occupied=v end;t.move_car=function(h,a,b,c)local v=assert(cars[h]);v.x,v.y,v.z=a,b,c end
 t.ended=function()local r=t.status();return t.rpc("endrental","CONFIRM_END_RC16",r.order.token)end
 t.cars=cars;t.blips=blips;t.logs=logs;t.toasts=toasts;t.bus=bus;t.frames=frames;t.store=store;t.bank=function()return bank end;t.debits=function()return debits end;t.created=function()return created end
 t.map_count=function()return map_count end;t.marker=function()return next(blips)end;t.manual_gps=function(v)if v~=nil then manual_gps=v end;return manual_gps end
 t.unload=unload;t.native_count=function()return native_count end;t.resolves=function()return resolves end;t.stale_seat=function()return stale_seat end
 t.probes=function()return probes end;t.despawn=function(h)cars[h]=nil end;t.force_aboard=function(v)aboard=v end
 return t
end
-- Legacy and current journals clean the previous game session, preserving cooldown.
for _,version in ipairs({14,15})do
 for _,phase in ipairs({"paid","assigned","loading","pending","failed","active","returning","replacing","paying","uncertain","returned","destroyed","ended"})do
  local t=harness({store={vip_delivery_purchase_v7={version=version,id="rhino",phase=phase,paid=phase~="paying",amount=5000,site="p11",cooldown_until=10200,cooldown_remaining=200}}})
  local r=t.status();assert(not r.order and not r.locked and r.cooldown>0 and t.debits()==0 and not t.marker());assert(t.rent("apc").state=="busy")
 end
end
print("OK old-session reset RC14/RC15, cooldown preserved")
for id,kind in pairs({apc="ground_vehicle",lazer="jet",buzzard="heli",dodo="plane"})do
 for _,s in ipairs(sites)do
  local t=harness({x=s.x+.1,y=s.y,z=s.z})
  local best,d=nil,math.huge
  for _,q in ipairs(sites)do if q.interior==0 and q[kind]then local n=dist(q.x,q.y,s.x+.1,s.y);if n<d then best,d=q,n end end end
  assert(t.rent(id).state=="ok");t.step(40);assert(t.status().order.site==best.name and t.debits()==1)
 end
end
print("OK nearest compatible point, 19 positions x 4 categories")
for id,cost in pairs(price)do
 local t=harness({x=p.x+190,y=p.y,z=p.z,bank=10000,bool_debit=true,tracker=0x6CFDDD3E})
 assert(t.rpc("rent",id,"CONFIRM_RENT_RC16",1).state=="error"and t.debits()==0)
 assert(t.rent(id).order.price==cost);t.step(40);assert(t.status().order.phase=="assigned"and t.created()==0 and t.bank()==10000-cost)
 assert(t.rpc("locate").state=="ok"and t.rpc("gps").state=="error")
 local q,h=t.deliver();assert(t.created()==1 and t.debits()==1 and t.cars[h].tracker==0)
 t.manual_gps({x=q.x,y=q.y});assert(t.rpc("clearmap").state=="ok");t.step(20);assert(not t.marker()and t.manual_gps())
 assert(t.rpc("showmap").state=="ok");t.step(20);assert(t.marker())
 t.aboard(h);t.step(20);assert(not t.marker()and t.rpc("locate").state=="error")
 t.aboard(nil);t.step(20);assert(t.marker())
 local token=t.status().order.token
 assert(t.rpc("endrental","CONFIRM_END_RC16",token+1).state=="busy")
 assert(t.ended().state=="ok");t.step(20);assert(not t.status().order and t.cars[h] and not t.marker()and t.manual_gps())
end
print("OK all 7 prices, 180m range, tracker pass, hide/show, aboard, read-only GPS, End rental leaves vehicle")
for _,opts in ipairs({{},{marker_queued=true},{marker_remove_fail=true},{classic=false}})do
 local t=harness(opts)
 assert(t.rent("lazer").state=="ok");t.step(20);local q,h=t.deliver()
 assert(t.rent("rhino").state=="busy"and t.debits()==1)
 t.aboard(h);t.wait()
 assert(t.rent("rhino").state=="ok");t.step(60)
 local r=t.status();assert(r.order.paid and r.order.id=="rhino"and r.order.site~=q.name and t.cars[h] and t.debits()==2 and t.bank()==991000)
 local q2,h2=t.deliver()
 assert(q2.id~=q.id and h2~=h and t.cars[h] and t.cars[h2] and t.created()==2)
end
print("OK new rental during old occupancy, distinct site, old car remains, independent even if old marker removal fails")
do
 local t=harness({reject_at=2})
 assert(t.rent("lazer").state=="ok");t.step(24);local q,h=t.deliver();t.wait()
 local old=t.status().order
 local r=t.rent("rhino");assert(r.state=="error"and r.order.token==old.token and r.order.id=="lazer"and t.cars[h]and t.bank()==996000)
end
print("OK declined second payment preserves previous tracking and vehicle")
do
 local t=harness({x=p.x+200,y=p.y,z=p.z})
 assert(t.rent("lazer").state=="ok");t.step(40);local q=t.status().order.site;t.wait()
 assert(t.rent("lazer").state=="ok");t.step(40);assert(t.status().order.site~=q and t.created()==0 and t.debits()==2)
 t.deliver();assert(t.created()==1)
end
print("OK paid but uncollected booking ends only after new payment; same model allowed at distinct site")
do
 local t=harness({map_off=true})
 assert(t.rent("rhino").state=="ok");t.step(30);local _,h=t.deliver();assert(t.rpc("locate").state=="ok"and t.rpc("gps").state=="error")
 t.wait();assert(t.rent("apc").state=="ok");t.step(30);local _,h2=t.deliver();assert(t.cars[h]and t.cars[h2])
 t.unload("removed");assert(t.map_count()==0)
end
print("OK diagnostic mode, multiple vehicles, zero map operations")
do
 local t=harness({marker_queued=true})
 t.occ(true);assert(t.rent("lazer").state=="ok");while not t.status().message:find("Delivery zone full")do t.step(1)end;local old=t.status().order.site
 assert(t.status().message:find("Delivery zone full"));assert(t.rpc("changepickup",old).state=="ok");t.step(80)
 local r=t.status();assert(r.order.site~=old and r.order.paid and t.debits()==1)
 t.occ(false);t.deliver()
end
print("OK free relocation, occupied site and deferred marker removal")
do
 local t=harness()
 for i=1,7 do
  if i>1 then t.wait()end
  assert(t.rent("apc").state=="ok");t.step(40);t.deliver()
 end
 assert(t.created()==7 and t.debits()==7)
 local count=0;for _ in pairs(t.cars)do count=count+1 end;assert(count==7)
end
print("OK more than five rentals, no artificial numerical cap, all previous vehicles retained")
-- Exhaust 5 compatible air sites; after one becomes physically clear within
-- the streamed sector it is eligible again (no permanent site/number cap).
do
 local t=harness()
 local used={}
 for i=1,5 do
  if i>1 then t.wait()end
  assert(t.rent("lazer").state=="ok");t.step(40);local q,h=t.deliver();assert(not used[q.id]);used[q.id]={q=q,h=h}
 end
 t.wait();assert(t.rent("lazer").state=="error"and t.debits()==5)
 local q=sites[11];local old=assert(used[q.id]);t.move_car(old.h,q.x+500,q.y,q.z);t.approach(q)
 assert(t.rent("lazer").state=="ok");t.step(40);assert(t.status().order.site==q.name);t.deliver();assert(t.created()==6 and t.cars[old.h])
end
print("OK all compatible sites reserved: no charge; physically cleared site reused, no permanent limit")
do
 local made={};local t=harness({logo=true,made=made});assert(t.rent("rhino").state=="ok");t.step(20);assert(t.marker())
 local _,h=t.deliver();t.aboard(h);t.step(20);assert(not t.marker());t.aboard(nil);t.step(20);assert(t.marker())
 assert(made.sprite==1 and made.row==1 and made.text==2)
 local none={};local f=harness({logo=true,logo_fail=true,made=none});assert(f.rent("rhino").state=="ok");f.step(20);assert(f.marker()and not none.text)
end
print("OK logo pin: made once, named, falls back to the objective pin")
do
 local function count(t,s)local n=0;for _,m in ipairs(t.toasts)do if m:find(s,1,true)then n=n+1 end end;return n end
 local t=harness({x=p.x+190});assert(t.rent("rhino").state=="ok")
 local s=0;while count(t,"ready for pickup")==0 do t.step(1);s=s+1;assert(s<40)end
 assert(s>=18 and s<=30,"tip after "..s);t.step(200);assert(count(t,"ready for pickup")==1 and #t.toasts==1)
 assert(t.toasts[1]:find("190 m away. Open the map",1,true),t.toasts[1])
 t.deliver();assert(count(t,"has arrived")==1)
 local n=harness();n.rent("rhino");n.step(100);assert(count(n,"has arrived")==1 and count(n,"ready for pickup")==0)
 local q=sites[10];local o=harness({x=q.x+33,y=q.y,z=q.z});o.occ({x=q.x,y=q.y,z=q.z,r=60});o.rent("apc");o.step(100)
 assert(count(o,"New pickup")==1 and count(o,"ready for pickup")==0)
end
do
 local function stats(t)local r={};for _,l in ipairs(t.logs)do if l:find("DELIVERY STATS")then r[#r+1]=l end end;return r end
 local t=harness({x=p.x+190});t.rent("rhino");t.step(40);assert(#stats(t)==0);t.deliver()
 local r=stats(t);assert(#r==1 and r[1]:find("delivered | entered at 160 m | player at 160 m",1,true)and r[1]:find("refusals: none",1,true),r[1]);print("   "..r[1])
 local q=sites[10];local o=harness({x=q.x+33,y=q.y,z=q.z});o.occ({x=q.x,y=q.y,z=q.z,r=60});o.rent("apc");o.step(100)
 r=stats(o);assert(#r==1 and r[1]:find("p10 | moved to another point",1,true)and r[1]:find("Delivery zone full x2",1,true),r[1]);print("   "..r[1])
end
print("OK delivery distance, time and refusals in the log")
print("OK pickup tip once, 5 s after the order, replaced by newer delivery news")
do
 -- The opening picture goes up on the first tick after our app opens.
 local t=harness();local host,open=t.bus["phone_kit.host"],t.bus["phone_kit.to_host"]
 host({t="frame",seq=41,path="phone_kit/frames/f1.jpg"});open({t="open",app="wallet"});t.step(2);assert(#t.frames==0)
 open({t="open",app="cia-services"});t.step(1);assert(#t.frames==1 and t.frames[1].seq==42.5)
 local f=assert(io.open("source/CIA Services/payload/scripts/"..t.frames[1].path,"rb"));f:close()
 t.step(3);assert(#t.frames==1);local r=t.status();assert(r.openedFor>0 and not t.status().openedFor)
 open({t="close"});open({t="open",app="cia-services"});t.step(1);assert(#t.frames==2 and t.frames[2].seq==42.5)
 host({t="gone"});open({t="open",app="cia-services"});open({t="close"});t.step(2);assert(#t.frames==2 and not t.status().openedFor)
end
print("OK opening picture: at once, our app only, empty page skipped")
-- RC22: a pickup that stays occupied, and faster delivery.
do
 local q=sites[10]
 local t=harness({x=q.x+33,y=q.y,z=q.z,walls=fence(q)})
 t.occ({x=q.x,y=q.y,z=q.z,item=true,dx=3})
 assert(t.rent("apc").state=="ok");t.step(200)
 local r=t.status();assert(r.order.paid and r.order.site~=q.name and t.debits()==1 and t.created()==0,r.message)
 local n=0;for _,l in ipairs(t.logs)do if l:find("GROUND BEGIN")then n=n+1 end end;assert(n<=2,"log spam "..n)
 assert(table.concat(t.logs,"\n"):find("BLOCKS model=0xABC",1,true))
 assert(table.concat(t.toasts,"\n"):find("New pickup",1,true))
 t.deliver();assert(t.created()==1 and t.debits()==1)
 for _,o in ipairs({{gone=true},{dz=-7}})do
  o.x,o.y,o.z,o.item=q.x,q.y,q.z,true
  local g=harness({x=q.x+33,y=q.y,z=q.z});g.occ(o);assert(g.rent("apc").state=="ok");g.step(20)
  assert(g.status().order.phase=="active"and g.status().order.site==q.name)
 end
 local c=harness({x=q.x+33,y=q.y,z=q.z});c.rent("apc")
 local s=0;while c.status().order.phase~="active"do c.step(1);s=s+1;assert(s<20)end
 print("   delivery on site in "..s.." steps of 0.25 s (status calls included)")
end
do
 -- The pin cannot be removed: the delivery still moves.
 local q=sites[10];local t=harness({x=q.x+33,y=q.y,z=q.z,marker_remove_fail=true})
 t.occ({x=q.x,y=q.y,z=q.z,r=60});t.rent("apc");t.step(200);assert(t.status().order.site~=q.name and t.debits()==1)
 -- Creation refused twice: another point, one vehicle, one payment.
 local b=harness({x=q.x+33,y=q.y,z=q.z,refuse=2});b.rent("apc");b.step(80)
 assert(b.status().order.site~=q.name and b.created()==0);b.deliver();assert(b.created()==1 and b.debits()==1)
 -- Every air point was used and is still taken: stay, keep trying, no charge.
 local a=harness();for i=1,4 do if i>1 then a.wait()end;assert(a.rent("lazer").state=="ok");a.step(40);a.deliver()end
 a.wait();assert(a.rent("lazer").state=="ok");a.step(40);local last=pad_name(a.status().order.site)
 a.occ({x=last.x,y=last.y,z=last.z,r=60});a.approach(last);a.step(100)
 local r=a.status();assert(r.order.phase=="assigned"and r.order.site==last.name and r.message:find("No other pickup is free"),r.message)
 a.occ(false);a.step(40);assert(a.status().order.phase=="active"and a.debits()==5 and a.created()==5)
end
print("OK two attempts then another point, blocked pin, refused creation, no point left")
print("OK occupied pickup moves for free, phantom entries ignored, no log spam")
-- RC25: delivery zones.
do
 local q=sites[10]
 local function log_has(t,s)return table.concat(t.logs,"\n"):find(s,1,true)end
 local function run(id,site,o,occ,steps)
  o.x,o.y,o.z=o.x or site.x+150,o.y or site.y,site.z
  local t=harness(o);if occ==nil then occ={x=site.x,y=site.y,z=site.z}end;t.occ(occ);assert(t.rent(id).state=="ok");t.step(steps or 400)
  local r=t.status();local _,car=next(t.cars);return t,r.order,car,car and dist(car.x,car.y,site.x,site.y),r
 end
 for id,far in pairs({apc=9,buzzard=19,lazer=27})do
  local site=id=="apc"and q or sites[11]
  local t,o,car,d=run(id,site,{})
  assert(o.phase=="active"and o.site==site.name and math.abs(d-far)<.01 and t.debits()==1 and t.created()==1,id)
  local m=t.blips[t.marker()];assert(dist(m.x,m.y,car.x,car.y)<.01,"pin must stand on the vehicle")
  assert(#t.toasts==1 and t.toasts[1]:find("has arrived"),"no false alarm on screen")
 end
 -- Obstacles: a post 8 cm wide, a wall between the place and the centre, a roof, a kerb too high.
 local hx,hy=-math.sin(q.heading),math.cos(q.heading)
 local function at(a,s)return q.x+hx*a+math.cos(q.heading)*s,q.y+hy*a+math.sin(q.heading)*s end
 local px,py=at(10.2,1);local _,o,car,d=run("apc",q,{walls={{x=px,y=py,r=.26,top=9}}})
 assert(o.phase=="active"and dist(car.x,car.y,px,py)>3,"created on a post")
 local rx,ry=at(9,0);_,o,car=run("apc",q,{walls={{x=rx,y=ry,r=4,top=6,low=4}}});assert(dist(car.x,car.y,rx,ry)>4,"created under a roof")
 _,o,car=run("apc",q,{slope=function(a,b)return dist(a,b,rx,ry)<1 and 1 or 0 end});assert(dist(car.x,car.y,rx,ry)>4)
 -- Everything around is built up: the last resort is still the next point.
 local ring=fence(q)
 local t;t,o=run("apc",q,{walls=ring});assert(o.site~=q.name and o.phase=="assigned"and t.created()==0 and t.debits()==1 and log_has(t,"behind an obstacle x"))
 -- Probes that lie, refuse, fail or do not exist never place a vehicle.
 for _,kind in ipairs({"dead","refused","error","missing"})do
  t,o=run("apc",q,{probe=kind});assert(o.site~=q.name and t.created()==0 and t.debits()==1,kind)
 end
 -- Centre free: used as before, without a single probe.
 t,o,car,d=run("apc",q,{},false);assert(d==0 and t.probes()==0)
 -- Player standing on the pickup: a place at a safe distance.
 t,o,car,d=run("apc",q,{x=q.x+2,y=q.y},false);assert(o.phase=="active"and dist(car.x,car.y,q.x+2,q.y)>=11)
 -- The chosen place is taken while the vehicle loads: next place, same point.
 local n=harness({x=q.x+150,y=q.y,z=q.z});n.occ({x=q.x,y=q.y,z=q.z});n.rent("apc")
 local k=0;while not log_has(n,"PICKUP PLACE")do n.step(1);k=k+1;assert(k<300)end
 n.occ({x=rx,y=ry,z=q.z,r=2});n.step(200);local r=n.status()
 assert(r.order.phase=="active"and r.order.site==q.name and n.created()==1 and n.debits()==1);_,car=next(n.cars);assert(dist(car.x,car.y,rx,ry)>4)
end
-- Places surveyed in game are used first, in order, even without the probes.
do
 local q=sites[10];q.places={{x=q.x+15,y=q.y,z=q.z+.2,survey_z=q.survey_z,heading=2,ground=q.ground+.2},{x=q.x,y=q.y+20,z=q.z,survey_z=q.survey_z,heading=3,ground=q.ground}}
 for i,o in ipairs({{},{},{probe="missing"}})do
  o.x,o.y,o.z=q.x-150,q.y,q.z;o.places=q.places;o.slope=function(a)return a==q.x+15 and .2 or 0 end
  local t=harness(o);t.occ({x=q.x,y=q.y,z=q.z,r=i==2 and 16 or 1});t.rent("apc");t.step(80);local r=t.status();local _,car=next(t.cars)
  assert(r.order.phase=="active"and r.order.site==q.name and t.probes()==0 and t.debits()==1,i)
  local w=q.places[i==2 and 2 or 1];assert(car.x==w.x and car.y==w.y)
 end
 q.places=nil
end
-- Drawn zones: the vehicle fits entirely inside, whatever the shape or the order.
do
 local q=sites[10]
 local function draw(...)q.corners={};q.room=nil;q.grid=nil;q.corner_low,q.corner_high=q.ground,q.ground;for _,c in ipairs({...})do q.corners[#q.corners+1]={x=q.x+c[1],y=q.y+c[2]}end end
 local function go(o,id)
  o.x,o.y,o.z=q.x-150,q.y,q.z;o.free_heading=true
  local t=harness(o);t.occ({x=q.x,y=q.y,z=q.z,r=8});t.rent(id or"apc");t.step(60);if o.wait then assert(t.status().order.site==q.name and t.created()==0)end;t.move(q.x-60,q.y,q.z);t.step(300);local _,car=next(t.cars);return t,car,t.status()
 end
 draw({20,-10},{45,-10},{45,15},{20,15});local t,car,r=go({wait=true})
 assert(r.order.phase=="active"and r.order.site==q.name and car.x>q.x+23 and car.x<q.x+42 and car.y>q.y-7 and car.y<q.y+12,"outside the drawn zone "..tostring(car and car.x-q.x).." "..tostring(car and car.y-q.y).." "..r.order.phase.." "..r.order.site.."\n"..table.concat(t.logs,"\n",#t.logs-12))
 -- Corners given in a crossed order: same area.
 draw({20,-10},{45,15},{45,-10},{20,15});t,car,r=go({});assert(car and car.x>q.x+23 and car.x<q.x+42)
 -- An L shape: never in the missing corner.
 draw({20,-20},{50,-20},{50,-8},{32,-8},{32,20},{20,20});t,car,r=go({walls={{x=q.x+26,y=q.y,r=9,top=9}}})
 assert(car and not(car.x>q.x+32 and car.y>q.y-8))
 -- Too small, or walled up: no vehicle there, next point, one debit.
 draw({20,0},{24,0},{24,4},{20,4});t,car,r=go({});assert(not car and r.order.site~=q.name and t.debits()==1)
 draw({20,-10},{45,-10},{45,15},{20,15});t,car,r=go({walls={{x=q.x+32,y=q.y+2,r=14,top=9}}});assert(not car and r.order.site~=q.name)
 q.corners=nil;q.room=nil;q.grid=nil
end
-- The real survey: helicopters on every single place, planes never there.
do
 for _,s in ipairs(sites)do for k,v in pairs(surveyed[s.id])do s[k]=v end;s.plane=planes[s.id];s.jet=s.plane end
 local function at(n,id,o)
  local q=sites[n];o=o or{};o.x,o.y,o.z=q.x+60,q.y,q.z;o.free_heading=true;local t=harness(o);t.step(8)
  if o.occ then t.occ({x=q.x,y=q.y,z=q.z,r=o.occ})end
  assert(t.rent(id).state=="ok");t.step(300);local _,car=next(t.cars);return t,car,t.status().order,q
 end
 local function near(car,list)for _,w in ipairs(list or{})do if dist(car.x,car.y,w.x,w.y)<.01 then return true end end end
 for _,n in ipairs({2,3})do
  local t,car,o,q=at(n,"buzzard");assert(car and o.site==q.name and(near(car,q.places)or near(car,q.points)),"helicopter at a ground point: "..n)
  assert(dist(car.x,car.y,q.x,q.y)>10,"never on the centre of a ground point")
 end
 for _,n in ipairs({1,14})do local t,car,o,q=at(n,"buzzard",{occ=1});assert(car and o.site==q.name and near(car,n==1 and q.places or q.points),"other place: "..n)end
 for _,id in ipairs({"lazer","shamal","nimbus","dodo"})do
  for _,n in ipairs({1,2,3,11,14})do
   local t,car,o=at(n,id,{occ=1});assert(not car or not near(car,sites[n].places)and not near(car,sites[n].points),id.." on a single place")
   assert(o.site=="Point 01"or o.site=="Point 06"or o.site=="Point 14"or o.site=="Point 16",id.." at a point without planes: "..o.site)
  end
 end
 local t,car,o,q=at(2,"apc",{occ=30});assert(car and o.site==q.name and car.y<q.y-20,"drawn zone of point 02")
 for _,s in ipairs(sites)do s.places=nil;s.points=nil;s.corners=nil;s.room=nil;s.grid=nil;if s.id=="p11"or s.id=="p14"then s.plane=true;s.jet=true end end
end
print("OK real survey: helicopters on single places, planes kept to air points and zones, drawn zone used")
print("OK drawn zones: any shape, any order, vehicle fully inside, too small or walled refused")
print("OK surveyed places first")
print("OK delivery zone: free place nearby, pin on it, obstacles avoided, unsafe probes refused, last resort kept")
-- RC16 regressions. Each one fails on the RC15 it is based on.
local wanted=os.getenv("CIA_ONLY")
local function regression(name,f)
 if wanted and wanted~="all"then local ok,e=pcall(f);print((ok and "PASS "or "FAIL ")..name..(ok and ""or" | "..tostring(e):gsub("\n.*","")))
 else f();print("OK "..name)end
end
regression("refused pin removals keep retrying, in the app and aboard",function()
 local t=harness({marker_refusals=12,x=p.x+190})
 assert(t.rent("lazer").state=="ok");t.step(50);assert(t.marker())
 assert(t.rpc("clearmap").state=="ok");t.step(120);assert(not t.marker(),"pin left behind")
 local a=harness({marker_refusals=12});assert(a.rent("rhino").state=="ok");a.step(20);local _,h=a.deliver()
 a.aboard(h);a.step(100);assert(not a.marker(),"pin left while aboard")
 local s=harness({marker_remove_fail=true,x=p.x+190});assert(s.rent("lazer").state=="ok");s.step(50)
 s.rpc("clearmap");s.step(300);assert(s.status().order.markerFailed)
 local n=#s.logs;s.step(200);assert(#s.logs==n,"removal attempts must stop")
end)
regression("no native call at game shutdown; pin removed when the script is removed",function()
 local t=harness({x=p.x+190});assert(t.rent("lazer").state=="ok");t.step(50);assert(t.marker())
 local n=t.native_count();t.unload("shutdown");assert(t.native_count()==n,"native call at shutdown")
 t.unload("removed");assert(not t.marker())
end)
regression("delivery waits after a teleport; fast flight is not one",function()
 local t=harness({x=p.x+1500});assert(t.rent("rhino").state=="ok");t.step(50)
 local site=pad_name(t.status().order.site)
 t.move(site.x+1000,site.y,site.z);t.step(40);t.move(site.x+165,site.y,site.z)
 t.step(14);assert(t.created()==0,"spawn right after a teleport")
 t.step(60);assert(t.created()==1 and t.status().order.phase=="active"and t.debits()==1)
 local d=harness({x=p.x+400});assert(d.rent("rhino").state=="ok");d.step(20)
 for i=400,160,-40 do d.move(p.x+i,p.y,p.z);d.step(1)end
 for _,l in ipairs(d.logs)do assert(not l:find("PLAYER JUMP"))end
end)
regression("busy creation queue is asked again, bounded, never charged twice",function()
 local t=harness({queue_busy=3});assert(t.rent("rhino").state=="ok");t.step(120)
 assert(t.status().order.phase=="active"and t.created()==1 and t.debits()==1)
 local f=harness({queue_busy=1000});assert(f.rent("rhino").state=="ok");f.step(200)
 assert(f.status().order.phase=="assigned"and f.status().order.site~=p.name and f.created()==0 and f.debits()==1)
end)
regression("despawned rental is never passed to the seat query",function()
 local t=harness();assert(t.rent("rhino").state=="ok");t.step(20);local _,h=t.deliver()
 t.force_aboard("0000000000000099");t.despawn(h)
 assert(t.rpc("locate").state=="error");t.step(60)
 assert(not t.status().order and t.debits()==1 and t.stale_seat()==0,"seat query on a despawned vehicle")
end)
regression("native lookups are cached",function()
 local t=harness();assert(t.rent("rhino").state=="ok");t.step(20);t.deliver();t.step(100)
 local n=t.resolves();t.step(400);assert(t.resolves()==n,(t.resolves()-n).." lookups in 100 s of play")
end)
assert(total_forbidden==0)
print("OK zero player-waypoint, vehicle deletion or mission-entity natives")
