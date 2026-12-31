-- CIA Services | CIA Services 1.2.0 | mode solo.
local MODELS={
    ["buzzard"]={id="buzzard",name="Bottcher Buzzard",hash="0x964E35F77D2E6F77",kind="heli",pilot=true}, -- vise-validate: model-hash
    ["shamal"]={id="shamal",name="Buckingham Shamal",hash="0xA12D0ADFB58E0BC1",kind="jet",pilot=true}, -- vise-validate: model-hash
    ["apc"]={id="apc",name="Hauners APC",hash="0x3E44C05A19E2EBBD",kind="ground",pilot=true}, -- vise-validate: model-hash
    ["lazer"]={id="lazer",name="Hauners P-996 LAZER",hash="0x6C0088BE0B1440A1",kind="jet",pilot=true}, -- vise-validate: model-hash
    ["rhino"]={id="rhino",name="Hauners Rhino Tank",hash="0x833F7939ECB6A4E3",kind="ground",pilot=true}, -- vise-validate: model-hash
    ["nimbus"]={id="nimbus",name="Lapwing Nimbus",hash="0xE083106878133705",kind="jet",pilot=true}, -- vise-validate: model-hash
    ["dodo"]={id="dodo",name="Mammoth Dodo",hash="0xAFBE251620DAF34D",kind="plane",pilot=true}, -- vise-validate: model-hash
    -- Road cars. journal: older versions refuse an id they do not know, so they are recorded as an APC.
    -- police: the game's police versions of this model, for the siren (see road.police).
    -- armor: the game's own bulletproof parts this model has (body, tyres, glass). {} : armored as it comes.
    ["patriot"]={id="patriot",name="Mammoth Patriot '92",hash="0x4F973E5E23201EB3",kind="ground",pilot=true,journal="apc",road=true,armor={0xDB37E224,0x814A5969,0xB8F23806}}, -- vise-validate: model-hash
    ["stockade"]={id="stockade",name="Interstate Stockade '99",hash="0xBD6121AD56729DC4",kind="ground",pilot=true,journal="apc",road=true,armor={}}, -- vise-validate: model-hash
    ["stanier"]={id="stanier",name="Vapid Stanier G2",hash="0xBF0A70C52349C98F",kind="ground",pilot=true,journal="apc",road=true,weak=true,armor={0xDB37E224,0x814A5969,0xB8F23806},police={0x8BDE041C,0x2CA274DE,0x7F8AE636,0xD75192A7}}, -- vise-validate: model-hash
    ["buffalo"]={id="buffalo",name="Bravado Buffalo '19",hash="0x006FB8715D528CAE",kind="ground",pilot=true,journal="apc",road=true,weak=true,armor={0xDB37E224,0x814A5969,0xB8F23806},police={0x845C4327,0x84F29776,0x6FCFC207}}, -- vise-validate: model-hash
    ["bison"]={id="bison",name="Bravado Bison 1800",hash="0x090032E09079F6FE",kind="ground",pilot=true,journal="apc",road=true,weak=true,armor={0xDB37E224,0x814A5969,0xB8F23806},police={0x916E4C03,0x272B583F}}, -- vise-validate: model-hash
}
local APP="cia-services"
local function log(s) vise.log("[CIA_SERVICES] "..tostring(s)) end
local ui_ok,UI=pcall(require,"game_ui")
local CONTACT="CIA Services"
local RELEASE="1.2.0"
-- The fee follows the bank balance: one step up at each of these amounts.
-- Every rental fee stays between 1,500 and 45,000. The app only shows what is sent here.
local fees={from={20000,50000,100000,150000,300000,500000,1000000},level=nil,bank=nil,table={
 rhino={3000,4000,6000,12000,18000,24000,33000,45000},
 lazer={2500,3500,5000,10500,16000,21000,30000,43000},
 buzzard={2300,2900,4600,9800,13800,19000,27600,41400},
 apc={1500,2000,3000,6000,9000,12000,18000,27000},shamal={1500,2000,3000,6000,9000,12000,18000,27000},
 nimbus={1500,2000,3000,6000,9000,12000,18000,27000},dodo={1500,2000,3000,6000,9000,12000,18000,27000},
 patriot={2400,3000,4200,8400,12600,17400,25200,37800},
 stockade={1800,2400,3600,7200,10800,14400,21600,32400},
 bison={1800,2100,2700,5400,8400,10800,15600,21600},stanier={1800,2100,2700,5400,8400,10800,15600,21600},buffalo={1800,2100,2700,5400,8400,10800,15600,21600},
}}
-- A service with fewer fees than levels stays at its highest one.
function fees.capped(list) return fees.level and list[math.min(fees.level,#list)] end
-- nil while the balance is unknown: no fee is shown and nothing can be rented.
local function price(v) return fees.level and fees.table[v.id][fees.level] end
local JOURNAL="vip_delivery_purchase_v7"
-- The standard profile uses only the native coordinate marker from WorldNav.
-- Missing or invalid profile fails closed (no map calls).
local profile_ok,map_profile=pcall(require,"cia_services_map_profile")
local LOGO_PIN=profile_ok and map_profile=="logo" -- CIA seal on the pickup pin
local MAP_ENABLED=profile_ok and (map_profile=="standard" or LOGO_PIN)
local COOLDOWN=300
local BANK=0x545AA73A
-- Relevés modifiables sans toucher au service de location.
local sites_ok,sites=pcall(require,"cia_services_sites")
if not sites_ok or type(sites)~="table" or #sites==0 then
 error("CIA Services : file scripts/lib/cia_services_sites.luau unavailable")
end
-- Les 19 points proviennent de mesures F12, jamais de centres de batiments.
-- Full PED vehicle-query signatures from VISE 1.2.0 natives-verified-1.0.2.1.md.
-- Additional boolean cells are explicitly false, not omitted.
local sig={
 ["VEHICLE::_GET_VEHICLE_PETROL_CAPACITY_AND_LEVEL"]="h,buf,buf->",
 ["VEHICLE::_SET_PETROL_LEVEL_FRACTION"]="h,f32->",
 ["PED::IS_PED_IN_VEHICLE"]="h,h,b,b,b->b",
 ["MAP::BLIP_ADD_FOR_COORDS"]="u32,v3->i32",
 ["MAP::DOES_BLIP_EXIST"]="i32->b",
 ["MAP::GET_BLIP_COORDS"]="i32->v3",
 ["MAP::REMOVE_BLIP"]="buf->",
 ["MAP::_BLIP_SET_TEXT_BY_HASH"]="i32,u32->",
 ["VEHICLE::SET_VEHICLE_IS_WANTED"]="h,b->",
 ["VEHICLE::SET_VEHICLE_ALARM"]="h,b->",
 ["VEHICLE::_SET_VEHICLE_ALARM_TIME"]="h,i32->",
 ["VEHICLE::_GET_CURRENT_MOD_ITEM_IN_SLOT_ON_VEHICLE"]="h,u32->u32",
 ["VEHICLE::_IS_MOD_INSTALLED_ON_VEHICLE"]="h,u32->b",
 ["VEHICLE::_REMOVE_MOD_ITEM_FROM_VEHICLE"]="h,u32->",
 ["VEHICLE::SET_VEHICLE_IS_STOLEN"]="h,b->",
 ["VEHICLE::_ADD_MOD_ITEM_TO_VEHICLE"]="h,u32->",
 ["VEHICLE::SET_VEHICLE_TYRES_CAN_BURST"]="h,b->",
 ["ENTITY::SET_ENTITY_PROOFS"]="h,u32,b->",
 ["VEHICLE::_APPLY_VEHICLE_PRESET_BY_HASH"]="h,u32->",["VEHICLE::SET_CAN_RESPRAY_VEHICLE"]="h,b->",
 ["ENTITY::SET_ENTITY_VISIBLE"]="h,b->",["ENTITY::SET_ENTITY_ALPHA"]="h,i32,b->",["PLAYER::IS_PLAYER_CONTROL_ON"]="i32->b",
 ["ENTITY::SET_ENTITY_VELOCITY"]="h,v3->",["ENTITY::SET_ENTITY_COORDS_NO_OFFSET"]="h,v3,b,b,b,f32->",
 ["VEHICLE::SET_VEHICLE_DOORS_LOCKED"]="h,i32->",
 ["VEHICLE::_SET_VEHICLE_NEEDS_KEYS"]="h,b->",
 ["VEHICLE::_SET_VEHICLE_NEVER_UNLOCKS"]="h,b->",
 ["VEHICLE::SET_VEHICLE_INFLUENCES_WANTED_LEVEL"]="h,b->",
 ["INTERIOR::GET_INTERIOR_AT_COORDS"]="v3->i32",
 ["MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD"]="v3,buf,buf->b",
 ["ENTITY::IS_ENTITY_DEAD"]="h->b",["PAD::DISABLE_CONTROL_ACTION"]="i32,u32,b->",

 ["PLAYER::GET_PLAYER_PED"]="i32->h",["ENTITY::DOES_ENTITY_EXIST"]="h->b",["ENTITY::GET_ENTITY_COORDS"]="h,b->v3",["ENTITY::GET_ENTITY_MODEL"]="h->u64",["ENTITY::GET_ENTITY_HEADING"]="h->f32",
 ["PED::IS_PED_IN_ANY_VEHICLE"]="h,b,b,b->b",["VISE::_IS_MISSION_ACTIVE"]="->b",["STREAMING::IS_MODEL_VALID"]="u64->b",["STREAMING::IS_MODEL_A_VEHICLE"]="u64->b",
 ["STREAMING::REQUEST_MODEL"]="u64->",["STREAMING::HAS_MODEL_LOADED"]="u64->b",["STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED"]="u64->",
 ["VISE::_CREATE_VEHICLE"]="u64,v3,f32->i32",["VISE::_CREATE_VEHICLE_TRACKED"]="u64,v3,f32->u32",["VISE::_CREATE_RESULT"]="u32->i32,h",["VISE::_CREATE_RELEASE"]="u32->",
 ["VISE::_BANK_DEBIT"]="i64->i64",["VISE::_GET_BANK_BALANCE"]="u32->i64",["VISE::_ADD_CASH"]="u32,i64->i64",
 ["ITEMSETS::CREATE_ITEMSET"]="b->u64",["ITEMSETS::IS_ITEMSET_VALID"]="u64->b",["ENTITY::_GET_ENTITIES_NEAR_POINT"]="v3,f32,u64,i32->i32",["ITEMSETS::GET_ITEMSET_SIZE"]="u64->i32",["ITEMSETS::DESTROY_ITEMSET"]="u64->",
 ["SHAPETEST::START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE"]="v3,v3,i32,h,i32->i32",["SHAPETEST::GET_SHAPE_TEST_RESULT"]="i32,buf,buf,buf,buf,b->u32",
 ["ITEMSETS::GET_INDEXED_ITEM_IN_ITEMSET"]="i32,u64->u64",["MISC::_GET_ENTITY_FROM_ITEM"]="u64->h",["ENTITY::IS_ENTITY_A_VEHICLE"]="h->b",
}

local order,queued,scan_set=nil,nil,nil
-- Only the newest paid rental is tracked. Old vehicles are never deleted.
-- Record their pickup sites, not their entity handles. A site is reusable
-- after a fresh nearby clearance check; no numerical rental cap.
local retired_sites={}
local rental_sequence=0
local retired_marker_failed=false
local storage_read,storage_locked=false,false
local storage_reason,last_mode=nil,nil
local revision,dirty=0,true
local last_message=nil
local cooldown_until,remaining=0,0
local delivery_marker,marker_kind,marker_site,marker_owner=nil,nil,nil,nil
local marker_pause=0
-- The game's own objective style, the one its missions use for a destination.
-- Never BLIP_STYLE_WAYPOINT (0x85C4987B): that style belongs to the player's own
-- waypoint, and the game crashed when a destination was set on such a pin.
local PIN_STYLE=0x1857A152
local marker_pos=nil
local marker_verified=false
local marker_remove_attempts=0
local marker_absent=0
-- Pin removal is bounded: about 12 to 18 s of attempts, then the app reports it.
local PIN_TRIES=24
local can_order={active=true,paid=true,assigned=true,loading=true,failed=true}
local function changed() revision=revision+1;dirty=true end
-- Forward all native results, including trailing nils, without allocating a table.
local function native_result(name,ok,...)
 if not ok then error(name.." : "..tostring((...)),0) end
 return ...
end
local function N(n,...)
 return native_result(n,pcall(vise.native.call,n,assert(sig[n]),...))
end
local function valid(h) return type(h)=="string" and vise.native.handle_valid(h) end
local function finite(n) return type(n)=="number" and n==n and math.abs(n)<math.huge end
local function dist(a,b) return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2) end
-- Model hashes are text, in either case. The same case is by far the most common: no copy then.
local function same_model(hash,want) return hash==want or type(hash)=="string" and hash:upper()==want:upper() end
-- Asked several times in one script tick, and it cannot change within one: the answer is
-- kept until the next tick forgets it. A failed read is never kept.
local mission=nil
local function free_roam()
 if not vise.native.available() then return false,"Native functions unavailable" end
 if mission~=nil then return not mission,mission and "Mission active" or nil end
 if type(vise.story)=="table" and type(vise.story.is_mission_active)=="function" then
  local ok,res=pcall(vise.story.is_mission_active)
  if ok and type(res)=="boolean" then
   mission=res
   return not res,res and "Mission active" or nil
  end
 end
 local ok,res=pcall(N,"VISE::_IS_MISSION_ACTIVE")
 if not ok or type(res)~="boolean" then return false,"Mission status unavailable" end
 mission=res
 return not res,res and "Mission active" or nil
end
local function player(foot)
 local ok,reason=free_roam();if not ok then return nil,reason end
 local p=N("PLAYER::GET_PLAYER_PED",0)
 if not valid(p) or N("ENTITY::DOES_ENTITY_EXIST",p)~=true then return nil,"Player unavailable" end
 if foot and N("PED::IS_PED_IN_ANY_VEHICLE",p,true,false,false)~=false then return nil,"Exit the vehicle first" end
 local x,y,z=N("ENTITY::GET_ENTITY_COORDS",p,true)
 if not finite(x) or not finite(y) or not finite(z) or math.abs(x)>=32768 or math.abs(y)>=32768 or math.abs(z)>=2699 then return nil,"Position unavailable" end
 return {x=x,y=y,z=z,ped=p}
end
local function model_ok(v)
 local a=N("STREAMING::IS_MODEL_VALID",v.hash)
 local b=N("STREAMING::IS_MODEL_A_VEHICLE",v.hash)
 log("MODEL | "..v.id.." | valid="..tostring(a).." | vehicle="..tostring(b))
 return a==true and b==true
end
local required={"ENTITY::IS_ENTITY_A_VEHICLE","INTERIOR::GET_INTERIOR_AT_COORDS","MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD","ENTITY::IS_ENTITY_DEAD","PLAYER::GET_PLAYER_PED","ENTITY::DOES_ENTITY_EXIST","ENTITY::GET_ENTITY_COORDS","ENTITY::GET_ENTITY_MODEL","ENTITY::GET_ENTITY_HEADING","PED::IS_PED_IN_ANY_VEHICLE","STREAMING::IS_MODEL_VALID","STREAMING::IS_MODEL_A_VEHICLE","STREAMING::REQUEST_MODEL","STREAMING::HAS_MODEL_LOADED","STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED","ITEMSETS::CREATE_ITEMSET","ITEMSETS::IS_ITEMSET_VALID","ENTITY::_GET_ENTITIES_NEAR_POINT","ITEMSETS::GET_ITEMSET_SIZE","ITEMSETS::DESTROY_ITEMSET","VISE::_BANK_DEBIT","VISE::_GET_BANK_BALANCE","VISE::_ADD_CASH"}
-- Choose only an interface for which every required native is registered.
local known_native={}
local function has_native(n)
 if known_native[n] then return true end
 local ok,h=pcall(vise.native.resolve,n)
 -- Remember successes only: a native may still be missing while the game loads.
 if ok and h~=nil and h~=false then known_native[n]=true;return true end
 return false
end
local function creation_mode()
 local mode
 if has_native("VISE::_CREATE_VEHICLE_TRACKED") and has_native("VISE::_CREATE_RESULT") and has_native("VISE::_CREATE_RELEASE") then
  mode="tracked"
 elseif has_native("VISE::_CREATE_VEHICLE") and has_native("ITEMSETS::GET_INDEXED_ITEM_IN_ITEMSET") and has_native("MISC::_GET_ENTITY_FROM_ITEM") and has_native("ENTITY::IS_ENTITY_A_VEHICLE") then
  mode="classic"
 end
 if mode~=last_mode then log("CREATION MODE | "..tostring(mode));last_mode=mode end
 return mode
end
local ready_cache=nil
local function readiness()
 if not vise.native.available() then return false,"Native functions unavailable" end
 if ready_cache then return true,nil,ready_cache end
 for _,n in ipairs(required) do
  if not has_native(n) then return false,"Missing native: "..n end
 end
 local mode=creation_mode()
 if not mode then return false,"No supported vehicle creation mode" end
 ready_cache=mode
 return true,nil,mode
end
local function get(k)
 if type(vise.storage)~="table" or type(vise.storage.get)~="function" then return false,nil end
 return pcall(vise.storage.get,k)
end
local function save(k,value)
 if type(vise.storage)~="table" or type(vise.storage.set)~="function" then return false end
 local ok,result=pcall(vise.storage.set,k,value)
 if not ok or result==false then return false end
 local good,read=get(k)
 return good and type(read)=="table" and read.phase==value.phase and read.id==value.id and read.paid==value.paid and read.site==value.site and read.cooldown_until==value.cooldown_until and read.version==value.version and read.amount==value.amount and read.previous_phase==value.previous_phase
end
local function site_by_id(id)
 for _,s in ipairs(sites) do if s.id==id then return s end end
end

local function wall()
 if vise.time and type(vise.time.now)=="function" then
  local ok,n=pcall(vise.time.now);if ok and finite(n) and n>0 then return n end
 end
 return nil
end
local function cooldown()
 local n=wall()
 if n and cooldown_until>0 then return math.max(0,math.min(COOLDOWN,math.ceil(cooldown_until-n))) end
 return math.ceil(remaining)
end
local function start_cooldown()
 local n=wall();cooldown_until=n and n+COOLDOWN or 0;remaining=COOLDOWN
end
local function persist(o)
 local record={version=15,id=o.v.journal or o.v.id,phase=o.phase,paid=o.paid==true,site=o.site and o.site.id or nil,
  before_bank=o.before_bank,before_spendable=o.before_spendable,after_bank=o.after_bank,amount=o.amount,
  message=o.message,cooldown_until=cooldown_until,cooldown_remaining=cooldown(),point=o.point,previous_phase=o.previous_phase}
 changed()
 if not save(JOURNAL,record) then
  storage_locked=true;storage_reason="Journal not confirmed. No new payment."
  log("JOURNAL FAILED | "..o.phase);return false
 end
 return true
end
local terminal={returned=true,destroyed=true,ended=true,rejected=true,closed=true}
local function restore()
 if storage_read then return end
 local ok,r=get(JOURNAL);if not ok then storage_reason="Journal unavailable";return end
 storage_read=true
 if r==nil then return end
 if type(r)~="table" or not MODELS[r.id] or type(r.paid)~="boolean" then storage_locked=true;storage_reason="Invalid journal";return end
 cooldown_until=finite(r.cooldown_until) and r.cooldown_until or 0
 -- If wall-clock API is absent, restart the conservative cooldown on reload.
 remaining=((r.version==10 or r.version==11 or r.version==12 or r.version==13 or r.version==14 or r.version==15) and (tonumber(r.cooldown_remaining) or 0)>0) and COOLDOWN or 0
 if terminal[r.phase] then return end
 -- Rentals are session-scoped. Never spawn, delete or re-debit a
 -- rental from a previous game process (or service reload).
 -- Preserve the existing five-minute charge cooldown, if recorded.
 local interrupted=(r.phase=="paying" or r.phase=="pending" or r.phase=="uncertain" or not r.paid)
 local old={v=MODELS[r.id],amount=finite(r.amount) and r.amount>0 and r.amount or 1,
  paid=r.paid,phase="ended",age=0,before_bank=r.before_bank,before_spendable=r.before_spendable,after_bank=r.after_bank}
 old.message=interrupted and "Previous session interrupted. Review your balance; no rental restored." or "Previous session rental ended."
 if persist(old) then last_message=old.message end
 order=nil
 changed()
 log("SESSION RENTAL CLOSED | "..r.id.." | "..tostring(r.phase).." | paid="..tostring(r.paid).." | no new debit/refund")
end
-- What a point can take. Its surveyed centre: as classified. Its single places:
-- ground vehicles and helicopters. A drawn zone: what fits in it.
-- Planes: only at the points chosen for them, whatever the zone.
local function centre_takes(s,v) return v.kind=="ground" and s.ground_vehicle or v.kind~="ground" and s[v.kind] or false end
local function site_takes(s,v)
 if (v.kind=="jet" or v.kind=="plane") and not s.plane then return false end
 return centre_takes(s,v) or v.kind=="heli" and (s.places~=nil or s.points~=nil) or s.room~=nil and s.room[v.kind]==true
end
local function choose(p,v,excluded)
 local best,d
 for _,s in ipairs(sites) do if not retired_sites[s.id] and (not excluded or not excluded[s.id]) and s.interior==0 and site_takes(s,v) then local ds=dist(p,s);if not best or ds<d then best,d=s,ds end end end
 return best,d
end
-- The nearby search also counts things that are not in the way: entries whose
-- entity is gone, or vehicles on another level. Only those are ignored. Anything
-- that cannot be read still blocks the pickup.
local function blocking(p,radius,count)
 if not has_native("ITEMSETS::GET_INDEXED_ITEM_IN_ITEMSET") or not has_native("MISC::_GET_ENTITY_FROM_ITEM") or not finite(count) or count>64 then return count,"not inspected" end
 local n,seen=0,{}
 for i=0,count-1 do
  local blocks,note=true,"unreadable"
  local item=N("ITEMSETS::GET_INDEXED_ITEM_IN_ITEMSET",i,scan_set)
  local h=type(item)=="string" and not item:match("^0x0+$") and N("MISC::_GET_ENTITY_FROM_ITEM",item) or nil
  if valid(h) then
   if N("ENTITY::DOES_ENTITY_EXIST",h)~=true then blocks=false;note="gone"
   else
    local x,y,z=N("ENTITY::GET_ENTITY_COORDS",h,true)
    if finite(x) and finite(y) and finite(z) then
     local d,dz=dist(p,{x=x,y=y}),z-p.z
     -- 4 m more than the search: a long vehicle can reach in from outside.
     blocks=d<=radius+4 and math.abs(dz)<=5
     note=string.format("model=%s | %.1f m | dz=%.1f",tostring(N("ENTITY::GET_ENTITY_MODEL",h)),d,dz)
    end
   end
  end
  if blocks then n=n+1 end
  seen[#seen+1]=(blocks and "BLOCKS " or "ignored ")..note
 end
 return n,table.concat(seen," ; ")
end
local last_area=nil
local function clear_area(p,radius)
 scan_set=N("ITEMSETS::CREATE_ITEMSET",true)
 if type(scan_set)~="string" or scan_set:match("^0x0+$") then scan_set=nil;return false end
 if N("ITEMSETS::IS_ITEMSET_VALID",scan_set)~=true then scan_set=nil;return false end
 N("ENTITY::_GET_ENTITIES_NEAR_POINT",p.x,p.y,p.z,radius,scan_set,2)
 local count=N("ITEMSETS::GET_ITEMSET_SIZE",scan_set)
 local left,note=count,""
 if count~=0 then left,note=blocking(p,radius,count) end
 N("ITEMSETS::DESTROY_ITEMSET",scan_set);scan_set=nil
 -- Same answer as last time: one line is enough.
 local line="PICKUP AREA COUNT | "..tostring(count).." | radius="..tostring(radius).." | "..note
 if line~=last_area then last_area=line;log(line) end
 return left==0
end
local near -- cars delivered next to the player, set below
local function radius(v,site) if site and site.near then return near.AREA end;return v.kind=="jet" and 26 or v.kind=="ground" and 8 or 18 end
-- Only a native coordinate blip owned by this service is used.
-- No custom GameUI sprite/style/text, no entity marker, no scripted routes.
local function marker_exists(id)
 local alive=nil
 if has_native("MAP::GET_BLIP_COORDS") then
  local ok,x,y,z=pcall(N,"MAP::GET_BLIP_COORDS",id)
  if ok and finite(x) and finite(y) and finite(z) then
   if x~=0 or y~=0 or z~=0 then return true,{x=x,y=y,z=z} end
  end
 end
 if has_native("MAP::DOES_BLIP_EXIST") then
  local ok,r=pcall(N,"MAP::DOES_BLIP_EXIST",id)
  if ok and type(r)=="boolean" then alive=r end
 end
 return alive
end
local function marker_cleared(id,method)
 log("MAP MARKER REMOVED | "..id.." | true | "..method)
 delivery_marker,marker_kind,marker_site,marker_owner=nil,nil,nil,nil
 marker_pos=nil;marker_verified=false;marker_remove_attempts=0;marker_absent=0;retired_marker_failed=false;marker_pause=1;changed()
 return true
end
local function remove_delivery_marker()
 if not delivery_marker then return true end
 local id=delivery_marker
 local before,coords=marker_exists(id)
 if before==false then
  -- An ID never seen alive needs several absent reads before it is forgotten.
  marker_absent=marker_absent+1
  if marker_verified or marker_absent>=4 then return marker_cleared(id,"already absent") end
  return false
 end
 marker_absent=0
 -- Refuse deletion of an unverified or recycled ID.
 if before~=true or not coords or not marker_pos or dist(coords,marker_pos)>=2 or math.abs(coords.z-marker_pos.z)>=3 or not has_native("MAP::REMOVE_BLIP") then
  return false
 end
 marker_verified=true
 marker_remove_attempts=marker_remove_attempts+1
 -- MAP::REMOVE_BLIP only works under the game script that made the blip, and
 -- VISE ticks alternate between scripts: a refused call is normal, retry later.
 local verbose=marker_remove_attempts<=2 or marker_remove_attempts%10==0
 if verbose then log("TRACE | MAP REMOVE BEGIN | "..id.." | attempt="..marker_remove_attempts) end
 local b=buffer.create(4);buffer.writei32(b,0,id)
 local ok,err=pcall(N,"MAP::REMOVE_BLIP",b)
 local after=marker_exists(id)
 if verbose then log("MAP REMOVE NATIVE | "..id.." | "..tostring(ok).." | exists="..tostring(after).." | "..tostring(err or "")) end
 if after==false or (ok and after~=true and buffer.readi32(b,0)==0) then
  return marker_cleared(id,"native verified")
 end
 return false
end
local function live_position(o)
 local h=o.handle
 if not valid(h) or N("ENTITY::DOES_ENTITY_EXIST",h)~=true or N("ENTITY::IS_ENTITY_A_VEHICLE",h)~=true then return nil end
 local hash=N("ENTITY::GET_ENTITY_MODEL",h)
 if not same_model(hash,o.v.hash) then return nil end
 local x,y,z=N("ENTITY::GET_ENTITY_COORDS",h,true)
 if finite(x) and finite(y) and finite(z) then return {x=x,y=y,z=z} end
end
-- The actual rented entity, not just any vehicle occupied by the player.
-- present: the caller has just read this vehicle in the same tick.
local function player_onboard(o,present)
 if not valid(o.handle) or not has_native("PED::IS_PED_IN_VEHICLE") then return nil end
 -- Never hand a despawned vehicle to the seat query.
 if not present and N("ENTITY::DOES_ENTITY_EXIST",o.handle)~=true then return nil end
 local p=N("PLAYER::GET_PLAYER_PED",0)
 if not valid(p) or N("ENTITY::DOES_ENTITY_EXIST",p)~=true then return nil end
 if N("PED::IS_PED_IN_ANY_VEHICLE",p,true,false,false)==false then return false end
 local ok,r=pcall(N,"PED::IS_PED_IN_VEHICLE",p,o.handle,false,false,false)
 if ok and type(r)=="boolean" then return r end
 return nil
end
local function marker_error(o,err)
 o.marker_attempts=(o.marker_attempts or 0)+1
 log("MAP MARKER FAILED | "..tostring(err))
 if o.marker_attempts>=3 then o.marker_failed=true;changed() end
end
-- One removal attempt per map pass, up to PIN_TRIES. Never blocks a rental.
local function drop_marker(o)
 if remove_delivery_marker() then o.hide_tries=0;return end
 o.hide_tries=(o.hide_tries or 0)+1
 if o.hide_tries>=PIN_TRIES then
  o.marker_failed=true;changed();log("MAP PIN REMOVAL UNCONFIRMED | "..o.v.id)
 end
end
-- CIA logo and name on the pin, made once per session. Any refusal falls back
-- to PIN_STYLE. The pin has its own icon in the big map's list. No flashing: the
-- phone stopped opening in the only build that had both (RC22, cause not proven),
-- so they come back one at a time.
local logo_style,logo_text,logo_tried=nil,nil,false
local function pin_style()
 if not LOGO_PIN then return PIN_STYLE end
 if not logo_tried then
  logo_tried=true
  local ok,why=pcall(function()
   local image="media/cia_services/agency.png"
   local sprite,sprite_err=UI.map.sprite("cia_services",{image=image,shape="circle",fit="cover",rim=0})
   if not sprite then error("sprite: "..tostring(sprite_err),0) end
   local row,row_err=UI.map.row("cia_services",{label=CONTACT,image=image})
   log("MAP LIST | "..(row and "ready" or "no entry | "..tostring(row_err)))
   -- The safehouse parent is the one seen on both the radar and the big map.
   local style,style_err=UI.map.style("cia_services",{parent=0xFA79D23F,sprite=sprite,size=1.25,category=row or nil})
   if not style then error("style: "..tostring(style_err),0) end
   logo_style=style
   local bridge=vise.gameui
   if type(bridge)=="table" and type(bridge.text_key)=="function" then
    local text_ok,hash=pcall(bridge.text_key,CONTACT)
    if text_ok and type(hash)=="number" and hash~=0 then logo_text=hash end
   end
  end)
  log("MAP LOGO | "..(logo_style and "ready" or "unavailable, objective pin used | "..tostring(why)))
 end
 return logo_style or PIN_STYLE
end
local function dress_pin(id)
 if not LOGO_PIN or not logo_style then return end
 if logo_text and has_native("MAP::_BLIP_SET_TEXT_BY_HASH") then pcall(N,"MAP::_BLIP_SET_TEXT_BY_HASH",id,logo_text) end
end
local function sync_marker(o)
 -- Keep the previous marker during an unconfirmed payment; once paid,
 -- remove it separately. Marker cleanup never gates payment or delivery.
 if not o or not o.paid or not o.site or not o.point then return false end
 local wanted,q
 if o.phase=="active" then
  if o.age<0.5 then return false end
  local q_live=live_position(o);if not q_live then return false end
  local aboard=player_onboard(o,true)
  if aboard~=nil and aboard~=o.onboard then
   o.onboard=aboard;o.marker_failed=retired_marker_failed;o.marker_attempts=0;o.hide_tries=0;changed()
   log("MAP BOARDING | "..o.v.id.." | "..tostring(aboard))
  end
  -- In RC3 the actual game returned "the game made no blip" for entity blips.
  -- Use the proven coordinate API, updating only after meaningful movement.
  wanted="vehicle_coords";q=q_live
 elseif not o.site.near and (o.phase=="assigned" or o.phase=="loading" or o.phase=="pending" or o.phase=="failed") then
  wanted="pickup";q=o.point
 end
 if delivery_marker and marker_owner~=o then
  if not retired_marker_failed then
   local ok,removed=pcall(remove_delivery_marker)
   if not ok or not removed then
    o.old_marker_attempts=(o.old_marker_attempts or 0)+1
    if o.old_marker_attempts>=PIN_TRIES then
     retired_marker_failed=true;o.marker_failed=true;changed()
     log("OLD MAP PIN CLEANUP UNCONFIRMED | new rental continues")
    end
   end
   return true
  end
  return false
 end
 if o.onboard and o.phase=="active" then
  if delivery_marker and not o.marker_failed then drop_marker(o) end
  return false
 end
 if not MAP_ENABLED or not wanted then return false end
 if o.marker_hidden then
  if delivery_marker and not o.marker_failed then drop_marker(o);return true end
  return false
 end
 if o.marker_failed then return false end
 if delivery_marker then
  -- A pickup pin must stand on the place chosen in the zone, not on its centre.
  local moved=marker_kind=="pickup" and marker_pos and dist(o.point,marker_pos)>=3
  if marker_owner==o and marker_site==o.site.id and marker_pos and not moved and dist(q,marker_pos)<20 and math.abs(q.z-marker_pos.z)<5 then
   -- Keep the existing pickup marker when the newly spawned vehicle is still
   -- at that point. No removal/recreation is necessary.
   if marker_kind~=wanted then marker_kind=wanted;changed();log("MAP VEHICLE | "..o.v.id.." | retained coordinate marker") end
   return false
  end
  drop_marker(o)
  return true
 end
 if marker_pause>0 then marker_pause=marker_pause-1;return false end
 -- Do not add a map pin during a mission, a load or just after a teleport.
 if (o.phase=="assigned" or o.phase=="loading") and (o.settle or 0)>0 then return false end
 if not player(false) then return false end
 if not has_native("MAP::BLIP_ADD_FOR_COORDS") or not has_native("MAP::REMOVE_BLIP") or not has_native("MAP::GET_BLIP_COORDS") then
  marker_error(o,"native coordinate marker API unavailable");return false
 end
 local style=pin_style()
 log("MAP NATIVE ADD BEGIN | "..o.v.id.." | "..o.site.id)
 local ok,id=pcall(N,"MAP::BLIP_ADD_FOR_COORDS",style,q.x,q.y,q.z)
 local err=not ok and id or "native marker unavailable"
 if not ok then id=nil end
 if type(id)=="number" and id>0 then
  delivery_marker,marker_kind,marker_site,marker_pos,marker_owner=id,wanted,o.site.id,q,o
  marker_verified=marker_exists(id)==true;marker_remove_attempts=0
  o.marker_attempts=0;dress_pin(id)
  log((wanted=="vehicle_coords" and "MAP VEHICLE" or "MAP PICKUP").." | "..o.v.id.." | "..o.site.id.." | "..id);changed()
 else marker_error(o,err) end
 return true
end
-- The game's own tip, top left. The game queues tips, so they never overlap.
local function notify(body,seconds)
 -- Any other news about this order makes the "ready for pickup" tip outdated.
 if order then order.announce=nil end
 if not ui_ok or not UI.hud or type(UI.hud.show)~="function" then return end
 local text,options=CONTACT..": "..body,{seconds=seconds or 6}
 local ok,id=pcall(UI.hud.show,"tip","",text,options)
 if not ok or not id then ok,id=pcall(UI.hud.show,"toast","",text,options) end
 if not ok or not id then log("ON-SCREEN MESSAGE REFUSED | "..tostring(id)) end
end
-- The game's own interaction prompts, used by the crate and the extraction.
local hub_ok,PromptHub=pcall(require,"prompt_hub")
local hub={off=false}
-- Set below: is our app on the phone, close it (true until that is over), and act after that.
local phone_up,phone_away,without_phone
local lift,crate,update,outfits,wardrobe -- extraction, weapons crate, update notice, outfits and their crate, set below
-- Every game tick, only while a prompt is up: a press may last a single tick.
function hub.frame(dt)
 if lift then lift.frame(dt) end
 if hub.off or not (lift and lift.prompt or crate and crate.prompt or wardrobe and wardrobe.prompt) then return end
 local ok,why=pcall(PromptHub.tick,dt)
 if not ok then hub.off=true;log("PROMPTS OFF, the app buttons remain | "..tostring(why)) end
end
-- Read only, and only from the script tick (snapshot itself calls no native).
function fees.read()
 local ok,bank=pcall(N,"VISE::_GET_BANK_BALANCE",0)
 fees.level,fees.bank=nil,nil
 if not ok or not finite(bank) or bank<0 then return end
 fees.bank=bank;fees.level=1
 for _,from in ipairs(fees.from) do if bank>=from then fees.level=fees.level+1 end end
end
local FOLLOW_PIN=MAP_ENABLED and " Open the map and follow the CIA marker." or " Open the app to locate it."
local wipe={DELAY=600,KEY="cia_wanted_v1",fees={2500,5000,7500,12000,15000,22500,45000,75000},ready_at=0,remaining=0,level=nil,known={},job=nil,message=nil,QUIET=15}
-- One payment at a time: every service confirms its own by the balance.
local function other_payment(me)
 return order~=nil and order.phase=="paying" or me~="wanted" and wipe.job~=nil or me~="extraction" and lift~=nil and lift.paying() or me~="crate" and crate~=nil and crate.paying() or me~="outfit" and wardrobe~=nil and wardrobe.paying()
end
sig["PLAYER::GET_PLAYER_WANTED_LEVEL"]="h->i32"
sig["PLAYER::CLEAR_PLAYER_WANTED_LEVEL"]="h->"
-- What the police remember once the stars are gone: who, which clothes, which vehicle.
sig["LAW::_GET_RECOGNITION_STATE_FOR_PED_IDENTITY"]="h,i32,b,b,b->u32"
sig["LAW::_GET_RECOGNITION_STATE_FOR_PED_APPEARANCE"]="h,i32,b,b,b->u32"
sig["LAW::_GET_RECOGNITION_STATE_FOR_PED_VEHICLE"]="h,i32,b,b,b->u32"
sig["LAW::_GET_JURISDICTION_OF_PED"]="h->u32"
sig["LAW::_CLEAR_CRIME_RECORD_FOR_PED"]="h,b->"
sig["LAW::_ABSOLVE_PED_CRIMES"]="h,i32,h->"
sig["LAW::_ABSOLVE_PED_FROM_WITNESSES"]="h,i32,b->"
sig["LAW::_ABSOLVE_PED_RECOGNITION"]="h,u32,h->"
sig["PLAYER::GET_PLAYERS_LAST_VEHICLE"]="->h"
sig["PLAYER::SET_POLICE_IGNORE_PLAYER"]="h,b->"
local function snapshot(message,state)
 local r={release=RELEASE,revision=revision,state=state or "ok",creationMode=last_mode,message=message or storage_reason or (order and order.message) or last_message,cooldown=cooldown(),locked=storage_locked or not storage_read,sites=16,mapMode=MAP_ENABLED and "standard" or "off"}
 if fees.level then
  r.feeLevel=fees.level;r.feeLevels=#fees.from+1;r.prices={}
  for id,v in pairs(MODELS) do r.prices[id]=price(v) end
 end
 r.canOrder=not r.locked and (not order or can_order[order.phase]==true)
 r.staleMarker=delivery_marker~=nil and (not order or (order.paid and marker_owner~=order))
 if order then
  local o=order;r.order={token=o.token,id=o.v.id,name=o.v.name,phase=o.phase,price=o.amount,paid=o.paid==true,site=o.site and o.site.name or nil,siteId=o.site and o.site.id or "",near=o.site~=nil and o.site.near==true,marker=delivery_marker~=nil and marker_owner==o and marker_site==(o.site and o.site.id),markerFailed=o.marker_failed==true,oldMarker=delivery_marker~=nil and marker_owner~=o,markerHidden=o.marker_hidden==true,canChangePickup=not (o.site and o.site.near) and (o.phase=="assigned" or o.phase=="failed") and not o.handle and not o.req,onboard=o.onboard==true,trackersClear=o.trackers_clean,armor=o.armor_state,weak=o.v.weak==true,siren=o.siren_state,operationError=o.operation_error,canOrder=can_order[o.phase]==true,canEnd=o.paid==true and can_order[o.phase]==true}
 end
 r.wanted={stars=wipe.level,known=wipe.known,fee=wipe.fee(),cooldown=wipe.left(),busy=wipe.job~=nil,message=wipe.message,failed=wipe.failed}
 if crate then r.crate=crate.state() end
 if wardrobe then r.outfits=wardrobe.state() end
 if outfits then r.clothes=outfits.state() end
 if lift then r.extraction=lift.state() end
 if update then r.update=update.state() end
 r.bank=fees.bank or (order and order.after_bank)
 return r
end
local function reserve_retired_site(o)
 if o and o.site and o.handle and not o.site.near then
  retired_sites[o.site.id]=true
  log("PICKUP RESERVED BY PREVIOUS VEHICLE | "..o.site.id)
 end
end
local function cleanup(o)
 if o.req then pcall(N,"VISE::_CREATE_RELEASE",o.req);o.req=nil end
 if o.requested then pcall(N,"STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED",o.v.hash);o.requested=false end
end
local function fail(message,uncertain)
 if not order then return end
 cleanup(order);order.phase=uncertain and "uncertain" or "failed";order.message=message
 if uncertain then storage_locked=true end
 persist(order)
 log("FAILED | "..message);notify(message)
end
local function balances()
 local stack=N("VISE::_ADD_CASH",BANK,0)
 local bank=N("VISE::_GET_BANK_BALANCE",0)
 if not finite(stack) or not finite(bank) or stack<0 or bank<0 then return nil end
 return {spendable=stack,bank=bank}
end

-- Clearing the wanted level: only when the player asks for it, never as part of a
-- rental. The stars go first and the fee is taken once the game reads zero stars,
-- so a refusal by the game never costs anything.
function wipe.left()
 local n=wall()
 if n and wipe.ready_at>0 then return math.max(0,math.min(wipe.DELAY,math.ceil(wipe.ready_at-n))) end
 return math.ceil(wipe.remaining)
end
function wipe.restore()
 if wipe.loaded then return end
 local ok,r=get(wipe.KEY);if not ok then return end
 wipe.loaded=true
 if type(r)~="table" then return end
 if finite(r.ready_at) then wipe.ready_at=r.ready_at end
 -- Without a clock, start the whole wait again.
 if not wall() and wipe.ready_at>0 then wipe.remaining=wipe.DELAY end
end
function wipe.stars(ped)
 local ok,n=pcall(N,"PLAYER::GET_PLAYER_WANTED_LEVEL",ped)
 if ok and finite(n) and n>=0 and n<=6 then return n end
end
function wipe.fee() return fees.capped(wipe.fees) end
-- Read only. 3 means known, 1 means not. 0 stands for the police force in charge here.
function wipe.recognised(ped)
 if not wipe.readers then
  wipe.readers={}
  for _,what in ipairs({{"LAW::_GET_RECOGNITION_STATE_FOR_PED_IDENTITY","face"},{"LAW::_GET_RECOGNITION_STATE_FOR_PED_APPEARANCE","outfit"},{"LAW::_GET_RECOGNITION_STATE_FOR_PED_VEHICLE","vehicle"}}) do
   if has_native(what[1]) then wipe.readers[#wipe.readers+1]=what end
  end
  log("WANTED | police memory readable="..#wipe.readers.." of 3")
 end
 local list={}
 for _,reader in ipairs(wipe.readers) do
  local ok,n=pcall(N,reader[1],ped,0,false,false,false)
  if ok and n==3 then list[#list+1]=reader[2] end
 end
 return list
end
-- The same four steps, in the same order, as "Wipe All Heat & ID" in the VISE menu.
-- 0 is its "any" value; the force in charge here is named as well.
function wipe.forget(ped)
 local nobody=string.rep("\0",16)
 local function step(name,...)
  if not has_native(name) then log("WANTED FORGET | "..name.." unavailable");return end
  local ok,why=pcall(N,name,...);if not ok then log("WANTED FORGET | "..name.." | "..tostring(why)) end
 end
 local forces={0}
 if has_native("LAW::_GET_JURISDICTION_OF_PED") then
  local ok,n=pcall(N,"LAW::_GET_JURISDICTION_OF_PED",ped);if ok and finite(n) and n>0 then forces[2]=n end
 end
 step("LAW::_CLEAR_CRIME_RECORD_FOR_PED",ped,true)
 for _,force in ipairs(forces) do
  local signed=force>=0x80000000 and force-0x100000000 or force
  step("LAW::_ABSOLVE_PED_CRIMES",ped,signed,nobody)
  step("LAW::_ABSOLVE_PED_FROM_WITNESSES",ped,signed,true)
  step("LAW::_ABSOLVE_PED_RECOGNITION",ped,force,nobody)
 end
 if has_native("PLAYER::GET_PLAYERS_LAST_VEHICLE") then
  local ok,car=pcall(N,"PLAYER::GET_PLAYERS_LAST_VEHICLE")
  if ok and valid(car) and N("ENTITY::DOES_ENTITY_EXIST",car)==true then
   step("VEHICLE::SET_VEHICLE_IS_WANTED",car,false);step("VEHICLE::SET_VEHICLE_IS_STOLEN",car,false)
  end
 end
 log("WANTED FORGET | force="..tostring(forces[2]).." | still known="..table.concat(wipe.recognised(ped),","))
end
-- Officers standing right there would recognise the player again at once: they look
-- away for a few seconds. Always given back, also when the mod is unloaded.
function wipe.hush(ped)
 if not has_native("PLAYER::SET_POLICE_IGNORE_PLAYER") then return end
 if wipe.quiet and wipe.quiet.ped~=ped then wipe.unhush() end
 local ok=pcall(N,"PLAYER::SET_POLICE_IGNORE_PLAYER",ped,true)
 if ok then wipe.quiet={ped=ped,left=wipe.QUIET} end
end
function wipe.unhush()
 local q=wipe.quiet;if not q then return end
 local ok,why=pcall(N,"PLAYER::SET_POLICE_IGNORE_PLAYER",q.ped,false)
 q.tries=(q.tries or 0)+1
 if ok or q.tries>=20 then wipe.quiet=nil end
 log("WANTED | police look again | "..(ok and "ok" or tostring(why)))
end
-- Read only. Keeps the number of stars in the app up to date.
function wipe.read()
 local n,known=nil,{}
 if wipe.usable() then
  local p=player(false);if p then n=wipe.stars(p.ped);known=wipe.recognised(p.ped) end
 end
 local text=table.concat(known,",")
 if n~=wipe.level or text~=table.concat(wipe.known,",") then
  if text~=table.concat(wipe.known,",") then log("WANTED | police know="..text.." | stars="..tostring(n)) end
  wipe.level=n;wipe.known=known;changed()
 end
end
function wipe.usable() return has_native("PLAYER::CLEAR_PLAYER_WANTED_LEVEL") and has_native("PLAYER::GET_PLAYER_WANTED_LEVEL") end
function wipe.finish(text,failed)
 wipe.job=nil;wipe.message=text;wipe.failed=failed==true
 log("WANTED | "..text)
 -- This is no news about the rental: its "ready for pickup" tip must still come.
 local announce=order and order.announce
 notify(text);if order then order.announce=announce end
 changed()
end
function wipe.request(confirmation,quoted)
 local function no(text) return snapshot(text.." No charge.","error") end
 if not storage_read or storage_locked then return no(storage_reason or "Journal unavailable.") end
 if wipe.job or other_payment("wanted") then return snapshot("Another payment is in progress. No charge.","busy") end
 if not wipe.usable() then return no("Not available on this VISE version.") end
 local t=wipe.left()
 if t>0 then return snapshot(string.format("Available again in %d:%02d. No charge.",math.floor(t/60),t%60),"busy") end
 local fee=wipe.fee()
 if confirmation~="CONFIRM_WANTED" or not fee then return no("Balance unavailable.") end
 if tonumber(quoted)~=fee then return no("Your balance changed, so the fee was updated. Check it and confirm again.") end
 local p,why=player(false);if not p then return no((why or "Player unavailable")..".") end
 local stars=wipe.stars(p.ped)
 if not stars then return no("Wanted level unavailable.") end
 if stars==0 and #wipe.recognised(p.ped)==0 then return no("You are not wanted.") end
 local b=balances()
 if not b or b.bank<fee or b.spendable<fee then return no("Insufficient funds or account unavailable.") end
 wipe.job={stage="clear",age=0,tries=0,next=0,fee=fee,stars=stars,ped=p.ped};wipe.message=nil;wipe.failed=false
 changed();log("WANTED | requested | stars="..stars.." | fee="..fee)
 return snapshot()
end
function wipe.pay(j)
 local b=balances()
 if not b or b.bank<j.fee or b.spendable<j.fee then wipe.finish("Wanted level cleared. The fee could not be taken.");return end
 -- The wait starts before the debit, so an error there cannot give a second use.
 local n=wall();wipe.ready_at=n and n+wipe.DELAY or 0;wipe.remaining=wipe.DELAY
 if type(vise.storage)=="table" and type(vise.storage.set)=="function" then
  local ok,saved=pcall(vise.storage.set,wipe.KEY,{ready_at=n and wipe.ready_at or 1})
  if not ok or saved==false then log("WANTED | wait not saved") end
 end
 j.bank=b.bank
 local ok,paid=pcall(N,"VISE::_BANK_DEBIT",j.fee)
 log("WANTED DEBIT | requested="..j.fee.." | result="..tostring(paid))
 if ok and (paid==0 or paid==-1) then wipe.finish("Wanted level cleared. The fee was declined, nothing was taken.");return end
 j.stage="paid";j.age=0
end
-- Never debits twice: "pay" runs once per request.
function wipe.step(dt)
 wipe.remaining=math.max(0,wipe.remaining-dt)
 if wipe.quiet then wipe.quiet.left=wipe.quiet.left-dt;if wipe.quiet.left<=0 then wipe.unhush() end end
 local j=wipe.job;if not j then return end
 j.age=j.age+dt
 if j.stage=="paid" then
  local b=balances()
  if b and b.bank==j.bank-j.fee then wipe.finish((wipe.readers and #wipe.readers>0 and "Wanted level cleared, the police forgot you. Fee: " or "Wanted level cleared. Fee: ")..j.fee..".")
  elseif j.age>=5 then wipe.finish("Wanted level cleared. Check your balance: the fee could not be confirmed.") end
  return
 end
 local p,why=player(false)
 if not p or p.ped~=j.ped then wipe.finish((why or "Player changed")..". Request cancelled. No charge.",true);return end
 local stars=wipe.stars(p.ped)
 local known=wipe.recognised(p.ped)
 if j.tries>0 and stars==0 and #known==0 and j.age>=j.next-0.25 then wipe.level=0;wipe.known=known;wipe.pay(j);return end
 if j.age<j.next then return end
 if j.tries>=3 then
  wipe.unhush()
  wipe.finish(stars==0 and "Stars cleared, but the police still know your "..table.concat(known,", ")..". No charge." or "The wanted level could not be cleared. No charge.",true);return
 end
 j.tries=j.tries+1;j.next=j.age+1
 wipe.hush(p.ped)
 N("PLAYER::CLEAR_PLAYER_WANTED_LEVEL",p.ped);wipe.forget(p.ped)
 log("WANTED | clear "..j.tries.." | stars before="..tostring(stars))
end

local function assign(selected)
 local o=order;if not o or not o.paid or storage_locked or (o.phase~="paid" and o.phase~="failed") then return end
 local ready,why=readiness();if not ready then
  if o.message~=why then o.message=why;changed();log("WAITING | "..why) end
  return
 end
 local p,reason=player(false);if not p then local msg=reason or "Player unavailable";if o.message~=msg then o.message=msg;changed() end;return end
 o.site=selected or ((o.site and o.site.interior==0 and not retired_sites[o.site.id]) and o.site or choose(p,o.v));if not o.site then o.message="No compatible pickup point";changed();return end
 if o.site.near then o.site=near.site(p) end
 o.near=nil;o.phase="assigned";o.age=0;o.delivery_wait=0.25;o.attempts=0;o.quiet=nil;o.zone_from=nil;o.zone_time=nil;o.refusals=nil
 o.point={x=o.site.x,y=o.site.y,z=o.site.z,heading=o.site.heading}
 o.probe=nil;o.scan_pause=0;o.block_reason=nil;o.marker_failed=false;o.marker_attempts=0;o.hide_tries=0
 o.settle=0;o.last_pos={x=p.x,y=p.y};o.pos_age=0;o.queue_busy=0
 o.message=o.site.near and near.SEARCH or "Pickup reserved. Collect your vehicle at any time."
 if not persist(o) then return end
 log(string.format("ASSIGNMENT | %s | %s | %s | %.0f m | %.3f %.3f %.3f | H=%.6f",o.v.id,o.site.id,o.site.category,dist(p,o.site),o.point.x,o.point.y,o.point.z,o.point.heading))
end
-- Move the already-paid reservation only before any native creation is in flight.
-- Do not charge again, reset the cooldown, or delete nearby civilian vehicles.
local refresh_retired_sites
local function change_pickup(o,site_id)
 if not o or not o.paid or not o.site or o.handle or o.req or storage_locked or (o.phase~="assigned" and o.phase~="failed") then
  return snapshot("Pickup cannot be changed during delivery.","error")
 end
 if site_id~=o.site.id and site_id~=o.site.name then return snapshot("Pickup changed. Check rental status.","busy") end
 if o.site.near then return snapshot("This vehicle is delivered next to you.","error") end
 local p,reason=player(false);if not p then return snapshot(reason or "Position unavailable.","error") end
 refresh_retired_sites(p)
 o.skipped_sites=o.skipped_sites or {}
 local excluded={};for id in pairs(o.skipped_sites) do excluded[id]=true end;excluded[o.site.id]=true
 local next_site,d=choose(p,o.v,excluded)
 if not next_site then excluded={[o.site.id]=true};next_site,d=choose(p,o.v,excluded) end
 if not next_site then return snapshot("No alternative compatible pickup.","error") end
 -- Separate marker removal and reassignment across script ticks. Never touch the player waypoint.
 -- No retry from the phone is needed even for deferred native removal.
 cleanup(o)
 o.change_pickup={site=next_site,distance=d,excluded=excluded,old_site=o.site.id,old_phase=o.phase,stage="marker",attempt_at=0}
 o.phase="relocating";o.age=0;o.message="Changing pickup. No additional charge."
 if not persist(o) then return snapshot("Pickup change unconfirmed.","error") end
 return snapshot()
end
local function advance_pickup_change(o)
 local c=o.change_pickup
 if not c then fail("Pickup change unavailable. Retry delivery.",false);return end
 if c.stage=="marker" then
  if delivery_marker and marker_owner==o then
   if c.auto and o.age>=3 then
    -- The pin is replaced later by the map pass. It never holds a delivery.
    c.stage="assign";return
   end
   if o.age>=10 then
    o.phase=c.old_phase;o.change_pickup=nil;o.message="Previous map pin could not be removed. No additional charge."
    persist(o);return
   end
   if o.age>=c.attempt_at then c.attempt_at=o.age+0.5;remove_delivery_marker() end
   return
  end
  c.stage="assign";return
 end
 o.skipped_sites=c.excluded;o.phase="paid";o.marker_hidden=false
 o.site=c.site;o.point={x=c.site.x,y=c.site.y,z=c.site.z,heading=c.site.heading};o.change_pickup=nil
 assign(c.site)
 if storage_locked or o.phase~="assigned" then return end
 o.message=string.format("Pickup changed to %s (%.1f km). No additional charge. Set a new destination manually on the map.",c.site.name,c.distance/1000)
 notify(string.format("New pickup: %s, %.1f km. No extra charge.",c.site.name,c.distance/1000)..FOLLOW_PIN,8)
 changed();log("PICKUP CHANGED | "..o.v.id.." | "..c.old_site.." -> "..c.site.id.." | no debit | player GPS untouched")
end
local function begin_payment(v,site)
 local p,why=player(false)
 if not p then return snapshot((why or "Player unavailable")..". No charge.","error") end
 local amount=price(v)
 local before=balances()
 if not before or before.bank<amount or before.spendable<amount then return snapshot("Insufficient funds or account unavailable. No charge.","error") end
 local previous=order
 rental_sequence=rental_sequence+1
 order={token=rental_sequence,v=v,amount=amount,site=site,phase="paying",paid=false,ped=p.ped,age=0,before_bank=before.bank,before_spendable=before.spendable,message="Confirming rental payment.",previous=previous}
 if not persist(order) then order=previous;return snapshot(storage_reason,"error") end
 log("DEBIT BEGIN | "..v.id.." | "..amount)
 local ok,paid=pcall(N,"VISE::_BANK_DEBIT",amount)
 log("DEBIT | "..v.id.." | requested="..amount.." | result="..tostring(paid))
 -- Some VISE builds return 1 for success rather than the debited amount.
 -- Never consider payment complete until both balances show the exact amount.
 if not ok or (paid~=amount and paid~=1 and paid~=0 and paid~=-1) then fail("Payment uncertain. Do not retry.",true)
 elseif paid==0 or paid==-1 then
  order.phase="rejected"
  local declined=order
  if persist(declined) then
   order=previous
   if previous then persist(previous) end
  end
  return snapshot("Payment declined. Previous rental unchanged.","error")
 else order.debit_accepted=true end
 return snapshot()
end
local rent
local function verify_payment(dt)
 local o=order;if not o or o.phase~="paying" or not o.debit_accepted then return end
 o.age=o.age+dt;local b=balances();local p=player(false)
 if p and p.ped~=o.ped then fail("Player changed during payment.",true);return end
 if b and p and b.bank==o.before_bank-o.amount and b.spendable==o.before_spendable-o.amount then
  o.paid=true;o.after_bank=b.bank;o.phase="paid";o.age=0;o.message="Rental paid. Selecting pickup point.";o.announce=5;start_cooldown()
  local previous=o.previous
  if previous then
   reserve_retired_site(previous)
   cleanup(previous)
   o.previous=nil
   retired_marker_failed=false
   log("PREVIOUS RENTAL RELEASED | "..previous.v.id.." | "..previous.phase.." | vehicle left in world; no refund")
  end
  if not persist(o) then return end
  log("PAYMENT CONFIRMED | "..o.v.id.." | "..o.before_bank.." -> "..o.after_bank)
 elseif o.age>=5 then fail("Payment not confirmed by balances. Do not pay again.",true) end
end
-- Sol a la position relevee, uniquement dans le secteur deja charge par le joueur.
-- Aucun REQUEST_COLLISION_AT_COORD, aucun point interieur en RC3.
local gz,normal=buffer.create(4),buffer.create(16)
local function ground_ok(o)
 local s=o.site
 if not o.quiet then log("TRACE | GROUND BEGIN | "..s.id) end
 local result=N("MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD",s.x,s.y,s.survey_z+2,gz,normal)
 if not o.quiet then log("TRACE | GROUND END | "..tostring(result)) end
 if result~=true then return false,"Ground not loaded" end
 local h,nz=buffer.readf32(gz,0),buffer.readf32(normal,8)
 if not finite(h) or not finite(nz) or nz<0.92 or math.abs(h-s.ground)>0.75 then return false,"Ground height or slope differs from survey" end
 return true
end
local function interior_ok(o)
 local s=o.site
 if not o.quiet then log("TRACE | INTERIOR BEGIN | "..s.id) end
 local interior=N("INTERIOR::GET_INTERIOR_AT_COORDS",s.x,s.y,s.survey_z)
 if not o.quiet then log("TRACE | INTERIOR END | "..tostring(interior)) end
 if not finite(interior) or interior~=0 then return false,"Indoor or unloaded pickup point" end
 return true
end
refresh_retired_sites=function(p)
 -- No scanning/polling of old vehicles. Verify only previously used sites
 -- in the player's immediate streamed area. A clean site can be reused.
 for _,q in ipairs(sites) do
  if retired_sites[q.id] and dist(p,q)<=180 and math.abs(p.z-q.z)<=12 then
   local ok,clear=pcall(function()
    local probe={site=q}
    return ground_ok(probe) and interior_ok(probe) and clear_area(q,26)
   end)
   if ok and clear then
    retired_sites[q.id]=nil
    log("PREVIOUS PICKUP AVAILABLE AGAIN | "..q.id)
   elseif not ok then
    if scan_set then pcall(N,"ITEMSETS::DESTROY_ITEMSET",scan_set);scan_set=nil end
    log("PREVIOUS PICKUP CHECK UNCONFIRMED | "..q.id)
   end
  end
 end
end
-- Delivery zone: when the surveyed centre is taken, look for a free place around
-- it, on the same level. Every place must pass all the checks of the centre, plus
-- probes for walls, trees, posts and furniture, which the vehicle count cannot see.
local zone={off=false,LINES=16}
zone.shape={
 -- rings (m from the centre), half length and half width of the space checked,
 -- distance between two probe lines, their heights, height looked at from above,
 -- and the height difference accepted under the vehicle.
 ground={rings={9,14,20},long=5,wide=3,gap=0.5,heights={0.7,2},above=6,flat=0.35},
 heli={rings={19,28},long=10,wide=9,gap=1,heights={0.8,2,3.5},above=12,flat=0.5},
 jet={rings={27,40},long=14,wide=12,gap=1,heights={0.8,2,3.5},above=12,flat=0.5},
}
zone.shape.plane=zone.shape.heli
zone.turns={0,4,2,6,1,7,3,5} -- eighths of a turn: ahead, behind, sides, diagonals
function zone.probes()
 return not zone.off and has_native("SHAPETEST::START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE") and has_native("SHAPETEST::GET_SHAPE_TEST_RESULT")
end
function zone.usable(s) return s.places~=nil or zone.probes() end
-- Returns hit, height of the hit, entity. nil when the game gave no answer.
function zone.probe(ped,x1,y1,z1,x2,y2,z2)
 if not zone.hit then zone.hit=buffer.create(4);zone.at=buffer.create(16);zone.normal=buffer.create(16);zone.entity=buffer.create(16) end
 buffer.writei32(zone.hit,0,0)
 -- Same arguments as VISE's own menu: everything solid, the player excepted.
 local id=N("SHAPETEST::START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE",x1,y1,z1,x2,y2,z2,-1,ped,4)
 if not finite(id) or id==0 then return nil end
 if N("SHAPETEST::GET_SHAPE_TEST_RESULT",id,zone.hit,zone.at,zone.normal,zone.entity,false)~=2 then return nil end
 if buffer.readi32(zone.hit,0)==0 then return false end
 return true,buffer.readf32(zone.at,8),buffer.readstring(zone.entity,0,16)
end
-- Called for both ends of every probe line: the direction is worked out once per heading.
function zone.spot(q,ahead,side)
 if q.turned~=q.heading then q.turned=q.heading;q.cos=math.cos(q.heading);q.sin=math.sin(q.heading) end
 local c,s=q.cos,q.sin
 return q.x-s*ahead+c*side,q.y+c*ahead+s*side
end
-- A zone can also be drawn in game: its corners, in the order they were walked.
-- If that outline crosses itself, the smallest shape around all corners is used.
function zone.outline(corners)
 local function side(a,b,c) return (b.x-a.x)*(c.y-a.y)-(b.y-a.y)*(c.x-a.x) end
 local n,crossed=#corners,false
 for i=1,n do for j=i+2,n do
  if not (i==1 and j==n) then
   local a,b,c,d=corners[i],corners[i%n+1],corners[j],corners[j%n+1]
   if side(a,b,c)*side(a,b,d)<0 and side(c,d,a)*side(c,d,b)<0 then crossed=true end
  end
 end end
 if not crossed then return corners end
 local sorted=table.move(corners,1,n,1,{})
 table.sort(sorted,function(a,b) if a.x~=b.x then return a.x<b.x end;return a.y<b.y end)
 local hull={}
 for pass=1,2 do
  local base=#hull
  for k=1,n do
   local q=sorted[pass==1 and k or n+1-k]
   while #hull>=base+2 and side(hull[#hull-1],hull[#hull],q)<=0 do hull[#hull]=nil end
   hull[#hull+1]=q
  end
  hull[#hull]=nil
 end
 return hull
end
function zone.area(poly)
 local sum=0
 for i=1,#poly do local a,b=poly[i],poly[i%#poly+1];sum=sum+a.x*b.y-b.x*a.y end
 return math.abs(sum)/2
end
function zone.inside(poly,x,y)
 local yes=false
 for i=1,#poly do
  local a,b=poly[i],poly[i%#poly+1]
  if (a.y>y)~=(b.y>y) and x<(b.x-a.x)*(y-a.y)/(b.y-a.y)+a.x then yes=not yes end
 end
 return yes
end
-- The whole space of the vehicle must be inside, not only its centre: the centre
-- is, and no side of the zone enters that space. VISE stops a script that works
-- too long in one tick, so this stays short.
function zone.fits(poly,q,shape)
 if not zone.inside(poly,q.x,q.y) then return false end
 local c,s=math.cos(q.heading),math.sin(q.heading)
 local w,l=shape.wide-0.01,shape.long-0.01
 for i=1,#poly do
  local a,b=poly[i],poly[i%#poly+1]
  local ax,ay,bx,by=a.x-q.x,a.y-q.y,b.x-q.x,b.y-q.y
  local u1,v1,u2,v2=c*ax+s*ay,c*ay-s*ax,c*bx+s*by,c*by-s*bx
  if not (u1>w and u2>w or u1<-w and u2<-w or v1>l and v2>l or v1<-l and v2<-l) then
   -- Part of the side between the two long edges, then between the two ends.
   local from,to,du,dv=0,1,u2-u1,v2-v1
   if du~=0 then local m,n=(-w-u1)/du,(w-u1)/du;from,to=math.max(from,math.min(m,n)),math.min(to,math.max(m,n)) end
   if dv~=0 then local m,n=(-l-v1)/dv,(l-v1)/dv;from,to=math.max(from,math.min(m,n)),math.min(to,math.max(m,n)) end
   if from<=to then return false end
  end
 end
 return true
end
-- Places inside a drawn zone, nearest to the surveyed point first. The vehicle
-- points like that point, or along the longest side when it does not fit so.
function zone.grid(corners,shape,site)
 if #corners<3 then return {},0 end
 local poly=zone.outline(corners);local area=zone.area(poly)
 local x1,x2,y1,y2,cx,cy,long,along=math.huge,-math.huge,math.huge,-math.huge,0,0,0,0
 for i=1,#poly do
  local a,b=poly[i],poly[i%#poly+1];local d=dist(a,b)
  x1,x2,y1,y2=math.min(x1,a.x),math.max(x2,a.x),math.min(y1,a.y),math.max(y2,a.y)
  cx,cy=cx+a.x/#poly,cy+a.y/#poly
  if d>long then long=d;along=math.atan2(a.x-b.x,b.y-a.y) end
 end
 local list={}
 local function try(x,y)
  for _,heading in ipairs({site.heading,along}) do
   local q={x=x,y=y,heading=heading}
   if zone.fits(poly,q,shape) then list[#list+1]=q;return end
  end
 end
 try(cx,cy)
 local step=math.max(2,math.sqrt((x2-x1)*(y2-y1))/10)
 for i=0,math.floor((x2-x1)/step) do for j=0,math.floor((y2-y1)/step) do try(x1+(i+0.5)*step,y1+(j+0.5)*step) end end
 for _,q in ipairs(list) do q.far=dist(q,site) end
 table.sort(list,function(a,b) return a.far<b.far end)
 return list,area
end
-- The surface seen from above must be the ground itself at nine points. That also
-- proves that the probes work here and that the area is loaded.
function zone.open_ground(q,shape,p,site)
 for i=-1,1 do for j=-1,1 do
  local x,y=zone.spot(q,i*shape.long,j*shape.wide)
  local hit,top=zone.probe(p.ped,x,y,q.ground+shape.above,x,y,q.ground-1.5)
  if not hit then return false,"no probe answer" end
  if not finite(top) or math.abs(top-q.ground)>shape.flat then return false,"covered or uneven" end
 end end
 -- Nothing but a vehicle may stand between the place and the surveyed centre.
 -- A drawn zone needs no such test: a person chose what belongs to it.
 if not site then return true end
 local hit,_,entity=zone.probe(p.ped,q.x,q.y,q.ground+1.2,site.x,site.y,site.ground+1.2)
 if hit==nil then return false,"no probe answer" end
 if hit and not (valid(entity) and N("ENTITY::DOES_ENTITY_EXIST",entity)==true and N("ENTITY::IS_ENTITY_A_VEHICLE",entity)==true) then return false,"behind an obstacle" end
 return true
end
-- Probe line number n of the space the vehicle will fill, or nil after the last.
function zone.line(q,shape,n)
 local along,across=2*shape.wide/shape.gap+1,2*shape.long/shape.gap+1
 local level=math.floor((n-1)/(along+across))+1
 local h=shape.heights[level];if not h then return nil end
 local k=(n-1)%(along+across)
 local x1,y1,x2,y2
 if k<along then
  local side=k*shape.gap-shape.wide
  x1,y1=zone.spot(q,-shape.long,side);x2,y2=zone.spot(q,shape.long,side)
 else
  local ahead=(k-along)*shape.gap-shape.long
  x1,y1=zone.spot(q,ahead,-shape.wide);x2,y2=zone.spot(q,ahead,shape.wide)
 end
 return x1,y1,x2,y2,q.ground+h
end
-- Which vehicles fit in the drawn zones. One zone and one kind per call.
function zone.measure()
 for _,s in ipairs(sites) do
  if s.corners then
   s.room=s.room or {}
   for kind,shape in pairs(zone.shape) do
    if s.room[kind]==nil then
     s.grid=s.grid or {};s.grid[kind]=zone.grid(s.corners,shape,s);s.room[kind]=#s.grid[kind]>0
     log("DRAWN ZONE | "..s.id.." | "..kind.." | "..#s.grid[kind].." positions")
     return
    end
   end
  end
 end
 zone.measured=true
end
-- Every place to try at a point, best first: the single places surveyed in game,
-- then the drawn zone, or the surroundings of the centre when none was drawn.
function zone.candidates(s,kind)
 local list,shape={},zone.shape[kind]
 if kind=="ground" or kind=="heli" then
  for _,q in ipairs(s.places or {}) do
   -- A person chose it clear of walls, so only what can change is checked.
   list[#list+1]={x=q.x,y=q.y,heading=q.heading,sure=true,top=q.survey_z+2,low=q.ground-0.75,high=q.ground+0.75,surveyed=true}
  end
  for _,q in ipairs(s.points or {}) do
   -- Surveyed without a direction: like the centre, or across, all checks made.
   for _,turn in ipairs({0,math.pi/2}) do
    list[#list+1]={x=q.x,y=q.y,heading=s.heading+turn,top=q.ground+2.5,low=q.ground-0.75,high=q.ground+0.75,surveyed=true}
   end
  end
 end
 if s.corners then
  for _,q in ipairs(s.grid and s.grid[kind] or {}) do
   list[#list+1]={x=q.x,y=q.y,heading=q.heading,top=s.corner_high+3,low=s.corner_low-0.75,high=s.corner_high+0.75,surveyed=true}
  end
 elseif centre_takes(s,{kind=kind}) then
  for _,ring in ipairs(shape.rings) do for _,turn in ipairs(zone.turns) do
   local a=turn*math.pi/4
   local x,y=zone.spot(s,math.cos(a)*ring,math.sin(a)*ring)
   list[#list+1]={x=x,y=y,heading=s.heading,top=s.survey_z+2,low=s.ground-0.75,high=s.ground+0.75}
  end end
 end
 return list
end
-- The game gives an interior number to some open places too: only a roof makes one of
-- those a real interior. Without an answer from the probe, the number decides.
local function indoors(ped,x,y,z)
 local id=N("INTERIOR::GET_INTERIOR_AT_COORDS",x,y,z)
 if finite(id) and id<=0 then return false end
 return not zone.probes() or zone.probe(ped,x,y,z,x,y,z+60)~=false,id
end
-- Without this, a flat roof looks like any other free place. The ground is followed
-- from the player: a sudden climb that never comes down again means a roof.
function zone.on_roof(p,q,top)
 zone.step_z=zone.step_z or buffer.create(4);zone.step_n=zone.step_n or buffer.create(16)
 local d=dist(p,q);local n=math.ceil(d/4);local last,climb=nil,0
 for i=0,n do
  local x,y=p.x+(q.x-p.x)*i/n,p.y+(q.y-p.y)*i/n
  if N("MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD",x,y,top,zone.step_z,zone.step_n)==true then
   local z=buffer.readf32(zone.step_z,0)
   if last and math.abs(z-last)>2 then climb=climb+z-last end
   last=z
  end
 end
 return climb>2
end
-- One short step at a time. Returns "busy", "full", or "found" and the place.
-- o.shape and o.radius, when given, replace the space kept free for that kind.
-- True ground or something built? Seen from the sky, a flat roof is as good as a field.
-- Two signs give it away: something solid lies well below the surface (the floors under a
-- roof, the street under a bridge), or the surface drops at once on several sides.
-- Returns what is wrong, or nil. An unanswered check counts as wrong.
zone.CROSS={{0,0},{6,0},{-6,0},{0,6},{0,-6}}
function zone.built(p,q)
 for _,c in ipairs(zone.CROSS) do
  local x,y,z=q.x+c[1],q.y+c[2],q.ground-0.6
  -- What is met within 2 m is the slab itself or the ground under a pavement.
  for _=1,4 do
   local hit,below=zone.probe(p.ped,x,y,z,x,y,q.ground-25)
   if hit==nil then return "no probe answer" end
   if not hit then break end
   if not finite(below) or q.ground-below>=2 then return "roof or bridge" end
   z=math.min(z,below)-0.3
  end
  if N("MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD",x,y,q.ground-1.5,gz,normal)==true then
   local z=buffer.readf32(gz,0);if finite(z) and q.ground-z>=2 and q.ground-z<=25 then return "ground further down" end
  end
 end
 local sides=0
 for turn=0,7 do
  local a=turn*math.pi/4;local last=q.ground
  for far=8,36,4 do
   local x,y=q.x+math.cos(a)*far,q.y+math.sin(a)*far
   local hit,top=zone.probe(p.ped,x,y,q.ground+25,x,y,q.ground-25)
   if hit==nil then return "no probe answer" end
   if not hit or not finite(top) or last-top>2 and top<q.ground-2 then sides=sides+1;break end
   last=math.min(top,q.ground+2)
  end
 end
 if sides>=3 then return "edges all around" end
end
function zone.step(o,p)
 local z,s,shape=o.zone,o.site,o.shape or zone.shape[o.v.kind]
 local around=o.radius or radius(o.v)
 local function refuse(why) z.why[why]=(z.why[why] or 0)+1;z.place=nil;return "busy" end
 local q=z.place
 if not q then
  if not z.list then z.list=zone.candidates(s,o.v.kind) end
  z.i=z.i+1
  local c=z.list[z.i];if not c then return "full" end
  around=c.around or around
  if not c.sure and not zone.probes() then return refuse("no obstacle check") end
  local d=dist(p,c)
  if d>175 then z.far=z.far or c.surveyed;return refuse("too far from the player") end
  if d<around+3 then return refuse("too near the player") end
  if N("MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD",c.x,c.y,c.top,gz,normal)~=true then return refuse("ground not loaded") end
  local h,nz=buffer.readf32(gz,0),buffer.readf32(normal,8)
  if not finite(h) or not finite(nz) or nz<0.92 or h<c.low or h>c.high then return refuse("other level or slope") end
  if indoors(p.ped,c.x,c.y,h+1) then return refuse("indoors") end
  local q={x=c.x,y=c.y,z=h+0.5,ground=h,heading=c.heading,shape=c.shape}
  if not clear_area(q,around) then return refuse("occupied") end
  z.ring=math.floor(dist(s,c)+0.5)
  if c.sure then return "found",{x=q.x,y=q.y,z=q.z,heading=q.heading} end
  z.place=q;z.stage="ground";z.surveyed=c.surveyed
  return "busy"
 end
 shape=q.shape or shape
 if z.stage=="ground" then
  local good,why=zone.open_ground(q,shape,p,not z.surveyed and s or nil)
  if not good then return refuse(why) end
  z.stage="lines";z.n=0;return "busy"
 end
 for _=1,zone.LINES do
  z.n=z.n+1
  local x1,y1,x2,y2,h=zone.line(q,shape,z.n)
  if not x1 then z.place=nil;return "found",{x=q.x,y=q.y,z=q.z,heading=q.heading} end
  local hit=zone.probe(p.ped,x1,y1,h,x2,y2,h)
  if hit==nil then return refuse("no probe answer") end
  if hit then return refuse("wall, tree or object") end
 end
 return "busy"
end
function zone.start(o)
 o.probe="zone";o.zone=o.zone or {i=0,why={}};o.zone.place=nil
end
-- Any error here must cost the zone, never the paid delivery.
function zone.search(o,p)
 local ok,state,place=pcall(zone.step,o,p)
 if not ok then
  if scan_set then pcall(N,"ITEMSETS::DESTROY_ITEMSET",scan_set);scan_set=nil end
  zone.off=true;log("DELIVERY ZONE OFF | "..tostring(state));return "full"
 end
 if state=="found" then
  log(string.format("DELIVERY ZONE | %s | place %d | %d m from the centre | %.3f %.3f %.3f",o.site.id,o.zone.i,o.zone.ring,place.x,place.y,place.z))
 elseif state=="full" then
  local why={};for reason,n in pairs(o.zone.why) do why[#why+1]=reason.." x"..n end;table.sort(why)
  local line="DELIVERY ZONE | "..o.site.id.." | no free place | "..table.concat(why,", ")
  if line~=zone.last then zone.last=line;log(line) end
 end
 return state,place
end
local function proximity(o,p,q)
 if not p then return "Player position unavailable" end
 q=q or o.point;local d=dist(p,q)
 local reach=180
 if d>reach or math.abs(p.z-q.z)>12 then return "Approach the assigned pickup (recommended 150-180 m, at ground level)" end
 if d<radius(o.v)+3 then return string.format("Move at least %.0f m away from the pickup point",radius(o.v)+3) end
 return nil
end
-- One line per delivery, to choose the delivery distance on real numbers.
local function delivery_stats(o,result,p)
 if not o.zone_from then return end
 local why={}
 for reason,n in pairs(o.refusals or {}) do why[#why+1]=reason.." x"..n end
 table.sort(why)
 log(string.format("DELIVERY STATS | %s | %s | %s | entered at %.0f m | player at %s | %.1f s in zone | refusals: %s",o.v.id,o.site.id,result,o.zone_from,p and string.format("%.0f m",dist(p,o.point)) or "?",o.zone_time or 0,#why>0 and table.concat(why,", ") or "none"))
 o.zone_from=nil;o.zone_time=nil;o.refusals=nil
end
local function blocked(o,reason,pause)
 -- Being too far is not a refusal. One count per check, or per stay for the rest.
 if not reason:find("^Approach") and (o.block_reason~=reason or not reason:find("^Move")) then
  o.refusals=o.refusals or {};o.refusals[reason]=(o.refusals[reason] or 0)+1
 end
 o.probe=nil;o.zone=nil;o.scan_pause=pause or 0.75;o.quiet=o.block_reason==reason
 if o.block_reason~=reason then
  -- Say it on screen too: the player may not have the app open.
  local taken=reason=="Pickup point occupied" and "Pickup occupied" or reason=="Delivery zone full" and reason
  if not reason:find("^Approach") then notify(taken and taken..". Trying once more, then another pickup." or reason) end
  o.block_reason=reason;o.message=taken and taken..". After two attempts the pickup changes by itself, for free." or (reason..". Retrying the same location.");changed()
  log("PICKUP WAITING | "..o.site.id.." | "..reason)
 end
end
-- A jump no vehicle can make (teleport, respawn, fast travel) leaves the new
-- area half streamed. Wait before any ground, area, model or spawn call there.
local SETTLE=3
local function settling(o,p,dt)
 o.settle=math.max(0,(o.settle or 0)-dt);o.pos_age=(o.pos_age or 0)+dt
 if not p then o.last_pos=nil;o.settle=SETTLE;return true end
 if o.last_pos then
  local moved=dist(p,o.last_pos)
  if moved>150 and moved>400*o.pos_age then
   o.settle=SETTLE;log(string.format("PLAYER JUMP | %.0f m | delivery paused %d s",moved,SETTLE))
  end
 end
 o.last_pos={x=p.x,y=p.y};o.pos_age=0
 return o.settle>0
end
-- Two attempts at a point, then the paid delivery moves to the next free one.
-- Only called when nothing was created, so nothing is charged or made twice.
local ATTEMPTS=2
local function attempt_failed(o,reason,creating)
 if o.site.near then
  o.attempts=(o.attempts or 0)+1;log("NEAR | attempt "..o.attempts.." failed | "..reason)
  if o.attempts>=4 then fail(reason..". Retry at no extra charge.",false);return end
  cleanup(o);o.near=nil;o.phase="assigned";o.age=0;o.queue_busy=0;o.scan_pause=1.5;persist(o);return
 end
 o.attempts=(o.attempts or 0)+1
 log("DELIVERY ATTEMPT "..o.attempts.."/"..ATTEMPTS.." FAILED | "..o.site.id.." | "..reason)
 if o.phase~="assigned" then cleanup(o);o.phase="assigned";o.age=0;o.queue_busy=0;if not persist(o) then return end end
 blocked(o,reason,1.5)
 if o.attempts<ATTEMPTS then return end
 o.attempts=0
 local r=change_pickup(o,o.site.id)
 if r.state=="ok" then delivery_stats(o,"moved to another point",player(false));o.change_pickup.auto=true;log("PICKUP CHANGE | automatic");return end
 -- No other compatible point is free: stay here and keep trying.
 log("PICKUP CHANGE | none available | "..tostring(r.message))
 if storage_locked then return end
 if creating then
  o.dead_ends=(o.dead_ends or 0)+1
  if o.dead_ends>=2 then fail(reason..". Retry at no extra charge.",false);return end
 end
 local text=reason..". No other pickup is free, still trying here. No extra charge."
 if o.message~=text then o.message=text;changed();notify(text) end
 o.scan_pause=3
end
local function place_ready(o,q)
 o.point=q;o.probe=nil;o.block_reason=nil;o.quiet=nil;o.phase="loading";o.age=0;o.message="Pickup clear. Loading vehicle.";changed()
 log(string.format("PICKUP PLACE | %s | %.3f %.3f %.3f | H=%.6f",o.site.id,q.x,q.y,q.z,q.heading))
end
-- Cars delivered next to the player. An error costs this way of delivering, never the paid
-- car: it then goes to a pickup point.
local function next_to_player(o,p,dt)
 if not p then return end
 if not o.requested then o.requested=true;N("STREAMING::REQUEST_MODEL",o.v.hash) end
 local ok,state,place=pcall(near.step,o,p,dt)
 if not ok then
  if scan_set then pcall(N,"ITEMSETS::DESTROY_ITEMSET",scan_set);scan_set=nil end
  near.off=true;log("NEAR OFF | "..tostring(state));cleanup(o)
  o.site=choose(p,o.v);o.phase="paid";o.announce=1;return
 end
 if state=="found" then place_ready(o,place);return end
 local text=near.SAY[state];if not text then return end
 if state=="full" then o.scan_pause=2 end
 if o.message~=text then o.message=text;changed();notify(text) end
end
local function candidate(o,p,dt)
 if o.site.near then next_to_player(o,p,dt);return end
 -- The zone is judged from its surveyed centre, wherever the last place was.
 local reason=proximity(o,p,o.site)
 -- Standing on the centre is no problem when the zone has other places.
 local on_centre=reason and reason:find("^Move") and zone.usable(o.site) and reason or nil
 if on_centre then reason=nil end
 -- A helicopter at a ground point goes to its other places, never to the centre.
 local elsewhere=not centre_takes(o.site,o.v)
 if elsewhere and reason and reason:find("^Move") then reason=nil end
 if p and not o.zone_from and dist(p,o.point)<=180 and math.abs(p.z-o.point.z)<=12 then o.zone_from=dist(p,o.point);o.zone_time=0 end
 if reason then
  if o.requested and (not p or dist(p,o.point)>200) then cleanup(o) end
  blocked(o,reason,0.25);return
 end
 if o.site.interior~=0 then blocked(o,"Indoor pickup point disabled");return end
 local q=o.site
 if not o.probe then
  if not o.quiet then log(string.format("TRACE | SECTOR NEARBY | %s | %s | %.1f m",o.site.id,o.v.id,dist(p,q))) end
  o.probe="ground"
  -- Load the model while the place is being checked, not after.
  if not o.requested then
   o.requested=true;log("TRACE | MODEL REQUEST BEGIN | "..o.v.id)
   N("STREAMING::REQUEST_MODEL",o.v.hash);log("TRACE | MODEL REQUEST END | "..o.v.id)
   return
  end
 end
 if o.probe=="zone" or on_centre or elsewhere then
  if o.probe~="zone" then zone.start(o) end
  local state,place=zone.search(o,p)
  if state=="found" then place_ready(o,place)
  elseif state=="full" then
   -- Some places were only too far away: look again when the player is closer.
   if o.zone.far then blocked(o,"Approach the pickup point")
   elseif on_centre then blocked(o,on_centre,3) else attempt_failed(o,zone.usable(o.site) and "Delivery zone full" or "Pickup point occupied") end
  end
  return
 end
 if o.probe=="ground" then
  local good,why=ground_ok(o)
  if not good then
   -- Far away the ground may only be loading: that is not a failed attempt.
   if dist(p,q)<=80 then attempt_failed(o,why) else blocked(o,why) end
   return
  end
  o.probe="interior";return
 end
 if o.probe=="interior" then
  local good,why=interior_ok(o);if not good then blocked(o,why);return end
  o.probe="clear";return
 end
 if not o.quiet then log("TRACE | AREA SCAN BEGIN | "..o.site.id) end
 local clear=clear_area(q,radius(o.v))
 if not o.quiet then log("TRACE | AREA SCAN END | "..tostring(clear)) end
 if not clear then
  if zone.usable(o.site) then zone.start(o) else attempt_failed(o,"Pickup point occupied") end
  return
 end
 place_ready(o,{x=q.x,y=q.y,z=q.z,heading=q.heading})
end
local function scan_created(o)
 local p=o.point
 scan_set=N("ITEMSETS::CREATE_ITEMSET",true)
 if type(scan_set)~="string" or scan_set:match("^0x0+$") then scan_set=nil;error("Invalid itemset creation",0) end
 if N("ITEMSETS::IS_ITEMSET_VALID",scan_set)~=true then scan_set=nil;error("Invalid itemset",0) end
 N("ENTITY::_GET_ENTITIES_NEAR_POINT",p.x,p.y,p.z,10,scan_set,2)
 local count=N("ITEMSETS::GET_ITEMSET_SIZE",scan_set)
 if not finite(count) or count<0 or count>64 or count%1~=0 then error("Incomplete scan",0) end
 local found,seen={},{}
 for i=0,count-1 do
  local item=N("ITEMSETS::GET_INDEXED_ITEM_IN_ITEMSET",i,scan_set)
  if type(item)=="string" and not item:match("^0x0+$") then
   local h=N("MISC::_GET_ENTITY_FROM_ITEM",item)
   if valid(h) and not seen[h] and not (o.others and o.others[h]) and N("ENTITY::DOES_ENTITY_EXIST",h)==true and N("ENTITY::IS_ENTITY_A_VEHICLE",h)==true then
    seen[h]=true
    local model=N("ENTITY::GET_ENTITY_MODEL",h)
    local x,y,z=N("ENTITY::GET_ENTITY_COORDS",h,true)
    if same_model(model,o.v.hash) and finite(x) and finite(y) and finite(z) and dist(p,{x=x,y=y})<=8 and math.abs(p.z-z)<=5 then
     found[#found+1]=h
    end
   end
  end
 end
 N("ITEMSETS::DESTROY_ITEMSET",scan_set);scan_set=nil
 return found
end

local function same_vehicle(o,h)
 if not valid(h) or N("ENTITY::DOES_ENTITY_EXIST",h)~=true or N("ENTITY::IS_ENTITY_A_VEHICLE",h)~=true then return false end
 return same_model(N("ENTITY::GET_ENTITY_MODEL",h),o.v.hash)
end
-- Verified tracker item/slot hashes provided from the VISE 1.0.2.1
-- scarlett_runtime.hpp and the vehicle-specific removal ABI in .cpp.
-- No global law, player wanted level, dispatch or crime suppression calls.
local TRACKER_SLOT=0x8C570222
local TRACKER_ITEMS={0x8BC8BE8D,0x3A402C7E,0xBCD8A25F,0x2147F71C,0x6CFDDD3E}
local TRACKER_DELAYS={0.15,0.50,1.20,4.50,5.25}
local function tracker_hash(h)
 return finite(h) and h%1==0 and h>0 and h<0xFFFFFFFF
end
local function read_tracker_slot(h)
 if not has_native("VEHICLE::_GET_CURRENT_MOD_ITEM_IN_SLOT_ON_VEHICLE") then return nil end
 local ok,r=pcall(N,"VEHICLE::_GET_CURRENT_MOD_ITEM_IN_SLOT_ON_VEHICLE",h,TRACKER_SLOT)
 if ok and finite(r) and r>=0 and r<=0xFFFFFFFF and r%1==0 then return r end
end
local function strip_trackers(o,h,stage)
 local key="VEHICLE::_REMOVE_MOD_ITEM_FROM_VEHICLE"
 if not has_native(key) then
  log("TRACKER UNAVAILABLE | "..o.v.id);o.tracker_stage=nil;return
 end
 local targets,seen={},{}
 local function add(hash)
  if tracker_hash(hash) and not seen[hash] then seen[hash]=true;targets[#targets+1]=hash end
 end
 -- Includes a custom tracker only if returned by the real TRACKER slot.
 local current=read_tracker_slot(h);add(current)
 for _,hash in ipairs(TRACKER_ITEMS) do add(hash) end
 add(TRACKER_SLOT)
 local calls=0
 for _,hash in ipairs(targets) do
  local ok,err=pcall(N,key,h,hash)
  if ok then calls=calls+1 else log("TRACKER REMOVE ERROR | "..tostring(err)) end
 end
 log("TRACKER STRIP | "..o.v.id.." | stage="..stage.." | slot="..tostring(current).." | calls="..calls.."/"..#targets)
end
local function verify_trackers(o,h)
 local item=read_tracker_slot(h)
 local verified=item~=nil and not tracker_hash(item)
 if has_native("VEHICLE::_IS_MOD_INSTALLED_ON_VEHICLE") then
  for _,hash in ipairs(TRACKER_ITEMS) do
   local ok,installed=pcall(N,"VEHICLE::_IS_MOD_INSTALLED_ON_VEHICLE",h,hash)
   if not ok or installed~=false then verified=false;log(string.format("TRACKER VERIFY | %s | %08X | installed=%s",o.v.id,hash,tostring(installed))) end
  end
 else verified=false end
 o.trackers_clean=verified
 log("TRACKER VERIFY | "..o.v.id.." | "..(verified and "clear" or "unconfirmed").." | slot="..tostring(item))
 changed()
end
local function tracker_tick(o,dt)
 if not o.tracker_stage then return end
 if not same_vehicle(o,o.handle) then o.tracker_stage=nil;return end
 o.tracker_elapsed=(o.tracker_elapsed or 0)+math.min(dt,0.25)
 local stage=o.tracker_stage
 if o.tracker_elapsed<TRACKER_DELAYS[stage] then return end
 if stage==#TRACKER_DELAYS then
  o.tracker_stage=nil;verify_trackers(o,o.handle);return
 end
 o.tracker_stage=stage+1;strip_trackers(o,o.handle,stage)
end
-- Only touch this confirmed vehicle. Never clear a player's wanted level,
-- change dispatch, suppress crime reports or grant an immunity window.
local function authorize_rental(o,h)
 for _,key in ipairs({"VEHICLE::SET_VEHICLE_IS_STOLEN","VEHICLE::SET_VEHICLE_INFLUENCES_WANTED_LEVEL","VEHICLE::SET_VEHICLE_IS_WANTED","VEHICLE::SET_VEHICLE_ALARM","VEHICLE::_SET_VEHICLE_ALARM_TIME"}) do
  if has_native(key) then
   log("ACCESS BEGIN | "..o.v.id.." | "..key)
   local value=false;if key=="VEHICLE::_SET_VEHICLE_ALARM_TIME" then value=0 end
   local ok,result=pcall(N,key,h,value)
   log("ACCESS | "..o.v.id.." | "..key.." | "..(ok and "called" or tostring(result)))
  else log("ACCESS UNAVAILABLE | "..key) end
 end
end
-- Road cars only. Recent cars ask for a cloned key before the engine starts: open this one.
-- Then the armor: the parts the game itself fits on this model, once its stock parts have
-- settled. Bullets are also taken off its damage, in case the game refuses the body part.
local road={DELAYS={0.5,1.5,2.25,3},BEST=0x06F8B9A9}
function road.try(o,key,...)
 if not has_native(key) then log("ROAD UNAVAILABLE | "..key);return false end
 local ok,r=pcall(N,key,o.handle,...)
 if not ok then log("ROAD ERROR | "..key.." | "..tostring(r));return false end
 return true,r
end
function road.unlock(o)
 road.try(o,"VEHICLE::SET_VEHICLE_DOORS_LOCKED",1)
 road.try(o,"VEHICLE::_SET_VEHICLE_NEEDS_KEYS",false)
 road.try(o,"VEHICLE::_SET_VEHICLE_NEVER_UNLOCKS",false)
end
function road.start_armor(o) if o.v.armor then o.armor_stage=1;o.armor_elapsed=0 end end
-- Unmarked police cars are changed out of sight: hidden at once, shown when they are finished.
-- Both calls are needed (VISE, entity-lifecycle). A car is never left hidden: see road.unveil.
function road.show(v,on)
 if not same_vehicle(v.o,v.h) then return end
 for key,value in pairs({["ENTITY::SET_ENTITY_VISIBLE"]=on,["ENTITY::SET_ENTITY_ALPHA"]=on and 255 or 0}) do
  if has_native(key) then
   local ok,e
   if key=="ENTITY::SET_ENTITY_ALPHA" then ok,e=pcall(N,key,v.h,value,false) else ok,e=pcall(N,key,v.h,value) end
   if not ok then log("SIREN HIDE ERROR | "..tostring(e)) end
  end
 end
end
function road.veil(o) road.veiled={o=o,h=o.handle,t=0};road.show(road.veiled,false) end
function road.unveil(why)
 local v=road.veiled;if not v then return end
 road.veiled=nil;road.show(v,true);log(string.format("SIREN | %s | shown after %.1f s%s",v.o.v.id,v.t,why and " | "..why or ""))
end
function road.open(o)
 if not o.v.road then return end
 road.unlock(o)
 if o.v.police then o.police={t=0,step="start"} else road.start_armor(o) end
end
function road.fitted(o,part)
 local ok,r=road.try(o,"VEHICLE::_IS_MOD_INSTALLED_ON_VEHICLE",part);return ok and r==true
end
function road.tick(o,dt)
 local stage=o.armor_stage;if o.police then road.police(o,dt);return end;if not stage then return end
 o.armor_elapsed=o.armor_elapsed+math.min(dt,0.25)
 if o.armor_elapsed<road.DELAYS[stage] then return end
 if not same_vehicle(o,o.handle) then o.armor_stage=nil;return end
 local parts,weak=o.v.armor,o.v.weak==true
 if stage<#road.DELAYS then
  for i,part in ipairs(parts) do
   -- Cars not proven bulletproof in game: the strongest body part first, then a lighter one.
   if i==1 and weak then if stage==1 then part=road.BEST elseif road.fitted(o,road.BEST) then part=nil end end
   if part and not road.fitted(o,part) then road.try(o,"VEHICLE::_ADD_MOD_ITEM_TO_VEHICLE",part) end
  end
  o.armor_stage=stage+1;return
 end
 o.armor_stage=nil
 local tyres=road.try(o,"VEHICLE::SET_VEHICLE_TYRES_CAN_BURST",false)
 -- The Stockade holds as it comes (seen in game): nothing else is changed on it.
 if #parts==0 then o.armor_state="standard";log("ARMOR | "..o.v.id.." | standard | tyres="..tostring(tyres));changed();return end
 local best=weak and road.fitted(o,road.BEST) or false
 local body,glass=best or road.fitted(o,parts[1]),road.fitted(o,parts[3])
 tyres=road.fitted(o,parts[2]) or tyres
 -- Without the body part, or on a car not proven in game, bullets are taken off its damage.
 local shield=(weak or not body) and road.try(o,"ENTITY::SET_ENTITY_PROOFS",1,false) or false
 o.armor_state=(body or shield) and (glass and tyres and "full" or not glass and "noglass" or "partial") or "partial"
 log("ARMOR PARTS | body="..tostring(body).." | strongest="..tostring(best).." | glass="..tostring(glass).." | tyres="..tostring(tyres).." | shield="..tostring(shield))
 -- The Patriot '92 holds with its parts, windows included (seen in game): left alone from here.
 if not weak then log("ARMOR | "..o.v.id.." | "..o.armor_state);changed();return end
 log("ARMOR | "..o.v.id.." | "..o.armor_state.." | not proven in game");changed()
end
-- Unmarked police cars. No native gives a car a siren: in this game a police car is the plain
-- model with other parts, and three of them, shared by every police version, are the siren, its
-- sound and its lights (Kerosene, src/siren.cpp). They are asked for on the plain car first. If
-- the game refuses, the car takes a police version, the one with the fewest markings, and what
-- shows from outside goes back to what the plain car had. Must run on a car that is seconds old.
road.SIREN={0xE98F6CA0,0x4FD248B1,0xECEABCD5}
-- Light bar, sirens, two livery layers, bull bar, unit number, stickers, searchlight.
road.MARKS={0x3DF45510,0x290F4879,0x805D8F10,0x46268FEE,0x7057084C,0x0DE015EA,0xCA4AD6F8,0x22C10B34,0xA3F3538A}
road.PAINT={0xFDB508CB,0x96853611,0x5A3D8325,0x6111A819,0x0EE0D415,0x45080836}
road.BARS={0xB7EC0DD7,0xE858EEB0,0x5D95D924,0xF9678BE7}
function road.slot(o,slot)
 local ok,r=road.try(o,"VEHICLE::_GET_CURRENT_MOD_ITEM_IN_SLOT_ON_VEHICLE",slot)
 return ok and tracker_hash(r) and r or 0
end
function road.has_siren(o)
 for _,part in ipairs(road.SIREN) do if not road.fitted(o,part) then return false end end
 return true
end
-- What a passer-by would see that the plain car did not have.
function road.marks(o,j)
 local list,seen={},{}
 local function add(item,slot) if not seen[item] then seen[item]=true;list[#list+1]={item=item,slot=slot} end end
 for _,part in ipairs(road.SIREN) do seen[part]=true end
 for _,slot in ipairs(road.MARKS) do local item=road.slot(o,slot);if item~=0 and item~=j.plain[slot] then add(item,slot) end end
 for _,item in ipairs(road.BARS) do if road.fitted(o,item) then add(item) end end
 return list
end
function road.put(o,item) if item~=0 and not road.fitted(o,item) then road.try(o,"VEHICLE::_ADD_MOD_ITEM_TO_VEHICLE",item) end end
-- Stanier: version 4 had the fewest markings in game, so it is taken at once. The others are
-- only tried if it comes without the siren.
road.best={stanier=4}
function road.arrived(o)
 local here=o.site.near and player(false)
 notify("Agent, your "..o.v.name.." has arrived"..(here and ", "..near.where(here,o.point) or "").."."..(MAP_ENABLED and " Follow the CIA marker." or ""))
end
function road.police(o,dt)
 local j=o.police
 j.t=j.t+math.min(dt,0.25);if j.t<0.3 then return end
 j.t=0
 if not same_vehicle(o,o.handle) then o.police=nil;return end
 -- New parts could show again: hidden once more at every step.
 if road.veiled then road.show(road.veiled,false) else road.veil(o) end
 local function finish(how)
  road.best[o.v.id]=how=="plain car" and 0 or j.best
  o.police=nil;o.siren_state=road.has_siren(o) and "fitted" or "none"
  local left={}
  for _,m in ipairs(road.marks(o,j)) do left[#left+1]=string.format("%08X:%08X",m.slot or 0,m.item) end
  log("SIREN | "..o.v.id.." | "..o.siren_state.." | "..how.." | markings left="..#left.." "..table.concat(left,","))
  -- A police version has its own trackers and locks: both are done again, then the armor.
  o.tracker_stage=1;o.tracker_elapsed=0;road.unlock(o);road.start_armor(o);road.unveil();road.arrived(o);changed()
 end
 if j.step=="start" then
  j.plain={}
  for _,slot in ipairs(road.MARKS) do j.plain[slot]=road.slot(o,slot) end
  for _,slot in ipairs(road.PAINT) do j.plain[slot]=road.slot(o,slot) end
  for _,part in ipairs(road.SIREN) do road.put(o,part) end
  j.step="plain";return
 end
 if j.step=="plain" then
  if road.has_siren(o) then finish("plain car");return end
  -- A version already found the best on this model is taken directly the next time.
  local known=road.best[o.v.id]
  if known and known>0 then j.known=true;j.best=known;j.passes=0;j.step="strip";road.try(o,"VEHICLE::_APPLY_VEHICLE_PRESET_BY_HASH",o.v.police[known]);return end
  j.i=1;j.step="version";road.try(o,"VEHICLE::_APPLY_VEHICLE_PRESET_BY_HASH",o.v.police[1]);return
 end
 if j.step=="version" then
  local siren,marks=road.has_siren(o),road.marks(o,j)
  log(string.format("SIREN VERSION | %s | %08X | siren=%s | markings=%d",o.v.id,o.v.police[j.i],tostring(siren),#marks))
  if siren and (not j.fewest or #marks<j.fewest) then j.best=j.i;j.fewest=#marks end
  j.i=j.i+1
  if j.fewest~=0 and o.v.police[j.i] then road.try(o,"VEHICLE::_APPLY_VEHICLE_PRESET_BY_HASH",o.v.police[j.i]);return end
  j.passes=0;j.step="strip"
  if j.best and j.best~=j.i-1 then road.try(o,"VEHICLE::_APPLY_VEHICLE_PRESET_BY_HASH",o.v.police[j.best]);return end
 end
 -- "strip": markings off and the plain car's paint back, in a few passes since a part may need two.
 if j.known and j.passes==0 and not road.has_siren(o) then
  j.known,j.best=nil,nil;j.i=1;j.step="version";road.try(o,"VEHICLE::_APPLY_VEHICLE_PRESET_BY_HASH",o.v.police[1]);return
 end
 local marks=road.marks(o,j)
 -- What did not move after two passes will not move after a third.
 local stuck=j.passes>=2 and j.last==#marks;j.last=#marks
 if j.passes>=3 or stuck or j.passes>0 and #marks==0 then finish("police version "..tostring(j.best).." without its markings");return end
 j.passes=j.passes+1
 for _,m in ipairs(marks) do
  road.try(o,"VEHICLE::_REMOVE_MOD_ITEM_FROM_VEHICLE",m.item)
  if m.slot then road.put(o,j.plain[m.slot]) end
 end
 for _,slot in ipairs(road.PAINT) do 
  local now,plain=road.slot(o,slot),j.plain[slot]
  if now~=plain then if plain~=0 then road.put(o,plain) else road.try(o,"VEHICLE::_REMOVE_MOD_ITEM_FROM_VEHICLE",now) end end
 end
end
local function delivered(o,h)
 if not same_vehicle(o,h) then fail("Vehicle creation not confirmed.",true);return end
 o.handle=h;if o.v.police then road.veil(o) end
 cleanup(o);o.phase="active";o.age=0;o.message="Vehicle ready. End tracking from this app.";
 if not o.v.police then road.arrived(o) end
 if not persist(o) then return end
 o.marker_failed=retired_marker_failed;o.marker_attempts=0
 authorize_rental(o,h);road.open(o)
 if road.lock then road.lock.add(o,h) end
 -- Bounded post-spawn passes match the trainer staging. Strip once now
 -- and then recheck on subsequent ticks; no repeating law flag changes.
 o.tracker_stage=1;o.tracker_elapsed=0
 strip_trackers(o,h,0)
 delivery_stats(o,"delivered",player(false))
 log("SPAWN_OK | "..o.v.id.." | "..o.site.id.." | "..o.mode)
 -- Le marqueur du retrait est remplace plus tard, sans operation carte au moment du spawn.
end
local function end_rental(phase,msg)
 local o=order
 if not o then return false end
 reserve_retired_site(o)
 cleanup(o)
 o.phase=phase;o.message=msg
 if persist(o) then
  order=nil;last_message=msg;retired_marker_failed=false;changed()
  log("RENTAL ENDED | "..phase.." | vehicle left in world")
  return true
 end
 return false
end
local function end_current_rental(confirmation,token)
 local o=order
 if storage_locked or not o or not o.paid or not can_order[o.phase] or confirmation~="CONFIRM_END_RC16" then return snapshot("No available rental to end.","error") end
 if token~=o.token then return snapshot("Rental changed. Check rental status.","busy") end
 if not end_rental("ended","Rental tracking ended. Vehicle left in the world. No refund.") then return snapshot(storage_reason,"error") end
 return snapshot()
end
rent=function(id,confirmation,quoted)
 if not storage_read or storage_locked then return snapshot(storage_reason or "Journal unavailable","error") end
 if other_payment() then return snapshot("Another payment is in progress. No charge.","busy") end
 if cooldown()>0 then
  local t=cooldown()
  return snapshot(string.format("Next rental available in %d:%02d. No charge.",math.floor(t/60),t%60),"busy")
 end
 local v=MODELS[id]
 if not v or confirmation~="CONFIRM_RENT_RC16" or not tonumber(quoted) then return snapshot("Invalid or outdated price. No charge.","error") end
 local fee=price(v)
 if not fee then return snapshot("Balance unavailable. No charge.","error") end
 if tonumber(quoted)~=fee then return snapshot("Your balance changed, so the fee was updated. Check it and confirm again. No charge.","error") end
 if order and not can_order[order.phase] then return snapshot("Another rental operation is in progress. No charge.","busy") end
 local ready,reason=readiness();if not ready then return snapshot(reason..". No charge.","error") end
 local p,why=player(false);if not p then return snapshot((why or "Player unavailable")..". No charge.","error") end
 -- The current pickup is always excluded, even if its vehicle has moved.
 -- New rental never waits for a previous entity or marker to disappear.
 refresh_retired_sites(p)
 local excluded={}
 if order and order.site then excluded[order.site.id]=true end
 local chosen
 if v.road and near and not near.off and zone.probes() then
  if indoors(p.ped,p.x,p.y,p.z) then return snapshot("Go outside first. No charge.","error") end
  chosen=near.site(p)
 else chosen=choose(p,v,excluded) end
 if not chosen then return snapshot("No different compatible pickup confirmed free. Approach a previously used site after clearing it, then try again. No charge.","error") end
 if not model_ok(v) then return snapshot("Vehicle model unavailable. No charge.","error") end
 if order then log("NEW RENTAL | "..order.v.id.." -> "..v.id.." | new pickup "..chosen.id.." | no vehicle deletion") end
 return begin_payment(v,chosen)
end
-- Twice the range for the rented vehicle: half of the fuel it burns is put back. No other
-- vehicle is touched. A refill is kept, and a sudden large drop is the game's own doing.
local tank,level=buffer.create(4),buffer.create(4)
local function fuel_step(o,dt)
 if o.fuel_off then return end
 o.fuel_wait=(o.fuel_wait or 0)+dt;if o.fuel_wait<2 then return end
 o.fuel_wait=0
 if not has_native("VEHICLE::_GET_VEHICLE_PETROL_CAPACITY_AND_LEVEL") or not has_native("VEHICLE::_SET_PETROL_LEVEL_FRACTION") then
  o.fuel_off=true;log("FUEL | not available on this VISE version");return
 end
 local ok,why=pcall(function()
  buffer.writef32(tank,0,0);buffer.writef32(level,0,0)
  N("VEHICLE::_GET_VEHICLE_PETROL_CAPACITY_AND_LEVEL",o.handle,tank,level)
  local full,now=buffer.readf32(tank,0),buffer.readf32(level,0)
  if not finite(full) or full<=0 or not finite(now) or now<0 or now>full*1.01 then o.fuel_off=true;log("FUEL | this vehicle has no readable tank");return end
  local before=o.fuel
  if not before then log(string.format("FUEL | %.2f of %.2f, range doubled",now,full)) end
  if not before or now>=before or before-now>full*0.1 then o.fuel=now;return end
  local used=before-now;if used<full*0.002 then return end
  local new=math.min(full,now+used/2)
  N("VEHICLE::_SET_PETROL_LEVEL_FRACTION",o.handle,math.min(1,new/full));o.fuel=new
 end)
 if not ok then o.fuel_off=true;log("FUEL OFF | "..tostring(why)) end
end
local function monitor(o,dt)
 if o.phase~="active" then return end
 if o.tracker_stage then tracker_tick(o,dt) end
 road.tick(o,dt)
 if not same_vehicle(o,o.handle) then
  o.missing=(o.missing or 0)+dt
  if o.missing>=6 then end_rental("ended","Vehicle no longer present. Rental ended.") end
 elseif N("ENTITY::IS_ENTITY_DEAD",o.handle)==true then end_rental("destroyed","Vehicle destroyed. Rental ended.")
 else o.missing=0;fuel_step(o,dt) end
end
local function advance(dt)
 local o=order;if not o or storage_locked or not o.paid or o.phase=="failed" or o.phase=="uncertain" then return end
 if o.phase=="paid" then assign();return end
 local roam,why=free_roam()
 if not roam then
  o.paused=(o.paused or 0)+dt
  if o.paused>=3 and o.block_reason~=why and (o.phase=="assigned" or o.phase=="loading") then
   o.block_reason=why;o.message="Delivery paused: "..tostring(why)..".";changed()
   log("DELIVERY PAUSED | "..tostring(why));notify(o.message)
  end
  return
 end
 if (o.paused or 0)>=3 and (o.phase=="assigned" or o.phase=="loading") then o.block_reason=nil;o.message=o.site.near and near.SEARCH or "Pickup reserved. Collect your vehicle at any time.";changed() end
 o.paused=0;o.age=o.age+dt
 if o.zone_from and (o.phase=="assigned" or o.phase=="loading" or o.phase=="pending") then o.zone_time=(o.zone_time or 0)+dt end
 if o.phase=="relocating" then advance_pickup_change(o);return end
 if o.phase=="active" then monitor(o,dt);return end
 if not o.site then return end
 if o.phase=="assigned" then
  o.delivery_wait=math.max(0,(o.delivery_wait or 0)-dt)
  if o.delivery_wait>0 then return end
  local p=player(false)
  -- 5 s after the payment. The vehicle itself is only made when the player is
  -- near, so this says "ready for pickup", never "arrived".
  if o.announce then
   o.announce=o.announce-dt
   if o.site.near then
    if o.announce<=0 then notify("Dispatch confirmed. Your "..o.v.name.." is inbound.") end
   elseif o.announce<=0 and p and o.probe~="zone" then
    local d=dist(p,o.point)
    notify(string.format("Agent, your %s is ready for pickup at %s, %s away.",o.v.name,o.site.name,d>=1000 and string.format("%.1f km",d/1000) or string.format("%.0f m",d))..FOLLOW_PIN,8)
    log("PICKUP ANNOUNCED | "..o.site.id)
   end
  end
  if settling(o,p,dt) then o.probe=nil;o.zone=nil;return end
  if (o.scan_pause or 0)>0 then o.scan_pause=o.scan_pause-dt;return end
  candidate(o,p,dt);return
 end
 if o.phase=="loading" then
  local p=player(false)
  local settled=not settling(o,p,dt)
  if o.site.near and (not settled or near.left(o,p)) then o.near=nil;o.phase="assigned";o.age=0;o.message=near.SEARCH;changed();return end
  local reason=not settled and "Waiting for the area to load" or not o.site.near and proximity(o,p)
  if reason then cleanup(o);o.phase="assigned";blocked(o,reason,0.75);changed();return end
  if o.age>20 then attempt_failed(o,"Loading timed out",true);return end
  if N("STREAMING::HAS_MODEL_LOADED",o.v.hash)~=true then return end
  log("TRACE | PRE-SPAWN AREA BEGIN | "..o.site.id)
  local free=clear_area(o.point,radius(o.v,o.site));log("TRACE | PRE-SPAWN AREA END | "..tostring(free))
  if not free and o.site.near then o.near=nil;o.phase="assigned";o.age=0;o.message=near.SEARCH;changed();return end
  if not free then
   -- Taken while the vehicle was loading: keep it loaded and try the next place.
   if zone.usable(o.site) then o.phase="assigned";o.age=0;zone.start(o);changed() else attempt_failed(o,"Pickup point occupied") end
   return
  end
  local q=o.point;o.mode=creation_mode()
  if o.site.near then near.remember(o) end
  if not o.mode then fail("Creation unavailable. Retry at no extra charge.",false);return end
  o.phase="pending";o.age=0;o.message="Creating vehicle."
  if not persist(o) then cleanup(o);return end
  if o.mode=="classic" then
   log("TRACE | CLASSIC SPAWN BEGIN | "..o.v.id.." | "..o.site.id)
   local r=N("VISE::_CREATE_VEHICLE",o.v.hash,q.x,q.y,q.z,q.heading);log("CLASSIC SPAWN | "..o.v.id.." | "..tostring(r))
   -- 0 means the game's create queue was busy and nothing was taken: ask again.
   if r==0 and (o.queue_busy or 0)<8 then
    o.queue_busy=(o.queue_busy or 0)+1;o.phase="loading";o.age=0;o.message="Pickup clear. Loading vehicle."
    if not persist(o) then cleanup(o) end
    return
   end
   if r==0 or r==-1 then attempt_failed(o,"Creation refused",true) elseif r~=1 then fail("Creation uncertain. Do not pay again.",true) end
  else
   log("TRACE | TRACKED SPAWN BEGIN | "..o.v.id.." | "..o.site.id)
   local req=N("VISE::_CREATE_VEHICLE_TRACKED",o.v.hash,q.x,q.y,q.z,q.heading)
   if type(req)~="number" or req<0 then fail("Creation uncertain.",true) elseif req==0 then attempt_failed(o,"Creation refused",true) else o.req=req;log("CREATION | "..req) end
  end
  return
 end
 if o.phase~="pending" then return end
 if o.mode=="classic" then
  if o.age>20 then fail("Creation accepted but vehicle not confirmed. Do not pay again.",true);return end
  local found=scan_created(o)
  if #found>1 then fail("Ambiguous creation. Do not pay again.",true);return end
  local h=found[1];if h and o.confirm_handle==h then delivered(o,h);return end;o.confirm_handle=h
 else
  local state,h=N("VISE::_CREATE_RESULT",o.req)
  if state==2 then delivered(o,h)
  elseif state==3 then attempt_failed(o,"Creation failed",true)
  elseif state~=1 or o.age>30 then fail("Creation uncertain. Do not pay again.",true) end
 end
end
-- Every vehicle near a point, handed one by one to the caller. Always closes the set.
local function nearby(q,range,each)
 local set=N("ITEMSETS::CREATE_ITEMSET",true)
 if type(set)~="string" or set:match("^0x0+$") then error("Invalid itemset creation",0) end
 scan_set=set
 N("ENTITY::_GET_ENTITIES_NEAR_POINT",q.x,q.y,q.z,range,set,2)
 local count=N("ITEMSETS::GET_ITEMSET_SIZE",set)
 for i=0,math.min(finite(count) and count or 0,128)-1 do
  local item=N("ITEMSETS::GET_INDEXED_ITEM_IN_ITEMSET",i,set)
  local h=type(item)=="string" and not item:match("^0x0+$") and N("MISC::_GET_ENTITY_FROM_ITEM",item) or nil
  if valid(h) and N("ENTITY::DOES_ENTITY_EXIST",h)==true and N("ENTITY::IS_ENTITY_A_VEHICLE",h)==true then each(h) end
 end
 N("ITEMSETS::DESTROY_ITEMSET",set);scan_set=nil
end
do
 local C={N=N,sig=sig,log=log,valid=valid,finite=finite,dist=dist,has_native=has_native,wall=wall,get=get,
  fees=fees,player=player,balances=balances,snapshot=snapshot,changed=changed,zone=zone,clear_area=clear_area,creation_mode=creation_mode,nearby=nearby,
  sites=sites,retired=retired_sites,PromptHub=PromptHub,hub_ok=hub_ok,hub_off=function() return hub.off end,
  -- The same pass as on a rented vehicle: at once, then checked again for about 5 s.
  untrack=function(id,hash,h) local o={v={id=id,hash=hash},handle=h,tracker_stage=1};strip_trackers(o,h,0);return o end,untrack_tick=tracker_tick,
  indoors=indoors,phone_up=function() return phone_up() end,phone_away=function() return phone_away() end,without_phone=function(task) return without_phone(task) end,
  map_enabled=MAP_ENABLED,pin_style=pin_style,dress_pin=dress_pin,other_payment=other_payment,
  current=function() return order end,locked=function() return not storage_read or storage_locked,storage_reason end,
  -- No news about the rental: its own "ready for pickup" tip must still come.
  say=function(text,seconds) local announce=order and order.announce;notify(text,seconds);if order then order.announce=announce end end}
 local function load(name,module)
  local ok,made=pcall(function() return module()(C) end)
  if ok then return made end
  log("SERVICE OFF | "..name.." | "..tostring(made))
 end
 lift=load("extraction",function() return require("cia_services_extraction") end)
 -- Set aside for now. With true the outfit crate is back, in the app too: the app shows it
 -- only when the service answers for it.
 local OUTFITS=false
 if OUTFITS then outfits=load("outfits",function() return require("cia_services_outfits") end);C.outfits=outfits end
 crate=load("weapons crate",function() return require("cia_services_crate") end)
 road.lock=load("rental lock",function() local make=require("cia_services_rental");return function(c) return make({N=c.N,log=c.log,notify=notify,has=has_native,valid=valid,same=same_vehicle,phone=function() return road.phone_open~=nil and road.phone_open() end}) end end)
 near=load("delivery next to the player",function() return require("cia_services_near") end)
 if near then
  near.SEARCH="Looking for a free place near you."
  near.SAY={fast="Slow down or stop: your vehicle is delivered next to you.",full="No free place near you. Move a little, the search goes on. No extra charge."}
 end
 if outfits then wardrobe=load("outfit crate",function() local make=require("cia_services_crate");return function(c) return make(c,true) end end) end
 if crate and wardrobe then crate.other=wardrobe;wardrobe.other=crate end
 update=load("update notice",function() local make=require("cia_services_update");return function(c) return make(c,RELEASE,"Donutake/cia-services") end end)
end
local methods={status=true,rent=true,dispatch=true,gps=true,locate=true,retry=true,changepickup=true,clearmap=true,showmap=true,endrental=true,crate=true,takeweapons=true,cancelcrate=true,outfit=true,takeoutfit=true,canceloutfit=true,ownclothes=true,wanted=true,extraction=true,board=true,recall=true,["return"]=true}
local function answer(c,r) vise.events.emit("phone_kit.reply",{id=c.id,ok=true,v=r}) end
vise.events.on("phone_kit.call",function(c)
 if type(c)~="table" or c.app~=APP or c.id==nil or type(c.fn)~="string" then return end
 local method=c.fn:match("^cia%.services%.(%w+)$")
 -- Not queued: this must never make a request of the player "busy". No native here.
 if method=="latest" then
  if update then pcall(update.heard,type(c.args)=="table" and c.args[1] or nil) end
  answer(c,{state="ok"});return
 end
 if not methods[method] then return end
 if queued then answer(c,snapshot("Service busy.","busy")) else queued={id=c.id,method=method,args=c.args} end
end)
-- Phone Kit shows a dark screen until its web page is loaded. As soon as our app
-- opens, hand it a still picture of the opening screen, the same way its web host
-- hands it pages. The page then takes over. If Phone Kit ever changes this, the
-- picture is ignored and the app opens as before.
local APP_FRAME="phone_kit/apps/cia-services/splash.jpg"
-- Phone Kit 0.3.0 blocks the phone for good when it leaves the player's hand while an
-- app is open: it then waits for the screen of a handset that no longer exists, until
-- the game is restarted. So nothing here may take the phone away while our app is up:
-- getting in or out of a vehicle first closes the app, and is possible right after.
local guard={open=false,wait=0,BLOCK={0xFEFAB9B4,0xCEFD9220}} -- vehicle exit, enter vehicle
road.phone_open=function() return guard.open end
local host_seq,frame_due,app_opened=0,false,nil
vise.events.on("phone_kit.host",function(m)
 if type(m)~="table" then return end
 if m.t=="gone" then host_seq=0
 elseif m.t=="frame" and finite(m.seq) and m.seq%1==0 then host_seq=m.seq end
end)
vise.events.on("phone_kit.to_host",function(m)
 if type(m)~="table" then return end
 if m.t=="open" then guard.open=m.app==APP elseif m.t=="close" then if guard.open then guard.wait=1 end;guard.open=false end
 if m.t=="open" then frame_due=m.app==APP;app_opened=frame_due and 0 or nil
 elseif m.t=="close" then frame_due=false;app_opened=nil end
end)
phone_up=function() return guard.open or guard.wait>0 end
function guard.close(why)
 if not guard.open then return end
 guard.open=false;guard.wait=1;log("APP CLOSED | "..why)
 local ok,trouble=pcall(vise.events.emit,"phone_kit.host",{t="exit"})
 if not ok then log("APP CLOSE FAILED | "..tostring(trouble)) end
end
phone_away=function() guard.close("service");return phone_up() end
-- Every game tick: a press may last a single one.
function guard.frame(dt)
 if not guard.open and guard.wait<=0 then return end
 guard.wait=math.max(0,guard.wait-dt)
 if has_native("PAD::DISABLE_CONTROL_ACTION") then
  for _,control in ipairs(guard.BLOCK) do pcall(N,"PAD::DISABLE_CONTROL_ACTION",0,control,false) end
 end
 if guard.open and type(vise.input)=="table" then
  local pad,key=vise.input.pad_just_pressed,vise.input.just_pressed
  local ok,down=pcall(pad or tostring,"Y");local ok2,down2=pcall(key or tostring,"F")
  if ok and down==true or ok2 and down2==true then guard.close("vehicle button") end
 end
 if not guard.open and guard.wait<=0 and guard.task then
  local task=guard.task;guard.task=nil
  local ok,no=pcall(task);if not ok then log("DELAYED ACTION FAILED | "..tostring(no)) elseif no then notify(no) end
 end
end
-- For what makes the player drop the phone: the app goes first, then the action.
function guard.run(task)
 if not guard.open and guard.wait<=0 then return task() end
 guard.task=task;guard.leave=true
end
without_phone=function(task)
 if not phone_away() then return task() end
 guard.task=task
end
local function first_frame(dt)
 if app_opened then app_opened=app_opened+dt end
 if not frame_due then return end
 frame_due=false
 -- +1.5 also skips the next web frame: it is the empty page before ours loads.
 local ok,why=pcall(vise.events.emit,"phone_kit.host",{t="frame",path=APP_FRAME,seq=host_seq+1.5})
 if not ok then log("OPENING PICTURE FAILED | "..tostring(why)) end
end
local function request(c)
 local a=type(c.args)=="table" and c.args or {}
 fees.read();pcall(wipe.read)
 if c.method=="status" then
  local r=snapshot()
  -- First answer to a page: how long the still picture has been up already.
  if app_opened then r.openedFor=app_opened;log(string.format("APP PAGE LOADED | %.2f s after opening",app_opened));app_opened=nil end
  return r
 end
 if c.method=="rent" then return rent(a[1],a[2],a[3]) end
 if c.method=="endrental" then return end_current_rental(a[1],a[2]) end
 if c.method=="return" then return snapshot("Legacy return disabled. Use End rental in the updated app.","error") end
 if c.method=="dispatch" then
  if storage_locked or not order or not order.paid then return snapshot("No paid rental available.","error") end
  log("APP REQUEST | "..order.v.id.." | "..order.phase)
  if order.phase=="paid" or order.phase=="failed" then assign() end
  return snapshot()
 end
 if c.method=="wanted" then return wipe.request(a[1],a[2]) end
 if c.method=="extraction" or c.method=="board" or c.method=="recall" then
  if not lift then return snapshot("Extraction unavailable. No charge.","error") end
  if c.method=="extraction" then return lift.request(a[1],a[2]) end
  if c.method=="recall" then return lift.cancel() end
  local no=guard.run(lift.board);return snapshot(no,no and "error" or nil)
 end
 if c.method=="ownclothes" then
  if not outfits then return snapshot("Outfits unavailable.","error") end
  local no=guard.run(outfits.own_clothes);return snapshot(no,no and "error" or nil)
 end
 if c.method=="crate" or c.method=="takeweapons" or c.method=="cancelcrate" then
  if not crate then return snapshot("Weapons crate unavailable. No charge.","error") end
  if c.method=="crate" then return crate.request(a[1],a[2],a[3]) end
  if c.method=="cancelcrate" then return crate.cancel() end
  local no=guard.run(function() return crate.take(a[1]) end);return snapshot(no,no and "error" or nil)
 end
 if c.method=="outfit" or c.method=="takeoutfit" or c.method=="canceloutfit" then
  if not wardrobe then return snapshot("Outfit crate unavailable. No charge.","error") end
  if c.method=="outfit" then return wardrobe.request(a[1],a[2],a[3]) end
  if c.method=="canceloutfit" then return wardrobe.cancel() end
  local no=guard.run(function() return wardrobe.take() end);return snapshot(no,no and "error" or nil)
 end
 if c.method=="changepickup" then return change_pickup(order,a[1]) end
 if c.method=="clearmap" or c.method=="showmap" then
  local o=order
  if not o and c.method=="clearmap" and MAP_ENABLED and delivery_marker and free_roam() then
   retired_marker_failed=false;marker_remove_attempts=0;changed()
   return snapshot("Removing previous rental pin. Manual GPS is unchanged.")
  end
  if not MAP_ENABLED or not o or not o.paid or not o.site or not free_roam() or o.onboard or o.phase=="relocating" or o.phase=="uncertain" or o.phase=="pending" then return snapshot("Map controls unavailable.","error") end
  o.marker_attempts=0;o.marker_failed=false;o.hide_tries=0;o.old_marker_attempts=0;retired_marker_failed=false;marker_remove_attempts=0
  if c.method=="showmap" then
   o.marker_hidden=false;changed();return snapshot("Map pin requested.")
  end
  o.marker_hidden=true;changed()
  return snapshot("Map pin will be hidden. Manual GPS is unchanged.")
 end
 -- Reject stale Phone Kit pages that still send the old GPS RPC.
 -- No caller can create, move or clear player waypoints. Only the extraction reads one.
 if c.method=="gps" then
  log("GPS BLOCKED | native waypoint safety lock")
  return snapshot("In-app GPS disabled for stability. Use Locate pickup and set your destination on the map.","error")
 end
 if c.method=="locate" then
  local o=order
  if not o or not o.paid or not free_roam() or o.phase=="relocating" or o.phase=="uncertain" or o.phase=="pending" then return snapshot("No available rental to locate.","error") end
  if o.phase=="active" and (o.onboard or player_onboard(o)==true) then return snapshot("You are already in your rental.","error") end
  local q=o.phase=="active" and live_position(o) or (o.phase~="active" and o.point)
  if not q then return snapshot("Vehicle position unavailable.","error") end
  -- Read-only locate: only coordinates and a distance/bearing calculation.
  local p,reason=player(false)
  if not p then return snapshot(reason or "Position unavailable.","error") end
  local metres=math.floor(dist(p,q)+0.5)
  local distance=metres>=1000 and string.format("%.1f km",metres/1000) or tostring(metres).." m"
  local result=snapshot()
  result.location={id=o.v.id,phase=o.phase,site=o.site and o.site.name,distance=distance,
   marker=delivery_marker~=nil and marker_owner==o and not o.marker_failed,
   bearing=(function() local angle=math.deg(math.atan2(q.x-p.x,q.y-p.y));return ({"N","NE","E","SE","S","SW","W","NW"})[math.floor((angle+382.5)%360/45)+1] end)()}
  local pin=result.location.marker and not o.marker_hidden
  result.message=(pin and "Follow the pickup pin. Set GPS manually on the map." or (MAP_ENABLED and "Map pin hidden or unavailable." or "Map markers disabled (diagnostic mode).")).." "..distance.." "..result.location.bearing.."."
  log("LOCATE ONLY | "..o.v.id.." | "..distance.." | route=false")
  return result
 end
 if c.method=="retry" then
  if order and order.phase=="failed" and order.paid and not storage_locked then assign() end;return snapshot()
 end
end
local elapsed,map_elapsed,last_remaining=0,0,-1
local gate,clock_elapsed,restore_elapsed=0,0,1
local active_poll={relocating=0.5,paying=0.25,paid=0.25,assigned=0.25,loading=0.25,pending=0.25,active=2}
local startup_reported=false
local stale_tries=0
-- Read only. Tells a phone that no longer opens from an app that no longer answers.
local phone_was=nil
local function trace_phone()
 local phone=type(vise.gameui)=="table" and vise.gameui.phone
 if type(phone)~="table" or type(phone.is_open)~="function" then return end
 local ok,open=pcall(phone.is_open)
 if ok and type(open)=="boolean" and open~=phone_was then phone_was=open;log("PHONE | "..(open and "open" or "closed")) end
end
-- One service, on its own: an error in one never stops the others.
local function run_service(service,dt)
 if not service then return end
 local fine,trouble=pcall(service.step,dt)
 if fine then return end
 if scan_set then pcall(N,"ITEMSETS::DESTROY_ITEMSET",scan_set);scan_set=nil end
 pcall(service.failed_step,trouble)
end
local function run_order(step)
 if order.phase=="paying" then verify_payment(step) else advance(step) end
end
-- What the police know is only shown in the app, and every request from the app reads it
-- again before it answers. With the app closed, only the log uses it.
local POLICE_IDLE=5
local police_age=POLICE_IDLE -- the first read comes at once
vise.on_tick(function(dt)
 mission=nil
 dt=math.max(0,math.min(2,tonumber(dt) or 0))
 first_frame(dt)
 hub.frame(dt)
 guard.frame(dt)
 if road.lock and road.lock.gate then
  local fine,trouble=pcall(road.lock.frame,dt)
  if not fine then road.lock.gate=nil;log("RENTAL LOCK ERROR | "..tostring(trouble)) end
 end
 gate=gate+dt
 -- Short steps, close together, only while a free place is being searched.
 local searching=order and order.phase=="assigned" and (order.probe=="zone" or order.site~=nil and order.site.near==true)
 if not queued and gate<((searching or lift and lift.fast() or crate and crate.fast() or wardrobe and wardrobe.fast() or outfits and outfits.job) and 0.05 or 0.25) then return end
 dt=gate;gate=0;remaining=math.max(0,remaining-dt)
 restore_elapsed=restore_elapsed+dt
 if not storage_read and restore_elapsed>=1 then restore_elapsed=0;restore() end
 if storage_read then wipe.restore();if lift then lift.restore() end;if crate then crate.restore() end;if wardrobe then wardrobe.restore() end end
 trace_phone()
 if not zone.measured then zone.measure() end
 if not startup_reported and storage_read and vise.native.available() then
  startup_reported=true
  local ok,reason,mode=readiness()
  log("CAPABILITIES | "..tostring(ok).." | "..tostring(mode or reason))
  log("COMPATIBILITY | map="..tostring(has_native("MAP::BLIP_ADD_FOR_COORDS") and has_native("MAP::GET_BLIP_COORDS") and has_native("MAP::REMOVE_BLIP"))..
   " | waypoint=disabled (native GPS safety lock)"..
   " | tracker="..tostring(has_native("VEHICLE::_GET_CURRENT_MOD_ITEM_IN_SLOT_ON_VEHICLE") and has_native("VEHICLE::_REMOVE_MOD_ITEM_FROM_VEHICLE"))..
   " | no forced vehicle deletion".." | resolver only; no test spawn or waypoint")
 end
 local rpc_work=false
 if queued then
  local c=queued;rpc_work=c.method~="status";queued=nil;local ok,r=pcall(request,c)
  if not ok then
   log("RPC ERROR | "..tostring(r))
   if order and (order.phase=="paying" or order.phase=="pending") then fail("Operation uncertain. Check the log.",true) end
   r=snapshot("Native error. See vise.log.","error")
  end
  if c.method~="status" then
   log("RPC | "..c.method.." | "..tostring(r.state).." | "..tostring(r.order and r.order.phase or "none").." | "..tostring(r.message or ""))
  end
  answer(c,r)
  if guard.leave then guard.leave=nil;guard.close("action") end
 end
 -- Whatever happens to the rental (ended, mission, error), its car is shown again.
 if road.veiled then
  road.veiled.t=road.veiled.t+math.min(dt,0.25)
  if road.veiled.t>=8 or order~=road.veiled.o or not order.police or storage_locked then pcall(road.unveil,"early") end
 end
 if not rpc_work then
  local done,problem=pcall(wipe.step,dt)
  if not done then
   log("WANTED ERROR | "..tostring(problem))
   if wipe.job then
    local paid=wipe.job.stage=="paid" or wipe.job.bank~=nil
    wipe.finish(paid and "Check your balance: the fee could not be confirmed." or "The wanted level could not be cleared. No charge.",not paid)
   end
  end
  if road.lock and #road.lock.cars>0 then
   local fine,trouble=pcall(road.lock.step,dt)
   if not fine then log("RENTAL LOCK ERROR | "..tostring(trouble)) end
  end
  if update then
   local fine,trouble=pcall(update.step,dt)
   if not fine then log("SERVICE OFF | update notice | "..tostring(trouble));update=nil end
  end
  run_service(lift,dt);run_service(outfits,dt);run_service(crate,dt);run_service(wardrobe,dt)
 end
 map_elapsed=math.min(3,map_elapsed+dt)
 local map_work=false
 if (order or delivery_marker) and map_elapsed>=(order and order.phase=="active" and 0.5 or 0.75) and not rpc_work then
  map_elapsed=0
  if order and not storage_locked then
   local ok,r=pcall(sync_marker,order)
   if ok then map_work=r==true else order.marker_failed=true;changed();log("MAP MARKER ERROR | "..tostring(r)) end
  elseif not order and delivery_marker and not retired_marker_failed then
   map_work=true
   local ok,removed=pcall(remove_delivery_marker)
   if not ok or not removed then
    -- Do not let a stale map pin block purchases or spin forever.
    stale_tries=stale_tries+1
    if stale_tries>=PIN_TRIES then stale_tries=0;retired_marker_failed=true;log("OLD MAP PIN CLEANUP UNCONFIRMED | no rental") end
   end
  end
 end
 local interval=order and not storage_locked and (order.phase=="active" and (order.police and 0.1 or order.tracker_stage and 0.25) or searching and 0.05 or active_poll[order.phase])
 if interval then
  elapsed=elapsed+dt
  if elapsed>=interval and not map_work and not rpc_work then
   local step=elapsed;elapsed=0
   local ok,e=pcall(run_order,step)
   if not ok then
    if scan_set then pcall(N,"ITEMSETS::DESTROY_ITEMSET",scan_set);scan_set=nil end
    log("NATIVE ERROR | "..tostring(e))
    if order.phase=="active" then
     order.message="Native verification unavailable. See vise.log.";storage_locked=true;changed()
    else fail("Native error. See vise.log.",order.phase=="paying" or order.phase=="pending") end
   end
  end
 else elapsed=0 end
 clock_elapsed=clock_elapsed+dt
 if clock_elapsed>=1 then
  police_age=police_age+clock_elapsed;clock_elapsed=0
  if phone_up() or police_age>=POLICE_IDLE then police_age=0;pcall(wipe.read) end
  local left=remaining>0 or cooldown_until>0
  if left then
   local n=cooldown()
   if n==0 then cooldown_until=0;remaining=0 end
   if (n==0)~=(last_remaining==0) then last_remaining=n;changed() end
  end
 end
 if dirty and storage_read then dirty=false;fees.read();pcall(vise.events.emit,"phone_kit.to_page",{name="cia_services_status",v=snapshot()}) end
end)
if type(vise.on_unload)=="function" then vise.on_unload(function(reason)
 -- The game is closing: this is not a script tick, so no native may run.
 if reason=="shutdown" then return end
 mission=nil
 if order then cleanup(order) end
 wipe.unhush()
 pcall(road.unveil,"unload")
 if road.lock then road.lock.unload() end
 if lift then lift.unload() end
 if crate then crate.unload() end
 if wardrobe then wardrobe.unload() end
 if outfits then outfits.unload() end
 remove_delivery_marker()
end) end
log("CIA "..RELEASE.." | fees 1500-45000 by balance (20000/50000/100000/150000/300000/500000/1000000) | 300s | 16 outdoor pickup points / "..#sites.." | fleet 180m | automatic assignment | map profile="..(LOGO_PIN and "logo" or MAP_ENABLED and "standard-native" or "off").." (manual player GPS only; native waypoint calls disabled; custom style on the pin only; session rentals) | latest rental only; previous vehicles remain | no forced entity deletion | no forced collision | GameUI="..tostring(ui_ok))
