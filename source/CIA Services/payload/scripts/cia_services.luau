-- CIA Services | CIA Services 1.0.0-rc18 | mode solo.
local MODELS={
    ["buzzard"]={id="buzzard",name="Bottcher Buzzard",hash="0x964E35F77D2E6F77",kind="heli",pilot=true}, -- vise-validate: model-hash
    ["shamal"]={id="shamal",name="Buckingham Shamal",hash="0xA12D0ADFB58E0BC1",kind="jet",pilot=true}, -- vise-validate: model-hash
    ["apc"]={id="apc",name="Hauners APC",hash="0x3E44C05A19E2EBBD",kind="ground",pilot=true}, -- vise-validate: model-hash
    ["lazer"]={id="lazer",name="Hauners P-996 LAZER",hash="0x6C0088BE0B1440A1",kind="jet",pilot=true}, -- vise-validate: model-hash
    ["rhino"]={id="rhino",name="Hauners Rhino Tank",hash="0x833F7939ECB6A4E3",kind="ground",pilot=true}, -- vise-validate: model-hash
    ["nimbus"]={id="nimbus",name="Lapwing Nimbus",hash="0xE083106878133705",kind="jet",pilot=true}, -- vise-validate: model-hash
    ["dodo"]={id="dodo",name="Mammoth Dodo",hash="0xAFBE251620DAF34D",kind="plane",pilot=true}, -- vise-validate: model-hash
}
local APP="cia-services"
local function log(s) vise.log("[CIA_SERVICES] "..tostring(s)) end
local ui_ok,UI=pcall(require,"game_ui")
local CONTACT="CIA Services"
local RELEASE="1.0.0-rc18"
local PRICES={rhino=5000,lazer=4000,buzzard=3000,apc=2000,shamal=2000,nimbus=2000,dodo=2000}
local function price(v) return PRICES[v.id] end
local JOURNAL="vip_delivery_purchase_v7"
-- The standard profile uses only the native coordinate marker from WorldNav.
-- Missing or invalid profile fails closed (no map calls).
local profile_ok,map_profile=pcall(require,"cia_services_map_profile")
local MAP_ENABLED=profile_ok and map_profile=="standard"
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
 ["PED::IS_PED_IN_VEHICLE"]="h,h,b,b,b->b",
 ["MAP::BLIP_ADD_FOR_COORDS"]="u32,v3->i32",
 ["MAP::DOES_BLIP_EXIST"]="i32->b",
 ["MAP::GET_BLIP_COORDS"]="i32->v3",
 ["MAP::REMOVE_BLIP"]="buf->",
 ["VEHICLE::SET_VEHICLE_IS_WANTED"]="h,b->",
 ["VEHICLE::SET_VEHICLE_ALARM"]="h,b->",
 ["VEHICLE::_SET_VEHICLE_ALARM_TIME"]="h,i32->",
 ["VEHICLE::_GET_CURRENT_MOD_ITEM_IN_SLOT_ON_VEHICLE"]="h,u32->u32",
 ["VEHICLE::_IS_MOD_INSTALLED_ON_VEHICLE"]="h,u32->b",
 ["VEHICLE::_REMOVE_MOD_ITEM_FROM_VEHICLE"]="h,u32->",
 ["VEHICLE::SET_VEHICLE_IS_STOLEN"]="h,b->",
 ["VEHICLE::SET_VEHICLE_INFLUENCES_WANTED_LEVEL"]="h,b->",
 ["INTERIOR::GET_INTERIOR_AT_COORDS"]="v3->i32",
 ["MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD"]="v3,buf,buf->b",
 ["ENTITY::IS_ENTITY_DEAD"]="h->b",

 ["PLAYER::GET_PLAYER_PED"]="i32->h",["ENTITY::DOES_ENTITY_EXIST"]="h->b",["ENTITY::GET_ENTITY_COORDS"]="h,b->v3",["ENTITY::GET_ENTITY_MODEL"]="h->u64",["ENTITY::GET_ENTITY_HEADING"]="h->f32",
 ["PED::IS_PED_IN_ANY_VEHICLE"]="h,b,b,b->b",["VISE::_IS_MISSION_ACTIVE"]="->b",["STREAMING::IS_MODEL_VALID"]="u64->b",["STREAMING::IS_MODEL_A_VEHICLE"]="u64->b",
 ["STREAMING::REQUEST_MODEL"]="u64->",["STREAMING::HAS_MODEL_LOADED"]="u64->b",["STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED"]="u64->",
 ["VISE::_CREATE_VEHICLE"]="u64,v3,f32->i32",["VISE::_CREATE_VEHICLE_TRACKED"]="u64,v3,f32->u32",["VISE::_CREATE_RESULT"]="u32->i32,h",["VISE::_CREATE_RELEASE"]="u32->",
 ["VISE::_BANK_DEBIT"]="i64->i64",["VISE::_GET_BANK_BALANCE"]="u32->i64",["VISE::_ADD_CASH"]="u32,i64->i64",
 ["ITEMSETS::CREATE_ITEMSET"]="b->u64",["ITEMSETS::IS_ITEMSET_VALID"]="u64->b",["ENTITY::_GET_ENTITIES_NEAR_POINT"]="v3,f32,u64,i32->i32",["ITEMSETS::GET_ITEMSET_SIZE"]="u64->i32",["ITEMSETS::DESTROY_ITEMSET"]="u64->",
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
local STANDARD_STYLE=0x85C4987B -- WorldNav.BLIP_STYLE_WAYPOINT (built-in style, not a GPS route)
local marker_pos=nil
local marker_verified=false
local marker_remove_attempts=0
local marker_absent=0
-- Pin removal is bounded: about 12 to 18 s of attempts, then the app reports it.
local PIN_TRIES=24
local can_order={active=true,paid=true,assigned=true,loading=true,failed=true}
local function changed() revision=revision+1;dirty=true end
local function N(n,...)
 local r=table.pack(pcall(vise.native.call,n,assert(sig[n]),...))
 if not r[1] then error(n.." : "..tostring(r[2]),0) end
 return table.unpack(r,2,r.n)
