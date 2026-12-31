-- CIA Services | weapons crate: a wooden crate put down 50 to 80 m from the player,
-- anywhere outdoors, with explosives and long guns. It can be ordered at the wheel: the
-- crate is put down once the player slows down, or it would be far behind and unloaded. Loaded by cia_services.luau, which
-- hands over its own checked helpers in C. It is loaded twice: once for the weapons and
-- once for the outfits, so each has its own crate, fee, payment and wait.
--
-- The game's own trunk loadout (hold L1) only works on the player's personal vehicle
-- and scripts cannot fill it, so the crate hands its weapons over itself, one by one.
-- The fee is taken once the crate is really there. The player's own weapons are never
-- replaced, removed or dropped: only an item the game confirms leaves the crate.
return function(C,wear)
local N,log=C.N,C.log
local ME=wear and "outfit" or "crate"
if wear then log=function(text) C.log("OUTFIT "..text) end end
local CRATE="0x4F45ACF9028AAE59" -- prop_am_military_crate_01a, when a wooden one fails -- vise-validate: model-hash
-- The nailed crate that the game lets the player break into, in the containers at the
-- docks: read in game by the player, standing next to it.
local WOOD="0x0BFC532783B89628" -- prop_am_crate_wood_02a -- vise-validate: model-hash
local K={DELAY=300,KEY=wear and "cia_outfit_crate_v1" or "cia_crate_v1",fees=wear and C.outfits.fees or {1500,2000,2500,4000,5500,7000,10000,13500},ready_at=0,remaining=0,scan=0,pin_wait=0,
 -- The game's wheel has two places for long guns.
 PLACES=2,
 FAST=8,WAIT=600,REACH=3.5,SHOW=12,REASON=0xE5191663,
 -- same meaning as zone.shape in the service: a small free and flat space
 shape={long=1.5,wide=1.5,gap=0.5,heights={0.6,1.4},above=5,flat=0.35}}
-- Each kit has two long guns at most: the game shows no more than that in the weapon
-- wheel, and any other stays owned but out of sight. A handgun only where the kit needs
-- one, as the player often carries two already. Names and keys: the game's own catalogue.
-- mute: the suppressors made for that gun, the milder one first (keys from Kerosene, MIT).
-- muzzle: the flash hider that the gun comes with, in the place of the suppressor.
local I={
 duke={hash=0x298D4E30,name="Duke 556",ammo=240,count=1,long=true}, -- the game's M4
 quiet={hash=0x298D4E30,name="Duke 556",ammo=240,count=1,long=true,mute={0xF70AEB6B,0xDCC9B6E9},muzzle=0x9BA8A4F5},
 vf5={hash=0x9B877501,name="VF5",ammo=240,count=1,long=true,mute={0xEE1562E6,0xE08CC7D5}}, -- the most accurate SMG
 es9={hash=0x362C337E,name="Girardi ES9",ammo=90,count=1,hand=true,mute={0x42B2465F,0x50C0E27C}}, -- the most accurate pistol
 k17={hash=0x5875B5DC,name="Klose K17",ammo=90,count=1,hand=true,mute={0xA789560F,0x4CDD20B8}},
 pd90={hash=0x78F78BAD,name="PD-90",ammo=240,count=1,long=true},
 az={hash=0x2E40179C,name="AZ1200",ammo=80,count=1,long=true}, -- semi-automatic shotgun
 m350={hash=0xD1882243,name="M350 LMG",ammo=400,count=1,long=true},
 kvga={hash=0x62315124,name="KVGA-12",ammo=80,count=1,long=true}, -- automatic shotgun
 ff50={hash=0xF6F083A9,name="FF-50",ammo=60,count=1,long=true}, -- .50, the most powerful sniper
 hush={hash=0x2F824957,name="Internal Affairs FF-SR",ammo=60,count=1,long=true,variant=0xE96513DC,variantSlot=0xA09E1E6F,mute={0xC434F4E4},muzzle=0x41559EC9},
 tmr={hash=0xCF339C0D,name="M306 TMR",ammo=120,count=1,long=true},
 super={hash=0xA4C51AAE,name="Super400",ammo=80,count=1,long=true}, -- shotgun
 rpg={hash=0x1FEF3CBD,name="H-AT RPG",ammo=10,count=1,long=true},
 glr={hash=0x7115D13A,name="GLR40",ammo=20,count=1,long=true}, -- grenade launcher
 frag={hash=0xC24E18BF,name="Frag Grenades",ammo=5,count=5},
 sticky={hash=0x25EAE03C,name="Sticky Bombs",ammo=5,count=5},
 molotov={hash=0x517AB3F0,name="Molotovs",ammo=5,count=5},
 flash={hash=0x82ACE2D4,name="Flash Grenades",ammo=5,count=5},
 survival={hash=0xA17B7528,name="Survival Knife",count=1},
 knife={hash=0x4969611C,name="Combat Knife",count=1},
 armour={name="Body armour",armour=true},
}
K.kits={
 {id="assassin",name="Assassin",items={I.hush,I.es9,I.knife}},
 {id="stealth",name="Stealth",items={I.quiet,I.vf5,I.k17}},
 {id="forces",name="Special Forces",items={I.armour,I.duke,I.super,I.frag,I.sticky,I.knife}},
 {id="close",name="Close Quarters",items={I.armour,I.pd90,I.az,I.flash,I.survival}},
 {id="heavy",name="Heavy Assault",items={I.armour,I.m350,I.kvga,I.frag,I.molotov}},
 {id="range",name="Long Range",items={I.armour,I.ff50,I.tmr}},
 {id="explosives",name="Explosives",items={I.glr,I.rpg,I.frag,I.sticky,I.molotov}},
}
local long={}
for _,i in pairs(I) do if i.long then long[i.hash]=true end end
if wear then K.kits=C.outfits.kits end
local function kit(id) for _,k in ipairs(K.kits) do if k.id==id then return k end end end
for n,s in pairs({
 ["VISE::_CREATE_OBJECT"]="u64,v3,b->i32",
 ["OBJECT::GET_CLOSEST_OBJECT_OF_TYPE"]="v3,f32,u64,u64,b->h",
 ["OBJECT::PLACE_OBJECT_ON_GROUND_PROPERLY"]="h,b,b->b",
 ["OBJECT::_HAS_PROP_STORAGE"]="h->b",
 ["PATH::IS_POINT_ON_ROAD"]="v3->b",
 ["WATER::GET_WATER_HEIGHT_NO_WAVES"]="v3,buf->b",
 ["VISE::_GIVE_ITEM_TO_PED"]="h,u32,i32,i32->i32",
 ["WEAPON::SET_CURRENT_PED_WEAPON"]="h,u32,b,i32,b,b,i32->",
 ["WEAPON::GET_CURRENT_PED_WEAPON_ENTITY_INDEX"]="h,i32->h",
 ["WEAPON::_GET_WEAPON_TYPE_FROM_OBJECT"]="h->u32",
 ["WEAPON::_IS_WEAPON_MOD_ON_WEAPON_OBJECT"]="h,u32->b",
 ["WEAPON::_REMOVE_WEAPON_OBJECT_COMPONENT"]="h,u32->b",
 ["WEAPON::_ADD_WEAPON_OBJECT_COMPONENTS"]="h,buf->b",
 ["WEAPON::_IS_PED_CURRENT_WEAPON_SILENCED"]="h->b",
 ["WEAPON::GET_PED_WEAPON_GUID_AT_ATTACH_POINT"]="h,buf,i32,b->b",
 ["INVENTORY::_INVENTORY_GET_INVENTORY_ID_FROM_PED"]="h->i32",
 ["INVENTORY::INVENTORY_GET_INVENTORY_ITEM"]="i32,buf,buf,b->b",
 ["INVENTORY::_INVENTORY_GET_INVENTORY_ITEM_CHILD"]="i32,buf,i32,buf->b",
 ["INVENTORY::_INVENTORY_EQUIP_ITEM_WITH_GUID"]="i32,buf,b,u32->i32",
 ["INVENTORY::_REMOVE_INVENTORY_ITEM_BY_GUID"]="i32,buf->i32",
 ["WEAPON::GET_CURRENT_PED_WEAPON"]="h,buf,i32,b->b",
 ["WEAPON::_IS_WEAPON_A_LONGARM"]="i32->b",
 ["PED::_GET_PED_MAX_ARMOUR_ON_BODY_PART"]="h,i32->f32",
 ["PED::_FORCE_SET_PED_ARMOUR_ON_BODY_PART"]="h,f32,i32,b->",
 ["PED::_GET_PED_TOTAL_ARMOUR"]="h->f32",
 ["PED::_SET_PED_ARMOUR_ZONE_HEALTH"]="h,f32,i32->",
 ["WEAPON::HAS_PED_GOT_WEAPON"]="h,u32,i32,b->b",
 ["WEAPON::GET_PED_AMMO_TYPE_FROM_WEAPON"]="h,u32->u32",
 ["WEAPON::GET_PED_AMMO_BY_TYPE"]="h,u32->i32",
 ["WEAPON::GET_MAX_AMMO_BY_TYPE"]="h,buf,u32->b",
 ["WEAPON::GET_MAX_AMMO"]="h,buf,u32->b",
 ["INVENTORY::_INVENTORY_GET_ITEM_QUANTITY_WITH_ITEMID"]="i32,u32,b->u64",
 ["WEAPON::SET_PED_AMMO_BY_TYPE"]="h,u32,i32,u32->",
}) do C.sig[n]=s end
function K.usable()
 for _,n in ipairs({"VISE::_CREATE_OBJECT","OBJECT::GET_CLOSEST_OBJECT_OF_TYPE","VISE::_GIVE_ITEM_TO_PED","WEAPON::HAS_PED_GOT_WEAPON"}) do
  if not C.has_native(n) then return false,n end
 end
 return C.zone.probes(),"obstacle check"
