math.atan2=math.atan2 or math.atan
local file=os.getenv("CIA_SERVICE") or "source/CIA Services/payload/scripts/cia_services.luau"
local sites=assert(loadfile("source/CIA Services/payload/scripts/lib/cia_services_sites.luau"))()
local function eq(a,b)return math.abs(a-b)<0.00001 end
local function pad_at(x,y)for _,s in ipairs(sites)do if eq(x,s.x) and eq(y,s.y)then return s end end error("Unsurveyed position")end
local function pad_name(n)for _,s in ipairs(sites)do if s.name==n then return s end end error("Unknown site")end
local function dist(x,y,a,b)return math.sqrt((x-a)^2+(y-b)^2)end
local p=sites[11]
local price={rhino=5000,lazer=4000,buzzard=3000,shamal=2000,nimbus=2000,apc=2000,dodo=2000}
local total_forbidden=0
local function harness(opts)
 opts=opts or {}
 local x,y,z=opts.x or p.x+160,opts.y or p.y,opts.z or p.z
 local time,bank=10000,opts.bank or 1000000
 local store=opts.store or {};local events,logs={},{}
 local tick,handler,reply,unload
 local cars,blips,spawn_queue={}, {}, {}
 local created,debits,successful,removed,map_count,marker_id=0,0,0,0,0,100
 local marker_remove_delay={}
 local requested,scan,active_car,aboard=nil,{},nil,nil
 local occupied,mission,manual_gps=false,false,nil
 local pending_charge,delay=nil,0
 local refusals,busy,native_count,resolves,stale_seat=opts.marker_refusals or 0,opts.queue_busy or 0,0,0,0
 buffer={create=function(n)return{}end,readf32=function(b,n)return b[n]or 0 end,fromstring=function(s)return{payload=s}end,tostring=function(b)return b.payload end,writei32=function(b,n,v)b[n]=v end,readi32=function(b,n)return b[n]end}
 local function create(h,a,b,c,d)
  assert(h==requested)
  assert(store.vip_delivery_purchase_v7.phase=="pending")
  local pad=pad_at(a,b);assert(eq(c,pad.z)and eq(d,pad.heading))
  for _,v in pairs(cars)do assert(dist(a,b,v.x,v.y)>1,"created on old vehicle")end
  created=created+1
  local id=string.format("%016d",created)
  cars[id]={model=h,x=a,y=b,z=c,dead=false,tracker=opts.tracker or 0}
  active_car=id
  return id
 end
 local native={
  ["PLAYER::GET_PLAYER_PED"]=function()return "ped"end,
  ["ENTITY::DOES_ENTITY_EXIST"]=function(h)return h=="ped"or cars[h]~=nil end,
  ["ENTITY::IS_ENTITY_A_VEHICLE"]=function(h)return cars[h]~=nil end,
  ["ENTITY::IS_ENTITY_DEAD"]=function(h)return cars[h]and cars[h].dead or false end,
  ["ENTITY::GET_ENTITY_MODEL"]=function(h)assert(cars[h]);return cars[h].model end,
  ["ENTITY::GET_ENTITY_HEADING"]=function()return 1 end,
  ["ENTITY::GET_ENTITY_COORDS"]=function(h)if h=="ped"then return x,y,z end local c=assert(cars[h]);return c.x,c.y,c.z end,
  ["PED::IS_PED_IN_ANY_VEHICLE"]=function(h,a,b,c)assert(h=="ped"and a==true and b==false and c==false);return aboard~=nil end,
  ["PED::IS_PED_IN_VEHICLE"]=function(h,v,a,b,c)if not cars[v]then stale_seat=stale_seat+1 end;assert(h=="ped"and a==false and b==false and c==false);return aboard==v end,
  ["VISE::_IS_MISSION_ACTIVE"]=function()return mission end,
  ["STREAMING::IS_MODEL_VALID"]=function()return not opts.invalid_model end,
  ["STREAMING::IS_MODEL_A_VEHICLE"]=function()return true end,
  ["STREAMING::REQUEST_MODEL"]=function(h)requested=h end,
  ["STREAMING::HAS_MODEL_LOADED"]=function(h)return requested==h end,
  ["STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED"]=function(h)if requested==h then requested=nil end end,
  ["VISE::_CREATE_VEHICLE"]=function(h,a,b,c,d)if busy>0 then busy=busy-1;return 0 end;create(h,a,b,c,d);return 1 end,
  ["VISE::_CREATE_VEHICLE_TRACKED"]=function(h,a,b,c,d)create(h,a,b,c,d);return 5 end,
  ["VISE::_CREATE_RESULT"]=function(i)assert(i==5);return 2,active_car end,
  ["VISE::_CREATE_RELEASE"]=function()end,
  ["INTERIOR::GET_INTERIOR_AT_COORDS"]=function(a,b,c)local pt=pad_at(a,b);assert(eq(c,pt.survey_z));return pt.interior end,
  ["MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD"]=function(a,b,c,g,n)local pt=pad_at(a,b);assert(eq(c,pt.survey_z+2));g[0]=pt.ground;n[8]=pt.normal;return true end,
  ["ITEMSETS::CREATE_ITEMSET"]=function()return "0x0000000000000001"end,
  ["ITEMSETS::IS_ITEMSET_VALID"]=function()return true end,
  ["ENTITY::_GET_ENTITIES_NEAR_POINT"]=function(a,b,c,r)
   scan={}
   for h,v in pairs(cars)do if dist(a,b,v.x,v.y)<=r and math.abs(c-v.z)<=r then scan[#scan+1]=h end end
   if occupied then scan[#scan+1]="ambient"end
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
   assert(style==0x85C4987B and store.vip_delivery_purchase_v7.paid)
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
 if opts.classic~=false then native["VISE::_CREATE_VEHICLE_TRACKED"]=nil;native["VISE::_CREATE_RESULT"]=nil;native["VISE::_CREATE_RELEASE"]=nil end
 package.loaded.game_ui={hud={show=function()return 1 end},map=setmetatable({},{__index=function()error("Custom map forbidden")end})}
 package.loaded.cia_services_sites=sites;package.loaded.cia_services_map_profile=opts.map_off and "off"or"standard"
 vise={
  log=function(v)logs[#logs+1]=v end,on_tick=function(f)tick=f end,on_unload=function(f)unload=f end,time={now=function()return time end},
  events={on=function(e,f)handler=f end,emit=function(e,r)if e=="phone_kit.to_page"then events[#events+1]=r.v else reply=r.v end end},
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
 t.cars=cars;t.blips=blips;t.logs=logs;t.store=store;t.bank=function()return bank end;t.debits=function()return debits end;t.created=function()return created end
 t.map_count=function()return map_count end;t.marker=function()return next(blips)end;t.manual_gps=function(v)if v~=nil then manual_gps=v end;return manual_gps end
 t.unload=unload;t.native_count=function()return native_count end;t.resolves=function()return resolves end;t.stale_seat=function()return stale_seat end
 t.despawn=function(h)cars[h]=nil end;t.force_aboard=function(v)aboard=v end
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
 t.occ(true);assert(t.rent("lazer").state=="ok");t.step(80);local old=t.status().order.site
 assert(t.status().message:find("Pickup occupied"));assert(t.rpc("changepickup",old).state=="ok");t.step(80)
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
 assert(f.status().order.phase=="failed"and f.created()==0 and f.debits()==1)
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