end
local function valid(h) return type(h)=="string" and vise.native.handle_valid(h) end
local function finite(n) return type(n)=="number" and n==n and math.abs(n)<math.huge end
local function dist(a,b) return math.sqrt((a.x-b.x)^2+(a.y-b.y)^2) end
local function free_roam()
 if not vise.native.available() then return false,"Native functions unavailable" end
 if type(vise.story)=="table" and type(vise.story.is_mission_active)=="function" then
  local ok,res=pcall(vise.story.is_mission_active)
  if ok and type(res)=="boolean" then return not res,res and "Mission active" or nil end
 end
 local ok,res=pcall(N,"VISE::_IS_MISSION_ACTIVE")
 if not ok or type(res)~="boolean" then return false,"Mission status unavailable" end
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
 local record={version=15,id=o.v.id,phase=o.phase,paid=o.paid==true,site=o.site and o.site.id or nil,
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
local function choose(p,v,excluded)
 local best,d
 for _,s in ipairs(sites) do if not retired_sites[s.id] and (not excluded or not excluded[s.id]) and s.interior==0 and ((v.kind=="ground" and s.ground_vehicle) or (v.kind~="ground" and s[v.kind])) then local ds=dist(p,s);if not best or ds<d then best,d=s,ds end end end
 return best,d
end
local function clear_area(p,radius)
 scan_set=N("ITEMSETS::CREATE_ITEMSET",true)
 if type(scan_set)~="string" or scan_set:match("^0x0+$") then scan_set=nil;return false end
 if N("ITEMSETS::IS_ITEMSET_VALID",scan_set)~=true then scan_set=nil;return false end
 N("ENTITY::_GET_ENTITIES_NEAR_POINT",p.x,p.y,p.z,radius,scan_set,2)
 local count=N("ITEMSETS::GET_ITEMSET_SIZE",scan_set)
 N("ITEMSETS::DESTROY_ITEMSET",scan_set);scan_set=nil
 log("PICKUP AREA COUNT | "..tostring(count).." | radius="..tostring(radius))
 return count==0
end
local function radius(v) return v.kind=="jet" and 26 or v.kind=="ground" and 8 or 18 end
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
 if type(hash)~="string" or hash:upper()~=o.v.hash:upper() then return nil end
 local x,y,z=N("ENTITY::GET_ENTITY_COORDS",h,true)
 if finite(x) and finite(y) and finite(z) then return {x=x,y=y,z=z} end
end
-- The actual rented entity, not just any vehicle occupied by the player.
local function player_onboard(o)
 if not valid(o.handle) or not has_native("PED::IS_PED_IN_VEHICLE") then return nil end
 -- Never hand a despawned vehicle to the seat query.
 if N("ENTITY::DOES_ENTITY_EXIST",o.handle)~=true then return nil end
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
local function sync_marker(o)
 -- Keep the previous marker during an unconfirmed payment; once paid,
 -- remove it separately. Marker cleanup never gates payment or delivery.
 if not o or not o.paid or not o.site or not o.point then return false end
 local wanted,q
 if o.phase=="active" then
  if o.age<0.5 then return false end
  local q_live=live_position(o);if not q_live then return false end
  local aboard=player_onboard(o)
  if aboard~=nil and aboard~=o.onboard then
   o.onboard=aboard;o.marker_failed=retired_marker_failed;o.marker_attempts=0;o.hide_tries=0;changed()
   log("MAP BOARDING | "..o.v.id.." | "..tostring(aboard))
  end
  -- In RC3 the actual game returned "the game made no blip" for entity blips.
  -- Use the proven coordinate API, updating only after meaningful movement.
  wanted="vehicle_coords";q=q_live
 elseif o.phase=="assigned" or o.phase=="loading" or o.phase=="pending" or o.phase=="failed" then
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
  if marker_owner==o and marker_site==o.site.id and marker_pos and dist(q,marker_pos)<20 and math.abs(q.z-marker_pos.z)<5 then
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
 log("MAP NATIVE ADD BEGIN | "..o.v.id.." | "..o.site.id)
 local ok,id=pcall(N,"MAP::BLIP_ADD_FOR_COORDS",STANDARD_STYLE,q.x,q.y,q.z)
 local err=not ok and id or "native marker unavailable"
 if not ok then id=nil end
 if type(id)=="number" and id>0 then
  delivery_marker,marker_kind,marker_site,marker_pos,marker_owner=id,wanted,o.site.id,q,o
  marker_verified=marker_exists(id)==true;marker_remove_attempts=0
  o.marker_attempts=0
  log((wanted=="vehicle_coords" and "MAP VEHICLE" or "MAP PICKUP").." | "..o.v.id.." | "..o.site.id.." | "..id);changed()
 else marker_error(o,err) end
 return true
end
local function notify(body)
 if ui_ok and UI.hud and type(UI.hud.show)=="function" then pcall(UI.hud.show,"toast","",CONTACT.." : "..body,{seconds=6}) end
end
local function snapshot(message,state)
 local r={release=RELEASE,revision=revision,state=state or "ok",creationMode=last_mode,message=message or storage_reason or (order and order.message) or last_message,cooldown=cooldown(),locked=storage_locked or not storage_read,sites=16,mapMode=MAP_ENABLED and "standard" or "off"}
 r.canOrder=not r.locked and (not order or can_order[order.phase]==true)
 r.staleMarker=delivery_marker~=nil and (not order or (order.paid and marker_owner~=order))
 if order then
  local o=order;r.order={token=o.token,id=o.v.id,name=o.v.name,phase=o.phase,price=o.amount,paid=o.paid==true,site=o.site and o.site.name or nil,siteId=o.site and o.site.id or "",marker=delivery_marker~=nil and marker_owner==o and marker_site==(o.site and o.site.id),markerFailed=o.marker_failed==true,oldMarker=delivery_marker~=nil and marker_owner~=o,markerHidden=o.marker_hidden==true,canChangePickup=(o.phase=="assigned" or o.phase=="failed") and not o.handle and not o.req,onboard=o.onboard==true,trackersClear=o.trackers_clean,operationError=o.operation_error,canOrder=can_order[o.phase]==true,canEnd=o.paid==true and can_order[o.phase]==true}
  r.bank=o.after_bank
 end
 return r
end
local function reserve_retired_site(o)
 if o and o.site and o.handle then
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

local function assign(selected)
 local o=order;if not o or not o.paid or storage_locked or (o.phase~="paid" and o.phase~="failed") then return end
 local ready,why=readiness();if not ready then
  if o.message~=why then o.message=why;changed();log("WAITING | "..why) end
  return
 end
 local p,reason=player(false);if not p then local msg=reason or "Player unavailable";if o.message~=msg then o.message=msg;changed() end;return end
 o.site=selected or ((o.site and o.site.interior==0 and not retired_sites[o.site.id]) and o.site or choose(p,o.v));if not o.site then o.message="No compatible pickup point";changed();return end
 o.phase="assigned";o.age=0;o.delivery_wait=0.5
 o.point={x=o.site.x,y=o.site.y,z=o.site.z,heading=o.site.heading}
 o.probe=nil;o.scan_pause=0;o.block_reason=nil;o.marker_failed=false;o.marker_attempts=0;o.hide_tries=0
 o.settle=0;o.last_pos={x=p.x,y=p.y};o.pos_age=0;o.queue_busy=0
 o.message="Pickup reserved. Collect your vehicle at any time."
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
  o.paid=true;o.after_bank=b.bank;o.phase="paid";o.age=0;o.message="Rental paid. Selecting pickup point.";start_cooldown()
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
local gz,normal=nil,nil
local function ground_ok(o)
 local s=o.site
 if not gz then gz=buffer.create(4);normal=buffer.create(16) end
 log("TRACE | GROUND BEGIN | "..s.id)
 local result=N("MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD",s.x,s.y,s.survey_z+2,gz,normal)
 log("TRACE | GROUND END | "..tostring(result))
 if result~=true then return false,"Ground not loaded" end
 local h,nz=buffer.readf32(gz,0),buffer.readf32(normal,8)
 if not finite(h) or not finite(nz) or nz<0.92 or math.abs(h-s.ground)>0.75 then return false,"Ground height or slope differs from survey" end
 return true
end
local function interior_ok(o)
 local s=o.site
 log("TRACE | INTERIOR BEGIN | "..s.id)
 local interior=N("INTERIOR::GET_INTERIOR_AT_COORDS",s.x,s.y,s.survey_z)
 log("TRACE | INTERIOR END | "..tostring(interior))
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
local function proximity(o,p)
 if not p then return "Player position unavailable" end
 local q=o.point;local d=dist(p,q)
 local reach=180
 if d>reach or math.abs(p.z-q.z)>12 then return "Approach the assigned pickup (recommended 150-180 m, at ground level)" end
 if d<radius(o.v)+3 then return string.format("Move at least %.0f m away from the pickup point",radius(o.v)+3) end
 return nil
end
local function blocked(o,reason,pause)
 o.probe=nil;o.scan_pause=pause or 2
 if o.block_reason~=reason then
  o.block_reason=reason;o.message=reason=="Pickup point occupied" and "Pickup occupied. Wait for traffic to clear or change pickup for free." or (reason..". Retrying the same location.");changed()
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
local function candidate(o,p)
 local reason=proximity(o,p)
 if reason then blocked(o,reason,0.75);return end
 if o.site.interior~=0 then blocked(o,"Indoor pickup point disabled");return end
 local q=o.point
 if not o.probe then
  log(string.format("TRACE | SECTOR NEARBY | %s | %s | %.1f m",o.site.id,o.v.id,dist(p,q)));o.probe="ground"
 end
 if o.probe=="ground" then
  local good,why=ground_ok(o);if not good then blocked(o,why);return end
  o.probe="interior";return
 end
 if o.probe=="interior" then
  local good,why=interior_ok(o);if not good then blocked(o,why);return end
  o.probe="clear";return
 end
 log("TRACE | AREA SCAN BEGIN | "..o.site.id)
 local clear=clear_area(q,radius(o.v));log("TRACE | AREA SCAN END | "..tostring(clear))
 if not clear then blocked(o,"Pickup point occupied");return end
 o.probe=nil;o.block_reason=nil;o.phase="loading";o.age=0;o.requested=true;o.message="Pickup clear. Loading vehicle.";changed()
 log(string.format("FIXED PICKUP | %s | %.3f %.3f %.3f | H=%.6f",o.site.id,q.x,q.y,q.z,q.heading))
 log("TRACE | MODEL REQUEST BEGIN | "..o.v.id)
 N("STREAMING::REQUEST_MODEL",o.v.hash);log("TRACE | MODEL REQUEST END | "..o.v.id)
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
   if valid(h) and not seen[h] and N("ENTITY::DOES_ENTITY_EXIST",h)==true and N("ENTITY::IS_ENTITY_A_VEHICLE",h)==true then
    seen[h]=true
    local model=N("ENTITY::GET_ENTITY_MODEL",h)
    local x,y,z=N("ENTITY::GET_ENTITY_COORDS",h,true)
    if type(model)=="string" and model:upper()==o.v.hash:upper() and finite(x) and finite(y) and finite(z) and dist(p,{x=x,y=y})<=8 and math.abs(p.z-z)<=5 then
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
 local hash=N("ENTITY::GET_ENTITY_MODEL",h)
 return type(hash)=="string" and hash:upper()==o.v.hash:upper()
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
   if not ok or installed~=false then verified=false end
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
local function delivered(o,h)
 if not same_vehicle(o,h) then fail("Vehicle creation not confirmed.",true);return end
 o.handle=h;cleanup(o);o.phase="active";o.age=0;o.message="Vehicle ready. End tracking from this app."
 if not persist(o) then return end
 o.marker_failed=retired_marker_failed;o.marker_attempts=0
 authorize_rental(o,h)
 -- Bounded post-spawn passes match the trainer staging. Strip once now
 -- and then recheck on subsequent ticks; no repeating law flag changes.
 o.tracker_stage=1;o.tracker_elapsed=0
 strip_trackers(o,h,0)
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
 if cooldown()>0 then
  local t=cooldown()
  return snapshot(string.format("Next rental available in %d:%02d. No charge.",math.floor(t/60),t%60),"busy")
 end
 local v=MODELS[id]
 if not v or confirmation~="CONFIRM_RENT_RC16" or tonumber(quoted)~=price(v) then return snapshot("Invalid or outdated price. No charge.","error") end
 if order and not can_order[order.phase] then return snapshot("Another rental operation is in progress. No charge.","busy") end
 local ready,reason=readiness();if not ready then return snapshot(reason..". No charge.","error") end
 local p,why=player(false);if not p then return snapshot((why or "Player unavailable")..". No charge.","error") end
 -- The current pickup is always excluded, even if its vehicle has moved.
 -- New rental never waits for a previous entity or marker to disappear.
 refresh_retired_sites(p)
 local excluded={}
 if order and order.site then excluded[order.site.id]=true end
 local chosen=choose(p,v,excluded)
 if not chosen then return snapshot("No different compatible pickup confirmed free. Approach a previously used site after clearing it, then try again. No charge.","error") end
 if not model_ok(v) then return snapshot("Vehicle model unavailable. No charge.","error") end
 if order then log("NEW RENTAL | "..order.v.id.." -> "..v.id.." | new pickup "..chosen.id.." | no vehicle deletion") end
 return begin_payment(v,chosen)
end
local function monitor(o,dt)
 if o.phase~="active" then return end
 if o.tracker_stage then tracker_tick(o,dt) end
 if not same_vehicle(o,o.handle) then
  o.missing=(o.missing or 0)+1
  if o.missing>=3 then end_rental("ended","Vehicle no longer present. Rental ended.") end
 elseif N("ENTITY::IS_ENTITY_DEAD",o.handle)==true then end_rental("destroyed","Vehicle destroyed. Rental ended.")
 else o.missing=0 end
end
local function advance(dt)
 local o=order;if not o or storage_locked or not o.paid or o.phase=="failed" or o.phase=="uncertain" then return end
 if o.phase=="paid" then assign();return end
 if not free_roam() then return end
 o.age=o.age+dt
 if o.phase=="relocating" then advance_pickup_change(o);return end
 if o.phase=="active" then monitor(o,dt);return end
 if not o.site then return end
 if o.phase=="assigned" then
  o.delivery_wait=math.max(0,(o.delivery_wait or 0)-dt)
  if o.delivery_wait>0 then return end
  local p=player(false)
  if settling(o,p,dt) then o.probe=nil;return end
  if (o.scan_pause or 0)>0 then o.scan_pause=o.scan_pause-dt;return end
  candidate(o,p);return
 end
 if o.phase=="loading" then
  local p=player(false)
  local reason=settling(o,p,dt) and "Waiting for the area to load" or proximity(o,p)
  if reason then cleanup(o);o.phase="assigned";blocked(o,reason,0.75);changed();return end
  if o.age>20 then fail("Loading timed out. Retry at no extra charge.",false);return end
  if N("STREAMING::HAS_MODEL_LOADED",o.v.hash)~=true then return end
  log("TRACE | PRE-SPAWN AREA BEGIN | "..o.site.id)
  local free=clear_area(o.point,radius(o.v));log("TRACE | PRE-SPAWN AREA END | "..tostring(free))
  if not free then cleanup(o);o.phase="assigned";blocked(o,"Pickup point occupied");changed();return end
  local q=o.point;o.mode=creation_mode()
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
   if r==0 or r==-1 then fail("Creation refused. Retry at no extra charge.",false) elseif r~=1 then fail("Creation uncertain. Do not pay again.",true) end
  else
   log("TRACE | TRACKED SPAWN BEGIN | "..o.v.id.." | "..o.site.id)
   local req=N("VISE::_CREATE_VEHICLE_TRACKED",o.v.hash,q.x,q.y,q.z,q.heading)
   if type(req)~="number" or req<0 then fail("Creation uncertain.",true) elseif req==0 then fail("Creation refused. Retry at no extra charge.",false) else o.req=req;log("CREATION | "..req) end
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
  elseif state==3 then fail("Creation failed. Retry at no extra charge.",false)
  elseif state~=1 or o.age>30 then fail("Creation uncertain. Do not pay again.",true) end
 end
end
local methods={status=true,rent=true,dispatch=true,gps=true,locate=true,retry=true,changepickup=true,clearmap=true,showmap=true,endrental=true,["return"]=true}
local function answer(c,r) vise.events.emit("phone_kit.reply",{id=c.id,ok=true,v=r}) end
vise.events.on("phone_kit.call",function(c)
 if type(c)~="table" or c.app~=APP or c.id==nil or type(c.fn)~="string" then return end
 local method=c.fn:match("^cia%.services%.(%w+)$");if not methods[method] then return end
 if queued then answer(c,snapshot("Service busy.","busy")) else queued={id=c.id,method=method,args=c.args} end
end)
local function request(c)
 local a=type(c.args)=="table" and c.args or {}
 if c.method=="status" then return snapshot() end
 if c.method=="rent" then return rent(a[1],a[2],a[3]) end
 if c.method=="endrental" then return end_current_rental(a[1],a[2]) end
 if c.method=="return" then return snapshot("Legacy return disabled. Use End rental in the updated app.","error") end
 if c.method=="dispatch" then
  if storage_locked or not order or not order.paid then return snapshot("No paid rental available.","error") end
  log("APP REQUEST | "..order.v.id.." | "..order.phase)
  if order.phase=="paid" or order.phase=="failed" then assign() end
  return snapshot()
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
 -- No caller can create, read or clear player waypoints from this release.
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
local active_poll={relocating=0.5,paying=0.25,paid=0.25,assigned=0.5,loading=0.25,pending=0.25,active=2}
local startup_reported=false
local stale_tries=0
vise.on_tick(function(dt)
 dt=math.max(0,math.min(2,tonumber(dt) or 0))
 gate=gate+dt
 if not queued and gate<0.25 then return end
 dt=gate;gate=0;remaining=math.max(0,remaining-dt)
 restore_elapsed=restore_elapsed+dt
 if not storage_read and restore_elapsed>=1 then restore_elapsed=0;restore() end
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
 local interval=order and not storage_locked and (order.phase=="active" and order.tracker_stage and 0.25 or active_poll[order.phase])
 if interval then
  elapsed=elapsed+dt
  if elapsed>=interval and not map_work and not rpc_work then
   local step=elapsed;elapsed=0
   local ok,e=pcall(function()
    if order.phase=="paying" then verify_payment(step) else advance(step) end
   end)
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
  clock_elapsed=0
  local left=remaining>0 or cooldown_until>0
  if left then
   local n=cooldown()
   if n==0 then cooldown_until=0;remaining=0 end
   if (n==0)~=(last_remaining==0) then last_remaining=n;changed() end
  end
 end
 if dirty and storage_read then dirty=false;pcall(vise.events.emit,"phone_kit.to_page",{name="cia_services_status",v=snapshot()}) end
end)
if type(vise.on_unload)=="function" then vise.on_unload(function(reason)
 -- The game is closing: this is not a script tick, so no native may run.
 if reason=="shutdown" then return end
 if order then cleanup(order) end
 remove_delivery_marker()
end) end
log("CIA "..RELEASE.." | rental prices 5000/4000/3000/2000 | 300s | 16 outdoor pickup points / "..#sites.." | fleet 180m | automatic assignment | map profile="..(MAP_ENABLED and "standard-native" or "off").." (manual player GPS only; native waypoint calls disabled; custom sprites/styles disabled; session rentals) | latest rental only; previous vehicles remain | no forced entity deletion | no forced collision | GameUI="..tostring(ui_ok))