end
local function where(h)
 if not C.valid(h) or N("ENTITY::DOES_ENTITY_EXIST",h)~=true then return nil end
 local x,y,z=N("ENTITY::GET_ENTITY_COORDS",h,true)
 if C.finite(x) and C.finite(y) and C.finite(z) then return {x=x,y=y,z=z} end
end
function K.left()
 local n=C.wall()
 if n and K.ready_at>0 then return math.max(0,math.min(K.DELAY,math.ceil(K.ready_at-n))) end
 return math.ceil(K.remaining)
end
function K.restore()
 if K.loaded then return end
 local ok,r=C.get(K.KEY);if not ok then return end
 K.loaded=true
 if type(r)~="table" then return end
 if C.finite(r.ready_at) then K.ready_at=r.ready_at end
 if not C.wall() and K.ready_at>0 then K.remaining=K.DELAY end
end
-- Suppressors touch the player's inventory. If the game ever stops in the middle of it,
-- the note left in storage keeps this version from trying again.
local MUTE_KEY="cia_suppressor_rc36"
local function note(trying)
 if type(vise.storage)~="table" or type(vise.storage.set)~="function" then return end
 pcall(vise.storage.set,MUTE_KEY,{trying=trying})
end
local function mute_allowed()
 if K.mute_off==nil then
  local ok,v=C.get(MUTE_KEY);if not ok then return false end
  K.mute_off=type(v)=="table" and v.trying==true
  if K.mute_off then log("CRATE SUPPRESSOR | off: the last attempt never ended") end
 end
 if K.mute_off then return false end
 for _,n in ipairs({"WEAPON::SET_CURRENT_PED_WEAPON","WEAPON::GET_CURRENT_PED_WEAPON","WEAPON::GET_PED_WEAPON_GUID_AT_ATTACH_POINT","INVENTORY::_INVENTORY_GET_INVENTORY_ID_FROM_PED","INVENTORY::INVENTORY_GET_INVENTORY_ITEM","INVENTORY::_INVENTORY_GET_INVENTORY_ITEM_CHILD","INVENTORY::_INVENTORY_EQUIP_ITEM_WITH_GUID"}) do
  if not C.has_native(n) then return false end
 end
 return true
end
local function start_wait()
 local n=C.wall();K.ready_at=n and n+K.DELAY or 0;K.remaining=K.DELAY
 if type(vise.storage)=="table" and type(vise.storage.set)=="function" then
  local ok,saved=pcall(vise.storage.set,K.KEY,{ready_at=n and K.ready_at or 1})
  if not ok or saved==false then log("CRATE | wait not saved") end
 end
