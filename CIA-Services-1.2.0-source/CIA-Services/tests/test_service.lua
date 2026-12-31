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
local wide=130 -- the extraction looks for a place further away
local function zone_at(x,y)local b,d=nil,wide;for _,s in ipairs(sites)do local n=math.sqrt((x-s.x)^2+(y-s.y)^2);if n<d then b,d=s,n end end;return assert(b,"Outside every zone")end
local function pad_name(n)for _,s in ipairs(sites)do if s.name==n then return s end end error("Unknown site")end
local function fence(q)local r={};for i=0,71 do r[#r+1]={x=q.x+7*math.cos(i*math.pi/36),y=q.y+7*math.sin(i*math.pi/36),r=.4,top=9}end return r end
local function dist(x,y,a,b)return math.sqrt((x-a)^2+(y-b)^2)end
local p=sites[11]
local fee_from={20000,50000,100000,150000,300000,500000,1000000}
local fee_table={rhino={3000,4000,6000,12000,18000,24000,33000,45000},lazer={2500,3500,5000,10500,16000,21000,30000,43000},buzzard={2300,2900,4600,9800,13800,19000,27600,41400}}
for _,id in ipairs({"apc","shamal","nimbus","dodo"})do fee_table[id]={1500,2000,3000,6000,9000,12000,18000,27000}end
for _,id in ipairs({"stanier","buffalo","bison"})do fee_table[id]={1800,2100,2700,5400,8400,10800,15600,21600}end
fee_table.stockade={1800,2400,3600,7200,10800,14400,21600,32400}
fee_table.patriot={2400,3000,4200,8400,12600,17400,25200,37800}
local function fee(id,bank)local n=1;for _,v in ipairs(fee_from)do if bank>=v then n=n+1 end end;return fee_table[id][n]end
local total_forbidden=0
local t_fee=13500 -- extraction fee at the default balance
local function harness(opts)
 local made=(opts or {}).made or {}
 opts=opts or {}
 local x,y,z=opts.x or p.x+160,opts.y or p.y,opts.z or p.z
 local time,bank=10000,opts.bank or 400000
 local bus,frames={},{};local toasts={};local store=opts.store or {};local events,logs={},{}
 local tick,handler,reply,unload,pad
 local blocked={n=0}
 local cars,blips,spawn_queue={}, {}, {}
 local created,debits,successful,removed,map_count,marker_id=0,0,0,0,0,100
 local marker_remove_delay={}
 local police={level=opts.stars or 0,clears=0,debits=0}
 local requested,scan,active_car,aboard=nil,{},nil,nil
 local occupied,mission,manual_gps=false,false,nil
 local pending_charge,delay=nil,0
 local ghost=nil;local shot,probes={},0;local refuse=opts.refuse or 0
 local refusals,busy,native_count,resolves,stale_seat=opts.marker_refusals or 0,opts.queue_busy or 0,0,0,0
 buffer={create=function(n)return{}end,writef32=function(b,n,v)b[n]=v end,writeu32=function(b,n,v)b[n]=v end,readu32=function(b,n)return b[n]or 0 end,readf32=function(b,n)return b[n]or 0 end,fromstring=function(s)return{payload=s}end,tostring=function(b)return b.payload end,readstring=function(b)return b.s or""end,readu8=function(b,n)return b[n]or 0 end,writei32=function(b,n,v)b[n]=v end,readi32=function(b,n)return b[n]end}
 local function create(h,a,b,c,d)
  assert(h==requested)
  assert(store.vip_delivery_purchase_v7.phase=="pending")
  if opts.near then assert(eq(c,p.ground+.5)and dist(a,b,x,y)>=6 and dist(a,b,x,y)<=60)else local pad=zone_at(a,b);for _,w in ipairs(opts.places or{})do if w.x==a and w.y==b then pad=w end end;assert(eq(c,pad.z)and(opts.free_heading or eq(d,pad.heading)))end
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
  ["INTERIOR::GET_INTERIOR_AT_COORDS"]=function(a,b,c)local pt=zone_at(a,b);return opts.rooms and opts.rooms.on and 77 or pt.interior end,
  ["MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD"]=function(a,b,c,g,n)local pt=zone_at(a,b);assert(opts.crate or pt.corners or opts.free_heading or eq(c,pt.survey_z+2));local k=opts.slab;local on=k and dist(a,b,k.x,k.y)<=k.r and c>=pt.ground+k.h;g[0]=pt.ground+(opts.slope and dist(a,b,pt.x,pt.y)>1 and opts.slope(a,b)or 0)+(on and k.h or 0);n[8]=pt.normal;return c>=g[0] end,
  ["SHAPETEST::START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE"]=function(x1,y1,z1,x2,y2,z2,flags,ped,o)
   assert(flags==-1 and (ped=="ped"or ped=="mate000000000000")and o==4);if opts.probe=="error"then error("probe")end;if opts.probe=="dead"then shot={}return 1 end
   if opts.probe=="refused"then return 0 end
   local list={};for _,w in ipairs(opts.walls or{})do list[#list+1]=w end
   for h,v in pairs(cars)do if not v.ghost then list[#list+1]={x=v.x,y=v.y,r=2.5,top=v.z+2,id=h}end end
   local best,g=nil,((opts.crate or opts.near)and p or zone_at(x1,y1)).ground
   local down=x1==x2 and y1==y2 and z1>z2;local slab=opts.slab;if slab and dist(x1,y1,slab.x,slab.y)>slab.r then slab=nil end
   for _,w in ipairs(list)do
    local dx,dy=x2-x1,y2-y1;local l=dx*dx+dy*dy
    local k=l>0 and math.max(0,math.min(1,((w.x-x1)*dx+(w.y-y1)*dy)/l))or 0
    if dist(x1+k*dx,y1+k*dy,w.x,w.y)<=w.r then
     if l==0 and z2>z1 then local under=w.low or w.top;if not best or under<best.z then best={z=under,id=w.id}end elseif l==0 then if(w.top<=z1 or z1>=g)and(not best or w.top>best.z) then best={z=w.top,id=w.id}end elseif z1<=w.top and z1>=(w.low or -99)and(not best or k<best.k)then best={z=z1,id=w.id,k=k}end
    end
   end
   if slab and down and z1>=g+slab.h and z2<=g+slab.h and(not best or best.z<g+slab.h)then best={z=g+slab.h}end
   if down and z1>=g and z2<=g then best=best or{z=g}end
   shot=best or{};probes=probes+1;return 7
  end,
  ["SHAPETEST::GET_SHAPE_TEST_RESULT"]=function(id,hit,at,n,e,f)assert(f==false);hit[0]=shot.z and 1 or 0;at[8]=shot.z;e.s=shot.id;return 2 end,
  ["ITEMSETS::CREATE_ITEMSET"]=function()return "0x0000000000000001"end,
  ["ITEMSETS::IS_ITEMSET_VALID"]=function()return true end,
  ["ENTITY::_GET_ENTITIES_NEAR_POINT"]=function(a,b,c,r)
   assert(type(c)=="number","area check without a height")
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
   if opts.stars or opts.ask0 then assert(police.level==0 and n>=2500 and n<=75000,"paid while still wanted");police.debits=police.debits+1;if opts.wanted_debit=="error"then error("debit")end;if opts.wanted_debit then return opts.wanted_debit end
   else assert(n==store.vip_delivery_purchase_v7.amount and store.vip_delivery_purchase_v7.phase=="paying")end
   debits=debits+1
   if opts.reject_at==debits then return 0 end
   if not opts.no_book then delay=2;pending_charge=n end
   successful=successful+1
   return opts.bool_debit and 1 or n
  end,
  ["VISE::_GET_BANK_BALANCE"]=function()return bank end,
  ["VISE::_ADD_CASH"]=function(bucket,delta)assert(delta==0);return bank end,
  ["MAP::BLIP_ADD_FOR_COORDS"]=function(style,a,b,c)
   assert(style==(opts.logo and not opts.logo_fail and 0x4D53544C or 0x1857A152))
   if not opts.crate and not opts.lift then assert(store.vip_delivery_purchase_v7.paid);assert(next(blips)==nil,"more than one tracked pin")end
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
  ["VEHICLE::_GET_CURRENT_MOD_ITEM_IN_SLOT_ON_VEHICLE"]=function(h,slot)local c=assert(cars[h]);if slot==0x8C570222 then return c.tracker end;return c.slots and c.slots[slot]or 0 end,
  ["VEHICLE::_IS_MOD_INSTALLED_ON_VEHICLE"]=function(h,hash)local c=assert(cars[h]);return c.tracker==hash or c.parts~=nil and c.parts[hash]==true end,
  ["VEHICLE::_ADD_MOD_ITEM_TO_VEHICLE"]=function(h,hash)local c=assert(cars[h]);c.asked=(c.asked or 0)+1;if not(opts.refuse_parts and opts.refuse_parts[hash])then c.parts=c.parts or{};c.parts[hash]=true;if opts.slot_of and opts.slot_of[hash]then c.slots=c.slots or{};c.slots[opts.slot_of[hash]]=hash end end end,
  -- A police version replaces every part, its tracker included.
  ["VEHICLE::_APPLY_VEHICLE_PRESET_BY_HASH"]=function(h,preset)local c=assert(cars[h]);c.presets=(c.presets or 0)+1;local q=opts.presets and opts.presets[preset];if not q then return end;c.parts={};c.slots={};c.tracker=0xBAD;for _,x in ipairs(q)do c.parts[x[2]]=true;if x[1]~=0 then c.slots[x[1]]=x[2]end end end,
  ["VEHICLE::SET_CAN_RESPRAY_VEHICLE"]=function(h,v)assert(v==false);assert(cars[h]).no_respray=true end,
  ["VEHICLE::SET_VEHICLE_TYRES_CAN_BURST"]=function(h,v)assert(cars[h]).burst=v end,
  ["ENTITY::SET_ENTITY_PROOFS"]=function(h,mask,b)assert(mask==1 and b==false);assert(cars[h]).proofs=mask end,
  ["VEHICLE::SET_VEHICLE_DOORS_LOCKED"]=function(h,v)assert(cars[h]).doors=v end,
  ["VEHICLE::_SET_VEHICLE_NEEDS_KEYS"]=function(h,v)assert(cars[h]).keys=v end,
  ["VEHICLE::_SET_VEHICLE_NEVER_UNLOCKS"]=function(h,v)assert(cars[h]).never=v end,
  ["VEHICLE::_REMOVE_MOD_ITEM_FROM_VEHICLE"]=function(h,hash)local c=assert(cars[h]);if c.tracker==hash or hash==0x8C570222 then c.tracker=0 elseif not(opts.keep and opts.keep[hash])then if c.parts then c.parts[hash]=nil end;for k,v in pairs(c.slots or{})do if v==hash then c.slots[k]=nil end end end end,
  ["VEHICLE::_SET_VEHICLE_ALARM_TIME"]=function(h,a)assert(cars[h]and a==0)end
 }
 for _,n in ipairs({"VEHICLE::SET_VEHICLE_IS_STOLEN","VEHICLE::SET_VEHICLE_IS_WANTED","VEHICLE::SET_VEHICLE_INFLUENCES_WANTED_LEVEL","VEHICLE::SET_VEHICLE_ALARM"})do native[n]=function(h,v)assert(cars[h]and v==false)end end
 if opts.interior then local real=native["INTERIOR::GET_INTERIOR_AT_COORDS"];native["INTERIOR::GET_INTERIOR_AT_COORDS"]=function(...)local r=real(...);return opts.interior or r end end
 native["PAD::DISABLE_CONTROL_ACTION"]=function(i,c,b)assert(i==0 and b==false);blocked[c]=true;blocked.n=blocked.n+1 end
 native["PLAYER::GET_PLAYER_WANTED_LEVEL"]=function(h)assert(h=="ped");return police.level end
 if opts.known then
  police.known=opts.known;police.forgets=0;police.ignore=nil;police.forces={}
  for k,i in pairs({IDENTITY=1,APPEARANCE=2,VEHICLE=3})do native["LAW::_GET_RECOGNITION_STATE_FOR_PED_"..k]=function(h,f,a,b,c)assert(h=="ped"and f==0 and a==false and b==false and c==false);return police.known[i]and 3 or 1 end end
  native["LAW::_GET_JURISDICTION_OF_PED"]=function()return 0x90000001 end
  native["LAW::_CLEAR_CRIME_RECORD_FOR_PED"]=function(h,v)assert(h=="ped"and v==true and(opts.stars or opts.ask0))end
  native["LAW::_ABSOLVE_PED_CRIMES"]=function(h,f,e)assert(h=="ped"and(f==0 or f==0x90000001-0x100000000)and #e==16)end
  native["LAW::_ABSOLVE_PED_FROM_WITNESSES"]=function(h,f,v)assert(h=="ped"and f<=0 and v==true)end
  native["LAW::_ABSOLVE_PED_RECOGNITION"]=function(h,f,e)assert(h=="ped"and f>=0 and #e==16);police.forgets=police.forgets+1;if not opts.memory then police.known={}end end
  native["PLAYER::SET_POLICE_IGNORE_PLAYER"]=function(h,v)assert(h=="ped");police.ignore=v end
 end
 native["PLAYER::CLEAR_PLAYER_WANTED_LEVEL"]=function(h)assert(h=="ped"and(opts.stars or opts.ask0),"nobody asked");police.clears=police.clears+1;if police.clears>=(opts.stubborn or 1)then police.level=0 end end
 -- Trunk: the game gives an item a moment after the request, if there is room.
 local bag,ammo,doors,given=opts.bag or{},{},{},{}
 local function item_step()for h,n in pairs(given)do if n<=1 then given[h]=nil;bag[h]=true else given[h]=n-1 end end end
 if not opts.no_give then
  native["VISE::_GIVE_ITEM_TO_PED"]=function(h,item,n,fit)assert(h=="ped"and(fit==0 or fit==1 and doors.may_swap and n==1),"could replace a player weapon");doors.gives=(doors.gives or 0)+1;if fit==1 then doors.swaps=(doors.swaps or 0)+1;doors.back={doors.back and doors.back[2]or 1,item}end;if not(opts.full and opts.full[item])and not(opts.picky and n==1 and fit==0)then given[item]=2 end;return 1 end
  native["WEAPON::HAS_PED_GOT_WEAPON"]=function(h,item,a,b)assert(h=="ped"and a==0 and b==false);return bag[item]==true end
 end
 native["WEAPON::GET_PED_AMMO_TYPE_FROM_WEAPON"]=function(h,item)return item+1 end
 native["WEAPON::GET_PED_AMMO_BY_TYPE"]=function(h,k)return ammo[k]or 0 end
 native["WEAPON::GET_MAX_AMMO_BY_TYPE"]=function(h,b,k)b[0]=opts.max_ammo or 200;return not opts.no_max end
 native["WEAPON::SET_PED_AMMO_BY_TYPE"]=function(h,k,n)assert(n>(ammo[k]or 0));ammo[k]=math.min(n,200)end
 -- Weapons crate: an object that appears a moment after the request.
 local box={objects={},debits=0,asked=0,n=0};local MILITARY,CRATE="0x4F45ACF9028AAE59","0x0BFC532783B89628"
 if opts.crate then
  local K=opts.crate;local exists,coords,debit=native["ENTITY::DOES_ENTITY_EXIST"],native["ENTITY::GET_ENTITY_COORDS"],native["VISE::_BANK_DEBIT"]
  native["ENTITY::DOES_ENTITY_EXIST"]=function(h)if h:sub(1,3)=="box"then return box.objects[h]~=nil end return exists(h)end
  native["ENTITY::GET_ENTITY_COORDS"]=function(h)local o=box.objects[h];if o then return o.x,o.y,o.z end return coords(h)end
  if not K.missing then native["VISE::_CREATE_OBJECT"]=function(m,a,b,c,d)assert((m==(K.model or CRATE)or m==MILITARY)and d==false);box.asked=box.asked+1;if K.refused or K.refuse_wood and m~=MILITARY then return 0 end;if not K.lost then box.next={x=a,y=b,z=c,t=3,m=m}end;return 1 end end
  native["OBJECT::GET_CLOSEST_OBJECT_OF_TYPE"]=function(a,b,c,r,m)for h,o in pairs(box.objects)do if o.m==m and dist(a,b,o.x,o.y)<=r then return h end end;return string.rep("\0",16)end
  native["PED::_SET_PED_ARMOUR_ZONE_HEALTH"]=function(h,v,z)if K.no_vest then return end;box.vest=250 end
  native["MISC::GET_MODEL_DIMENSIONS"]=function(m,a,b)local s=K.sizes and K.sizes[m]or 1.2;for i=0,8,4 do a[i]=-s/2;b[i]=s/2 end end
  native["OBJECT::PLACE_OBJECT_ON_GROUND_PROPERLY"]=function(h)assert(box.objects[h]);return true end
  native["OBJECT::_HAS_PROP_STORAGE"]=function()return false end
  native["PATH::IS_POINT_ON_ROAD"]=function(a,b)return K.road==true or type(K.road)=="function"and K.road(a,b)end
  native["WATER::GET_WATER_HEIGHT_NO_WAVES"]=function(a,b,c,w)w[0]=c;return K.water==true end
  local inside=native["INTERIOR::GET_INTERIOR_AT_COORDS"];native["INTERIOR::GET_INTERIOR_AT_COORDS"]=function(a,b,c)local ok,r=pcall(inside,a,b,c);return K.interior or ok and r or 0 end
  do native["MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD"]=function(a,b,c,g,n)local up=K.roof and dist(a,b,x,y)>45;g[0]=p.ground+(up and 2.5 or 0);n[8]=1;return true end end
  native["INVENTORY::_SET_LONGARM_CARRY_LIMIT"]=function()error("the long gun limit must stay as it is")end
  native["WEAPON::GET_CURRENT_PED_WEAPON"]=function(h,b,point,f)assert(h=="ped"and f==false and(point==0 or point==9 or point==10));local w=doors.back and(point==9 and doors.back[1]or point==10 and doors.back[2]);if not w then return false end;b[0]=w;return true end
  native["WEAPON::_IS_WEAPON_A_LONGARM"]=function()return true end
  native["TASK::TASK_START_SCENARIO_IN_PLACE_HASH"]=function()error("no animation on the crate")end
  native["TASK::CLEAR_PED_TASKS"]=native["TASK::TASK_START_SCENARIO_IN_PLACE_HASH"]
  native["PED::_GET_PED_MAX_ARMOUR_ON_BODY_PART"]=function(_,z)return z==5 and 0 or 50 end
  native["PED::_FORCE_SET_PED_ARMOUR_ON_BODY_PART"]=function(_,v,z,d)assert(v==50 and z<5 and d==false);if K.no_vest then error("refused")end;if K.late_vest then return end;box.zones=box.zones or{};box.zones[z]=v;box.vest=0;for _,n in pairs(box.zones)do box.vest=box.vest+n end end
  native["PED::_GET_PED_TOTAL_ARMOUR"]=function()return box.vest or K.vest or 0 end
  native["VISE::_BANK_DEBIT"]=function(n)
   if not box.fee or n~=box.fee then return debit(n)end
   assert(next(box.objects),"paid before the crate was there");box.debits=box.debits+1
   if K.debit=="error"then error("debit")end;if K.debit then return K.debit end;delay=2;pending_charge=n;return n
  end
  function box.step()local q=box.next;if q then q.t=q.t-1;if q.t<=0 then box.n=box.n+1;box.objects[string.format("box%013d",box.n)]=q;box.next=nil end end end
 end
 if opts.near then
  local K=opts.near
  native["PATH::IS_POINT_ON_ROAD"]=function(a,b)return K.road~=nil and K.road(a,b)end
  native["WATER::GET_WATER_HEIGHT_NO_WAVES"]=function(a,b,c,w)w[0]=c;return K.water~=nil and K.water(a,b)end
  native["INTERIOR::GET_INTERIOR_AT_COORDS"]=function()return K.inside and 5 or 0 end
  native["MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD"]=function(a,b,c,g,n)if K.dead then return false end;g[0]=p.ground;n[8]=K.steep and K.steep(a,b)and .5 or 1;return c>=p.ground end
 end
 -- Emergency extraction: a helicopter that obeys the orders listed in opts.lift.
 local air={orders={},x=0,y=0,z=0,debits=0,sets=0,flags={}}
 if opts.lift then
  local L,HELI,PILOT=opts.lift,"0x964E35F77D2E6F77","0x6CDD53B4F85A54FC"
  local make,near,exists,coords,model,loaded,request,debit=native["VISE::_CREATE_VEHICLE"],native["ENTITY::_GET_ENTITIES_NEAR_POINT"],native["ENTITY::DOES_ENTITY_EXIST"],native["ENTITY::GET_ENTITY_COORDS"],native["ENTITY::GET_ENTITY_MODEL"],native["STREAMING::HAS_MODEL_LOADED"],native["STREAMING::REQUEST_MODEL"],native["VISE::_BANK_DEBIT"]
  air.id,air.pilot="heli000000000001","pilot00000000001"
  air.gps=L.gps==nil and{x=x+3000,y=y+400,z=0}or L.gps or nil
  native["MAP::IS_WAYPOINT_ACTIVE"]=function()if L.gps_error then error("no answer")end return air.gps~=nil end
  native["MAP::_GET_WAYPOINT_COORDS"]=function()local g=assert(air.gps,"no GPS point");return g.x,g.y,g.z end
  native["STREAMING::REQUEST_MODEL"]=function(h)if h==HELI or h==PILOT then return end request(h)end
  native["STREAMING::HAS_MODEL_LOADED"]=function(h)return h==HELI and not L.no_model or h==PILOT or loaded(h)end
  local function spawn(h,a,b,c)assert(h==HELI and not cars[air.id]);cars[air.id]={model=h,x=a,y=b,z=L.snap and p.ground or c,tracker=0x6CFDDD3E};air.made=c end
  native["VISE::_CREATE_VEHICLE"]=function(h,a,b,c,d)if h~=HELI then return make(h,a,b,c,d)end;if L.no_heli then return 1 end;spawn(h,a,b,c);return 1 end
  if opts.classic==false then
   native["VISE::_CREATE_VEHICLE_TRACKED"]=function(...)spawn(...);return 5 end
   native["VISE::_CREATE_RESULT"]=function()return 2,air.id end
  end
  native["VISE::_CREATE_PED"]=function(h)assert(h==PILOT);if not L.no_pilot then air.crew=true end;return 1 end
  native["PED::GET_CLOSEST_PED"]=function(_,_,_,_,_,_,b)b.s=air.crew and air.pilot or"ped";return true end
  native["ENTITY::DOES_ENTITY_EXIST"]=function(h)if h==air.pilot then return air.crew==true end return exists(h)end
  native["ENTITY::GET_ENTITY_MODEL"]=function(h)if h==air.pilot then return PILOT end;if h=="ped"then return"0x1"end return model(h)end
  native["ENTITY::GET_ENTITY_COORDS"]=function(h)if h==air.pilot then h=air.id end;return coords(h)end
  native["PED::IS_PED_DEAD_OR_DYING"]=function()return air.dead==true end
  local seats={};air.seats=seats
  native["PED::SET_PED_INTO_VEHICLE"]=function(h,v,n)assert(v==air.id and(not seats[n]or seats[n]==h),"seat taken");for k,o in pairs(seats)do if o==h then seats[k]=nil end end;seats[n]=h;if h=="ped"then aboard=v end end
  native["VEHICLE::GET_PED_IN_VEHICLE_SEAT"]=function(v,n)assert(v==air.id);return seats[n]or string.rep("\0",16)end
  -- Jason or Lucia, the one not played
  if L.mate then local m=L.mate;m.id="mate000000000000"
   local real,inside,any=native["ENTITY::DOES_ENTITY_EXIST"],native["PED::IS_PED_IN_VEHICLE"],native["PED::IS_PED_IN_ANY_VEHICLE"]
   local place,dead,kind=native["ENTITY::GET_ENTITY_COORDS"],native["ENTITY::IS_ENTITY_DEAD"],native["ENTITY::GET_ENTITY_MODEL"]
   local function seated(h)for n,o in pairs(seats)do if o==h then return n end end end
   m.seat=function()return seated(m.id)end
   native["PLAYER::GET_PLAYER_PED"]=function()return m.played and m.id or"ped"end
   native["PLAYER::_GET_PARTNER_PED"]=function()return m.played and"ped"or m.id end
   native["ENTITY::DOES_ENTITY_EXIST"]=function(h)if h==m.id then return true end return real(h)end
   native["ENTITY::GET_ENTITY_MODEL"]=function(h)if h==m.id then return"0x2"end return kind(h)end
   native["ENTITY::GET_ENTITY_COORDS"]=function(h)if h~=m.id then return place(h)end;if seated(h)then return place(air.id)end;return m.x,m.y,m.z end
   native["ENTITY::IS_ENTITY_DEAD"]=function(h)if h==m.id then return m.dead==true end return dead(h)end
   native["PED::IS_PED_DEAD_OR_DYING"]=function(h)if h==m.id then return m.dead==true end return air.dead==true end
   native["PED::IS_PED_IN_VEHICLE"]=function(h,v,...)if h==m.id then return v==air.id and seated(h)~=nil end return inside(h,v,...)end
   native["PED::IS_PED_IN_ANY_VEHICLE"]=function(h,...)if h==m.id then return seated(h)~=nil end return any(h,...)end
   local put_in=native["PED::SET_PED_INTO_VEHICLE"]
   native["PED::SET_PED_INTO_VEHICLE"]=function(h,v,n)if h==m.id then m.puts=(m.puts or 0)+1;if m.stuck then return end end;return put_in(h,v,n)end
   native["VEHICLE::_SET_VEHICLE_DOORS_LOCKED_FOR_PED"]=function(v,h,on)assert(v==air.id and(h=="ped"or h==m.id));air.locked=on end
   local function out(h)assert(h==m.id);local n=seated(h);if n then m.x,m.y,m.z=place(air.id);m.x=m.x+3;seats[n]=nil end end
   native["TASK::TASK_LEAVE_ANY_VEHICLE"]=function(h,a,b)assert(a==0 and b==0);m.asked=true;if not m.deaf then out(h)end end
   native["TASK::CLEAR_PED_TASKS_IMMEDIATELY"]=function(h,a,b)assert(a==false and b==false);m.pulled=true;out(h)end
  end
  native["TASK::TASK_ENTER_VEHICLE"]=function()error("the game's own way in pulls the pilot out")end
  native["VEHICLE::GET_VEHICLE_MAX_NUMBER_OF_PASSENGERS"]=function()return L.places or 3 end
  native["VEHICLE::_SET_VEHICLE_DOORS_LOCKED_FOR_PED"]=function(v,h,on)assert(v==air.id and(h=="ped"or L.mate and h==L.mate.id));air.locked=on end
  native["VEHICLE::SET_VEHICLE_EXCLUSIVE_DRIVER"]=function(v,h,n)assert(v==air.id and h==air.pilot and n==0);air.exclusive=true end
  native["VEHICLE::SET_VEHICLE_HAS_BEEN_OWNED_BY_PLAYER"]=function(v,on)assert(v==air.id and on)end
  native["VEHICLE::SET_VEHICLE_IS_STOLEN"]=function(v,on)assert(v==air.id and on==false);air.clean=true end
  native["PED::SET_PED_CONFIG_FLAG"]=function(h,f,on)assert(h==air.pilot and(f==215 or f==3)and on)end
  native["PAD::DISABLE_CONTROL_ACTION"]=function(_,c)if c==0xCEFD9220 then air.off=(air.off or 0)+1 end end
  if L.smooth~=false then
   -- Scripted: frozen, level, a small step at a time. The physics never gets it in the air.
   native["ENTITY::SET_ENTITY_VELOCITY"]=function(h,a,b,c)assert(h==air.id and a==0 and b==0 and c==0)end
   native["ENTITY::SET_ENTITY_ROTATION"]=function(h,a,b,c,o,f)assert(h==air.id and o==2 and f==false and a==0 and b==0 and air.frozen,"not level");air.turns=(air.turns or 0)+math.abs(c-(air.yaw or c));air.yaw=c end
   native["ENTITY::SET_ENTITY_COLLISION"]=function(h,a,b,c)assert(h==air.id and a==b and c==false);air.solid=a;cars[h].ghost=not a end
   native["VEHICLE::SET_VEHICLE_GRAVITY"]=function(h,on)assert(h==air.id);air.gravity=on end
   native["MISC::GET_MODEL_DIMENSIONS"]=function(m,a,b)assert(m==HELI);a[8]=-1.2;b[8]=2 end
   local function put(a,b,c)
    local v=cars[air.id];assert(air.frozen,"moved while the physics holds it")
    local far=math.sqrt((a-v.x)^2+(b-v.y)^2+(c-v.z)^2);assert(far<60*.05+.01,"jumps "..far)
    assert(c>=v.z or c>=zone_at(a,b).ground+1.19,"under the ground")
    if air.solid==false and c<v.z then air.touch=(v.z-c)/.05 end
    air.top=math.max(air.top or c,c);if opts.roofs then opts.roofs(a,b,c)end
    v.x,v.y,v.z=a,b,c;if aboard==air.id then x,y,z=a,b,c;air.carried=true end
   end
   native["ENTITY::SET_ENTITY_COORDS_NO_OFFSET"]=function(h,a,b,c,d,e,f,w)assert(h==air.id and d==false and e==false and f==false and w==0);if not L.heavy then put(a,b,c)end end
   air.put=L.heavy and function(a,b,c)local v=cars[air.id];if L.heavy==true then v.x,v.y,v.z=a,b,c;if aboard==air.id then x,y,z=a,b,c;air.carried=true end end end
   if L.roads then native["PATH::GET_CLOSEST_VEHICLE_NODE_WITH_HEADING"]=function(a,b,c,at,h,flags)
    assert(flags==1);local best,d;for _,r in ipairs(L.roads)do local n=dist(a,b,r.x,r.y);if not d or n<d then best,d=r,n end end
    at[0],at[4],at[8],h[0]=best.x,best.y,best.z,best.heading;return true end end
   native["VEHICLE::SET_VEHICLE_ON_GROUND_PROPERLY"]=function(h,a,b,c)assert(h==air.id and a==false and b==0 and c==false);return true end
  end
  native["VEHICLE::SET_VEHICLE_ENGINE_ON"]=function()end
  native["ENTITY::SET_ENTITY_INVINCIBLE"]=function(h,v)air.flags[h]=v end
  native["ENTITY::SET_ENTITY_VISIBLE"]=function(h,v)assert(h==air.pilot and v)end
  native["ENTITY::FREEZE_ENTITY_POSITION"]=function(h,v)assert(h==air.id);air.frozen=v;if v then air.vel=nil end end
  native["ENTITY::SET_ENTITY_COORDS"]=function(h,a,b,c)assert(h==air.id,"only the helicopter may be placed");if air.put and air.frozen and air.solid==false then air.put(a,b,c);return end;air.sets=air.sets+1;local v=cars[h];v.x,v.y,v.z=a,b,c;air.goal=nil end
  native["ENTITY::GET_ENTITY_SPEED"]=function()return air.goal and air.moving and 20 or 0 end
  native["TASK::TASK_HELI_MISSION"]=function(h,v,a,b,gx,gy,gz,m,speed)
   assert(h==air.pilot and v==air.id and #a==16 and seats[-1]==h and not air.frozen);air.vel=nil
   air.orders[#air.orders+1]=m;local key=m..((seats[0]or seats[1]or seats[2])and"+"or"")
   if not(L.deaf and(L.deaf==true or L.deaf[key]))then air.goal={x=gx+((m==19 or m==20 or m==4 and air.orders[#air.orders-1]==19)and L.astray or 0),y=gy,z=gz,s=speed}end
  end
  native["VISE::_BANK_DEBIT"]=function(n)if not air.id or n~=t_fee then return debit(n)end;assert(air.carried,"paid before being carried");air.debits=air.debits+1;if L.debit=="error"then error("debit")end;if L.debit then return L.debit end;delay=2;pending_charge=n;return n end
  function air.step(dt)
   local v,g=cars[air.id],air.goal;air.moving=false
   local w=air.vel
   if v and w and not air.frozen then
    local floor=zone_at(v.x,v.y).ground+1.2
    local z=v.z+w[3]*dt
    if z<floor and v.z>floor then air.touch=-w[3];air.pitch=math.max(math.abs(air.tilt[1]),math.abs(air.tilt[2]))end
    v.x,v.y,v.z=v.x+w[1]*dt,v.y+w[2]*dt,math.max(floor,z)
    if aboard==air.id then x,y,z=v.x,v.y,v.z;air.carried=true end
   end
   if v and g then
    local dx,dy,dz=g.x-v.x,g.y-v.y,g.z-v.z;local d=math.sqrt(dx*dx+dy*dy+dz*dz)
    if d>0.3 then local k=math.min(1,g.s*dt/d);v.x,v.y,v.z=v.x+dx*k,v.y+dy*k,v.z+dz*k;air.moving=true;if aboard==air.id then air.carried=true end end
    if aboard==air.id then x,y,z=v.x,v.y,v.z end
   end
  end
 end
 local prompts={}
 package.loaded.prompt_hub={register=function(o)assert(not prompts[o.id]);prompts[o.id]=o end,unregister=function(id)prompts[id]=nil end,tick=function()if opts.hub_error then error("hub")end end}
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
 package.loaded.cia_services_near=nil;package.preload.cia_services_near=function()error("missing")end
 if not opts.no_near then package.loaded.cia_services_near=assert(loadfile((file:gsub("cia_services%.luau$","lib/cia_services_near.luau"))))()end
 package.loaded.cia_services_rental=assert(loadfile((file:gsub("cia_services%.luau$","lib/cia_services_rental.luau"))))();package.loaded.cia_services_extraction=assert(loadfile((file:gsub("cia_services%.luau$","lib/cia_services_extraction.luau"))))();package.loaded.cia_services_update=assert(loadfile((file:gsub("cia_services%.luau$","lib/cia_services_update.luau"))))();package.loaded.cia_services_crate=assert(loadfile((file:gsub("cia_services%.luau$","lib/cia_services_crate.luau"))))();package.loaded.cia_services_sites=sites;package.loaded.cia_services_map_profile=opts.map_off and "off"or opts.logo and "logo"or"standard"
 vise={
  log=function(v)logs[#logs+1]=v end,on_tick=function(f)tick=f end,on_unload=function(f)unload=f end,time={now=function()return time end},
  events={on=function(e,f)if e=="phone_kit.call"then handler=f else bus[e]=f end end,emit=function(e,r)if e=="phone_kit.host"then frames[#frames+1]=r;bus[e](r)elseif e=="phone_kit.to_page"then events[#events+1]=r.v else reply=r.v end end},
  gameui=opts.logo and {text_key=function()return 55 end}or nil,
  native={available=function()return true end,resolve=function(n)resolves=resolves+1;return native[n]and"0x1"or nil end,handle_valid=function(h)return h=="ped"or type(h)=="string"and #h==16 and h~=string.rep("\0",16)end,
   call=function(n,s,...)
    native_count=native_count+1
    if n:find("WAYPOINT")and n~="MAP::IS_WAYPOINT_ACTIVE"and n~="MAP::_GET_WAYPOINT_COORDS"or n:find("DELETE_ENTITY")or n:find("DELETE_VEHICLE")or n:find("MISSION_ENTITY")then total_forbidden=total_forbidden+1;error("Forbidden native "..n)end
    if n:sub(1,5)=="MAP::"then assert(not opts.map_off);map_count=map_count+1 end
    if n=="PED::IS_PED_IN_ANY_VEHICLE"then assert(s=="h,b,b,b->b")elseif n=="PED::IS_PED_IN_VEHICLE"then assert(s=="h,h,b,b,b->b")end
    assert(native[n],n);return native[n](...)
   end},
  input={pad_just_pressed=function(k)local v=pad==k;pad=nil;return v end,just_pressed=function()return false end},
  storage={get=function(k)return store[k]end,set=function(k,v)if opts.no_storage then return false end;store[k]=v;return true end}
 }
 assert(loadfile(file))()
 local fuel={cap=60,level=60,sets=0}
 native["VEHICLE::_GET_VEHICLE_PETROL_CAPACITY_AND_LEVEL"]=function(h,a,b)assert(cars[h]);fuel.car=h;a[0]=fuel.cap;b[0]=fuel.level end
 native["VEHICLE::_SET_PETROL_LEVEL_FRACTION"]=function(h,f)assert(h==fuel.car and f>=0 and f<=1);fuel.sets=fuel.sets+1;fuel.level=f*fuel.cap end
 local function step(n)
  for _=1,n do
   time=time+.25
   for id,d in pairs(marker_remove_delay)do if d<=1 then marker_remove_delay[id]=nil;blips[id]=nil;removed=removed+1 else marker_remove_delay[id]=d-1 end end
   if delay>0 then delay=delay-1;if delay==0 then bank=bank-pending_charge end end
   item_step();if box.step then box.step()end;if opts.lift then for _=1,5 do air.step(.05);tick(.05)end else tick(.25)end
  end
 end
 step(28)
 local t={}
 t.rpc=function(fn,...)reply=nil;handler({id=1,app="cia-services",fn="cia.services."..fn,args={...}});step(1);return assert(reply,fn)end
 t.rent=function(id)return t.rpc("rent",id,"CONFIRM_RENT_RC16",fee(id,bank))end
 t.set_bank=function(v)bank=v end
 t.crateTick=function() time=time+.05;item_step();tick(.05) end
 t.step=step;t.tick=function(d)time=time+d;tick(d)end;t.move=function(a,b,c)x,y,z=a,b,c end;t.approach=function(q)t.move(q.x+160,q.y,q.z)end
 t.status=function()return t.rpc("status")end;t.wait=function()step(1250);assert(t.status().cooldown==0)end
 t.deliver=function()local q=pad_name(assert(t.status().order.site));t.approach(q);step(100);assert(t.status().order.phase=="active","Delivery phase "..tostring(t.status().order.phase).."\n"..table.concat(logs,"\n"));return q,active_car end
 t.aboard=function(v)aboard=v end;t.occ=function(v)occupied=v end;t.move_car=function(h,a,b,c)local v=assert(cars[h]);v.x,v.y,v.z=a,b,c end
 t.ended=function()local r=t.status();return t.rpc("endrental","CONFIRM_END_RC16",r.order.token)end
 t.car=function()return active_car end;t.cars=cars;t.blips=blips;t.logs=logs;t.toasts=toasts;t.bus=bus;t.frames=frames;t.store=store;t.bank=function()return bank end;t.debits=function()return debits end;t.created=function()return created end
 t.map_count=function()return map_count end;t.marker=function()return next(blips)end;t.manual_gps=function(v)if v~=nil then manual_gps=v end;return manual_gps end
 t.native=native;t.police=police;t.occupy_mission=function(v)mission=v end;t.bag=bag;t.ammo=ammo;t.doors=doors;t.box=box;t.blocked=blocked;t.press=function(k)pad=k end;t.prompt=function()local q=prompts.cia_crate;return q and q.when()and q or nil end
 t.air=air;t.board_prompt=function()local q=prompts.cia_extraction;return q and q.when()and q or nil end;t.pos=function()return x,y,z end
 t.unload=unload;t.native_count=function()return native_count end;t.resolves=function()return resolves end;t.stale_seat=function()return stale_seat end
 t.fuel=fuel;t.probes=function()return probes end;t.despawn=function(h)cars[h]=nil end;t.force_aboard=function(v)aboard=v end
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
for id in pairs(fee_table)do
 local cost=fee(id,10000)
 local t=harness({x=p.x+190,y=p.y,z=p.z,bank=10000,bool_debit=true,tracker=0x6CFDDD3E,no_near=true})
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
-- Every step, one euro below and exactly on it, for every vehicle.
for id in pairs(fee_table)do
 for _,bank in ipairs({10000,19999,20000,49999,50000,99999,100000,149999,150000,299999,300000,499999,500000,999999,1000000,5000000000})do
  local t=harness({bank=bank,no_near=true})
  local s=t.status();assert(s.bank==bank and s.prices[id]==fee(id,bank)and s.prices[id]>=1500 and s.prices[id]<=45000)
  assert(t.rent(id).state=="ok");t.step(40);assert(t.status().order.price==fee(id,bank)and t.bank()==bank-fee(id,bank)and t.debits()==1)
 end
end
do -- the balance crosses a step, up or down, between the display and the order
 for _,to in ipairs({50000,19999})do
  local t=harness({bank=20000});local shown=t.status().prices.rhino;t.set_bank(to)
  local r=t.rpc("rent","rhino","CONFIRM_RENT_RC16",shown)
  assert(r.state=="error"and r.message:find("No charge")and t.debits()==0 and not r.order and r.prices.rhino==fee("rhino",to)and r.bank==to)
  assert(t.rpc("rent","rhino","CONFIRM_RENT_RC16",r.prices.rhino).state=="ok"and t.debits()==1)
 end
end
do -- paying takes the balance under the step: the next fee follows
 local t=harness({bank=20500});assert(t.status().feeLevel==2)
 assert(t.rent("apc").state=="ok");t.step(40);local s=t.status();assert(s.bank==18500 and s.feeLevel==1 and s.prices.apc==1500 and s.order.price==2000)
end
do -- too poor, or balance unreadable: never charged
 local t=harness({bank=1499});assert(t.rent("apc").state=="error"and t.debits()==0)
 t=harness({bank=1500});assert(t.rent("apc").state=="ok");t.step(40);assert(t.bank()==0 and t.status().order.paid)
 t=harness({bank=-1});local s=t.status();assert(s.state=="ok"and not s.prices and not s.feeLevel)
 assert(t.rpc("rent","apc","CONFIRM_RENT_RC16",1500).state=="error"and t.debits()==0)
end
-- Road cars: open without a cloned key; armor confirmed part by part; other vehicles untouched.
do
 local BEST,BODY,TYRES,GLASS=0x06F8B9A9,0xCDFB47AB,0x814A5969,0xB8F23806
 local t
 local function go(id,opts)
  opts=opts or{};opts.x,opts.y,opts.z=p.x+190,p.y,p.z
  local h
  if fee_table[id]and(id=="apc"or id=="rhino")then t=harness(opts);assert(t.rent(id).state=="ok");t.step(40);local _;_,h=t.deliver()
  else opts.near={};opts.z=p.ground+1;t=harness(opts);assert(t.rent(id).state=="ok");t.step(120);h=t.car();assert(h and t.status().order.phase=="active",t.status().message)end
  t.step(60)
  return t,t.cars[h],t.status().order,opts.store
 end
 local S1,S2,S3=0xE98F6CA0,0x4FD248B1,0xECEABCD5
 local function siren(c)return c.parts and c.parts[S1]and c.parts[S2]and c.parts[S3]end
 local t,c,o,store=go("patriot",{store={}})
 assert(o.armor=="full"and c.parts[0xDB37E224]and not c.parts[BODY]and not c.parts[BEST]and not c.proofs and o.siren==nil and not c.presets)
 assert(c.doors==1 and c.keys==false and c.never==false and o.id=="patriot"and store.vip_delivery_purchase_v7.id=="apc")
 t,c,o=go("patriot",{refuse_parts={[0xDB37E224]=true}});assert(o.armor=="full"and c.proofs==1)
 t,c,o=go("patriot",{refuse_parts={[GLASS]=true}});assert(o.armor=="noglass"and not c.proofs)
 t,c,o=go("stockade");assert(o.armor=="standard"and c.burst==false and not c.asked and not c.proofs and o.siren==nil)
 local none={[S1]=true,[S2]=true,[S3]=true}
 local BAR,LIVERY,PAINT=0x3DF45510,0x805D8F10,0xFDB508CB
 for id,list in pairs({stanier={0x8BDE041C,0x2CA274DE,0x7F8AE636,0xD75192A7},buffalo={0x845C4327,0x84F29776,0x6FCFC207},bison={0x916E4C03,0x272B583F}})do
  -- The plain car takes the three siren parts: no police version is used.
  t,c,o=go(id);assert(o.siren=="fitted"and siren(c)and not c.presets and c.tracker==0)
  assert(o.armor=="full"and o.weak and c.keys==false and c.doors==1 and c.parts[BEST]and c.parts[TYRES]and c.parts[GLASS]and c.asked==6 and c.burst==false and c.proofs==1)
  -- It refuses them, one police version is unmarked: that one stays, whatever its rank.
  for n=1,#list do
   local presets={};for k,x in ipairs(list)do presets[x]=k==n and{{0,S1},{0,S2},{0,S3},{PAINT,0xC1}}or{{0,S1},{0,S2},{0,S3},{BAR,0xA0+k},{LIVERY,0xB0}}end
   t,c,o=go(id,{refuse_parts=none,presets=presets});assert(o.siren=="fitted"and siren(c)and c.presets==(id=="stanier"and 1 or n)and next(c.slots)==nil and c.tracker==0 and o.armor=="full",id..n)
  end
  -- Every version is marked: the one with the fewest markings, which are then taken off.
  local presets={};for k,x in ipairs(list)do presets[x]={{0,S1},{0,S2},{0,S3},{BAR,0xA0+k},{PAINT,0xC0},{0,0xB7EC0DD7}};if k~=1 then table.insert(presets[x],{LIVERY,0xB0})end end
  t,c,o=go(id,{refuse_parts=none,presets=presets})
  assert(o.siren=="fitted"and siren(c)and c.presets==(id=="stanier"and 1 or #list+1)and not c.slots[BAR]and not c.slots[LIVERY]and not c.slots[PAINT]and not c.parts[0xB7EC0DD7]and c.tracker==0)
  -- A marking that cannot be taken off ends the attempts, the siren stays.
  t,c,o=go(id,{refuse_parts=none,presets=presets,keep={[0xA1]=true,[0xA4]=true}});assert(o.siren=="fitted"and c.slots[BAR]==(id=="stanier"and 0xA4 or 0xA1)and o.armor=="full")
  -- Stanier: its known version comes without the siren, the others are tried.
  if id=="stanier"then local less={};for k,v in pairs(presets)do less[k]=v end;less[list[4]]={{BAR,0xA4}};t,c,o=go(id,{refuse_parts=none,presets=less});assert(o.siren=="fitted"and siren(c)and c.presets>=5 and not c.slots[BAR],c.presets)end
  -- The game refuses everything: a plain car, said as such, still delivered once.
  t,c,o=go(id,{refuse_parts=none});assert(o.siren=="none"and o.phase=="active"and o.armor=="full"and t.debits()==1)
  t,c,o=go(id,{refuse_parts={[BEST]=true,[0xDB37E224]=true,[TYRES]=true,[GLASS]=true}});assert(o.armor=="noglass"and c.proofs==1 and c.burst==false and o.siren=="fitted")
 end
 for _,id in ipairs({"apc","rhino"})do t,c,o=go(id);assert(o.armor==nil and c.doors==nil and c.keys==nil and not c.asked and c.burst==nil)end
end
-- Rentals: no storage, no sale. A tracker only next to a shop, only on our own vehicle.
do
 local MIL,SX,SY=0x6CFDDD3E,-1134.3,1208.3
 local function ride(t,h,x,y)t.aboard(h);t.move(x,y,7);t.move_car(h,x,y,7);t.step(6)end
 local t=harness({near={},x=p.x+190,y=p.y,z=p.ground+1});assert(t.rent("patriot").state=="ok");t.step(120);local a=t.car();local c=t.cars[a];t.step(40)
 assert(c.no_respray and not c.parts[MIL])
 t.move(SX+40,SY,7);t.step(6);assert(not c.parts[MIL],"tracker on an empty car")
 ride(t,a,SX+40,SY);assert(c.parts[MIL]);ride(t,a,SX+80,SY);assert(c.parts[MIL]);ride(t,a,SX+200,SY);assert(not c.parts[MIL])
 ride(t,a,SX,SY);assert(c.parts[MIL]);ride(t,a,p.x+900,p.y);assert(not c.parts[MIL])
 -- An ended rental is still covered; another car is never touched.
 t.ended();t.step(4);ride(t,a,SX,SY);assert(c.parts[MIL])
 t.cars["street0000000001"]={model="0xEAA63C6E490A96D5",x=SX,y=SY,z=7,dead=false,tracker=0};ride(t,a,SX+300,SY);ride(t,"street0000000001",SX,SY)
 assert(not t.cars["street0000000001"].parts and not t.cars["street0000000001"].no_respray)
 ride(t,a,SX,SY);t.unload("reload");assert(not c.parts[MIL])
 -- Refused by the game: three attempts, nothing else.
 t=harness({near={},x=p.x+190,y=p.y,z=p.ground+1,refuse_parts={[MIL]=true}});assert(t.rent("patriot").state=="ok");t.step(120);a=t.car();c=t.cars[a];t.step(40)
 local n=c.asked;ride(t,a,SX,SY);t.step(40);ride(t,a,SX+300,SY);ride(t,a,SX,SY);t.step(40);assert(c.asked==n+6 and not c.parts[MIL]and t.status().order.phase=="active")
 -- Kept out by hand: an unmarked police car, or any ground vehicle without the tracker.
 local FULL={[MIL]=true}
 local function own(id,opts)
  opts=opts or{};opts.near={};opts.x,opts.y,opts.z=p.x+190,p.y,p.ground+1;opts.refuse_parts=opts.refuse_parts or FULL
  local t=harness(opts);assert(t.rent(id).state=="ok");t.step(120);local h=t.car();t.step(40)
  local v={x=0,y=0,push=0,back=0,on=true};t.v=v;t.h=h;t.c=t.cars[h]
  -- As the real one: says "is this prompt valid", so it must not decide anything.
  t.native["PLAYER::IS_PLAYER_CONTROL_ON"]=function()return false end
  t.native["PAD::DISABLE_CONTROL_ACTION"]=function(p,c,x)assert(p==0 and x==false);if c==0x43DBF61F then v.menu=(v.menu or 0)+1 end end
  t.native["ENTITY::SET_ENTITY_VELOCITY"]=function(e,a,b,c)assert(e==h and c==0);v.push=v.push+1;if not v.dull then v.x,v.y=a,b end end
  t.native["ENTITY::SET_ENTITY_COORDS_NO_OFFSET"]=function(e,a,b,c)assert(e==h);v.back=v.back+1;if v.stay then return end;t.move_car(h,a,b,c);if t.held then t.move(a,b,c)end end
  t.held=true;t.aboard(h)
  return t
 end
 -- Drives at full throttle for some seconds; returns the closest it came to the shop.
 local function drive(t,x,y,dx,dy,secs,speed,z)
  local v,c=t.v,t.c;local least=1e9;speed=speed or 12;z=z or 7
  t.move(x,y,z);t.move_car(t.h,x,y,z);t.aboard(t.h);v.x,v.y=dx*speed,dy*speed
  for _=1,math.floor(secs*60)do
   local k=v.x*dx+v.y*dy;if k<speed then v.x,v.y=v.x+dx*10/60,v.y+dy*10/60 end
   local a,b=c.x+v.x/60,c.y+v.y/60;t.move_car(t.h,a,b,z);t.move(a,b,z);t.tick(1/60)
   least=math.min(least,math.sqrt((c.x-SX)^2+(c.y-SY)^2))
  end
  return least
 end
 for _,id in ipairs({"bison","buffalo","stanier","patriot"})do for _,angle in ipairs({0,1,2.5,4})do for _,speed in ipairs({4,12,25})do
  local q=own(id);local dx,dy=math.cos(angle),math.sin(angle)
  local least=drive(q,SX-dx*60,SY-dy*60,dx,dy,20,speed,3)
  assert(q.v.push>0 and least>9,id.." entered: "..least.." angle "..angle.." speed "..speed.." push "..q.v.push.." back "..q.v.back);q.v.x,q.v.y=0,0
  -- Backing out is free.
  local n=q.v.push;drive(q,q.c.x,q.c.y,-dx,-dy,4,6,3);assert(q.v.push<=n+1 and math.sqrt((q.c.x-SX)^2+(q.c.y-SY)^2)>24)
 end end end
 -- A push without effect: put back where it was.
 local q=own("bison");q.v.dull=true;local least=drive(q,SX-60,SY,1,0,12,8,3);assert(q.v.back>=1 and least>4,least)
 -- Passing in the street, on a bridge, in a scene, on foot, or with the tracker fitted: left alone.
 q=own("bison");drive(q,SX-60,SY+12,1,0,10,14,3);assert(q.v.push==0 and q.v.back==0)
 drive(q,SX-60,SY,1,0,10,14,15);assert(q.v.push==0)
assert(not q.v.menu)
 -- Inside whatever is done (the shop's own scene): four attempts, then only the menu is locked,
 -- also once the player is out of the seat. Free again after a while away.
 q=own("stanier");drive(q,SX-60,SY,1,0,1,6,3);q.v.dull,q.v.stay=true,true;q.move_car(q.h,SX+3,SY,3);q.move(SX+3,SY,3)
 for _=1,900 do q.tick(1/60)end;local n,m=q.v.push,q.v.menu;assert(q.v.back==4 and m>800,q.v.back)
 for _=1,60 do q.tick(1/60)end;assert(q.v.push==n and q.v.menu==m+60);q.aboard(nil);for _=1,60 do q.tick(1/60)end;assert(q.v.menu==m+120)
 q.move(SX+18,SY,3);for _=1,60 do q.tick(1/60)end;assert(q.v.menu<=m+155)
 -- An unmarked police car never gets a tracker, even if the game would take it.
 q=own("stanier",{refuse_parts={}});q.v.dull,q.v.stay=true,true;q.move_car(q.h,SX+3,SY,3);q.move(SX+3,SY,3);for _=1,600 do q.tick(1/60);assert(not q.c.parts[MIL])end
 q=own("patriot",{refuse_parts={}});drive(q,SX-60,SY,1,0,8,10,3);assert(q.c.parts[MIL]and q.v.push==0)
 q=own("bison");q.aboard(nil);q.move_car(q.h,SX+5,SY,3);q.move(SX,SY,3);q.step(20);assert(q.v.push==0 and q.v.back==0)
end
-- Unmarked police cars change out of sight, and are always shown in the end.
do
 local none={[0xE98F6CA0]=true,[0x4FD248B1]=true,[0xECEABCD5]=true}
 local S={{0,0xE98F6CA0},{0,0x4FD248B1},{0,0xECEABCD5},{0x3DF45510,0xA1}}
 local function go(opts)
  opts.near={};opts.x,opts.y,opts.z=p.x+190,p.y,p.ground+1;opts.refuse_parts=none;opts.presets={[0x916E4C03]=S,[0x272B583F]=S}
  local t=harness(opts);local alpha,vis,shown=255,true,0
  t.native["ENTITY::SET_ENTITY_VISIBLE"]=function(h,v)vis=v end
  t.native["ENTITY::SET_ENTITY_ALPHA"]=function(h,a,b)assert(b==false);alpha=a end
  for _,n in ipairs({"VEHICLE::_APPLY_VEHICLE_PRESET_BY_HASH","VEHICLE::_REMOVE_MOD_ITEM_FROM_VEHICLE"})do local real=t.native[n]
   t.native[n]=function(h,i)if n:find("APPLY")or i==0xA1 then assert(alpha==0 and vis==false,"police look in sight")end;return real(h,i)end end
  t.seen=function()return alpha==255 and vis end
  return t
 end
 local t=go({});assert(t.rent("bison").state=="ok");local hidden=0
 for _=1,1200 do t.step(1);if not t.seen()then hidden=hidden+1 end end
 assert(t.seen()and hidden>3 and hidden<30 and t.status().order.siren=="fitted",hidden)
 for _,how in ipairs({"end","unload","mission"})do
  t=go({});assert(t.rent("bison").state=="ok");local k=0;while t.seen()and k<3000 do t.step(1);k=k+1 end;assert(not t.seen())
  if how=="end"then t.ended()elseif how=="unload"then t.unload("reload")else t.occupy_mission(true)end
  if how~="unload"then for _=1,200 do t.step(1)end end
  assert(t.seen(),how)
  if how=="mission"then t.occupy_mission(false);for _=1,200 do t.step(1)end;assert(t.seen()and t.status().order.siren=="fitted")end
 end
end
-- Cars next to the player: free place, no pickup point, one debit, no other car taken for ours.
do
 local X,Y=p.x+500,p.y+700
 local function new(near,opts)opts=opts or{};opts.near=near or{};opts.x,opts.y,opts.z=X,Y,p.ground+1;return harness(opts)end
 local function at(t)local c=t.cars[t.car()];return c and dist(c.x,c.y,t.pos()),c end
 for _,classic in ipairs({true,false})do for _,id in ipairs({"patriot","stockade","stanier","buffalo","bison"})do
  local store={};local t=new(nil,{classic=classic,store=store});assert(t.rent(id).state=="ok");t.step(8)
  assert(not t.marker());t.step(100);local d=at(t);local s=t.status()
  assert(d>=8 and d<=13 and s.order.phase=="active"and s.order.near and s.order.site=="Near you"and not s.order.canChangePickup and t.debits()==1 and t.created()==1,tostring(d))
  t.step(12);assert(t.marker());local told=false;for _,m in ipairs(t.toasts)do local text=type(m)=="table"and table.concat({tostring(m.text),tostring(m.body),tostring(m[1]),tostring(m[2])})or tostring(m);if text:find("m [NESW]+ of you")then told=true end end;assert(told)
 end end
 -- Seven in a row, without moving: never on an earlier car.
 local t=new(nil,{bank=5000000});for i=1,7 do local r=t.rent(i%2==0 and"stanier"or"bison");assert(r.state=="ok",r.message);t.step(120);assert(t.created()==i and t.status().order.phase=="active",t.status().message);t.wait()end
 -- On the road only when there is nothing else; never in water, on a slope, indoors.
 t=new({road=function(a)return a>X end});t.rent("bison");t.step(120);local _,c=at(t);assert(c.x<=X)
 t=new({road=function()return true end});t.rent("bison");t.step(200);assert(at(t))
 t=new({water=function(a)return a>X-1 end});t.rent("bison");t.step(200);_,c=at(t);assert(c.x<X)
 t=new({inside=true},{walls={{x=X,y=Y,r=100,top=p.ground+9,low=p.ground+6}}});local r=t.rent("bison");assert(r.state=="error"and r.message:find("Go outside")and t.debits()==0)
 -- Nothing free: paid once, says so, and goes on when the player finds room.
 local K={steep=function()return true end};t=new(K);t.rent("bison");t.step(700);assert(not t.car()and t.status().message:find("No free place near you")and t.debits()==1 and t.status().order.phase=="assigned")
 K.steep=nil;t.step(200);assert(at(t)<=13 and t.debits()==1)
 -- Driving: waits, then comes to where the player stops.
 t=new();t.rent("bison");for i=1,60 do t.move(X+i*4,Y,p.ground+1);t.step(1)end;assert(not t.car()and t.status().message:find("Slow down"));t.step(120);assert(at(t)<=13 and t.debits()==1)
 -- A refused creation is retried, then offered again for free. Walking off starts over.
 t=new(nil,{refuse=2});t.rent("bison");t.step(300);assert(at(t)<=13)
 t=new(nil,{refuse=4});t.rent("bison");t.step(400);assert(t.status().order.phase=="failed"and t.debits()==1);assert(t.rpc("retry").state=="ok");t.step(150);assert(at(t)<=13 and t.debits()==1)
 -- The same model already parked in the street is not taken for the rented one.
 t=new();t.cars["street0000000001"]={model="0xEAA63C6E490A96D5",x=X+3,y=Y+17,z=p.ground+.5,dead=false,tracker=0};t.rent("bison");t.step(150);assert(t.status().order.phase=="active"and t.car()~="street0000000001"and t.cars["street0000000001"].doors==nil and t.cars[t.car()].doors==1)
 -- Without the module, or without obstacle checks: a pickup point, as before.
 t=harness({no_near=true,x=p.x+190});assert(t.rent("bison").state=="ok");t.step(40);assert(not t.status().order.near);t.deliver()
 -- Military vehicles keep their points.
 t=new();t.rent("rhino");t.step(120);assert(not t.car()and t.status().order.site:find("Point")and t.status().order.canChangePickup)
end
print("OK armored and unmarked cars next to the player: free place, roads last, driving, no room, retries, one debit, military points kept")
print("OK armored and unmarked cars: open, parts confirmed or replaced, other vehicles untouched")
print("OK fees by balance: 12 vehicles x 16 balances, step crossed before the order, low or unknown balance")
print("OK all 12 prices, 180m range, tracker pass, hide/show, aboard, read-only GPS, End rental leaves vehicle")
for _,opts in ipairs({{},{marker_queued=true},{marker_remove_fail=true},{classic=false}})do
 local t=harness(opts)
 assert(t.rent("lazer").state=="ok");t.step(20);local q,h=t.deliver()
 assert(t.rent("rhino").state=="busy"and t.debits()==1)
 t.aboard(h);t.wait()
 assert(t.rent("rhino").state=="ok");t.step(60)
 local r=t.status();assert(r.order.paid and r.order.id=="rhino"and r.order.site~=q.name and t.cars[h] and t.debits()==2 and t.bank()==355000)
 local q2,h2=t.deliver()
 assert(q2.id~=q.id and h2~=h and t.cars[h] and t.cars[h2] and t.created()==2)
end
print("OK new rental during old occupancy, distinct site, old car remains, independent even if old marker removal fails")
do
 local t=harness({reject_at=2})
 assert(t.rent("lazer").state=="ok");t.step(24);local q,h=t.deliver();t.wait()
 local old=t.status().order
 local r=t.rent("rhino");assert(r.state=="error"and r.order.token==old.token and r.order.id=="lazer"and t.cars[h]and t.bank()==379000)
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
 assert(t.toasts[1]:find("Agent, your ",1,true))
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
regression("rented vehicle: half of the fuel used is put back, refills and big drops untouched",function()
 local t=harness();assert(t.rent("rhino").state=="ok");t.step(20);local _,h=t.deliver();t.step(20);assert(t.fuel.sets==0 and t.fuel.car==h)
 for _=1,400 do t.fuel.level=t.fuel.level-0.05;t.step(1)end;assert(math.abs(t.fuel.level-50)<0.5,t.fuel.level)
 t.fuel.level=60;t.step(20);assert(t.fuel.level==60);t.fuel.level=20;t.step(20);assert(t.fuel.level==20)
 local d=harness();d.fuel.cap=0;assert(d.rent("rhino").state=="ok");d.step(20);d.deliver();d.step(40);assert(d.fuel.sets==0)
end)
regression("police memory: slower with the app closed, never stale in the app",function()
 local t=harness({known={}});local reads=0;local real=t.native["PLAYER::GET_PLAYER_WANTED_LEVEL"]
 t.native["PLAYER::GET_PLAYER_WANTED_LEVEL"]=function(h)reads=reads+1;return real(h)end
 t.step(80);assert(reads>=3 and reads<=5,reads.." reads in 20 s, app closed")
 t.police.level=3;assert(t.status().wanted.stars==3,"a request reads it again first")
 t.bus["phone_kit.to_host"]({t="open",app="cia-services"});reads=0;t.step(80);assert(reads>=18,reads.." reads in 20 s, app open")
end)
regression("native lookups are cached",function()
 local t=harness();assert(t.rent("rhino").state=="ok");t.step(20);t.deliver();t.step(100)
 local n=t.resolves();t.step(400);assert(t.resolves()==n,(t.resolves()-n).." lookups in 100 s of play")
end)
do -- weapons crate: there before paying, one debit, 50 to 80 m, nothing of the player's lost
 local s0=sites[11];local DUKE,LAIRD,SUPER,RPG,GLR,KNIFE=0x298D4E30,0x13A8DC79,0xA4C51AAE,0x1FEF3CBD,0x7115D13A,0x4969611C
 local function new(o,more)
  local h={crate=o or{},x=s0.x+160,y=s0.y,z=s0.ground+1};for k,v in pairs(more or{})do h[k]=v end
  local t=harness(h);t.k=function()return t.status().crate end
  t.ask=function()local fee=t.k().fee;t.box.fee=fee;return t.rpc("crate","CONFIRM_CRATE",fee,t.kit or"forces")end
  t.till=function()for _=1,500 do if not t.k().busy then return t.k()end;t.step(1)end;error("busy: "..tostring(t.k().text).."\n"..table.concat(t.logs,"\n",math.max(1,#t.logs-20)))end
  t.object=function()return next(t.box.objects)end
  t.go=function(kit)t.kit=kit;local r=t.ask();assert(r.state=="ok",tostring(r.message).."\n"..table.concat(t.logs,"\n",math.max(1,#t.logs-6)));local c=t.till();assert(c.left,tostring(c.message).."\n"..table.concat(t.logs,"\n",math.max(1,#t.logs-8)));local h,q=t.object();return h,q end
  t.beside=function()local _,q=t.object();t.move(q.x+2,q.y,q.z+1);t.step(6)end
  return t
 end
 local function free(t,text)local b=t.bank();local c=t.till();assert(c.message:find(text)and c.message:find("No charge")and c.failed and not c.left and c.cooldown==0,c.message);assert(t.box.debits==0 and t.bank()==b)end
 for i,bank in ipairs({19999,20000,50000,149999,150000,300000,500000,1000000})do assert(new({},{bank=bank}).k().fee==({1500,2000,2500,4000,5500,7000,10000,13500})[i])end
 for _,logo in ipairs({true,false})do
  local t=new({},{logo=logo});local x0,y0=t.pos();assert(#t.k().kits==7 and t.rpc("crate","CONFIRM_CRATE",1,"forces").state=="error"and t.rpc("crate","CONFIRM_CRATE",7000).message:find("Choose a weapons kit")and t.rpc("crate","CONFIRM_CRATE",4500,"x").state=="error"and t.rpc("crate").state=="error"and t.rpc("takeweapons").state=="error")
  local h,q=t.go();local d=dist(x0,y0,q.x,q.y);assert(d>=50 and d<=80,d);t.step(8)
  assert(t.box.debits==1 and t.bank()==393000 and t.k().cooldown>280 and #t.k().left==6 and t.k().kit=="Special Forces" and t.k().message:find("Fee: 7000"))
  assert(t.marker()and not t.prompt()and t.rpc("takeweapons").state=="error"and not t.doors.gives,"far away");assert(t.ask().state=="busy")
  t.beside();assert(t.prompt()and t.prompt().entity==h);assert(t.prompt().text()=="TAKE WEAPONS");t.prompt().on_press();t.step(2);assert(t.k().taking and t.doors.gives or t.box.vest,"one press");t.step(120);for _,id in ipairs({DUKE,SUPER,0xC24E18BF,0x25EAE03C})do assert(t.ammo[id+1]==200,"as much as the player can carry")end
  for _,id in ipairs({DUKE,SUPER,KNIFE})do assert(t.bag[id])end;assert(t.box.vest==250 and t.doors.gives==5 and not t.k().left and not t.prompt()and t.k().message=="All weapons taken.",tostring(t.box.vest).." "..t.doors.gives.." "..table.concat(t.logs,"\n",#t.logs-20))
  t.step(20);assert(not t.marker()and t.box.debits==1 and t.box.asked==1)
 end
 -- a vest already on is made new, and one the game does not confirm does not stay in the crate
 for _,o in ipairs({{vest=40},{vest=250},{no_vest=true},{late_vest=true}})do local t=new(o);t.go();t.beside();t.rpc("takeweapons");t.step(120);assert(not t.k().left and(o.no_vest or t.box.vest==250),t.k().message)end
 -- every kit: two long guns and one handgun at most, no gun twice
 local t=new();for _,k in ipairs(t.k().kits)do local n=0;for _,i in ipairs(k.items)do for _,w in ipairs({"Duke 556","Laird 350","Super400","H-AT RPG","GLR40","VF5","PD-90","AZ1200","M350 LMG","KVGA-12","FF-50","Internal Affairs FF-SR","M306 TMR"})do if i==w then n=n+1 end end end;assert(n==(k.id=="assassin"and 1 or 2),k.id);assert((k.quiet==true)==(k.id=="assassin"or k.id=="stealth"),k.id)end
 for id,want in pairs({explosives={GLR,RPG},assassin={0x2F824957,0x362C337E,KNIFE},stealth={DUKE,0x9B877501,0x5875B5DC},close={0x78F78BAD,0x2E40179C,0x82ACE2D4,0xA17B7528},heavy={0xD1882243,0x62315124},range={0xF6F083A9,0xCF339C0D}})do t=new();t.go(id);t.beside();assert(t.rpc("takeweapons").state=="ok");t.step(120);for _,w in ipairs(want)do assert(t.bag[w])end;assert(not t.k().left and not t.doors.swaps)end
 -- suppressors: given, found on the gun, put on once; the gun is delivered whatever happens
 local function quiet(o,more)
  o=o or{};local w=new({},more);local n=w.native;local inv={parts={},equips=0,asks=0,sets=0,removed=0};local hand,give=0,n["VISE::_GIVE_ITEM_TO_PED"]
  local MUTES={[0xC434F4E4]=0x2F824957,[0xDCC9B6E9]=DUKE,[0xE08CC7D5]=0x9B877501,[0x50C0E27C]=0x362C337E,[0x4CDD20B8]=0x5875B5DC,[0x42B2465F]=0x362C337E,[0xF70AEB6B]=DUKE,[0xEE1562E6]=0x9B877501,[0xA789560F]=0x5875B5DC}
  n["WEAPON::SET_CURRENT_PED_WEAPON"]=function(h,g)assert(h=="ped");inv.sets=inv.sets+1;if not o.no_hand then hand=g end end
  n["WEAPON::GET_CURRENT_PED_WEAPON"]=function(h,b,point)if point~=0 or hand==0 then return false end;b[0]=hand;return true end
  n["WEAPON::_IS_WEAPON_A_LONGARM"]=function()return false end
  n["WEAPON::_IS_PED_CURRENT_WEAPON_SILENCED"]=function()for _,q in ipairs(inv.parts[hand]or{})do if q.worn and MUTES[q.key]then return true end end;return false end
  n["WEAPON::GET_PED_WEAPON_GUID_AT_ATTACH_POINT"]=function(h,b,point,f)assert(point==0 and f==false);b.g=hand;return hand~=0 end
  n["INVENTORY::_INVENTORY_GET_INVENTORY_ID_FROM_PED"]=function()return o.no_inventory and 0 or 7 end
  local function base()inv.parts[hand]=inv.parts[hand]or{{key=hand==0x2F824957 and 0x41559EC9 or hand==DUKE and 0x9BA8A4F5 or 0xFFFF,slot=hand==0x2F824957 and 0x100CB60C or 9,worn=true}};return inv.parts[hand]end
  n["INVENTORY::INVENTORY_GET_INVENTORY_ITEM"]=function(i,g,b)if o.throws then error("inventory")end;if g.base then b[0x38]=#base()else b[0x10]=g.g;b[0x38]=1 end;return true end
  n["INVENTORY::_INVENTORY_GET_INVENTORY_ITEM_CHILD"]=function(i,g,k,b)if not g.base then b.base=true;b[0x10]=hand==0x2F824957 and inv.variant and 0xE96513DC or 1;b[0x24]=0xA09E1E6F;b[0x28]=1;b[0x38]=#base();return true end;local q=base()[k+1];b.q=q;b[0x10]=q.key;b[0x24]=q.slot;b[0x28]=q.worn and 1 or 0;return true end
  n["INVENTORY::_INVENTORY_EQUIP_ITEM_WITH_GUID"]=function(i,g,on)assert(g.q,"only a part");inv.equips=inv.equips+1;if not o.stuck then g.q.worn=on end;return 1 end
  n["VISE::_GIVE_ITEM_TO_PED"]=function(h,item,c,fit)if item==0xE96513DC then inv.variant=true;return 1 end;if not MUTES[item]then return give(h,item,c,fit)end;assert(MUTES[item]==hand and(c==1 or c==2)and(fit==0 or fit==3));inv.asks=inv.asks+1;if not o.lost and c==2 and inv.asks>=(o.copies or 0)and(not o.second or fit==3)and not(o.fresh_slot and #base()>0 and base()[1].key~=0xFFFF and base()[1].worn)then table.insert(base(),{key=item,slot=hand==0x2F824957 and 0x100CB60C or 9,worn=false})end;return 1 end
  n["INVENTORY::_REMOVE_INVENTORY_ITEM_BY_GUID"]=function(i,g)assert(g.q and(g.q.key==0x41559EC9 or g.q.key==0x9BA8A4F5),"only a flash hider");inv.removed=inv.removed+1;for k,q in ipairs(base())do if q==g.q then table.remove(base(),k)end end;return 1 end
  if o.object then
   local obj=string.rep("r",16)
   local exists=n["ENTITY::DOES_ENTITY_EXIST"]
   local silent=n["WEAPON::_IS_PED_CURRENT_WEAPON_SILENCED"]
   local guid=n["WEAPON::GET_PED_WEAPON_GUID_AT_ATTACH_POINT"]
   n["WEAPON::GET_PED_WEAPON_GUID_AT_ATTACH_POINT"]=function(h,b,p,f)b[0]=o.serial or 44;return guid(h,b,p,f)end
   n["ENTITY::DOES_ENTITY_EXIST"]=function(h)if h==obj then return true end;return exists(h)end
   n["WEAPON::GET_CURRENT_PED_WEAPON_ENTITY_INDEX"]=function(h,a)assert(a==0);return obj end
   n["WEAPON::_GET_WEAPON_TYPE_FROM_OBJECT"]=function(h)assert(h==obj);return o.wrong and 1 or hand end
   local parts={[0x41559EC9]=true};inv.object=parts
   n["WEAPON::_IS_WEAPON_MOD_ON_WEAPON_OBJECT"]=function(h,key)return parts[key]==true end
   n["WEAPON::_REMOVE_WEAPON_OBJECT_COMPONENT"]=function(h,key)parts[key]=nil;return true end
   n["WEAPON::_ADD_WEAPON_OBJECT_COMPONENTS"]=function(h,r)assert(h==obj and r[8]==1 and r[12]==1 and r[16]==4);parts[r[40]]=true;return true end
   n["WEAPON::_IS_PED_CURRENT_WEAPON_SILENCED"]=function()if hand==0x2F824957 then return not o.visual and parts[0xC434F4E4]==true end;return silent()end
  end
  w.inv=inv;return w
 end
 t=new({},{no_max=true});t.go();t.beside();t.rpc("takeweapons");t.step(120);assert(t.ammo[DUKE+1]==200 and t.ammo[0xC24E18BF+1]==200,"no limit read: the game cuts")
 for _,id in ipairs({"assassin","stealth"})do
  local guns=id=="assassin"and 2 or 3;local store={}
  t=quiet();t.go(id);t.beside();t.rpc("takeweapons")
  local ticks=0
  repeat t.crateTick();ticks=ticks+1 until (t.toasts[#t.toasts] or ""):find("All weapons taken") or ticks>=240
  print("Simulated collection",id,ticks*.05,t.k().message)
  assert(not t.k().left and ticks<100 and not t.k().message:find("No supp"),t.k().message)
  t=quiet({},{store=store});t.go(id);t.beside();t.rpc("takeweapons");t.step(300);assert(not t.k().left and t.k().message:find("^All weapons taken%. Suppressor on: ")and not t.k().message:find("No supp"),t.k().message)
  if id=="assassin" then assert(t.inv.variant and not t.k().message:find("unconfirmed"),t.k().message)end
  assert(t.inv.removed==0 and t.inv.asks==guns and t.inv.equips==guns*2,t.inv.asks.." "..t.inv.equips);for _,g in pairs(t.inv.parts)do assert(not g[1].worn and g[2].worn,"flash hider off, suppressor on")end;assert(store.cia_suppressor_rc36.trying==false)
  t=quiet({second=true});t.go(id);t.beside();t.rpc("takeweapons");t.step(600);assert(not t.k().left and t.k().message:find("Suppressor on: ")and not t.k().message:find("No supp")and t.inv.asks==guns*2)
  t=quiet({copies=2});t.go(id);t.beside();t.rpc("takeweapons");t.step(600);assert(not t.k().message:find("No supp"),"other copies of the gun first")
  t=quiet({fresh_slot=true});t.go(id);t.beside();t.rpc("takeweapons");t.step(900);assert(not t.k().message:find("No supp")and t.inv.removed==(id=="assassin"and 0 or 1),t.k().message)
  t=quiet({fresh_slot=true},{bag={[0x2F824957]=true,[DUKE]=true}});t.go(id);t.beside();t.rpc("takeweapons");t.step(900);assert(t.k().message:find("No suppressor on: ")and t.inv.removed==0,"the player's own gun is left as it is")
  for _,o in ipairs({{lost=true},{stuck=true},{no_hand=true},{no_inventory=true},{throws=true}})do t=quiet(o);t.go(id);t.beside();t.rpc("takeweapons");t.step(1500);assert(not t.k().left and t.k().message:find("^All weapons taken%. No suppressor on: ")and t.k().message:find("Ammu%-Nation")and t.inv.asks<=guns*5,t.k().message)end
  if id=="assassin"then
   for _,o in ipairs({{object=true},{object=true,visual=true},{object=true,wrong=true}})do
    t=quiet(o);t.go(id);t.beside();t.rpc("takeweapons");t.step(350)
    assert(t.k().ffSuppressed==not(o.visual or o.wrong))
    local parts=t.inv.object
    if o.visual or o.wrong then
     assert(parts[0x41559EC9] and not parts[0xC434F4E4] and t.k().message:find("No suppressor"),t.k().message)
    else
     assert(parts[0xC434F4E4] and not parts[0x41559EC9] and not t.k().message:find("No suppressor"),t.k().message)
     local draw=t.native["WEAPON::SET_CURRENT_PED_WEAPON"]
     for _,serial in ipairs({45,44})do
      draw("ped",0x5595784F);t.step(30);parts[0x41559EC9]=true;parts[0xC434F4E4]=nil;o.serial=serial
      draw("ped",0x2F824957);t.step(35);assert((parts[0xC434F4E4]==true)==(serial==44),"rifle GUID")
     end
    end
   end
   t=quiet({lost=true});t.go(id);t.beside();t.rpc("takeweapons");t.step(1500)
   assert(t.inv.removed==0 and t.inv.parts[0x2F824957][1].worn,"restore original FF-SR muzzle on refusal")
   t=quiet();t.native["WEAPON::_IS_PED_CURRENT_WEAPON_SILENCED"]=function()return false end
   t.go(id);t.beside();t.rpc("takeweapons");t.step(900);assert(t.k().message:find("No suppressor on: Internal Affairs FF%-SR"))
  end
  -- the game stopped in the middle of it once: never tried again
  t=quiet({},{store={cia_suppressor_rc36={trying=true}}});t.go(id);t.beside();t.rpc("takeweapons");t.step(300);assert(not t.k().left and t.inv.asks==0 and t.inv.sets==0 and t.k().message:find("No suppressor"))
 end
 t=quiet();t.go("forces");t.beside();t.rpc("takeweapons");t.step(200);assert(not t.k().left and t.inv.asks==0 and t.inv.sets==0,"only the quiet kits")
 -- two handguns already: the pistol waits, and is swapped only when asked
 do local full={[0x362C337E]=true};t=quiet({},{full=full});t.go("assassin");t.beside();t.rpc("takeweapons");t.step(300);local k=t.k();assert(#k.left==1 and k.choose[1]=="Girardi ES9"and k.message:find("2 handguns")and not t.doors.swaps,k.message)
  full[0x362C337E]=nil;assert(t.rpc("takeweapons","Girardi ES9").state=="ok");t.step(200);assert(not t.k().left and t.bag[0x362C337E])end
 -- the wheel is full: long guns stay in the crate, nothing is called received, nothing is lost
 t=new();t.doors.back={1,2};t.go("explosives");t.beside();t.rpc("takeweapons");t.step(120)
 local k=t.k();assert(#k.left==2 and k.choose[1]=="GLR40"and k.message:find("^3 taken")and k.message:find("wheel holds 2")and not t.bag[GLR]and not t.doors.swaps,k.message)
 assert(t.prompt().text()=="TAKE WEAPONS"and t.rpc("takeweapons","Duke 556").state=="error")
 -- one chosen by name is swapped, and only that one
 t.doors.may_swap=true;assert(t.rpc("takeweapons","GLR40").state=="ok");t.step(40);k=t.k();assert(t.bag[GLR]and #k.left==1 and t.doors.swaps==1 and k.message=="GLR40 taken.",k.message)
 -- owned but out of sight, as earlier versions left some: never called received
 t=new({},{bag={[GLR]=true}});t.doors.back={1,2};t.go("explosives");t.beside();t.rpc("takeweapons");t.step(120);k=t.k();assert(#k.left==2 and k.left[1]=="GLR40",k.message)
 t.doors.may_swap=true;t.rpc("takeweapons","GLR40");t.step(40);assert(#t.k().left==1 and t.doors.swaps==1)
 -- no room at all for one: it stays, and can be taken later
 local full={[SUPER]=true};t=new({},{full=full,bag={[DUKE]=true}});t.go();t.beside();t.rpc("takeweapons");t.step(200)
 assert(#t.k().left==1 and t.k().left[1]=="Super400"and t.ammo[DUKE+1]==200);full[SUPER]=nil;t.rpc("takeweapons");t.step(40);assert(not t.k().left)
 -- walking away or getting in a car while taking: the rest stays
 t=new();local h=t.go();t.beside();t.rpc("takeweapons");t.step(3);local x,y,z=t.pos();t.move(x+40,y,z);t.step(6);assert(not t.k().taking and #t.k().left>0 and not t.prompt())
 t=new({},{hub_error=true});t.go();t.beside();assert(t.rpc("takeweapons").state=="ok");t.step(120);assert(not t.k().left)
 -- the game clears the crate: put back for free, three times at most
 t=new();h=t.go();t.box.objects={};t.step(60);assert(t.object()and t.box.debits==1 and t.box.asked==2);t.beside();assert(t.prompt())
 for _=1,4 do t.box.objects={};t.step(60)end;assert(not t.k().left and t.k().failed and t.box.debits==1)
 -- failures before the crate is there are free
 for text,o in pairs({["could not be created"]={refused=true},["did not arrive"]={lost=true},["No free place"]={water=true}})do t=new(o);assert(t.ask().state=="ok");free(t,text)end
 t=new({road=true});t.go()
 -- the game refuses the wooden crate: the military one comes instead
 t=new({refuse_wood=true});local _,q=t.go();assert(q.m=="0x4F45ACF9028AAE59"and t.box.debits==1)
 -- the prompt alone
 t=new();t.go();t.beside();t.prompt().on_press();t.step(120);assert(not t.k().left)
 -- whatever an earlier test version had picked by itself, everyone gets the same crate
 do t=new({},{store={cia_crate_model_v1={name="crate_wood_04a"}}});local _,made=t.go();assert(made.m=="0x0BFC532783B89628")end
 -- at the wheel: waits while fast, lands near the place where the player slows down
 t=new();t.aboard("somecar");assert(t.ask().state=="ok");t.till();assert(t.k().left and t.box.debits==1)
 t=new({lost=true});t.aboard("somecar");t.ask();for i=1,200 do local x,y,z=t.pos();t.move(x+5,y,z);t.step(1)end
 assert(t.k().busy and t.k().cancel and t.k().text:find("slow down")and t.box.debits==0 and t.box.asked<=1)
 assert(t.rpc("cancelcrate").state=="ok"and not t.k().busy and t.k().message:find("No charge")and t.rpc("cancelcrate").state=="error")
 t=new();t.aboard("somecar");t.ask();for i=1,200 do local x,y,z=t.pos();t.move(x+5,y,z);t.step(1)end;t.box.objects={};t.box.asked=0
 t.till();do local x,y=t.pos();local _,q=t.object();local d=dist(x,y,q.x,q.y);assert(t.k().left and d>=50 and d<=81 and t.box.debits==1,d)end
 t=new();t.ask();for i=1,2500 do local x,y,z=t.pos();t.move(x+(i%400<200 and 5 or -5),y,z);t.step(1)end;assert(not t.k().busy and t.k().message:find("10 minutes")and t.box.debits==0)
 t=new({roof=true});t.ask();free(t,"No free place")
 t=new({},{walls={{x=s0.x+160,y=s0.y,r=120,top=300}}});t.ask();free(t,"No free place")
 t=new({missing=true});assert(t.ask().state=="error");t=new({},{probe="missing"});assert(t.ask().state=="error");t=new({},{no_give=true});assert(t.ask().state=="error")
 t=new({},{bank=499});assert(t.ask().state=="error"and t.box.asked==0)
 t=new();t.occupy_mission(true);assert(t.rpc("crate","CONFIRM_CRATE",7000).state=="error")
 t=new({lost=true});t.ask();t.step(8);t.occupy_mission(true);t.step(30);t.occupy_mission(false);free(t,"cancelled")
 t=new();t.ask();t.set_bank(100);t.till();assert(t.box.debits==0 and t.k().message:find("Insufficient")and not t.k().left)
 -- payment: never a second debit
 t=new({debit=0});t.ask();t.till();assert(t.box.debits==1 and not t.k().left and t.k().message:find("Payment declined"))
 t=new({debit="error"});t.go();t.step(40);assert(t.box.debits==1 and t.k().message:find("Check your balance"))
 -- with a rental: never two payments at once, and the wait survives a restart
 t=new();assert(t.rent("apc").state=="ok"and t.ask().state=="busy");t.step(20);assert(t.ask().state=="ok");t.till();assert(t.k().left and t.debits()==1 and t.box.debits==1 and t.status().order)
 local store={};t=new({},{store=store});t.go();t=new({},{store=store});assert(t.k().cooldown>0 and not t.k().left and t.ask().state=="busy")
 -- an interior number in the open, as reported in the game: delivered; under a real roof: not
 t=new({interior=77});t.go();t=new({interior=77},{walls={{x=s0.x+160,y=s0.y,r=300,top=300}}});t.ask();free(t,"No free place")
 -- the app leaves the phone before anything that takes the phone out of the hand
 t=new();t.go();t.beside();local host,up=0,t.bus["phone_kit.to_host"];t.bus["phone_kit.host"]=function(m)if m.t=="exit"then host=host+1;up({t="close"})end end
 t.step(2);assert(t.blocked.n==0);up({t="open",app="wallet"});t.step(2);assert(t.blocked.n==0)
 up({t="open",app="cia-services"});t.step(2);assert(t.blocked[0xFEFAB9B4]and t.blocked[0xCEFD9220]and host==0)
 assert(t.rpc("takeweapons").state=="ok"and host==1 and not t.doors.gives);t.step(2);assert(not t.doors.gives);t.step(120);assert(not t.k().left)
 local n=t.blocked.n;t.step(4);assert(t.blocked.n==n,"controls given back")
 up({t="open",app="cia-services"});t.step(1);t.press("Y");t.step(1);assert(host==2);t.step(8);n=t.blocked.n;t.step(4);assert(t.blocked.n==n)
 up({t="open",app="cia-services"});t.step(1);up({t="close"});t.step(8);n=t.blocked.n;t.step(4);assert(t.blocked.n==n and host==2)
 -- a later order leaves the first crate behind
 t=new();t.go();t.step(1300);assert(t.k().cooldown==0);t.go();t.step(20);assert(t.box.debits==2 and t.box.n==2)
 -- the outfits are set aside: nothing of them is offered or run
 t=new();assert(t.status().outfits==nil and t.status().clothes==nil and t.k().fee);for _,m in ipairs({"outfit","takeoutfit","canceloutfit","ownclothes"})do local r=t.rpc(m,"CONFIRM_CRATE",1500,"police");assert(r.state=="error"and r.message:find("unavailable"),r.message)end
 t=new();t.go();t.beside();t.unload("reload");assert(not t.prompt())
end
print("OK weapons crate: 50 to 80 m, paid once it is there, seven kits, two long guns at most, suppressors tried once and never in the way, swaps only when asked, failures free")
do -- wanted level: stars first, one debit, wait between two uses
 local function ask(t)local w=t.status().wanted;return t.rpc("wanted","CONFIRM_WANTED",w.fee)end
 for i,bank in ipairs({19999,20000,50000,149999,150000,300000,500000,1000000})do assert(harness({bank=bank}).status().wanted.fee==({2500,5000,7500,12000,15000,22500,45000,75000})[i])end
 local t=harness({stars=3,bank=100000});local w=t.status().wanted;assert(w.stars==3 and w.fee==12000 and w.cooldown==0)
 assert(t.rpc("wanted","CONFIRM_WANTED",1).state=="error"and t.rpc("wanted").state=="error"and t.police.clears==0)
 assert(ask(t).state=="ok"and t.police.debits==0 and t.rent("apc").state=="busy"and ask(t).state=="busy");t.step(20)
 w=t.status().wanted;assert(w.stars==0 and w.cooldown>580 and w.cooldown<=600 and not w.busy and not w.failed and t.police.debits==1 and t.police.clears==1 and t.bank()==88000,w.message)
 t.police.level=2;assert(ask(t).state=="busy"and t.police.clears==1);t.step(3600);assert(ask(t).state=="ok");t.step(20);assert(t.police.debits==2)
 local n
 -- the wait survives a restart
 local store={};t=harness({stars=2,store=store});ask(t);t.step(20);n=harness({stars=2,store=store});assert(n.status().wanted.cooldown>0 and ask(n).state=="busy"and n.police.clears==0)
 -- the game refuses, then gives up: free
 t=harness({stars=4,stubborn=3});ask(t);t.step(30);assert(t.police.clears==3 and t.police.debits==1)
 t=harness({stars=4,stubborn=99});local b=t.bank();ask(t);t.step(40);w=t.status().wanted;assert(t.police.clears==3 and t.police.debits==0 and t.bank()==b and w.failed and w.cooldown==0 and w.message:find("No charge"))
 -- face, outfit and vehicle are forgotten too; officers look away for 15 s, then again
 t=harness({stars=3,known={true,true,true}});assert(#t.status().wanted.known==3);ask(t);t.step(20)
 w=t.status().wanted;assert(w.stars==0 and #w.known==0 and t.police.debits==1 and t.police.forgets==2 and t.police.ignore==true and w.message:find("forgot you"),w.message);t.step(70);assert(t.police.ignore==false)
 -- no stars left but still recognised: the service can be used
 t=harness({ask0=true,known={false,true,false}});w=t.status().wanted;assert(w.stars==0 and w.known[1]=="outfit"and ask(t).state=="ok");t.step(20);assert(t.police.debits==1 and #t.status().wanted.known==0)
 -- the game keeps the description: free, and the reason is given
 t=harness({stars=2,memory=true,known={true,false,true}});ask(t);t.step(40);w=t.status().wanted
 assert(t.police.debits==0 and w.failed and w.cooldown==0 and w.message:find("still know your face, vehicle")and t.police.ignore==false,w.message)
 t=harness({stars=2,known={true}});ask(t);t.step(4);assert(t.police.ignore==true);t.unload("reload");assert(t.police.ignore==false)
 t=harness({known={}});assert(ask(t).state=="error"and t.police.clears==0)
 -- not wanted, poor, mission, declined, debit error, no booking: never two debits
 t=harness({});assert(ask(t).state=="error")
 t=harness({stars=1,bank=999});assert(ask(t).state=="error"and t.police.clears==0)
 t=harness({stars=1});t.occupy_mission(true);assert(t.status().wanted.stars==nil and t.rpc("wanted","CONFIRM_WANTED",4000).state=="error"and t.police.clears==0)
 t=harness({stars=1});ask(t);t.occupy_mission(true);t.step(20);assert(t.police.debits==0 and t.status().wanted.failed)
 t=harness({stars=1,wanted_debit=0});ask(t);t.step(40);assert(t.police.debits==1 and t.status().wanted.message:find("nothing was taken"))
 t=harness({stars=1,wanted_debit="error"});ask(t);t.step(60);assert(t.police.debits==1 and t.status().wanted.message:find("Check your balance")and t.status().wanted.cooldown>0 and not t.status().locked)
end
print("OK wanted level: paid only once cleared, single debit, 10 min wait kept, refusals free")
do -- emergency extraction: carried first, one debit, every failure free
 wide=9000
 local s0=sites[11]
 local function call(o,more)
  local h={lift=o or{},x=s0.x+60,y=s0.y,z=s0.ground+1,free_heading=true};for k,v in pairs(more or{})do h[k]=v end
  local t=harness(h);t.e=function()return t.status().extraction end
  t.ask=function()return t.rpc("extraction","CONFIRM_EXTRACTION",t.e().fee)end
  t.till=function(stage,n)for _=1,n or 1200 do if t.e().stage==stage then return t.e()end t.step(1)end;error("never "..tostring(stage).." but "..tostring(t.e().stage).." "..tostring(t.e().message).."\n"..table.concat(t.logs,"\n",math.max(1,#t.logs-25)))end
  t.go=function()assert(t.ask().state=="ok",t.e().message);t.till("board");local v=t.cars[t.air.id];t.move(v.x+5,v.y,v.z);assert(t.rpc("board").state=="ok")end
  return t
 end
 local function free(t,text)t.till(nil);local e=t.e();assert(t.air.debits==0 and t.debits()==0 and e.message:find(text)and e.message:find("No charge"),e.message);assert(not(t.cars[t.air.id]and t.air.flags[t.air.id]))end
 for i,bank in ipairs({19999,20000,50000,149999,150000,300000,500000,1000000})do assert(call({},{bank=bank}).e().fee==({2500,3500,5000,8000,10500,13500,16500,20000})[i])end
 for _,classic in ipairs({true,false})do for _,snap in ipairs({false,true})do
  local t=call({snap=snap},{classic=classic});local x0,y0=t.pos()
  assert(t.rpc("extraction","CONFIRM_EXTRACTION",1).state=="error"and t.rpc("board").state=="error")
  t.ask();assert(t.ask().state=="busy");t.till("board");assert(t.air.sets==0 and t.e().cooldown>500 and t.air.debits==0)
  local v=t.cars[t.air.id];assert(dist(v.x,v.y,x0,y0)>=19);assert(t.rpc("board").state=="error")
  t.move(v.x+5,v.y,v.z);t.step(1);t.board_prompt().on_press();t.till("cruise",20);assert(t.air.seats[1]=="ped"and t.air.seats[-1]==t.air.pilot and not t.board_prompt())
  assert(t.air.touch<1.1 and t.air.solid==false and t.air.frozen,"soft, and never left to the physics "..tostring(t.air.touch).." "..tostring(t.air.solid).." "..tostring(t.air.frozen))
  assert(t.rpc("recall").state=="error");assert(t.e().to=="your GPS point");t.till("arrive");t.till(nil)
  local x1,y1=t.pos();assert(dist(x1,y1,t.air.gps.x,t.air.gps.y)<5,"lands at the GPS point")
  local e=t.e();assert(t.air.debits==1 and t.bank()==386500 and not e.failed and e.message:find("Fee: 13500")and e.cooldown>0,e.message)
  assert(t.ask().state=="busy"and not t.air.flags[t.air.id]and not t.air.flags[t.air.pilot]);t.step(40);assert(t.air.debits==1)
 end end
 -- a pilot who ignores every order: the helicopter is set down, then the controls
 local t=call({deaf=true});t.go();t.till(nil);assert(t.air.debits==1 and t.air.sets==0 and t.air.seats[-1]==t.air.pilot,"the mod flies it")
 -- the same where the mod cannot fly it: refused calls, or a helicopter that they do not move
 t=call({heavy=true});t.go();t.till(nil);assert(t.air.debits==1 and t.air.sets==0,"the second way to place it")
 t=call({heavy="stuck"});t.go();t.till(nil);assert(t.air.debits==1 and #t.air.orders>0,"last resort: the pilot's own orders")
 t=call({deaf=true,smooth=false});t.go();free(t,"controls");assert(t.air.sets==1 and t.air.seats[-1]=="ped"and t.air.seats[0]==t.air.pilot or t.air.seats[1]==t.air.pilot)
 -- one who only ignores the first landing order, or only stalls once the player is aboard
 t=call({deaf={["20"]=true},smooth=false});t.ask();t.till("board");assert(t.air.sets==0 and t.air.orders[3]==19)
 t=call({deaf={["20+"]=true,["19+"]=true},smooth=false});t.go();t.till(nil);assert(t.air.debits==1)
 t=call({deaf={["4+"]=true},smooth=false});t.go();free(t,"controls")
 -- no pilot, no helicopter, no model, no room
 t=call({no_pilot=true});t.ask();free(t,"did not come");assert(t.air.sets==1 and t.air.locked)
 t=call({no_heli=true});t.ask();free(t,"did not come")
 t=call({no_model=true});t.ask();free(t,"could not be prepared")
 -- no room at all: it hovers over the lowest obstacles, boards from below, flies and is paid
 local wood={};for a=0,71 do for _,r in ipairs({14,22,30,38,46,54,62,70,78,86,94,102,110,118,126,134,142,150})do wood[#wood+1]={x=s0.x+60+math.cos(a*math.pi/36)*r,y=s0.y+math.sin(a*math.pi/36)*r,r=5,top=s0.ground+9}end end
 t=call({},{walls=wood});t.ask();t.till("board");local v=t.cars[t.air.id];local e=t.e();assert(e.hover and e.canBoard and v.z>s0.ground+12 and v.z<s0.ground+18 and t.air.sets==0,v.z);local a,b=t.pos();assert(dist(v.x,v.y,a,b)>=10 and dist(v.x,v.y,a,b)<=30)
 local function pins()local n=0;for _ in pairs(t.blips)do n=n+1 end;return n end
 assert(pins()==1);t.move(v.x+20,v.y,s0.z);t.step(1);assert(t.rpc("board").state=="error"and not t.board_prompt())
 t.move(v.x+1,v.y,s0.z);t.step(1);t.board_prompt().on_press();t.till("cruise",20);t.step(10);assert(t.air.sets==0 and pins()==0);t.till(nil);assert(t.air.debits==1)
 -- inside a building the player must step out first; a pilot who does not come costs nothing
 local inside={}
 t=call({},{walls=wood,rooms=inside});t.ask();t.till("board");v=t.cars[t.air.id];t.move(v.x+1,v.y,s0.z);inside.on=true;local no=t.rpc("board");assert(no.state=="error"and no.message:find("Go outside"),no.message);inside.on=nil;free(t,"without you")
 t=call({no_pilot=true},{walls=wood});t.ask();free(t,"did not come")
 t=call({deaf=true},{walls=wood});t.ask();t.till("board");t=call({deaf=true,smooth=false},{walls=wood});t.ask();free(t,"close enough");assert(t.air.sets==0,"set down on a roof or trees")
 -- a free place further away: it lands there, not here
 local near={};for _,w in ipairs(wood)do if dist(w.x,w.y,s0.x+60,s0.y)<60 then near[#near+1]=w end end
 t=call({},{walls=near});t.ask();t.till("board");v=t.cars[t.air.id];a,b=t.pos();assert(not t.e().hover and dist(v.x,v.y,a,b)>60 and dist(v.x,v.y,a,b)<=141 and v.z<s0.ground+3)
 t=call({},{probe="missing"});assert(t.ask().state=="error")
 -- a wide flat roof, the player on it: it lands on the ground beyond, or hovers, never on the roof
 local px,py=s0.x+60,s0.y
 for _,h in ipairs({3,6})do t=call({},{slab={x=px,y=py,r=60,h=h},z=s0.ground+h+1});t.ask();t.till("board");v=t.cars[t.air.id];assert(t.e().hover or dist(v.x,v.y,px,py)>60 and v.z<s0.ground+3,"landed on a roof");assert(h~=3 or not t.e().hover)end
 -- a house right where it would land first: another place is taken
 for _,h in ipairs({2.4,3,5})do t=call({},{slab={x=px+20,y=py,r=11,h=h}});t.ask();t.till("board");v=t.cars[t.air.id];assert(not t.e().hover and dist(v.x,v.y,px+20,py)>=17 and v.z<s0.ground+2,h)end
 -- a pilot who puts it down elsewhere is ordered again, then it is set down on the checked place
 t=call({astray=18,smooth=false});t.ask();t.till("board");v=t.cars[t.air.id];local ok;for _,l in ipairs(t.logs)do local a,b=l:match("landing place (%S+) (%S+)");if a then ok=dist(v.x,v.y,tonumber(a),tonumber(b))<3 end end;assert(ok and t.air.sets==1)
 -- an interior number in the open does not stop it
 t=call({},{interior=77});assert(t.ask().state=="ok",t.e().message);t.till("board")
 -- no GPS point, one that cannot be read, or one right here: nothing is called, nothing is paid
 for _,o in ipairs({{gps=false},{gps_error=true},{gps={x=0,y=0,z=0}},{gps={x=s0.x+160,y=s0.y,z=0}}})do t=call(o);local no=t.ask();assert(no.state=="error"and no.message:find("GPS point")and no.message:find("No charge")and not t.e().stage,no.message)end
 -- shown before the call
 t=call();t.rpc("status");t.ask();t.step(8);local g=t.e().gps;assert(g and not g.near and g.m>2900 and g.m<3200)
 -- removed after the call or in flight: the last one stays; moved: it follows
 t=call();local old=t.air.gps;t.ask();t.till("approach");t.air.gps=nil;local a2,b2;t.till("board");local v2=t.cars[t.air.id];t.move(v2.x+5,v2.y,v2.z);t.rpc("board");t.till(nil);a2,b2=t.pos();assert(dist(a2,b2,old.x,old.y)<5 and t.air.debits==1)
 for _,stage in ipairs({"approach","board","cruise","search"})do
  t=call();if stage=="approach"then t.ask();t.till(stage)else if stage=="board"then t.ask();t.till(stage)else t.go();t.till(stage)end end
  t.air.gps={x=s0.x+60,y=s0.y+2500,z=0};t.step(8);if stage=="approach"or stage=="board"then t.till("board");v2=t.cars[t.air.id];t.move(v2.x+5,v2.y,v2.z);t.rpc("board")end
  t.till(nil);a2,b2=t.pos();assert(dist(a2,b2,s0.x+60,s0.y+2500)<5 and t.air.debits==1,stage)
 end
 -- a house on the point: beside it. Nothing safe for 400 m around: a CIA point, free
 local gx,gy=s0.x+3060,s0.y+400
 t=call({},{slab={x=gx,y=gy,r=20,h=6}});t.go();t.till(nil);a2,b2=t.pos();local far=dist(a2,b2,gx,gy);assert(far>22 and far<90 and t.air.debits==1,far)
 t=call({},{slab={x=gx,y=gy,r=700,h=6}});t.go();t.till(nil,6000);a2,b2=t.pos();local near2=1e9;for _,s in ipairs(sites)do near2=math.min(near2,dist(a2,b2,s.x,s.y))end;assert(near2<5 and t.air.debits==0 and t.e().message:find("no safe place")and t.e().message:find("No charge"),t.e().message)
 -- the player is a passenger: no other way in, and the pilot is put back if thrown out
 t=call();t.ask();t.till("board");v=t.cars[t.air.id];assert(t.air.locked and t.air.exclusive and t.air.clean and t.air.frozen);t.step(2);local n0=t.air.off or 0;t.move(v.x+5,v.y,v.z);t.step(2);assert(t.air.off>n0,"the game's own button is off")
 t.air.seats[-1]="ped";t.aboard(t.air.id);t.till("cruise",20);assert(t.air.seats[-1]==t.air.pilot and t.air.seats[1]=="ped"and not t.air.locked and t.air.frozen and t.air.solid==false);t.till(nil);assert(t.air.debits==1)
 -- Parachute is optional, requested only while aboard and never forced open.
 for _,mode in ipairs({"owned","new","missing","ignored"})do
  t=call();local key=0xFBAB5776;local grants=0;local owned=mode=="owned"
  t.native["ITEMDATABASE::_ITEMDATABASE_IS_KEY_VALID"]=function(h,c)return mode~="missing" and h==key and c==0 end
  t.native["WEAPON::HAS_PED_GOT_WEAPON"]=function(p,h)return p=="ped" and h==key and owned end
  t.native["VISE::_GIVE_ITEM_TO_PED"]=function(p,h,q,f)assert(p=="ped"and h==key and q==1 and f==0);grants=grants+1;owned=mode=="new";return 1 end
  t.go();t.till("cruise");t.step(18)
  assert(grants==((mode=="new"or mode=="ignored")and 1 or 0),mode)
  assert(t.air.debits==0 and not t.doors.swaps)
  if mode=="ignored"then assert(table.concat(t.logs):find("PARACHUTE | verified=false"))end
 end
 do
  t=call();local got=false
  vise.weapon={catalog=function()return {available=true,weapons={{group="GROUP_PARACHUTE",hash=1234567}}}end}
  t.native["WEAPON::HAS_PED_GOT_WEAPON"]=function()return got end
  t.native["VISE::_GIVE_ITEM_TO_PED"]=function(p,h)got=p=="ped" and h==1234567;return 1 end
  t.go();t.till("cruise");t.step(18);assert(got and table.concat(t.logs):find("PARACHUTE | verified=true"))
 end
 -- a pilot who never stays in the seat: it ends free, on the ground
 t=call();t.ask();t.till("board");for _=1,60 do t.air.seats[-1]=nil;t.step(1)end;free(t,"pilot was lost");assert(t.air.frozen)
 -- no back seat: beside the pilot
 t=call({places=1});t.go();t.till("cruise",20);assert(t.air.seats[0]=="ped")
 -- after the ride it stays locked, waits for the player to step away, then leaves
 t=call();t.go();t.till(nil);v=t.cars[t.air.id];assert(t.air.frozen);t.air.seats[1]=nil;t.aboard(nil);t.move(v.x+5,v.y,v.z);t.step(4);n0=t.air.off;t.step(2);assert(t.air.locked and t.air.off>n0 and t.air.frozen);t.move(v.x+16,v.y,v.z);t.step(12);assert(t.air.frozen and not t.air.solid and v.z>s0.ground+2);t.step(260);assert(not t.air.frozen and t.air.solid and t.air.gravity and v.z>s0.ground+60,"given back out of sight")
 -- a road close by comes first, at the pickup and at the GPS point, along the road; not one on a bridge
 do local g=s0.ground;local list={{x=px+60,y=py+20,z=g,heading=0.6},{x=s0.x+3060+50,y=s0.y+400,z=g,heading=-0.4}}
  t=call({roads=list});t.ask();t.till("board");v=t.cars[t.air.id];assert(dist(v.x,v.y,list[1].x,list[1].y)<1 and math.abs(t.air.yaw-0.6)<0.1,"not on the road")
  t.move(v.x+5,v.y,v.z);t.rpc("board");t.till(nil);v=t.cars[t.air.id];assert(t.air.debits==1 and v.z<g+2)
  t=call({roads={{x=px+60,y=py+20,z=g+5,heading=0}}},{slab={x=px+60,y=py+20,r=9,h=5}});t.ask();t.till("board");v=t.cars[t.air.id];assert(v.z<g+2 and dist(v.x,v.y,px+60,py+20)>10,"landed on a bridge")
 end
 -- once it comes down it never climbs again: a car or the player below makes it stop for 4 s at most
 for _,what in ipairs({"car","player","car at the GPS point","passing"})do
  t=call();t.ask()
  if what=="car at the GPS point"then t.till("board");v=t.cars[t.air.id];t.move(v.x+5,v.y,v.z);t.rpc("board");t.till("arrive")else t.till("descend")end
  v=t.cars[t.air.id];local gx,gy
  for _,l in ipairs(t.logs)do local a,b=l:match("landing place (%S+) (%S+)");if a then gx,gy=tonumber(a),tonumber(b)end end
  if what=="player"then t.move(gx,gy,s0.ground+1)elseif what~="passing"then t.cars["car0000000000001"]={model="0xCA",x=what=="car"and gx or v.x,y=what=="car"and gy or v.y,z=s0.ground+1}end
  local low,left,top=v.z,200,0
  while t.e().stage=="descend"or t.e().stage=="arrive"do
   if what=="passing"then t.cars["car0000000000001"]=left%4<2 and{model="0xCA",x=gx+(left%9)-4,y=gy,z=s0.ground+1}or nil end
   t.step(1);left=left-1;assert(left>0,"never down: "..what)
   if v.z<s0.ground+20 then assert(v.z<=low+0.01,"it climbed: "..what);low=v.z end
  end
  assert(v.z<s0.ground+2.5,what);for _,l in ipairs(t.logs)do assert(not l:find("refused from above"),what)end
  if what=="car"or what=="player"then assert(not t.air.solid,"solid inside "..what);t.cars["car0000000000001"]=nil;if what=="player"then t.move(v.x+5,v.y,s0.ground+1)end;t.step(3);assert(t.air.solid,what);t.step(20);assert(v.z<s0.ground+2.5)end
 end
 -- with the partner: nobody leaves alone, and nobody stays aboard. Alone: no wait at all.
 for _,c in ipairs({{d=4},{d=30},{d=30,hover=true},{d=30,deaf=true},{d=30,stuck=true},{d=30,dead=true},{d=400},{d=4,places=1}})do
  local m={x=s0.x+60+c.d,y=s0.y,z=s0.z,dead=c.dead,deaf=c.deaf,stuck=c.stuck}
  local more=c.hover and{walls={{x=s0.x+60,y=s0.y,r=400,top=s0.ground+9,skip=s0}}}or{}
  t=call({mate=m,places=c.places},c.hover and nil or more);t.go();local along=c.d<100 and not c.dead
  t.step(1);if along then assert(t.e().stage=="board"or m.seat(),"left without the partner")end
  local n=0;while t.e().stage~="cruise"do n=n+1;assert(n<80,"never left");if along and not c.stuck then assert(t.e().text=="Waiting for your partner."or m.seat()or n<4,t.e().text)end;t.step(1)end
  if c.stuck then assert(not m.seat()and m.puts>=2)elseif c.places==1 then assert(not m.seat())elseif along then assert(m.seat()and m.seat()>=0 and t.air.seats[-1]==t.air.pilot,"partner left behind")else assert(not m.puts and n<8,"waited for nobody")end
  t.till(nil);assert(t.air.debits==1);local seated=m.seat()
  v=t.cars[t.air.id];for k,o in pairs(t.air.seats)do if o=="ped"then t.air.seats[k]=nil end end;t.aboard(nil);t.move(v.x+16,v.y,s0.z)
  if seated then t.step(4);assert(m.seat()and t.air.frozen,"flew off with the partner");t.step(60);assert(m.asked and not m.seat()and(m.pulled==true)==(c.deaf==true))end
  t.step(20);assert(v.z>s0.ground+2,"never flew off")
 end
 -- playing the other one during the flight changes nothing
 do local m={x=s0.x+64,y=s0.y,z=s0.z};t=call({mate=m});t.go();t.till("cruise");t.step(20);m.played=true;t.step(30);assert(t.e().stage=="cruise",tostring(t.e().message));t.till(nil);assert(t.air.debits==1,t.e().message)end
 -- the game's tracker is taken off, also one that comes back when the player is aboard
 t=call();t.ask();t.till("board");v=t.cars[t.air.id];assert(v.tracker==0,"tracker left");v.tracker=0x8BC8BE8D;t.move(v.x+5,v.y,v.z);t.rpc("board");t.till("cruise");t.step(30);assert(v.tracker==0);t.till(nil);assert(t.air.debits==1)
 do local clear=0;for _,l in ipairs(t.logs)do if l:find("TRACKER VERIFY | extraction | clear",1,true)then clear=clear+1 end end;assert(clear==2,clear)end
 -- a wall that only shows from above: another place
 do local walls={};t=call({},{walls=walls});t.ask();t.till("approach");local a,b;for _,l in ipairs(t.logs)do a,b=l:match("landing place (%S+) (%S+)");if a then break end end;a,b=tonumber(a),tonumber(b)
  walls[1]={x=a+7,y=b,r=3,top=s0.ground+8};t.till("board");v=t.cars[t.air.id];assert(dist(v.x,v.y,a,b)>8 and t.air.asked~=2,"landed against the wall")end
 -- a tower on the way: over it, never through it
 do local tower={x=s0.x+1500,y=s0.y+200,r=60,top=s0.ground+260}
  t=call({},{walls={tower},roofs=function(a,b,c)assert(dist(a,b,tower.x,tower.y)>tower.r or c>tower.top,"through the tower")end});t.go();t.till(nil,3000);assert(t.air.debits==1 and t.air.top>tower.top)end
 -- a mission in full flight: once it is over the player gets the controls
 t=call();t.go();t.till("cruise");t.step(60);t.occupy_mission(true);t.step(40);t.occupy_mission(false);t.step(10);assert(t.air.debits==0 and not t.air.frozen and t.air.seats[-1]=="ped")
 -- missed
 t=call();t.ask();t.till("board");free(t,"without you")
 -- cancelled at each stage, player gone, pilot or helicopter lost, mission
 for _,stage in ipairs({"model","pilot","approach","descend","board"})do t=call(stage=="model"and{no_model=true}or stage=="pilot"and{no_pilot=true}or{});t.ask();t.till(stage);assert(t.rpc("recall").state=="ok");free(t,"cancelled")end
 for _,smooth in ipairs({true,false})do t=call({deaf=true,smooth=smooth});t.ask();t.till("approach");for _,l in ipairs(t.logs)do local a,b=l:match("landing place (%S+) (%S+)");if a then t.move(tonumber(a),tonumber(b),s0.z)end end;t.step(400);assert(t.air.sets==0 and (t.e().stage=="board")==smooth);t.move(s0.x+60,s0.y,s0.z);t.till("board");assert(t.air.sets==(smooth and 0 or 1))end
 t=call();t.ask();t.till("approach");t.move(s0.x+600,s0.y,s0.z);free(t,"too far")
 t=call();t.ask();t.till("approach");t.air.dead=true;free(t,"pilot was lost")
 t=call();t.go();t.till("cruise");t.air.dead=true;free(t,"controls")
 t=call();t.go();t.till("cruise");t.despawn(t.air.id);t.aboard(nil);free(t,"lost")
 t=call();t.ask();t.till("approach");t.occupy_mission(true);t.step(30);free(t,"Mission")
 -- stepping out early: free near the start, paid after a real flight
 t=call();t.go();t.till("cruise");t.aboard(nil);t.air.goal=nil;free(t,"You left")
 t=call();t.go();t.till("cruise");t.step(80);t.aboard(nil);t.till(nil);assert(t.air.debits==1 and t.e().message:find("You left the helicopter. Fee"))
 -- payment trouble: never a second debit
 t=call({debit=0});t.go();t.till(nil);assert(t.air.debits==1 and t.e().message:find("nothing was taken"))
 t=call({debit="error"});t.go();t.till(nil);t.step(40);assert(t.air.debits==1 and t.e().message:find("Check your balance")and not t.status().locked)
 t=call();t.go();t.till("cruise");t.set_bank(10);t.till(nil);assert(t.air.debits==0 and t.e().message:find("could not be taken"))
 -- mission, vehicle, poor; the wait survives a restart; unloading releases everything
 t=call({},{bank=2499});assert(t.ask().state=="error");t=call();t.occupy_mission(true);assert(t.rpc("extraction","CONFIRM_EXTRACTION",13500).state=="error")
 local store={};t=call({},{store=store});t.ask();t.till("board");t=call({},{store=store});assert(t.e().cooldown>0 and t.ask().state=="busy")
 t=call();t.ask();t.till("approach");t.unload("reload");assert(not t.air.flags[t.air.id])
 -- a rental goes on as usual at the same time
 t=call();assert(t.rent("apc").state=="ok"and t.ask().state=="busy");t.step(20);assert(t.ask().state=="ok");t.till("board");assert(t.status().order.phase~="failed"and t.debits()==1 and t.air.debits==0)
 wide=130
end
print("OK extraction: carried before paying, single debit, level landing, passenger only, deaf pilot, cancel, losses and refusals free, both creation modes")
do
 local function told(t)local n=0;for _,m in ipairs(t.toasts)do if m:find("Update 99.2.0 is available",1,true)then n=n+1 end end;return n end
 local t=harness({});t.rpc("latest","v1.0.0");t.step(100);assert(#t.toasts==0 and not t.status().update)
 t.occupy_mission(true);t.rpc("latest","v99.2.0");assert(t.status().update.latest=="99.2.0");t.step(100);assert(told(t)==0,"silent in a mission")
 t.occupy_mission(false);t.step(20);assert(told(t)==0);t.step(40);assert(told(t)==1);t.rpc("latest","v99.2.0");t.step(400);assert(told(t)==1,"once per session")
 -- The next session tells it again without opening the app.
 local n=harness({store=t.store});n.step(60);assert(told(n)==1 and n.debits()==0)
 -- A request of the player waiting in the queue is not disturbed.
 assert(n.rent("rhino").state=="ok")
end
print("OK update notice: newer only, free roam only, once per session, remembered")
assert(total_forbidden==0)
print("OK player GPS point never changed, zero vehicle deletion or mission-entity natives")