end
function K.fee() return C.fees.capped(K.fees) end
function K.paying() return K.job~=nil and K.job.stage=="paid" end
function K.fast() return (K.box and K.box.queue and not K.box.kit.outfit and not C.phone_up()) or K.job~=nil and K.job.stage=="place" and not K.job.driving end
local texts={drive="On its way: slow down to get it",place="Looking for a free place…",create="Delivering the crate…",confirm="Delivering the crate…",paid="Confirming payment…"}
local function names(list,guns) local r={};for _,i in ipairs(list) do if not guns or i.long or i.hand then r[#r+1]=i.name end end;return r end
-- The kits never change while the game runs: their list for the app is made once.
local kits
local function kit_list()
 if kits then return kits end
 kits={};for _,k in ipairs(K.kits) do local quiet;for _,i in ipairs(k.items) do quiet=quiet or i.mute~=nil end;kits[#kits+1]={id=k.id,name=k.name,items=names(k.items),quiet=quiet} end
 return kits
end
function K.state()
 local j,b=K.job,K.box
 return {fee=j and j.fee or K.fee(),cooldown=K.left(),busy=j~=nil,text=j and texts[j.stage=="place" and j.driving and "drive" or j.stage] or nil,cancel=j~=nil and j.stage=="place",message=K.message,failed=K.failed==true,
  ffSuppressed=K.ffReceipt==true,kits=kit_list(),kit=j and j.kit.name or b and b.kit.name or nil,left=b and names(b.left) or nil,choose=b and b.open and names(b.left,true) or nil,taking=b~=nil and b.queue~=nil,distance=b and b.distance or nil,bearing=b and b.bearing or nil}
end
local function finish(text,failed)
 K.job=nil;K.message=text;K.failed=failed==true
 log("CRATE | "..text);C.say(text,8);C.changed()
end
local function direction(p,q) return ({"N","NE","E","SE","S","SW","W","NW"})[math.floor((math.deg(math.atan2(q.x-p.x,q.y-p.y))+382.5)%360/45)+1] end
-- 50 to 80 m around the player: the same level first, then a hillside or a street below,
-- and a road only when nothing else is free: a driver often has little else around.
local BANDS,RINGS,TURNS={{up=3,down=4},{up=14,down=30},{up=3,down=4,road=true}},{60,70,52,78},12
-- Place number i around p, or nil after the last. Made one at a time, when it is looked at.
local function place(p,i)
 local n=i-1
 local band=BANDS[math.floor(n/(#RINGS*TURNS))+1];if not band then return nil end
 local ring=RINGS[math.floor(n/TURNS)%#RINGS+1]
 local a=(n%TURNS+(ring%4)/4)*math.pi/6
 return {x=p.x+math.cos(a)*ring,y=p.y+math.sin(a)*ring,top=p.z+band.up+2,low=p.z-band.down,high=p.z+band.up,road=band.road}
end
function K.request(confirmation,quoted,id)
 local function no(text) return C.snapshot(text.." No charge.","error") end
 local locked,why=C.locked();if locked then return no(why or "Journal unavailable.") end
 if K.job then return C.snapshot("A crate is already on its way.","busy") end
 if C.other_payment(ME) then return C.snapshot("Another payment is in progress. No charge.","busy") end
 local usable,what=K.usable()
 if not usable then log("CRATE UNAVAILABLE | "..tostring(what));return no("Not available on this VISE version.") end
 local t=K.left()
 if t>0 then return C.snapshot(string.format("Available again in %d:%02d. No charge.",math.floor(t/60),t%60),"busy") end
 local chosen=kit(id);if not chosen then return no(wear and "Choose an outfit." or "Choose a weapons kit.") end
 local fee=K.fee()
 if confirmation~="CONFIRM_CRATE" or not fee then return no("Balance unavailable.") end
 if tonumber(quoted)~=fee then return no("Your balance changed, so the fee was updated. Check it and confirm again.") end
 local p,reason=C.player(false);if not p then return no((reason or "Player unavailable")..".") end
 local b=C.balances()
 if not b or b.bank<fee or b.spendable<fee then return no("Insufficient funds or account unavailable.") end
 local model=WOOD
 if N("STREAMING::IS_MODEL_VALID",model)~=true then log("CRATE | wooden crate unknown to the game");model=CRATE end
 if N("STREAMING::IS_MODEL_VALID",model)~=true then return no("Crate unavailable.") end
 if chosen.outfit then local refused=C.outfits.prepare(chosen.id);if refused then return no(refused) end end
 K.job={stage="place",kit=chosen,model=model,age=0,total=0,clock=0,fee=fee,ped=p.ped,from=p,i=0,why={}}
 K.ffReceipt=nil;K.message=nil;K.failed=false;C.changed();log("CRATE | requested | "..chosen.id.." | fee="..fee.." | model="..model)
 return C.snapshot()
end
local gz,normal,water=buffer.create(4),buffer.create(16),buffer.create(4)
local stages={}
-- One candidate or a few probe lines per call: VISE stops a script that works too long.
function stages.place(j,p)
 if j.total>K.WAIT then finish("You did not slow down for 10 minutes. Delivery cancelled. No charge.",true);return end
 -- Too fast: the order waits, and starts around the place where the player slows down.
 if j.driving then j.spot=nil;j.i=0;j.from=nil;return end
 if not j.from or C.dist(p,j.from)>25 then j.from=p;j.i=0;j.spot=nil;j.why={} end
 local function refuse(why) j.why[why]=(j.why[why] or 0)+1;j.spot=nil end
 local q=j.spot
 if not q then
  j.i=j.i+1
  local c=place(j.from,j.i)
  if not c then
   local why={};for reason,n in pairs(j.why) do why[#why+1]=reason.." x"..n end;table.sort(why)
   log("CRATE | no free place | "..table.concat(why,", "))
   finish("No free place 50 to 80 m around you. Move and order again. No charge.",true);return
  end
  if N("MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD",c.x,c.y,c.top,gz,normal)~=true then return refuse("ground not loaded") end
  local h,nz=buffer.readf32(gz,0),buffer.readf32(normal,8)
  if not C.finite(h) or not C.finite(nz) or nz<0.92 or h<c.low or h>c.high then return refuse("other level or slope") end
  if C.indoors(p.ped,c.x,c.y,h+1) then return refuse("indoors") end
  if C.has_native("WATER::GET_WATER_HEIGHT_NO_WAVES") then
   local ok,wet=pcall(N,"WATER::GET_WATER_HEIGHT_NO_WAVES",c.x,c.y,h+1,water)
   if ok and wet==true and buffer.readf32(water,0)>h-0.1 then return refuse("water") end
  end
  if c.road and not C.has_native("PATH::IS_POINT_ON_ROAD") then return refuse("tried before") end
  if C.has_native("PATH::IS_POINT_ON_ROAD") then
   local ok,road=pcall(N,"PATH::IS_POINT_ON_ROAD",c.x,c.y,h);if ok and (road==true)~=(c.road==true) then return refuse(c.road and "tried before" or "road") end
  end
  q={x=c.x,y=c.y,z=h+0.5,ground=h,heading=0}
  if C.zone.on_roof(p,q,c.top) then return refuse("roof") end
  if not C.clear_area(q,4) then return refuse("vehicle") end
  local other=K.other;for _,o in ipairs({other and other.job and other.job.place or false,other and other.box and other.box.q or false}) do
   if o and C.dist(q,o)<8 then return refuse("the other crate") end
  end
  local good,why=C.zone.open_ground(q,K.shape,p);if not good then return refuse(why) end
  j.spot=q;j.n=0;return
 end
 for _=1,16 do
  j.n=j.n+1
  local x1,y1,x2,y2,h=C.zone.line(q,K.shape,j.n)
  if not x1 then
   j.place=q;j.stage="create";j.age=0;j.asked=0;C.changed()
   log(string.format("CRATE | place %d | %.0f m | %.1f %.1f %.1f",j.i,C.dist(p,q),q.x,q.y,q.ground));return
  end
  if C.zone.probe(p.ped,x1,y1,h,x2,y2,h)~=false then return refuse("wall, tree or object") end
 end
end
local function find(q,model)
 local h=N("OBJECT::GET_CLOSEST_OBJECT_OF_TYPE",q.x,q.y,q.ground,3.0,model,0,false)
 local at=where(h)
 if at and C.dist(at,q)<=3 and math.abs(at.z-q.ground)<=3 then return h,at end
end
local function settle_down(h)
 if C.has_native("OBJECT::PLACE_OBJECT_ON_GROUND_PROPERLY") then pcall(N,"OBJECT::PLACE_OBJECT_ON_GROUND_PROPERLY",h,false,false) end
end
-- The military crate of the earlier versions, when the game refuses the wooden one.
local function plain(j)
 if j.model==CRATE or N("STREAMING::IS_MODEL_VALID",CRATE)~=true then return false end
 log("CRATE | wooden crate refused, military crate instead");j.model=CRATE;j.stage="create";j.asked=0;j.age=0;return true
end
function stages.create(j)
 -- An outfit the game cannot load is refused here, before the crate and the payment.
 if j.kit.outfit then
  local ready,why=C.outfits.ready(j.kit.id)
  if ready==nil then return end
  if not ready then finish(why.." No charge.",true);return end
 end
 -- A crate of the same kind already standing there would be taken for ours.
 if j.asked==0 and find(j.place,j.model) then j.stage="place";j.spot=nil;j.age=0;return end
 j.asked=j.asked+1
 local q=j.place
 local r=N("VISE::_CREATE_OBJECT",j.model,q.x,q.y,q.ground+0.15,false)
 if r==1 then j.stage="confirm";j.age=0
 elseif j.asked>=20 and not plain(j) then finish("The crate could not be created. No charge.",true) end
end
function stages.confirm(j,p)
 local h=find(j.place,j.model)
 if not h then
  -- Driven off meanwhile: the game only keeps what is near the player. Try again there.
  if C.dist(p,j.place)>110 and (j.again or 0)<5 then j.again=(j.again or 0)+1;j.stage="place";j.from=nil;j.age=0;C.changed();log("CRATE | too far, again");return end
  if j.age>15 and not plain(j) then finish("The crate did not arrive. No charge.",true) end;return end
 if C.other_payment(ME) then return end
 settle_down(h)
 if C.has_native("OBJECT::_HAS_PROP_STORAGE") then local ok,r=pcall(N,"OBJECT::_HAS_PROP_STORAGE",h);log("CRATE | game storage="..tostring(ok and r)) end
 local b=C.balances()
 if not b or b.bank<j.fee or b.spendable<j.fee then finish("Insufficient funds. The crate stays locked. No charge.",true);return end
 start_wait();j.handle=h;j.bank=b.bank;j.stage="paid";j.age=0;C.changed()
 local ok,paid=pcall(N,"VISE::_BANK_DEBIT",j.fee)
 log("CRATE DEBIT | requested="..j.fee.." | result="..tostring(paid))
 if ok and (paid==0 or paid==-1) then j.declined=true end
end
local function unprompt()
 if K.prompt then pcall(C.PromptHub.unregister,"cia_"..ME);K.prompt=nil end
end
-- Ends with a usable crate whatever the balance shows, except a clear refusal.
local function settle(j,p)
 local b=C.balances();local note
 if j.declined then finish("Payment declined. The crate stays locked. No charge.",true);return
 elseif b and b.bank==j.bank-j.fee then note="Fee: "..j.fee.."."
 elseif j.age>=5 then note="Check your balance: the fee could not be confirmed."
 else return end
 unprompt()
 K.box={handle=j.handle,model=j.model,q=j.place,kit=j.kit,left=table.move(j.kit.items,1,#j.kit.items,1,{}),missing=0,respawns=0}
 if p then K.box.distance=math.floor(C.dist(p,j.place)+0.5);K.box.bearing=direction(p,j.place) end
 finish(string.format(j.kit.name.." crate delivered%s. %s",p and string.format(" %d m %s of you",K.box.distance,K.box.bearing) or "",note))
end
function K.step(dt)
 K.remaining=math.max(0,K.remaining-dt)
 K.pin(dt)
 local j=K.job
 if j then
  j.age=j.age+dt
  local p,why=C.player(false)
  if j.stage=="paid" then settle(j,p);return end
  if not p or p.ped~=j.ped then
   j.lost=(j.lost or 0)+dt
   if j.lost>=4 then finish((why or "Player changed")..". Delivery cancelled. No charge.",true) end
   return
  end
  j.lost=0;j.total=j.total+dt;j.clock=j.clock+dt
  -- Speed over half a second, on foot or in any vehicle.
  if not j.last then j.last=p;j.clock=0
  elseif j.clock>=0.5 then
   local driving=C.dist(p,j.last)/j.clock>K.FAST;j.last=p;j.clock=0
   if driving~=(j.driving==true) then j.driving=driving;C.changed();log("CRATE | "..(driving and "moving fast, waiting" or "slow enough")) end
  end
  stages[j.stage](j,p);return
 end
 K.watch(dt)
end
-- The long guns the player really has at hand or on the back, which is what the wheel
-- shows: the game can own one more and never show it. nil when the game does not answer.
local seen=buffer.create(4)
local function long_guns(ped)
 if not C.has_native("WEAPON::GET_CURRENT_PED_WEAPON") or not C.has_native("WEAPON::_IS_WEAPON_A_LONGARM") then return nil end
 local ok,found,n=pcall(function()
  local found,n={},0
  for _,point in ipairs({0,9,10}) do -- in hand, and the two places on the back
   buffer.writeu32(seen,0,0)
   if N("WEAPON::GET_CURRENT_PED_WEAPON",ped,seen,point,false)==true then
    local hash=buffer.readu32(seen,0)
    if hash~=0 and not found[hash] then
     found[hash]=true
     if long[hash] or N("WEAPON::_IS_WEAPON_A_LONGARM",buffer.readi32(seen,0))==true then n=n+1 end
    end
   end
  end
  return found,n
 end)
 if not ok then log("CRATE | long guns not readable | "..tostring(found));return nil end
 return found,n
end
local function near(b,range)
 local p,why=C.player(true);if not p then return nil,(why or "Player unavailable").."." end
 local at=where(b.handle)
 if not at or C.dist(p,at)>range or math.abs(p.z-at.z)>3 then return nil,"Stand next to the crate." end
 return p
end
-- Takes everything there is room for, or one gun that the player chose by name: only
-- then may the game put one of the player's own on the ground. Returns why not.
function K.take(only)
 local b=K.box
 if not b then return "No crate available." end
 if b.queue then return b.kit.outfit and "Changing already." or "Taking the weapons already." end
 local p,why=near(b,K.REACH+1);if not p then return why end
 local queue=table.move(b.left,1,#b.left,1,{});b.chosen=nil
 if only~=nil then
  for _,item in ipairs(b.left) do if (item.long or item.hand) and item.name==only then b.chosen=item end end
  if not b.chosen then return "This weapon is not in the crate." end
  queue={b.chosen}
 end
 b.ffVerified=nil;b.variantMissing=nil;b.queue=queue;b.taken=0;b.pause=0;b.ask=nil;b.fit=nil;b.hidden=nil;b.full=false;b.open=true;b.mute=nil;b.loud={};b.silent={}
 C.changed();return nil
end
-- As much as the player can carry, throwables too, and never less than they had. The
-- game's own limit is asked for, by ammunition then by weapon. It was seen to answer
-- nothing: then far too much is asked for, and the game cuts it down to its limit.
local function ammo(ped,item,given)
 if not item.ammo then return end
 local ok,why=pcall(function()
  local kind=N("WEAPON::GET_PED_AMMO_TYPE_FROM_WEAPON",ped,item.hash)
  if not C.finite(kind) or kind==0 then log("CRATE AMMO | "..item.name.." | no ammunition type");return end
  local max=buffer.create(4)
  local most=N("WEAPON::GET_MAX_AMMO_BY_TYPE",ped,max,kind)==true and buffer.readi32(max,0) or 0
  if most<=0 and C.has_native("WEAPON::GET_MAX_AMMO") and N("WEAPON::GET_MAX_AMMO",ped,max,item.hash)==true then most=buffer.readi32(max,0) end
  local have=N("WEAPON::GET_PED_AMMO_BY_TYPE",ped,kind)
  local want=most>0 and most or 9999
  if want>have then N("WEAPON::SET_PED_AMMO_BY_TYPE",ped,kind,want,K.REASON) end
  log("CRATE AMMO | "..item.name.." | "..have.." -> "..want.." | maximum="..most.." | now="..tostring(N("WEAPON::GET_PED_AMMO_BY_TYPE",ped,kind)))
 end)
 if not ok then log("CRATE AMMO FAILED | "..item.name.." | "..tostring(why)) end
end
-- The vest: every zone up to what the game allows, as VISE's own menu does. Never lowered,
-- so one already worn is made new again. True once the game shows some armour, false while
-- it does not: it was seen to answer 0 right after the call, so it is asked again, the
-- second time through the game's other armour native.
local function armour(ped,try)
 local function read(n,...)
  if not C.has_native(n) then return nil end
  local ok,v=pcall(N,n,...);if ok and C.finite(v) then return v end
  log("CRATE ARMOUR | "..n.." | "..tostring(v))
 end
 local before=read("PED::_GET_PED_TOTAL_ARMOUR",ped)
 if try>1 and before and before>0 then log("CRATE ARMOUR | now="..before);return true end
 local most,any,given,list={},false,0,{}
 for zone=0,5 do local m=read("PED::_GET_PED_MAX_ARMOUR_ON_BODY_PART",ped,zone) or 0;most[zone]=m;any=any or m>0;list[#list+1]=string.format("%g",m) end
 local force,other="PED::_FORCE_SET_PED_ARMOUR_ON_BODY_PART","PED::_SET_PED_ARMOUR_ZONE_HEALTH"
 local second=try%2==0 and C.has_native(other)
 if second or C.has_native(force) then
  for zone=0,5 do
   local v=any and most[zone] or 100
   if v>0 then
    local ok,why
    if second then ok,why=pcall(N,other,ped,v,zone) else ok,why=pcall(N,force,ped,v,zone,false) end
    if ok then given=given+1 else log("CRATE ARMOUR | zone "..zone.." | "..tostring(why)) end
   end
  end
 end
 local after=read("PED::_GET_PED_TOTAL_ARMOUR",ped)
 log("CRATE ARMOUR | try="..try.." | before="..tostring(before).." | after="..tostring(after).." | zones="..given.." | maximum="..table.concat(list,","))
 return after~=nil and after>0
end
local function next_item(b,item,result)
 table.remove(b.queue,1);b.ask=nil;b.fit=nil;b.hidden=nil;b.pause=0
 log("CRATE ITEM | "..item.name.." | "..result)
end
-- The gun is in hand: its suppressor is given as the game gives any item, looked for on
-- that gun, and put on as VISE's own wardrobe puts clothes on. The player can own several
-- copies of one gun and the game fills the first with room, so it is asked for again until
-- the one in hand has it. Only the flash hider of a gun that this crate has just given may
-- be taken away, to make room. Whatever fails, the gun stays. Poll only while the crate is being collected.
local function current(ped)
 buffer.writeu32(seen,0,0)
 return N("WEAPON::GET_CURRENT_PED_WEAPON",ped,seen,0,false)==true and buffer.readu32(seen,0) or 0
end
local function hold(ped,hash) N("WEAPON::SET_CURRENT_PED_WEAPON",ped,hash,true,0,false,false,0) end
local function silenced(ped) return C.has_native("WEAPON::_IS_PED_CURRENT_WEAPON_SILENCED") and N("WEAPON::_IS_PED_CURRENT_WEAPON_SILENCED",ped)==true end
-- The parts on the gun in hand, two levels down: key at 0x10, slot 0x24, worn 0x28, how
-- many of its own 0x38; each record begins with the id that the next call takes.
local function parts(ped)
 local inv=N("INVENTORY::_INVENTORY_GET_INVENTORY_ID_FROM_PED",ped)
 if not C.finite(inv) or inv==0 or inv==-1 then return nil,"no inventory" end
 local gun=buffer.create(128)
 if N("WEAPON::GET_PED_WEAPON_GUID_AT_ATTACH_POINT",ped,gun,0,false)~=true then return nil,"gun not found" end
 local list,calls={},0
 local function walk(id,depth)
  local rec=buffer.create(128)
  if N("INVENTORY::INVENTORY_GET_INVENTORY_ITEM",inv,id,rec,false)~=true then return end
  if depth==0 then list.gun=buffer.readu32(rec,0x10) end
  for i=0,math.min(buffer.readu32(rec,0x38),40)-1 do
   if calls>=120 then return end
   calls=calls+1
   local c=buffer.create(128)
   if N("INVENTORY::_INVENTORY_GET_INVENTORY_ITEM_CHILD",inv,id,i,c)==true then
    list[#list+1]={id=c,key=buffer.readu32(c,0x10),slot=buffer.readu32(c,0x24),worn=buffer.readu8(c,0x28)~=0,depth=depth,owner=id}
    if depth<1 and buffer.readu32(c,0x38)>0 then walk(c,depth+1) end
   end
  end
 end
 walk(gun,0);return list,inv
end
-- How many of an item the player owns, wherever it is: for the log only.
local function owned(inv,key)
 local n="INVENTORY::_INVENTORY_GET_ITEM_QUANTITY_WITH_ITEMID"
 if not C.has_native(n) then return "?" end
 local ok,v=pcall(N,n,inv,key,true);return tostring(ok and v)
end
local function mute_done(b,ok,text)
 local m=b.mute
 if not ok and m.restore then
  local a=m.restore
  pcall(N,"INVENTORY::_INVENTORY_EQUIP_ITEM_WITH_GUID",a.inv,a.id,true,a.slot)
 end
 if m.item.variant and not m.variantOK then b.variantMissing=true end
 if m.item==I.hush then b.ffVerified=ok end
 local item=m.item;b.mute=nil;note(false)
 local list=ok and b.silent or b.loud;list[#list+1]=(item.variant and not m.variantOK) and "FF-SR" or item.name
 log("CRATE SUPPRESSOR | "..item.name.." | "..text)
end
-- FF-SR object fitting. The inventory grant can succeed without delivering a part.
-- One component record in the native array format used by Dirty Work magazines.
local function mount(obj,key)
 local record=buffer.create(64)
 buffer.writeu32(record,8,1)
 buffer.writeu32(record,12,1)
 buffer.writeu32(record,16,4)
 buffer.writeu32(record,40,key)
 return N("WEAPON::_ADD_WEAPON_OBJECT_COMPONENTS",obj,record)
end
local function wears(obj,key)
 return N("WEAPON::_IS_WEAPON_MOD_ON_WEAPON_OBJECT",obj,key)
end
local function rifle(ped)
 if current(ped)~=I.hush.hash then return end
 local obj=N("WEAPON::GET_CURRENT_PED_WEAPON_ENTITY_INDEX",ped,0)
 if C.valid(obj) and N("ENTITY::DOES_ENTITY_EXIST",obj)==true and N("WEAPON::_GET_WEAPON_TYPE_FROM_OBJECT",obj)==I.hush.hash then return obj end
end
local function identity(ped)
 local id=buffer.create(128)
 if N("WEAPON::GET_PED_WEAPON_GUID_AT_ATTACH_POINT",ped,id,0,false)~=true then return end
 local a,b,c,d=buffer.readu32(id,0),buffer.readu32(id,4),buffer.readu32(id,8),buffer.readu32(id,12)
 if a+b+c+d>0 then return string.format("%08X%08X%08X%08X",a,b,c,d) end
end
local function fitObject(obj)
 local key=I.hush.mute[1]
 if wears(obj,key)~=false then return end
 local factory=wears(obj,I.hush.muzzle)
 if factory==nil then return end
 if factory then
  N("WEAPON::_REMOVE_WEAPON_OBJECT_COMPONENT",obj,I.hush.muzzle)
  if wears(obj,I.hush.muzzle)~=false then return end
 end
 local ok,result=pcall(mount,obj,key)
 if not ok then
  log("CRATE SUPPRESSOR | FF-SR object error | "..tostring(result))
  if factory and wears(obj,key)==false then pcall(mount,obj,I.hush.muzzle) end
  return
 end
 log("CRATE SUPPRESSOR | FF-SR object | add="..tostring(result).." | factory="..tostring(factory))
 return {obj=obj,factory=factory}
end
local function inspectFit(ped,f,last)
 local obj=rifle(ped)
 if not obj or obj~=f.obj then return false end
 local visible=wears(obj,I.hush.mute[1])
 local quiet=silenced(ped)
 if not last and not (visible and quiet) then return nil end
 log("CRATE SUPPRESSOR | FF-SR object | mounted="..tostring(visible).." | silenced="..tostring(quiet))
 if visible and quiet then return true end
 if visible then N("WEAPON::_REMOVE_WEAPON_OBJECT_COMPONENT",obj,I.hush.mute[1]) end
 if f.factory and wears(obj,I.hush.muzzle)==false then mount(obj,I.hush.muzzle) end
 return false
end
-- A redraw can rebuild the object. Only refit the same inventory GUID, once per draw.
local function watchRifle(dt)
 local w=K.rifle
 if not w then return end
 w.delay=w.delay-dt
 if w.delay>0 then return end
 w.delay=0.35
 local player=C.player(false)
 if not player then return end
 local ped=player.ped
 if w.pending then
  if not inspectFit(ped,w.pending,true) then K.rifle=nil end
  w.pending=nil;note(false);return
 end
 local obj=rifle(ped)
 if not obj then w.obj=nil;return end
 if w.obj==obj then return end
 w.obj=obj
 if identity(ped)~=w.id or silenced(ped) then return end
 note(true)
 w.pending=fitObject(obj)
 if not w.pending then note(false) end
end
local function objectSupport()
 for _,name in ipairs({"GET_CURRENT_PED_WEAPON_ENTITY_INDEX","_GET_WEAPON_TYPE_FROM_OBJECT","_IS_WEAPON_MOD_ON_WEAPON_OBJECT","_REMOVE_WEAPON_OBJECT_COMPONENT","_ADD_WEAPON_OBJECT_COMPONENTS","_IS_PED_CURRENT_WEAPON_SILENCED"}) do
  if not C.has_native("WEAPON::"..name) then return false end
 end
 return true
end
local function mute_step(b,ped)
 local m=b.mute;local item=m.item;m.n=m.n+1;b.pause=0.10
 if m.stage=="object" then
  local ok=inspectFit(ped,m.object,m.n>=5)
  if ok==nil then return end
  if ok and m.id then K.rifle={id=m.id,obj=m.object.obj,delay=0.35} end
  mute_done(b,ok,ok and "object verified" or "object not confirmed");return
 end
 if m.stage=="redraw" then
  if m.n==1 then hold(ped,0x5595784F) -- unarmed, then the gun again: it is drawn with its parts
  elseif m.n==2 then hold(ped,item.hash)
  elseif m.n>=5 then
   if current(ped)==item.hash and silenced(ped) then mute_done(b,true,"verified after redraw")
   elseif m.n>=8 then mute_done(b,false,"silencing not confirmed after redraw") end
  end
  return
 end
 if current(ped)~=item.hash then
  if m.n>12 then mute_done(b,false,"the gun is not in hand") elseif m.n%4==1 then hold(ped,item.hash) end
  return
 end
 if m.stage=="hold" then
  if not item.variant and silenced(ped) then mute_done(b,true,"already silenced");return end
  note(true);m.stage="find";m.n=1;m.given=0
 end
 -- Allow the inventory transaction to settle without rebuilding the part tree every tick.
 if m.given>0 and not m.tries and (m.n==2 or m.n==3 or m.n==5 or m.n==6) then return end
 local list,inv=parts(ped)
 if not list or list.gun~=item.hash then
  if m.n>8 then mute_done(b,false,"parts not readable | "..tostring(inv)) end
  return
 end
 -- Internal Affairs is a named part of the FF-SR, not a standalone weapon.
 if item.variant and not m.variantChecked then
  local variant
  for _,q in ipairs(list) do
   if q.key==item.variant and q.slot==item.variantSlot then variant=q;break end
  end
  if variant and variant.worn then m.variantOK=true
  elseif m.fresh and m.n<7 then
   if variant and not m.equipping then
    m.equipping=true
    N("INVENTORY::_INVENTORY_EQUIP_ITEM_WITH_GUID",inv,variant.id,true,variant.slot)
   elseif not variant and not m.requested then
    m.requested=true
    N("VISE::_GIVE_ITEM_TO_PED",ped,item.variant,2,0)
   end
   return
  end
  m.variantChecked=true;m.n=1
  log("CRATE VARIANT | Internal Affairs FF-SR | verified="..tostring(m.variantOK==true))
  if silenced(ped) then mute_done(b,true,"already silenced");return end
 end
 local found
 for _,part in ipairs(list) do for _,key in ipairs(item.mute) do if part.key==key and (not found or part.worn) then found=part end end end
 if found then
  if not found.worn then
   m.tries=(m.tries or 0)+1
   if m.tries>4 then mute_done(b,false,"on the gun but not worn");return end
   if m.tries==1 or m.tries==3 then
    local r=N("INVENTORY::_INVENTORY_EQUIP_ITEM_WITH_GUID",inv,found.id,true,m.tries==1 and found.slot or 0)
    log(string.format("CRATE SUPPRESSOR | %s | put on %08X in %08X | %s",item.name,found.key,found.slot,tostring(r)))
   end
   return
  end
  -- One part worn in a slot: the flash hider that was there comes off and is kept.
  for _,part in ipairs(list) do
   if part.worn and part.id~=found.id and part.slot==found.slot and part.owner==found.owner then N("INVENTORY::_INVENTORY_EQUIP_ITEM_WITH_GUID",inv,part.id,false,0) end
  end
  m.stage="redraw";m.n=0;return
 end
 if item==I.hush and objectSupport() then
  local obj=rifle(ped)
  if not obj and m.n<6 then return end
  if not obj then mute_done(b,false,"FF-SR object unavailable");return end
  for _,q in ipairs(list) do
   if q.worn and q.slot==0x100CB60C and q.key~=item.muzzle then mute_done(b,false,"custom muzzle kept");return end
  end
  m.id=identity(ped)
  m.object=fitObject(obj)
  if not m.object then mute_done(b,false,"FF-SR object unchanged");return end
  m.stage="object";m.n=0;return
 end
 -- Not there yet: asked for again, then once more without the flash hider.
 if m.given>0 and m.n<7 then return end
 -- On the FF-SR the factory part remains equipped after a successful grant request.
 -- Release just the observed muzzle slot, keeping its GUID for rollback.
 if item==I.hush and m.fresh and not m.cleared and m.given>=1 then
  m.cleared=true
  for _,part in ipairs(list) do
   if part.key==item.muzzle and part.slot==0x100CB60C and part.worn then
    m.restore={inv=inv,id=part.id,slot=part.slot}
    local result=N("INVENTORY::_INVENTORY_EQUIP_ITEM_WITH_GUID",inv,part.id,false,0)
    log("CRATE SUPPRESSOR | FF-SR | release factory slot | "..tostring(result))
    m.n=4;return
   end
  end
 end
 if item~=I.hush and m.given==3 and item.muzzle and m.fresh and not m.cleared and C.has_native("INVENTORY::_REMOVE_INVENTORY_ITEM_BY_GUID") then
  m.cleared=true
  for _,part in ipairs(list) do
   if part.key==item.muzzle then
    local r=N("INVENTORY::_REMOVE_INVENTORY_ITEM_BY_GUID",inv,part.id)
    log("CRATE SUPPRESSOR | "..item.name.." | flash hider taken off | "..tostring(r));m.n=4;return
   end
  end
 end
 if m.given<(item.variant and 3 or (m.cleared and 5 or 4)) then
  m.given=m.given+1;m.n=1
  local fit=m.given==2 and 3 or 0
  -- VISE's count goes where the game reads how to count: 2 is "the usual quantity", and
  -- with 1 the game was seen to say yes and add no part.
  local count=m.given==4 and 1 or 2
  local key=item.mute[m.given==3 and 2 or 1] or item.mute[1]
  local r=N("VISE::_GIVE_ITEM_TO_PED",ped,key,count,fit)
  log(string.format("CRATE SUPPRESSOR | %s | asked %08X, count %d, fit %d | %s | owned before=%s, guns=%s",item.name,key,count,fit,tostring(r),owned(inv,key),owned(inv,item.hash)))
 else
  local tree={};for i=1,math.min(#list,24) do local q=list[i];tree[i]=string.format("%s%08X@%08X%s",q.depth>0 and "-" or "",q.key,q.slot,q.worn and "*" or "") end
  mute_done(b,false,"the game did not put it on this gun | owned="..owned(inv,item.mute[1]).." | "..table.concat(tree," "))
 end
end
local function done(b)
 K.ffReceipt=b.ffVerified==true
 b.queue=nil;C.changed()
 -- Said once, with the way to finish it.
 local loud=(b.silent and #b.silent>0 and " Suppressor on: "..table.concat(b.silent,", ").."." or "")..(b.loud and #b.loud>0 and " No suppressor on: "..table.concat(b.loud,", ")..". Ammu-Nation fits one." or "")
 if b.variantMissing then loud=loud.." Internal Affairs variant unconfirmed." end
 if #b.left==0 then
  unprompt();K.box=nil;K.message=b.kit.outfit and "Outfit on. Your own clothes are kept: get them back in the CIA app." or "All weapons taken."..loud;K.failed=false;C.say(K.message,6);return
 end
 if b.kit.outfit then K.message=(b.refused or "The outfit could not be put on.").." It stays in the crate."
 elseif b.full then
  K.message=(b.taken>0 and b.taken.." taken. " or "").."Your weapon wheel holds "..K.PLACES.." long weapons and 2 handguns, and it is full. Still in the crate: "..table.concat(names(b.left),", ")..". Choose one in the CIA app to swap."
 elseif b.chosen and b.taken>0 then K.message=b.chosen.name.." taken."
 else K.message=(b.taken>0 and b.taken.." taken. " or "").."No room for: "..table.concat(names(b.left),", ")..". It stays in the crate." end
 K.message=K.message..loud
 K.failed=false;C.say(K.message,8)
end
local function hand_over(b,dt)
 -- A new weapon may take the hand that holds the phone: wait until our app is closed.
 b.pause=b.pause-dt;if b.pause>0 or C.phone_up() then return end
 local item=b.queue[1]
 if not item and not b.mute then done(b);return end
 local p,why=near(b,8)
 if not p then if b.mute then mute_done(b,false,"stopped") end;b.queue=nil;b.wearing=nil;C.changed();log("CRATE | stopped | "..tostring(why));return end
 if b.mute then
  local ok,problem=pcall(mute_step,b,p.ped)
  if not ok and b.mute then mute_done(b,false,"error | "..tostring(problem)) end
  return
 end
 if item.outfit then
  if not b.wearing then
   b.refused=C.outfits.wear(item.outfit);if b.refused then next_item(b,item,b.refused);return end
   b.wearing=true;return
  end
  local on,reason=C.outfits.result(item.outfit);if on==nil then return end
  b.wearing=nil
  if on then table.remove(b.left,1);b.taken=b.taken+1 else b.refused=reason end
  C.changed();next_item(b,item,on and "outfit on" or tostring(reason))
  return
 end
 if item.armour then
  -- Nothing to make room for: it never stays in the crate.
  b.vest=(b.vest or 0)+1
  local on=armour(p.ped,b.vest)
  if not on and b.vest<5 then b.pause=0.25;return end
  b.vest=nil
  for i,other in ipairs(b.left) do if other==item then table.remove(b.left,i);break end end
  if on then b.taken=b.taken+1 else C.say("The game did not confirm the body armour.",6) end
  C.changed();next_item(b,item,on and "armour full" or "armour not confirmed")
  return
 end
 local guns,count
 if item.long then guns,count=long_guns(p.ped) end
 if N("WEAPON::HAS_PED_GOT_WEAPON",p.ped,item.hash,0,false)==true then
  -- Owned while two others fill the wheel: the player cannot reach it, so it is not
  -- counted as received. One that the game has just put in a free place is.
  local hidden=guns and not guns[item.hash] and count>=K.PLACES and not (b.ask and not b.hidden)
  if not hidden then
   ammo(p.ped,item,b.ask~=nil)
   for i,other in ipairs(b.left) do if other==item then table.remove(b.left,i);break end end
   b.taken=b.taken+1;C.changed()
   local given=b.ask~=nil
   next_item(b,item,b.ask and "given, fit "..b.fit or "already owned, ammunition full")
   if item.mute then if mute_allowed() then b.mute={item=item,stage="hold",n=0,fresh=given} else b.loud[#b.loud+1]=item.name end end
   return
  end
  b.hidden=true
  if b.chosen~=item then b.full=true;next_item(b,item,"owned but not in the wheel");return end
 end
 if not b.ask then
  -- 0: only if there is room. 1: swaps, and one of the player's long guns falls to the
  -- ground, so only for the one the player chose. The same for a handgun.
  if guns and count>=K.PLACES and b.chosen~=item then b.full=true;next_item(b,item,"the wheel is full");return end
  b.fit=b.fit or (guns and count>=K.PLACES and 1 or 0)
  local r=N("VISE::_GIVE_ITEM_TO_PED",p.ped,item.hash,item.count,b.fit)
  b.ask=0;b.pause=0.05
  if r~=1 then b.ask=99 end
  return
 end
 b.ask=b.ask+dt;b.pause=0.05
 if b.ask<2.5 then return end
 if b.chosen==item and b.fit==0 then log("CRATE ITEM | "..item.name.." | second try");b.fit=1;b.ask=nil;return end
 if (item.long or item.hand) and not b.chosen then b.full=true end
 next_item(b,item,b.ask>=99 and "refused" or "no room or not confirmed")
end
-- The crate: prompt when the player is close, and a new one if the game cleared it.
function K.watch(dt)
 if K.rifle and not (K.box and K.box.queue) then
  local ok,err=pcall(watchRifle,dt)
  if not ok then K.rifle=nil;note(false);log("CRATE SUPPRESSOR | redraw stopped | "..tostring(err)) end
 end
 local b=K.box;if not b then unprompt();return end
 if b.queue then hand_over(b,dt);return end
 K.scan=K.scan+dt;if K.scan<0.5 then return end
 local passed=K.scan;K.scan=0
 local p=C.player(false);if not p then unprompt();return end
 local d=C.dist(p,b.q)
 local there=where(b.handle)~=nil
 if there then b.missing=0
 elseif d<80 then
  b.missing=b.missing+passed
  if b.missing>=3 then
   local h=find(b.q,b.model)
   if h then b.handle=h;b.missing=0;settle_down(h)
   elseif b.missing>=6 then
    b.missing=0;b.respawns=b.respawns+1
    if b.respawns>3 then unprompt();K.box=nil;K.ffReceipt=nil;K.message="The crate was lost.";K.failed=true;log("CRATE | lost");C.changed();return end
    log("CRATE | cleared by the game, put back");N("VISE::_CREATE_OBJECT",b.model,b.q.x,b.q.y,b.q.ground+0.15,false)
   end
  end
 end
 local metres,bearing=math.floor(d/10+0.5)*10,direction(p,b.q)
 if metres~=b.distance or bearing~=b.bearing then b.distance=metres;b.bearing=bearing;C.changed() end
 local close=there and d<=K.SHOW and math.abs(p.z-b.q.ground)<=4
 if not close or K.prompt~=b.handle then unprompt() end
 if close and not K.prompt and C.hub_ok and not C.hub_off() then
  C.PromptHub.register({id="cia_"..ME,entity=b.handle,offset={0,0,0.6},range=K.REACH,priority=10,cooldown_s=0.3,
   when=function() return K.box==b and not b.queue end,
   text=function() return b.kit.outfit and "PUT ON OUTFIT" or "TAKE WEAPONS" end,
   -- One press opens it and hands everything over.
   on_press=function() local no=K.take();if no then C.say(no) end end})
  K.prompt=b.handle;log("CRATE PROMPT | on")
 end
end
-- One pin, on the crate that is waiting. The game only lets the script that made a pin
-- remove it, and VISE changes script between ticks, so a refused removal is retried.
function K.pin(dt)
 K.pin_wait=K.pin_wait-dt;if K.pin_wait>0 or not C.map_enabled then return end
 K.pin_wait=0.75
 local m,b=K.marker,K.box
 if m and m.box~=b then
  if (m.tries or 0)>=24 then return end
  m.tries=(m.tries or 0)+1
  local exists,x,y=pcall(N,"MAP::GET_BLIP_COORDS",m.id)
  -- Never touch a number the game has given to another pin.
  if exists and C.finite(x) and C.finite(y) and (x~=0 or y~=0) and C.dist({x=x,y=y},m.q)<2 then
   local buf=buffer.create(4);buffer.writei32(buf,0,m.id);pcall(N,"MAP::REMOVE_BLIP",buf)
  else K.marker=nil;log("CRATE PIN | removed") end
  return
 end
 if not b or m or b.pin_failed or not C.player(false) then return end
 for _,n in ipairs({"MAP::BLIP_ADD_FOR_COORDS","MAP::GET_BLIP_COORDS","MAP::REMOVE_BLIP"}) do if not C.has_native(n) then return end end
 local ok,id=pcall(N,"MAP::BLIP_ADD_FOR_COORDS",C.pin_style(),b.q.x,b.q.y,b.q.ground)
 if ok and type(id)=="number" and id>0 then K.marker={id=id,box=b,q=b.q};C.dress_pin(id);log("CRATE PIN | "..id)
 else b.pin_failed=true;log("CRATE PIN FAILED | "..tostring(id)) end
end
function K.failed_step(problem)
 log("CRATE ERROR | "..tostring(problem))
 if K.box and K.box.queue then if K.box.mute then K.box.mute=nil;note(false) end;K.box.queue=nil;K.box.wearing=nil;C.changed() end
 local j=K.job;if not j then return end
 if j.stage=="paid" then finish("Check your balance: the fee could not be confirmed.") else finish("The delivery stopped on an error. No charge.",true) end
end
function K.cancel()
 if not K.job then return C.snapshot("No delivery to cancel.","error") end
 if K.job.stage~="place" then return C.snapshot("Too late to cancel: the crate is being delivered.","busy") end
 finish("Delivery cancelled. No charge.");return C.snapshot()
end
function K.unload()
 K.rifle=nil
 if K.box and K.box.mute then note(false) end
 unprompt();K.box=nil;K.job=nil;K.pin_wait=0;pcall(K.pin,1)
end
return K
end
