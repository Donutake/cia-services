-- CIA Services | emergency extraction: a helicopter and its pilot come for the player,
-- then fly to the GPS point the player set on the map. Loaded by cia_services.luau, which
-- hands over its own checked helpers in C. No player teleport or deletion. The player's GPS
-- point is read, never set, moved or cleared.
--
-- The whole flight is scripted: always the same pilot, who only sits at the controls, and
-- a helicopter that neither the game's physics nor its pilots move. It is held still and
-- put a little further on every frame, always level, as VISE's own menu moves a vehicle.
-- The game's pilot orders (TASK_HELI_MISSION) and a velocity set over them made it tumble:
-- they are only used when this VISE lacks what the scripted flight needs.
-- It lands on a road of the game's own road network or on clear open ground.
-- The player is a passenger: the doors are locked
-- and the game's own "enter vehicle" button is off next to it.
-- The fee is taken once the player has been carried, never before.
--
-- The call is never refused for lack of room: the helicopter lands at the nearest free
-- place, up to 140 m away, or else hovers over the lowest obstacles beside the player.
-- The game has no known native to climb a cable into a helicopter (only to rappel down),
-- so from a hover the player is put straight into a seat.
return function(C)
local N,log=C.N,C.log
local NONE=string.rep("\0",16)
local HELI="0x964E35F77D2E6F77" -- vise-validate: model-hash
local PILOT="0x6CDD53B4F85A54FC" -- vise-validate: model-hash
local L={DELAY=600,KEY="cia_extraction_v1",fees={2500,3500,5000,8000,10500,13500,16500,20000},ready_at=0,remaining=0,
 NEAR=200,HOLD=180,CRUISE=45,UP=70,REACH=260,pin_wait=0,
 rings={20,26,34,44,56,70,85,100,120,140},
 -- The space kept free: the helicopter, its rotor, and a little more.
 shape={long=8,wide=7,gap=1,heights={0.8,2,3.5},above=12,flat=0.8},
 -- Along a road: a little narrower, so that a street is enough.
 road={long=8,wide=6,gap=1,heights={0.8,2,3.5},above=12,flat=0.8}}
for n,s in pairs({
 ["ITEMDATABASE::_ITEMDATABASE_IS_KEY_VALID"]="u32,u32->b",
 ["WEAPON::HAS_PED_GOT_WEAPON"]="h,u32,i32,b->b",
 ["VISE::_GIVE_ITEM_TO_PED"]="h,u32,i32,i32->i32",
 ["TASK::TASK_HELI_MISSION"]="h,h,h,h,v3,i32,f32,f32,f32,i32,f32,i32,v3,v3->",
 ["TASK::_TASK_HELI_GO_TO_COORD"]="h,v3,f32->",
 ["ENTITY::SET_ENTITY_VELOCITY"]="h,v3->",
 ["ENTITY::GET_ENTITY_HEADING"]="h->f32",
 ["ENTITY::IS_ENTITY_A_PED"]="h->b",
 ["PLAYER::_GET_PARTNER_PED"]="->h",
 ["TASK::TASK_LEAVE_ANY_VEHICLE"]="h,i32,i32->",
 ["TASK::CLEAR_PED_TASKS_IMMEDIATELY"]="h,b,b->",
 ["VEHICLE::SET_VEHICLE_DENSITY_MULTIPLIER_THIS_FRAME"]="f32->",
 ["VEHICLE::_SET_VEHICLE_DENSITY_MULTIPLIER_ON_ROADS_THIS_FRAME"]="f32->",
 ["ENTITY::SET_ENTITY_COORDS_NO_OFFSET"]="h,v3,b,b,b,f32->",
 ["ENTITY::SET_ENTITY_COLLISION"]="h,b,b,b->",
 ["ENTITY::SET_ENTITY_DYNAMIC"]="h,b->",
 ["VEHICLE::SET_VEHICLE_GRAVITY"]="h,b->",
 ["PHYSICS::ACTIVATE_PHYSICS"]="h->",
 ["MISC::GET_MODEL_DIMENSIONS"]="u64,buf,buf->",
 ["PATH::GET_CLOSEST_VEHICLE_NODE_WITH_HEADING"]="v3,buf,buf,i32->b",
 ["ENTITY::SET_ENTITY_ROTATION"]="h,v3,i32,b->",
 ["VEHICLE::SET_VEHICLE_ON_GROUND_PROPERLY"]="h,b,i32,b->b",
 ["VEHICLE::_SET_VEHICLE_DOORS_LOCKED_FOR_PED"]="h,h,b->",
 ["VEHICLE::SET_VEHICLE_EXCLUSIVE_DRIVER"]="h,h,i32->",
 ["VEHICLE::GET_VEHICLE_MAX_NUMBER_OF_PASSENGERS"]="h->i32",
 ["VEHICLE::SET_VEHICLE_HAS_BEEN_OWNED_BY_PLAYER"]="h,b->",
 ["VEHICLE::SET_VEHICLE_IS_STOLEN"]="h,b->",
 ["MAP::IS_WAYPOINT_ACTIVE"]="->b",
 ["MAP::_GET_WAYPOINT_COORDS"]="->v3",
 ["PED::SET_PED_CONFIG_FLAG"]="h,i32,b->",
 ["VISE::_CREATE_PED"]="u64,v3,f32->i32",
 ["PED::GET_CLOSEST_PED"]="v3,f32,b,b,buf,b,b,b,b->b",
 ["PED::SET_PED_INTO_VEHICLE"]="h,h,i32->",
 ["PED::IS_PED_DEAD_OR_DYING"]="h,b->b",
 ["PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS"]="h,b->",
 ["VEHICLE::GET_PED_IN_VEHICLE_SEAT"]="h,i32->h",
 ["VEHICLE::SET_VEHICLE_ENGINE_ON"]="h,b,b,b->",
 ["VEHICLE::SET_HELI_BLADES_FULL_SPEED"]="h->",
 ["ENTITY::FREEZE_ENTITY_POSITION"]="h,b->",
 ["ENTITY::SET_ENTITY_VISIBLE"]="h,b->",
 ["ENTITY::SET_ENTITY_INVINCIBLE"]="h,b->",
 ["ENTITY::SET_ENTITY_COORDS"]="h,v3,b,b,b,b,f32->",
 ["ENTITY::GET_ENTITY_SPEED"]="h->f32",
 ["WATER::GET_WATER_HEIGHT_NO_WAVES"]="v3,buf->b",
}) do C.sig[n]=s end
local needed={"MAP::IS_WAYPOINT_ACTIVE","MAP::_GET_WAYPOINT_COORDS","TASK::TASK_HELI_MISSION","VISE::_CREATE_PED","PED::GET_CLOSEST_PED","PED::SET_PED_INTO_VEHICLE","PED::IS_PED_IN_VEHICLE",
 "PED::IS_PED_DEAD_OR_DYING","VEHICLE::GET_PED_IN_VEHICLE_SEAT","VEHICLE::SET_VEHICLE_ENGINE_ON","ENTITY::FREEZE_ENTITY_POSITION","ENTITY::SET_ENTITY_COORDS","ENTITY::GET_ENTITY_SPEED",
 "ITEMSETS::GET_INDEXED_ITEM_IN_ITEMSET","MISC::_GET_ENTITY_FROM_ITEM"}
function L.usable()
 for _,n in ipairs(needed) do if not C.has_native(n) then return false,n end end
 return C.zone.probes(),"obstacle check"
end
-- Optional calls: a refusal is written down and changes nothing else.
local function try(n,...)
 if not C.has_native(n) then return false end
 local ok,r=pcall(N,n,...)
 if not ok then log("EXTRACTION | "..tostring(r)) end
 return ok,r
end
-- Three numbers, for the flight that asks on every frame. where() gives them as a point.
local function position(h)
 if not C.valid(h) or N("ENTITY::DOES_ENTITY_EXIST",h)~=true then return nil end
 local x,y,z=N("ENTITY::GET_ENTITY_COORDS",h,true)
 if C.finite(x) and C.finite(y) and C.finite(z) then return x,y,z end
end
local function where(h)
 local x,y,z=position(h)
 if x then return {x=x,y=y,z=z} end
end
-- The player's GPS point: {x,y,z}, or nil without one. Its height is often 0.
local function read_gps()
 for _,n in ipairs({"MAP::IS_WAYPOINT_ACTIVE","MAP::_GET_WAYPOINT_COORDS"}) do if not C.has_native(n) then return nil end end
 local ok,x,y,z=pcall(function()
  if N("MAP::IS_WAYPOINT_ACTIVE")~=true then return nil end
  return N("MAP::_GET_WAYPOINT_COORDS")
 end)
 if not ok then if not L.gps_error then L.gps_error=true;log("EXTRACTION | GPS point not readable | "..tostring(x)) end;return nil end
 if not C.finite(x) or not C.finite(y) or x==0 and y==0 then return nil end
 return {x=x,y=y,z=C.finite(z) and z or 0}
end
-- Once a second, only while the app is open or a flight is on.
local function watch_gps(dt)
 L.gps_wait=(L.gps_wait or 0)-dt
 if L.gps_wait>0 or not (L.job or C.phone_up()) then return end
 L.gps_wait=1
 local p=C.player(false);if not p then return end
 local g,old=read_gps(),L.point
 L.point=g
 if g then g.away=C.dist(p,g) end
 if (g==nil)~=(old==nil) or g and (C.dist(g,old)>5 or (g.away<L.NEAR)~=(old.away<L.NEAR)) then C.changed() end
end
function L.left()
 local n=C.wall()
 if n and L.ready_at>0 then return math.max(0,math.min(L.DELAY,math.ceil(L.ready_at-n))) end
 return math.ceil(L.remaining)
end
function L.restore()
 if L.loaded then return end
 local ok,r=C.get(L.KEY);if not ok then return end
 L.loaded=true
 if type(r)~="table" then return end
 if C.finite(r.ready_at) then L.ready_at=r.ready_at end
 if not C.wall() and L.ready_at>0 then L.remaining=L.DELAY end
end
local function start_wait()
 local n=C.wall();L.ready_at=n and n+L.DELAY or 0;L.remaining=L.DELAY
 if type(vise.storage)=="table" and type(vise.storage.set)=="function" then
  local ok,saved=pcall(vise.storage.set,L.KEY,{ready_at=n and L.ready_at or 1})
  if not ok or saved==false then log("EXTRACTION | wait not saved") end
 end
end
function L.fee() return C.fees.capped(L.fees) end
function L.paying() return L.job~=nil and L.job.stage=="paid" end
-- Short steps, close together, only while a new helicopter or pilot could be falling.
function L.fast() local j=L.job;return j~=nil and (j.stage=="place" or j.stage=="heli" or j.stage=="pilot") end
local texts={place="Looking for a landing place…",model="Preparing the helicopter…",heli="Preparing the helicopter…",pilot="Preparing the helicopter…",
 approach="Helicopter on its way",descend="Helicopter landing",board="Helicopter waiting for you",cruise="In flight",search="Looking for a place to land…",arrive="Landing",out="Arrived. Step out.",paid="Confirming payment…"}
local hovering={descend="Helicopter moving above you",board="Helicopter hovering. Get under it."}
function L.state()
 local j=L.job
 local g=L.point
 return {gps=g and {m=math.floor(g.away+0.5),near=g.away<L.NEAR} or nil,fee=j and j.fee or L.fee(),cooldown=L.left(),busy=j~=nil,stage=j and j.stage or nil,text=j and (j.wait and not j.alone and "Waiting for your partner." or j.hover and hovering[j.stage] or texts[j.stage]) or nil,
  to=j and j.dest and j.dest.name or nil,hover=j~=nil and j.hover==true,canBoard=j~=nil and j.stage=="board" and not j.entering,
  canCancel=j~=nil and (j.stage=="place" or j.stage=="pilot" or j.stage=="model" or j.stage=="approach" or j.stage=="descend" or j.stage=="board"),message=L.message,failed=L.failed==true}
end
local function drop_prompt()
 if L.prompt then pcall(C.PromptHub.unregister,"cia_extraction");L.prompt=nil end
end
-- The game's own vehicle tracker, taken off as on the rented vehicles.
local function untrack(j)
 local ok,o=pcall(C.untrack,"extraction",HELI,j.heli)
 if ok then j.track=o else log("EXTRACTION | tracker "..tostring(o)) end
end
local function set_stage(j,stage)
 j.stage=stage;j.age=0;j.leg=nil;log("EXTRACTION | "..stage);C.changed()
end
-- One order to the pilot. mission: 4 go to, 19 land, 20 land and wait, as in GTA V.
local function order(j,q,mission,flags,speed)
 N("TASK::TASK_HELI_MISSION",j.pilot,j.heli,NONE,NONE,q.x,q.y,q.z,mission,speed,5.0,-1.0,q.high or 40,-1.0,flags,0.0,0.0,0.0,0.0,0.0,0.0)
end
local go={
 function(j,q) order(j,q,4,0,q.speed) end,
 function(j,q) if not C.has_native("TASK::_TASK_HELI_GO_TO_COORD") then return false end;N("TASK::_TASK_HELI_GO_TO_COORD",j.heli,q.x,q.y,q.z,q.speed) end,
}
local land={
 function(j,q) order(j,q,20,0,12.0) end,
 function(j,q) order(j,q,19,0,12.0) end,
 function(j,q) order(j,q,4,32,12.0) end,
}
local hold={
 function(j,q) order(j,q,4,0,q.speed) end,
 go[2],
}
-- Follows one flight. "busy", "done", or "stuck" after the last order had no effect.
local function fly(j,q,orders,at,dt)
 local g=j.leg
 if not g then g={i=0,wait=0,total=0};j.leg=g end
 g.total=g.total+dt
 local landing=orders==land
 local away=C.dist(at,q)
 local off=q.level and math.abs(at.z-q.z) or 0
 if landing then
  local slow=N("ENTITY::GET_ENTITY_SPEED",j.heli)<0.7
  -- The pilot may choose another spot, a roof for one: only the checked place counts.
  local still=slow and math.abs(at.z-q.ground)<3.5 and away<(q.strict or 30)
  g.still=still and (g.still or 0)+dt or 0
  g.wrong=q.strict and slow and not still and (g.wrong or 0)+dt or 0
  if g.wrong>=4 and g.wait>=6 then g.wrong=0;g.wait=1e6;log(string.format("EXTRACTION | stopped in the wrong place | %.0f m away, height %.1f m",away,at.z-q.ground)) end
  if g.still>=1 then return "done" end
 elseif away<=q.near and off<=(q.level or 0) then return "done" end
 local left=landing and at.z or away+off
 local fine=landing or q.level
 if g.best and left<=g.best-(fine and 1.5 or 8) then g.best=left;g.wait=0 else g.wait=g.wait+dt end
 if g.total>q.limit then log("EXTRACTION | flight time limit");return "stuck" end
 if g.i==0 or g.wait>=(fine and 12 or 14) then
  g.i=g.i+1
  if not orders[g.i] then return "stuck" end
  g.best=left;g.wait=0
  local ok,r=pcall(orders[g.i],j,q)
  log(string.format("EXTRACTION ORDER | %s %d | %s | %.0f m away | height %.0f m",landing and "land" or "go",g.i,ok and (r==false and "missing" or "given") or tostring(r),away,at.z-q.ground))
  if not ok or r==false then g.wait=1e6 end
 end
 return "busy"
end
-- The scripted flight. j.pose is where the helicopter is, kept here and written every
-- frame. It is frozen once, solid only on the ground, and never left to the physics.
local smooth={"ENTITY::SET_ENTITY_COORDS_NO_OFFSET","ENTITY::SET_ENTITY_ROTATION","ENTITY::SET_ENTITY_VELOCITY","ENTITY::SET_ENTITY_COLLISION"}
local function scripted(j)
 if j.no_glide then return false end
 for _,n in ipairs(smooth) do if not C.has_native(n) then return false end end
 return true
end
local function can_glide(j) return j.pose~=nil end
local function limit(v,low,high) return math.max(low,math.min(high,v)) end
local function solid(j,on) j.solid=on;try("ENTITY::SET_ENTITY_COLLISION",j.heli,on,on,false) end
local function spin(j) try("VEHICLE::SET_VEHICLE_ENGINE_ON",j.heli,true,true,false);try("VEHICLE::SET_HELI_BLADES_FULL_SPEED",j.heli) end
-- From the origin of the model down to its skids.
local function belly()
 local low,high=buffer.create(16),buffer.create(16)
 local z=try("MISC::GET_MODEL_DIMENSIONS",HELI,low,high) and buffer.readf32(low,8)
 return C.finite(z) and z<=-0.3 and z>=-4 and -z or 1.6
end
local function take(j,at)
 local ok,yaw=try("ENTITY::GET_ENTITY_HEADING",j.heli)
 N("ENTITY::FREEZE_ENTITY_POSITION",j.heli,true);solid(j,false);try("VEHICLE::SET_VEHICLE_GRAVITY",j.heli,false)
 j.belly=belly();j.frozen=false
 j.pose={x=at.x,y=at.y,z=at.z,yaw=ok and C.finite(yaw) and yaw or j.sky and j.sky.heading or 0,v={0,0,0},stray=0,spin=0}
 log(string.format("EXTRACTION | scripted flight | skids %.2f m below",j.belly))
end
-- Back to the game's physics: only for the player at the controls, or out of sight.
local function release(j)
 if not j.pose then return end
 j.pose=nil;j.glide=nil;j.landed=nil;j.parked=nil
 if not where(j.heli) then return end
 solid(j,true);N("ENTITY::FREEZE_ENTITY_POSITION",j.heli,false)
 try("ENTITY::SET_ENTITY_DYNAMIC",j.heli,true);try("VEHICLE::SET_VEHICLE_GRAVITY",j.heli,true);try("PHYSICS::ACTIVATE_PHYSICS",j.heli)
 spin(j)
end
-- way: "land", "hover" or "go". Returns "busy" or "done".
local function glide(j,q,way)
 local g=j.glide
 if not g or g.way~=way or g.x~=q.x or g.y~=q.y then
  g={x=q.x,y=q.y,z=q.z,ground=q.ground,heading=q.heading,way=way,speed=q.speed or 30,from=j.pose.z}
  j.glide=g;log(string.format("EXTRACTION | flown by the mod | %s | %.0f m away",way,C.dist(j.pose,q)))
 end
 return g.state or "busy"
end
local function park(j)
 j.glide=nil
 if not j.parked then j.parked=true;if not j.pose then try("ENTITY::SET_ENTITY_VELOCITY",j.heli,0,0,0);N("ENTITY::FREEZE_ENTITY_POSITION",j.heli,true) end end
end
local function unpark(j)
 if not j.parked then return end
 j.parked=nil;j.landed=nil
 if not where(j.heli) then return end
 if j.pose then solid(j,false);spin(j) else N("ENTITY::FREEZE_ENTITY_POSITION",j.heli,false) end
end
-- Another vehicle where it stands or is about to stand.
local function traffic(j,q)
 local found=false
 C.nearby({x=q.x,y=q.y,z=q.ground+1},9,function(h) if h~=j.heli then found=true end end)
 return found
end
-- The other of Jason and Lucia, only when really along: alive and close to the helicopter,
-- not at home behind walls. Alone, this is nil and nothing waits.
local function partner(j,ped)
 if not C.has_native("PLAYER::_GET_PARTNER_PED") then return nil end
 local ok,h=pcall(N,"PLAYER::_GET_PARTNER_PED")
 if not ok or not C.valid(h) or h==ped or h==j.pilot then return nil end
 local at,q=where(h),where(j.heli)
 if not at or not q or N("PED::IS_PED_DEAD_OR_DYING",h,true)==true then return nil end
 local d=C.dist(at,q)
 if d>60 or math.abs(at.z-q.z)>30 or d>25 and C.indoors(h,at.x,at.y,at.z+1) then return nil end
 return h,d
end
local function riding(j,h) return N("PED::IS_PED_IN_VEHICLE",h,j.heli,false,false,false)==true end
-- Solid only once nothing stands inside it: no car near, nobody between the skids.
local function free_of(j)
 local s=j.pose
 local p=C.player(true)
 if p then
  if C.dist(p,s)<2.5 and not riding(j,p.ped) then return false end
  local mate=partner(j,p.ped);local at=mate and where(mate)
  if at and C.dist(at,s)<2.5 and not riding(j,mate) then return false end
 end
 return not traffic(j,{x=s.x,y=s.y,ground=s.z-j.belly})
end
local function touch(j)
 local s=j.pose
 park(j);j.landed=true
 if free_of(j) then solid(j,true) end
 try("VEHICLE::SET_VEHICLE_ON_GROUND_PROPERLY",j.heli,false,0,false)
 local at=where(j.heli)
 if at and C.dist(at,s)<=1 and math.abs(at.z-s.z)<=1.2 then s.x,s.y,s.z=at.x,at.y,at.z
 else N("ENTITY::SET_ENTITY_COORDS_NO_OFFSET",j.heli,s.x,s.y,s.z,false,false,false,0.0) end
 N("ENTITY::FREEZE_ENTITY_POSITION",j.heli,true)
 log(string.format("EXTRACTION | touchdown | %.1f %.1f %.1f | solid=%s",s.x,s.y,s.z,tostring(j.solid)))
end
local function glide_frame(j,dt)
 local s=j.pose
 if not s or j.landed or dt<=0 then return end
 local x,y,z=position(j.heli);if not x then return end
 dt=math.min(dt,0.1)
 -- Something else holds it: better know than fly a ghost.
 if math.abs(x-s.x)+math.abs(y-s.y)+math.abs(z-s.z)>8 then
  s.stray=s.stray+dt
  if s.stray>1 then
   if s.plain then error("the helicopter does not follow",0) end
   -- The other way to place it, seen to work in game.
   s.plain=true;s.stray=0;log("EXTRACTION | placed with SET_ENTITY_COORDS")
  end
 else s.stray=0 end
 local g=j.glide
 local ux,uy,down,floor=0,0,0,nil
 if g and (not g.state or g.way=="go") then
  local dx,dy=g.x-s.x,g.y-s.y;local d=math.sqrt(dx*dx+dy*dy)
  local flat=math.min(g.speed,d*0.8,math.sqrt(10*d))
  if g.way=="go" then
   -- Straight up first, and no further while something stands ahead.
   down=limit((g.z-s.z)*0.8,-8,12)
   if g.halt or s.z<math.min(g.z-8,g.from+40) then flat=0 end
   if d<30 then g.state="done" end
  else
   floor=g.way=="land" and g.ground+j.belly or nil
   local over=g.ground+25;if g.way=="hover" then over=math.max(over,g.z) end
   g.over=d<(g.over and 4 or 1.5)
   if d>12 and s.z<over then down=limit((over-s.z)*0.8,0,8);if s.z<over-10 then flat=0 end
   elseif not g.over then down=0
   elseif not floor then down=limit((g.z-s.z)*0.6,-12,6);if d<1 and math.abs(g.z-s.z)<0.5 then g.state="done" end
   elseif j.crowd then down=0 -- something right under the skids: a short stop, never back up
   else down=-limit((s.z-floor)*0.5,0.5,12) end
  end
  if d>0.05 then ux,uy=dx/d*flat,dy/d*flat end
  local want=d>25 and math.atan2(-dx,dy) or g.way=="land" and g.heading or nil
  if want then
   local turn=(want-s.yaw+math.pi)%(2*math.pi)-math.pi
   s.yaw=s.yaw+limit(turn*1.5*dt,-dt,dt)
  end
 end
 -- No jolt: at most 8 m/s more or less in a second.
 local v,most=s.v,8*dt
 v[1]=v[1]+limit(ux-v[1],-most,most)
 v[2]=v[2]+limit(uy-v[2],-most,most)
 v[3]=v[3]+limit(down-v[3],-most,most)
 s.x,s.y,s.z=s.x+v[1]*dt,s.y+v[2]*dt,s.z+v[3]*dt
 if floor and g.over and s.z<=floor+0.03 then s.z=floor;s.v={0,0,0};g.state="done" end
 N("ENTITY::SET_ENTITY_VELOCITY",j.heli,0,0,0)
 N("ENTITY::SET_ENTITY_ROTATION",j.heli,0,0,s.yaw,2,false)
 if s.plain then N("ENTITY::SET_ENTITY_COORDS",j.heli,s.x,s.y,s.z,false,false,false,false,0.0)
 else N("ENTITY::SET_ENTITY_COORDS_NO_OFFSET",j.heli,s.x,s.y,s.z,false,false,false,0.0) end
 s.spin=s.spin-dt;if s.spin<=0 then s.spin=1;spin(j) end
end
-- Something tall ahead: it waits there and climbs over it.
local function ahead(j,p,at,q)
 local g=j.glide;local far=C.dist(at,q);g.halt=false
 if far<=20 or at.z>=j.from.z+600 then return end
 local ux,uy=(q.x-at.x)/far,(q.y-at.y)/far
 for _,reach in ipairs({170,260}) do
  local r=math.min(far,reach)
  for _,side in ipairs({0,-9,9}) do
   local x,y=at.x-uy*side,at.y+ux*side
   if r>10 and C.zone.probe(p.ped,x+ux*10,y+uy*10,at.z-5,x+ux*r,y+uy*r,at.z-5)==true then
    j.top=math.max(j.top,at.z+40);g.z=j.top;g.halt=reach==170;return
   end
  end
 end
end
-- Places on the roads around a point, nearest first, from the game's own road network.
local NODE="PATH::GET_CLOSEST_VEHICLE_NODE_WITH_HEADING"
local node,turned=buffer.create(16),buffer.create(4)
local function roads(c,z,reach)
 local list={}
 if not C.has_native(NODE) then return list end
 for _,ring in ipairs({0,40,80,120}) do for turn=0,ring==0 and 0 or 7 do
  if ring<=reach then
   local a=turn*math.pi/4
   local ok,found=try(NODE,c.x+math.cos(a)*ring,c.y+math.sin(a)*ring,z,node,turned,1)
   if not ok then return list end
   local q={x=buffer.readf32(node,0),y=buffer.readf32(node,4),ground=buffer.readf32(node,8),heading=buffer.readf32(turned,0)}
   local new=found==true and C.finite(q.x) and C.finite(q.y) and C.finite(q.ground) and C.dist(c,q)<=reach
   for _,o in ipairs(list) do new=new and C.dist(o,q)>6 end
   if new then
    if not C.finite(q.heading) then q.heading=0 end
    q.d=C.dist(c,q);q.road=true;q.shape=L.road;q.around=8;q.surveyed=true;q.top=q.ground+3;q.low=q.ground-2;q.high=q.ground+2
    list[#list+1]=q
   end
  end
 end end
 table.sort(list,function(a,b) return a.d<b.d end)
 return list
end
-- Room for the rotor above the height of cars and fences. Returns what is wrong, or nil.
local function tight(p,q,ignore)
 for _,h in ipairs({4,6.5}) do for turn=0,7 do
  local a=turn*math.pi/4
  local hit,_,what=C.zone.probe(p.ped,q.x,q.y,q.ground+h,q.x+math.cos(a)*10,q.y+math.sin(a)*10,q.ground+h)
  if hit==nil then return "no probe answer" elseif hit and not (ignore and ignore(what)) then return "building or tree too close" end
 end end
end
local function stop(j)
 drop_prompt();j.glide=nil
 if j.req then try("VISE::_CREATE_RELEASE",j.req);j.req=nil end
 if j.requested then
  j.requested=false
  -- The rental service may be loading the same model for its own Buzzard.
  local o=C.current()
  if not (o and o.requested and o.v.hash==HELI) then try("STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED",HELI) end
  try("STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED",PILOT)
 end
 for _,h in ipairs({j.heli or NONE,j.pilot or NONE}) do
  if where(h) then try("ENTITY::SET_ENTITY_INVINCIBLE",h,false);if j.frozen then try("ENTITY::FREEZE_ENTITY_POSITION",h,false) end end
 end
end
local function finish(text,failed)
 local j=L.job
 if j then
  -- Still guarded afterwards, or the player could take it once the ride is over.
  local after=j.heli and not j.given and {heli=j.heli,pilot=j.pilot,parked=j.parked,locked=j.locked,age=0,near=true,
   pose=j.pose,glide=j.glide,landed=j.landed,solid=j.solid,belly=j.belly,leaving=j.leaving} or nil
  pcall(stop,j);j.pose=nil
  if after then L.last=after end
 end
 L.job=nil;L.message=text;L.failed=failed==true
 log("EXTRACTION END | "..text);C.say(text);C.changed()
end
-- The pilot flies off alone. Nothing is deleted: the game clears its own traffic.
local function send_away(j)
 local at=where(j.heli)
 j.glide=nil;unpark(j)
 if j.pose then
  local s=j.pose;local a=s.yaw
  j.leaving=0;glide(j,{x=s.x-math.sin(a)*900,y=s.y+math.cos(a)*900,z=s.z+140,ground=s.z,speed=L.CRUISE},"go");return
 end
 if j.pilot and at and N("VEHICLE::GET_PED_IN_VEHICLE_SEAT",j.heli,-1)==j.pilot then
  pcall(order,j,{x=at.x+1500,y=at.y+1500,z=at.z+120},4,0,L.CRUISE)
 end
end
-- Passengers ride in the back when there is a back: the seat beside the pilot is the last
-- choice.
local function seats(j)
 local n=C.has_native("VEHICLE::GET_VEHICLE_MAX_NUMBER_OF_PASSENGERS") and N("VEHICLE::GET_VEHICLE_MAX_NUMBER_OF_PASSENGERS",j.heli) or 1
 local list={}
 for _,seat in ipairs(C.finite(n) and n>=3 and {1,2,0} or C.finite(n) and n==2 and {1,0} or {0}) do
  if not C.valid(N("VEHICLE::GET_PED_IN_VEHICLE_SEAT",j.heli,seat)) then list[#list+1]=seat end
 end
 return list
end
-- Doors locked for the player, and a pilot who cannot be pulled out.
local function lock(j,ped,on) j.locked=on;try("VEHICLE::_SET_VEHICLE_DOORS_LOCKED_FOR_PED",j.heli,ped,on) end
local function secure(j,ped)
 lock(j,ped,true)
 -- Known to the game as the player's: riding in it is no theft.
 try("VEHICLE::SET_VEHICLE_HAS_BEEN_OWNED_BY_PLAYER",j.heli,true);try("VEHICLE::SET_VEHICLE_IS_STOLEN",j.heli,false)
 if not j.pilot then return end
 try("VEHICLE::SET_VEHICLE_EXCLUSIVE_DRIVER",j.heli,j.pilot,0)
 try("PED::SET_PED_CONFIG_FLAG",j.pilot,215,true) -- PCF_StayInCarOnJack
 try("PED::SET_PED_CONFIG_FLAG",j.pilot,3,true) -- not to be dragged out, as in VISE's menu
end
-- The pilot is no longer in the pilot seat: everyone back to their own. False when it
-- cannot be done.
local function reseat(j,p)
 j.reseats=(j.reseats or 0)+1
 if j.reseats>6 or not where(j.pilot) then return false end
 log("EXTRACTION | pilot out of the seat, put back")
 if N("VEHICLE::GET_PED_IN_VEHICLE_SEAT",j.heli,-1)==p.ped then
  local seat=seats(j)[1];if not seat then return false end
  N("PED::SET_PED_INTO_VEHICLE",p.ped,j.heli,seat)
 end
 N("PED::SET_PED_INTO_VEHICLE",j.pilot,j.heli,-1);secure(j,p.ped)
 return true
end
-- Only for a pilot who is lost during the flight: the pilot moves to a free seat, the
-- player to the first.
local function controls(j,p,why)
 -- On the ground there is nothing to save: the ride just ends.
 if j.parked then finish("The pilot was lost. No charge.",true);return end
 if C.phone_away() then return end -- changing seats with the phone in hand would block it
 log("EXTRACTION | controls to the player | "..why)
 L.give(j,p)
 finish("The pilot cannot go on. You have the controls. No charge.",true)
end
function L.give(j,p)
 j.given=true;j.glide=nil;unpark(j)
 try("VEHICLE::_SET_VEHICLE_DOORS_LOCKED_FOR_PED",j.heli,p.ped,false)
 local driver=N("VEHICLE::GET_PED_IN_VEHICLE_SEAT",j.heli,-1)
 if driver~=p.ped then
  for seat=0,2 do
   if C.valid(driver) and not C.valid(N("VEHICLE::GET_PED_IN_VEHICLE_SEAT",j.heli,seat)) then N("PED::SET_PED_INTO_VEHICLE",driver,j.heli,seat);break end
  end
  N("PED::SET_PED_INTO_VEHICLE",p.ped,j.heli,-1)
 end
 release(j)
end
-- Last resort for a helicopter the pilot cannot bring: put it on the landing place.
local function set_down(j)
 local q=j.place
 release(j)
 if j.frozen then N("ENTITY::FREEZE_ENTITY_POSITION",j.heli,false);j.frozen=false end
 N("ENTITY::SET_ENTITY_COORDS",j.heli,q.x,q.y,q.ground+1.5,false,false,false,true,0.0)
 log("EXTRACTION | helicopter set down on the landing place")
 j.set_down=true
end
-- Never on the player, who may have walked there.
local function under(j,p)
 if C.dist(p,j.place)>=9 then return false end
 if not j.warned then j.warned=true;C.say("Move away from the landing place.") end
 return true
end
local function ready_to_board(j)
 start_wait();set_stage(j,"board")
 C.say(j.hover and "Eagle One overhead. Move underneath to board." or "Eagle One on the ground. Board now, Agent.",8)
 if C.hub_ok and not C.hub_off() then
  C.PromptHub.register({id="cia_extraction",entity=j.heli,offset={0,0,0.5},range=j.hover and 60 or 8,priority=11,cooldown_s=1,
   when=function() return L.job==j and j.stage=="board" and not j.entering and (not j.hover or L.below(j)) end,text="BOARD",
   on_press=function() local no=C.without_phone(L.board);if no then C.say(no) end end})
  L.prompt=j.heli
 end
end
-- Under a hovering helicopter, close enough to be taken aboard.
function L.below(j)
 local p=C.player(true);local at=p and where(j.heli)
 return at~=nil and C.dist(p,at)<=15 and p.z<at.z+2
end
-- Returns why not.
function L.board()
 local j=L.job
 if not j or j.stage~="board" then return "No helicopter is waiting." end
 if j.entering then return nil end
 local p,why=C.player(true);if not p then return (why or "Player unavailable").."." end
 local at=where(j.heli)
 if j.hover then
  if not at or not L.below(j) then return "Get under the helicopter." end
  -- Branches overhead do not matter, a building does.
  if C.indoors(p.ped,p.x,p.y,p.z+1) then
   -- The helicopter itself may be what is overhead.
   local hit,_,what=C.zone.probe(p.ped,p.x,p.y,p.z+1,p.x,p.y,p.z+61)
   if not (hit and what==j.heli) then return "Go outside, under the helicopter." end
  end
 elseif not at or C.dist(p,at)>12 or math.abs(p.z-at.z)>5 then return "Stand next to the helicopter." end
 -- Put straight into a seat: the game's own way in goes through the cockpit door, and
 -- pulls the pilot out.
 local list=seats(j)
 local seat=list[(j.tried or 0)%math.max(1,#list)+1]
 if seat then j.entering=0;j.seat=seat;log("EXTRACTION | boarding, seat "..seat);C.changed();return nil end
 return "No free seat."
end
-- Around the GPS point, then around eight places near it.
local function gps_dest(j,n)
 local g,x,y=j.target,0,0
 if n>0 then
  local a,r=((n-1)%4)*math.pi/2+(n>4 and math.pi/4 or 0),n>4 and 400 or 220
  x,y=math.cos(a)*r,math.sin(a)*r
 end
 j.try=n;j.search=nil;j.hold=nil;j.leg=nil;j.limit=nil;j.glide=nil;j.free=nil
 j.dest={name="your GPS point",x=g.x+x,y=g.y+y,ground=g.z}
end
-- Only when nothing near the GPS point is safe: the nearest helicopter point. Never one that a rental uses or has used.
function L.fallback(p,skip)
 local best,d
 local o=C.current()
 for _,s in ipairs(C.sites) do
  if s.interior==0 and s.heli and not C.retired[s.id] and not (skip and skip[s.id]) and not (o and o.site and o.site.id==s.id) then
   local n=C.dist(p,s);if not best or n<d then best,d=s,n end
  end
 end
 return best and {id=best.id,name=best.name,x=best.x,y=best.y,z=best.z,ground=best.ground,site=true}
end
function L.request(confirmation,quoted)
 local function no(text) return C.snapshot(text.." No charge.","error") end
 local locked,why=C.locked();if locked then return no(why or "Journal unavailable.") end
 if L.job then return C.snapshot("An extraction is already in progress.","busy") end
 if C.other_payment("extraction") then return C.snapshot("Another payment is in progress. No charge.","busy") end
 local usable,what=L.usable()
 if not usable then log("EXTRACTION UNAVAILABLE | "..tostring(what));return no("Not available on this VISE version.") end
 local t=L.left()
 if t>0 then return C.snapshot(string.format("Available again in %d:%02d. No charge.",math.floor(t/60),t%60),"busy") end
 local fee=L.fee()
 if confirmation~="CONFIRM_EXTRACTION" or not fee then return no("Balance unavailable.") end
 if tonumber(quoted)~=fee then return no("Your balance changed, so the fee was updated. Check it and confirm again.") end
 local p,reason=C.player(true);if not p then return no((reason or "Player unavailable")..".") end
 local b=C.balances()
 if not b or b.bank<fee or b.spendable<fee then return no("Insufficient funds or account unavailable.") end
 for _,h in ipairs({HELI,PILOT}) do if N("STREAMING::IS_MODEL_VALID",h)~=true then return no("Helicopter unavailable.") end end
 local gps=read_gps()
 if not gps then L.point=nil;C.changed();return no("Set a GPS point on the map first.") end
 local away=C.dist(p,gps)
 if away<L.NEAR then return no("Your GPS point is too close. Set it at least "..L.NEAR.." m away.") end
 local list={}
 -- Near first; at each distance, places in plain sight of the player before the others.
 local streets=roads(p,p.z,140)
 for _,far in ipairs({false,true}) do
  for _,q in ipairs(streets) do if (q.d>90)==far and q.d>=16 and math.abs(q.ground+1-p.z)<=4+q.d*0.05 then list[#list+1]=q end end
  for _,hidden in ipairs({false,true}) do
  for _,ring in ipairs(L.rings) do if (ring>60)==far then
   local turns=ring<50 and 8 or 12;local slope=ring*0.05
   for turn=0,turns-1 do
    local a=turn*2*math.pi/turns
    list[#list+1]={x=p.x+math.cos(a)*ring,y=p.y+math.sin(a)*ring,heading=0,top=p.z+4+slope,low=p.z-4-slope,high=p.z+3+slope,surveyed=hidden}
   end
  end end end
 end
 L.job={stage="place",age=0,fee=fee,ped=p.ped,skipped={},from={x=p.x,y=p.y,z=p.z},
  pickup={v={kind="heli"},shape=L.shape,radius=12,site={id="extraction",x=p.x,y=p.y,ground=p.z-1,heading=0},zone={i=0,why={},list=list}}}
 gps.away=away;L.point=gps;L.job.target=gps;gps_dest(L.job,0)
 L.message=nil;L.failed=false;C.changed()
 log(string.format("EXTRACTION | requested | fee=%d | GPS point %.0f %.0f %.0f, %.0f m",fee,gps.x,gps.y,gps.z,away))
 return C.snapshot()
end
function L.cancel()
 local j=L.job
 if not j or not L.state().canCancel then return C.snapshot("Nothing to cancel.","error") end
 -- Without its pilot the helicopter would fall: it is left on the landing place.
 if j.frozen and j.heli then pcall(set_down,j) else pcall(send_away,j) end
 finish("Extraction cancelled. No charge.")
 return C.snapshot()
end
local function helis(q,range)
 local found={}
 C.nearby(q,range,function(h) if N("ENTITY::GET_ENTITY_MODEL",h):upper()==HELI:upper() then found[h]=true end end)
 return found
end
-- In the open sky around the landing place, in sight of it. Else right above it.
local function sky(j,p)
 local q=j.place;local up=q.ground+L.UP
 for _,d in ipairs({150,110,80}) do for turn=0,7 do
  local a=turn*math.pi/4;local c,s=math.cos(a),math.sin(a)
  if C.zone.probe(p.ped,q.x,q.y,up,q.x+c*(d+15),q.y+s*(d+15),up)==false then
   return {x=q.x+c*d,y=q.y+s*d,z=up,heading=math.atan2(c,-s)}
  end
 end end
 return {x=q.x,y=q.y,z=up,heading=0}
end
local water=buffer.create(4)
local function in_water(q)
 if not C.has_native("WATER::GET_WATER_HEIGHT_NO_WAVES") then return false end
 local ok,wet=pcall(N,"WATER::GET_WATER_HEIGHT_NO_WAVES",q.x,q.y,q.ground+1,water)
 return ok and wet==true and buffer.readf32(water,0)>q.ground-0.1
end
local stages={}
local function placed(j,q)
 j.place=q
 -- A second place for a helicopter that is already in the air.
 if j.pose then j.glide=nil;set_stage(j,"approach");return end
 j.requested=true;N("STREAMING::REQUEST_MODEL",HELI);N("STREAMING::REQUEST_MODEL",PILOT)
 set_stage(j,"model")
end
-- No room to land: the lowest tops beside the player, one place per call.
local function hover_place(j,p)
 local h=j.high
 if not h then
  h={i=0,list={}};j.high=h
  for _,ring in ipairs({12,18,26}) do for turn=0,7 do
   local a=turn*math.pi/4;h.list[#h.list+1]={x=p.x+math.cos(a)*ring,y=p.y+math.sin(a)*ring}
  end end
 end
 h.i=h.i+1
 local c=h.list[h.i]
 if c and not (h.best and h.best.ground<=p.z+1) then
  local top,answers=p.z-1,0
  for i=-1,1 do for k=-1,1 do
   local hit,z=C.zone.probe(p.ped,c.x+i*7,c.y+k*7,p.z+L.UP+15,c.x+i*7,c.y+k*7,p.z-15)
   if hit~=nil then answers=answers+1 end
   if hit and C.finite(z) then top=math.max(top,z) end
  end end
  if answers>=5 and (not h.best or top<h.best.ground) then h.best={x=c.x,y=c.y,ground=top} end
  return
 end
 local q=h.best or {x=h.list[1].x,y=h.list[1].y,ground=p.z+10}
 q.z=q.ground+5;q.high=math.ceil(math.max(5,q.z-p.z+1));j.hover=true
 log(string.format("EXTRACTION | hover place %.1f %.1f | %.0f m above the player",q.x,q.y,q.z-p.z))
 placed(j,q)
end
function stages.place(j,p)
 local o=j.pickup
 if j.high then hover_place(j,p);return end
 local state,q
 -- A refused place costs little: several per call, so the helicopter comes sooner.
 for _=1,4 do state,q=C.zone.step(o,p);if state~="busy" or o.zone.place then break end end
 if state=="full" then
  local why={};for reason,n in pairs(o.zone.why) do why[#why+1]=reason.." x"..n end;table.sort(why)
  log("EXTRACTION | no landing place | "..table.concat(why,", "))
  hover_place(j,p);return
 end
 if state~="found" then return end
 q.ground=q.z-0.5
 local function refuse(why) o.zone.why[why]=(o.zone.why[why] or 0)+1 end
 local c=o.zone.list[o.zone.i] or {}
 if not c.road and C.zone.on_roof(p,q,p.z+4+C.dist(p,q)*0.05) then return refuse("roof") end
 local built=C.zone.built(p,q) or tight(p,q);if built then return refuse(built) end
 if in_water(q) then return refuse("water") end
 if C.zone.probe(p.ped,q.x,q.y,q.ground+L.UP+5,q.x,q.y,q.ground+3)~=false then
  return refuse("no open sky")
 end
 q.shape=c.shape or L.shape;q.heading=c.road and c.heading or nil
 log(string.format("EXTRACTION | landing place %.1f %.1f %.1f | %s | try %d | %.0f m away",q.x,q.y,q.z,c.road and "road" or "open ground",o.zone.i,C.dist(p,q)))
 placed(j,q)
end
function stages.model(j,p)
 if j.age>25 then finish("The helicopter could not be prepared. No charge.",true);return end
 if N("STREAMING::HAS_MODEL_LOADED",HELI)~=true or N("STREAMING::HAS_MODEL_LOADED",PILOT)~=true then return end
 j.sky=j.sky or sky(j,p)
 local q=j.sky
 j.before=helis(q,90)
 if C.creation_mode()=="tracked" then
  local req=N("VISE::_CREATE_VEHICLE_TRACKED",HELI,q.x,q.y,q.z,q.heading)
  if type(req)~="number" or req<=0 then finish("The helicopter could not be created. No charge.",true);return end
  j.req=req
 else
  local r=N("VISE::_CREATE_VEHICLE",HELI,q.x,q.y,q.z,q.heading)
  if r==0 and (j.busy or 0)<20 then j.busy=(j.busy or 0)+1;return end
  if r~=1 then finish("The helicopter could not be created. No charge.",true);return end
 end
 set_stage(j,"heli")
end
function stages.heli(j)
 local h
 if j.req then
  local state,got=N("VISE::_CREATE_RESULT",j.req)
  if state==2 then h=got elseif state~=1 then finish("The helicopter could not be created. No charge.",true);return end
 else
  for found in pairs(helis(j.sky,90)) do if not j.before[found] then h=found;break end end
 end
 local at=h and where(h)
 if not at then
  if j.age>15 then finish("The helicopter did not come. No charge.",true) end
  return
 end
 j.heli=h;j.frozen=true;N("ENTITY::FREEZE_ENTITY_POSITION",h,true)
 try("ENTITY::SET_ENTITY_INVINCIBLE",h,true)
 log(string.format("EXTRACTION | helicopter at %.1f %.1f %.1f, asked at %.1f",at.x,at.y,at.z,j.sky.z))
 untrack(j);set_stage(j,"pilot")
end
function stages.pilot(j,p)
 local at=where(j.heli);if not at then finish("The helicopter was lost. No charge.",true);return end
 if j.age>12 then
  if not j.hover and under(j,p) then return end
  log("EXTRACTION | no pilot");j.pilot=nil
  if not j.hover then set_down(j) end
  secure(j,p.ped);finish("The pilot did not come. No charge.",true);return
 end
 if not j.asked then
  local r=N("VISE::_CREATE_PED",PILOT,at.x+3,at.y,at.z+1,0.0)
  if r==1 then j.asked=true end
  return
 end
 if not j.pilot then
  local out=buffer.create(16)
  if N("PED::GET_CLOSEST_PED",at.x,at.y,at.z,40.0,true,true,out,false,false,false,false)~=true then return end
  local h=buffer.readstring(out,0,16)
  if not where(h) or h==j.ped or N("ENTITY::GET_ENTITY_MODEL",h):upper()~=PILOT:upper() then return end
  j.pilot=h
  try("ENTITY::SET_ENTITY_VISIBLE",h,true);try("ENTITY::SET_ENTITY_INVINCIBLE",h,true)
  try("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS",h,true)
 end
 if N("VEHICLE::GET_PED_IN_VEHICLE_SEAT",j.heli,-1)~=j.pilot then N("PED::SET_PED_INTO_VEHICLE",j.pilot,j.heli,-1);return end
 N("VEHICLE::SET_VEHICLE_ENGINE_ON",j.heli,true,true,false);try("VEHICLE::SET_HELI_BLADES_FULL_SPEED",j.heli)
 if scripted(j) then take(j,at) else N("ENTITY::FREEZE_ENTITY_POSITION",j.heli,false);j.frozen=false end
 secure(j,p.ped)
 set_stage(j,"approach");C.say(j.hover and "No room to land. The helicopter will hover above you. Stay near this place."
  or string.format("Eagle One inbound. Landing %.0f m from you.%s",C.dist(p,j.place),L.marker and " Follow the CIA marker." or ""),7)
end
-- A hover place is above a roof or trees: nothing is ever set down there.
local function no_hover(j) send_away(j);finish("The helicopter could not get close enough. No charge.",true) end
local function landing(q,ground,strict) return {x=q.x,y=q.y,z=ground,ground=ground,limit=60,strict=strict} end
function stages.approach(j,p,at,dt)
 local q=j.place
 if can_glide(j) then
  local r=glide(j,q,j.hover and "hover" or "land")
  if j.glide.over or r~="busy" then j.stage="descend";j.age=0;log("EXTRACTION | descend");C.changed() end
  return
 end
 local r=fly(j,{x=q.x,y=q.y,z=q.ground+30,ground=q.ground,near=15,speed=25.0,limit=60},go,at,dt)
 if r=="done" then set_stage(j,"descend")
 elseif r=="stuck" and j.hover then no_hover(j)
 elseif r=="stuck" and not under(j,p) then set_down(j);set_stage(j,"descend") end
end
-- Once it comes down it goes all the way. Only something about 1 m under the skids makes
-- it stop, for 4 s at most and without climbing: in the air it cannot hit anyone.
local function below(j,p,q,dt)
 local s=j.pose;if not s or (j.jam or 0)>=4 then return false end
 local skids=s.z-(j.belly or 1.6)
 local hit=false
 if p and C.dist(p,s)<2.5 then
  if not j.warned then j.warned=true;C.say("Move away from under the helicopter.") end
  hit=skids-(p.z+0.9)<1.2
 end
 if not hit and skids-q.ground<3 then C.nearby({x=q.x,y=q.y,z=q.ground+1},3,function(h) if h~=j.heli then hit=true end end) end
 if hit then j.jam=(j.jam or 0)+dt end
 return hit
end
-- A car or a passer-by does not count: it moves on, a house does not.
local function moving(h)
 return h~=nil and C.valid(h) and N("ENTITY::DOES_ENTITY_EXIST",h)==true and (N("ENTITY::IS_ENTITY_A_VEHICLE",h)==true or N("ENTITY::IS_ENTITY_A_PED",h)==true)
end
local function refused(p,q)
 local shape=q.shape or L.shape;local spot={x=q.x,y=q.y,heading=q.heading or 0}
 for i=-1,1 do for k=-1,1 do
  local x,y=C.zone.spot(spot,i*shape.long,k*shape.wide)
  local hit,top,what=C.zone.probe(p.ped,x,y,q.ground+shape.above,x,y,q.ground-1.5)
  if not hit then return "no probe answer" end
  if math.abs(top-q.ground)>shape.flat and not moving(what) then return "covered or uneven" end
 end end
 return C.zone.built(p,q) or tight(p,q,moving)
end
function stages.descend(j,p,at,dt)
 j.crowd=not j.hover and not j.set_down and (j.pose and below(j,p,j.place,dt) or not j.pose and under(j,p))
 if j.set_down then
  if j.age<1.5 then return end
  if C.dist(at,j.place)<10 and math.abs(at.z-j.place.ground)<5 then park(j);ready_to_board(j)
  else send_away(j);finish("The helicopter could not land. No charge.",true) end
  return
 end
 local q=j.place
 if can_glide(j) then
  -- Looked at again from above, now that everything there is loaded: far away, a house
  -- may not have had its walls yet.
  if j.glide and j.glide.over and not q.seen and not j.hover then
   q.seen=true
   local why=refused(p,q)
   if why and (j.changes or 0)<4 then
    j.changes=(j.changes or 0)+1;log("EXTRACTION | place refused from above | "..why)
    j.glide=nil;j.pickup.zone.place=nil;set_stage(j,"place");return
   end
  end
  if glide(j,q,j.hover and "hover" or "land")=="done" then
   if j.hover then park(j) else touch(j) end
   ready_to_board(j)
  end
  return
 end
 local r=j.hover and fly(j,{x=q.x,y=q.y,z=q.z,ground=q.ground,high=q.high,near=8,level=3,speed=12.0,limit=45},hold,at,dt) or fly(j,landing(q,q.ground,10),land,at,dt)
 -- Too high is good enough for a hover: the player is taken aboard from there.
 if r=="done" or j.hover and r=="stuck" and C.dist(at,q)<=15 then park(j);ready_to_board(j)
 elseif r=="stuck" and j.hover then no_hover(j)
 elseif r=="stuck" and not under(j,p) then set_down(j);j.age=0 end
end
-- With the partner along, nobody leaves alone: a few seconds to get in, then a seat.
local function together(j,p,dt)
 if j.alone then return true end
 local mate,d=partner(j,p.ped)
 if mate and riding(j,mate) then
  log("EXTRACTION | partner aboard");j.alone=true;return true
 end
 if not mate then
  -- Lost from sight for one check is not gone.
  if j.wait and j.wait<8 then j.wait=j.wait+dt;return false end
  j.alone=true;log("EXTRACTION | no partner along");return true
 end
 if not j.wait then j.wait=0;j.seat_at=(j.hover or d<=8) and 1 or 4;log(string.format("EXTRACTION | partner %.0f m away",d));C.changed() end
 j.wait=j.wait+dt
 if j.wait>=12 then j.alone=true;log("EXTRACTION | partner could not be seated");C.say("Your partner could not board.",6);return true end
 if j.wait>=j.seat_at then
  local list=seats(j);j.mate_try=(j.mate_try or 0)+1
  local seat=list[(j.mate_try-1)%math.max(1,#list)+1]
  if seat then log("EXTRACTION | partner put in seat "..seat);try("PED::SET_PED_INTO_VEHICLE",mate,j.heli,seat) end
  j.seat_at=j.wait+1
 end
 return false
end
-- Prefer the actual game entry when there is exactly one parachute in the group.
local function chute_key()
 local api=vise.weapon
 if not api then return nil end
 if api.find then
  for _,name in ipairs({"GADGET_PARACHUTE","WEAPON_PARACHUTE","PARACHUTE"}) do
   local entry=api.find(name)
   if entry and C.finite(entry.hash) and entry.hash>0 then return entry.hash end
  end
 end
 if not api.catalog then return nil end
 local cat=api.catalog()
 if not cat or not cat.available then return nil end
 local key
 local group=vise.joaat and vise.joaat("GROUP_PARACHUTE")
 for _,w in ipairs(cat.weapons) do
  if w.group=="GROUP_PARACHUTE" or (group and group==w.group_hash) then
   if key or not C.finite(w.hash) or w.hash<=0 then return nil end
   key=w.hash
  end
 end
 return key
end
-- One request per controlled passenger per flight. Deployment stays manual.
local function parachute(j,ped)
 j.chutes=j.chutes or {}
 if j.chutes[ped] then return end
 j.chutes[ped]=true
 local resolved,live=pcall(chute_key)
 if not resolved then live=nil end
 -- Older runtimes can validate the two named gadget keys through the shop API.
 for _,key in ipairs(live and {live} or {0xFBAB5776,0xF44C59E3}) do
  local ok,valid=true,true
  if not live then ok,valid=try("ITEMDATABASE::_ITEMDATABASE_IS_KEY_VALID",key,0) end
  if ok and valid==true then
   local read,owned=try("WEAPON::HAS_PED_GOT_WEAPON",ped,key,0,false)
   if read and owned==true then log("EXTRACTION | PARACHUTE | already owned");return end
   if read and owned==false then
    local sent,result=try("VISE::_GIVE_ITEM_TO_PED",ped,key,1,0)
    log(string.format("EXTRACTION | PARACHUTE | %08X | request=%s",key,tostring(result)))
    if sent then j.check_chute={ped=ped,key=key,wait=0.6};return end
   end
   break
  end
 end
 log("EXTRACTION | PARACHUTE | no verified grant available")
 C.say("Parachute unavailable. Stay aboard.",6)
end
function stages.board(j,p,at,dt)
 if N("PED::IS_PED_IN_VEHICLE",p.ped,j.heli,false,false,false)==true then
  if N("VEHICLE::GET_PED_IN_VEHICLE_SEAT",j.heli,-1)~=j.pilot then
   if not reseat(j,p) then finish("The pilot was lost. No charge.",true) end
   return
  end
  parachute(j,p.ped)
  if not together(j,p,dt) then return end
  -- Unlocked from the inside only: the player must be able to step out.
  drop_prompt();lock(j,p.ped,false);unpark(j);untrack(j);j.reseats=0;j.from=at
  set_stage(j,"cruise");C.say(string.format("Eagle One airborne. Destination %.1f km away.",C.dist(at,j.target)/1000),7);return
 end
 if N("VEHICLE::GET_PED_IN_VEHICLE_SEAT",j.heli,-1)~=j.pilot and not reseat(j,p) then finish("The pilot was lost. No charge.",true);return end
 if j.entering then
  j.entering=j.entering+dt
  if j.entering>=0.5 and not j.placed then
   if C.phone_away() then return end
   j.placed=true
   if C.dist(p,at)<=18 then N("PED::SET_PED_INTO_VEHICLE",p.ped,j.heli,j.seat) end
  elseif j.entering>=3 then j.tried=(j.tried or 0)+1;j.entering=nil;j.placed=nil;C.changed() end
 end
 if j.age>L.HOLD then send_away(j);finish("The helicopter left without you. No charge.",true) end
end
-- True while the player is still carried. Otherwise the job has ended.
local function carried(j,p,at)
 if N("PED::IS_PED_IN_VEHICLE",p.ped,j.heli,false,false,false)==true then j.off=0
  if N("VEHICLE::GET_PED_IN_VEHICLE_SEAT",j.heli,-1)~=j.pilot and not reseat(j,p) then controls(j,p,"pilot out of the seat");return false end
  return true
 end
 j.off=(j.off or 0)+1;if j.off<4 then return false end
 send_away(j)
 if C.dist(at,j.from)<300 then finish("You left the helicopter. No charge.",true) else j.end_text="You left the helicopter.";set_stage(j,"out") end
 return false
end
-- Where to wait in the air: a little before the point, so that the place under the
-- helicopter can be examined too.
local function aim(j,at)
 local c=j.dest
 if c.site then return c end
 local d=C.dist(at,c)
 local k=d>60 and (d-60)/d or 0
 return {x=at.x+(c.x-at.x)*k,y=at.y+(c.y-at.y)*k}
end
function stages.cruise(j,p,at,dt)
 if not carried(j,p,at) then return end
 local s=j.dest;local d=C.dist(at,s)
 if s.site and d<150 and not j.checked then
  j.checked=true
  if not C.clear_area(s,14) then
   j.skipped[s.id]=true
   local n=0;for _ in pairs(j.skipped) do n=n+1 end
   local other=n<=3 and L.fallback(at,j.skipped)
   if not other then controls(j,p,"no free point");return end
   log("EXTRACTION | "..s.id.." occupied, going to "..other.id)
   j.dest=other;j.hold=nil;j.checked=nil;j.leg=nil;C.changed();return
  end
 end
 j.hold=j.hold or aim(j,at)
 j.top=j.top or math.max(j.from.z,s.ground)+90
 j.limit=j.limit or 90+d/8
 local q=j.hold
 local r
 if can_glide(j) then
  r=glide(j,{x=q.x,y=q.y,z=j.top,ground=s.ground,speed=L.CRUISE},"go");j.glide.z=j.top
  ahead(j,p,at,q)
 else
  r=fly(j,{x=q.x,y=q.y,z=j.top,ground=s.ground,near=30,speed=L.CRUISE,limit=j.limit},go,at,dt)
 end
 if r=="done" then set_stage(j,s.site and "arrive" or "search") elseif r=="stuck" then controls(j,p,"no progress") end
end
local height,slope=buffer.create(4),buffer.create(16)
-- In the air near the GPS point: the same rules as for the first landing.
function stages.search(j,p,at)
 if not carried(j,p,at) then return end
 local c,o=j.dest,j.search
 local top=at.z-6
 if not o then
  local ok,known=try("MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD",c.x,c.y,top,height,slope)
  local list=roads(c,ok and known==true and buffer.readf32(height,0) or c.ground,110)
  local function add(x,y) local q={x=x,y=y,heading=0,top=top,low=-100,high=top,surveyed=true};q.d=C.dist(c,q);list[#list+1]=q end
  add(c.x,c.y)
  for _,ring in ipairs({14,22,32,44,58,74,92,110}) do
   local turns=ring<50 and 8 or 12
   for turn=0,turns-1 do local a=turn*2*math.pi/turns;add(c.x+math.cos(a)*ring,c.y+math.sin(a)*ring) end
  end
  -- The nearest first, a road before a field that is hardly closer.
  table.sort(list,function(a,b) return a.d*(a.road and 0.7 or 1)<b.d*(b.road and 0.7 or 1) end)
  o={v={kind="heli"},shape=L.shape,radius=12,site={id="gps",x=c.x,y=c.y,ground=c.ground,heading=0},zone={i=0,why={},list=list}};j.search=o
 end
 local state,q
 for _=1,4 do state,q=C.zone.step(o,{x=at.x,y=at.y,z=at.z,ped=p.ped});if state~="busy" or o.zone.place then break end end
 if state=="full" then
  local why={};for reason,n in pairs(o.zone.why) do why[#why+1]=reason.." x"..n end;table.sort(why)
  log("EXTRACTION | no place at the GPS point | try "..j.try.." | "..table.concat(why,", "))
  if j.try<8 then
   if j.try==0 then C.say("No room to land at your GPS point. Looking close by.",7) end
   gps_dest(j,j.try+1);set_stage(j,"cruise");return
  end
  local site=L.fallback(at)
  if not site then controls(j,p,"no free point");return end
  j.dest=site;j.hold=nil;j.limit=nil;j.glide=nil;j.checked=nil;j.free=true;set_stage(j,"cruise")
  C.say("No safe place to land near your GPS point. Move it on the map, or you are dropped at "..site.name..", free.",9);return
 end
 if state~="found" then return end
 q.ground=q.z-0.5
 local function refuse(why) o.zone.why[why]=(o.zone.why[why] or 0)+1 end
 local spot=o.zone.list[o.zone.i] or {}
 if not spot.road and C.zone.on_roof({x=at.x,y=at.y,z=at.z,ped=p.ped},q,top) then return refuse("roof") end
 local built=C.zone.built(p,q) or tight(p,q);if built then return refuse(built) end
 if in_water(q) then return refuse("water") end
 if C.zone.probe(p.ped,q.x,q.y,math.max(at.z,q.ground+L.UP)+5,q.x,q.y,q.ground+3)~=false then return refuse("no open sky") end
 local far=C.dist(at,q)
 if far>20 and C.zone.probe(p.ped,at.x+(q.x-at.x)*12/far,at.y+(q.y-at.y)*12/far,at.z-4,q.x,q.y,at.z-4)~=false then return refuse("blocked on the way") end
 local off=C.dist(j.target,q)
 log(string.format("EXTRACTION | GPS landing place %.1f %.1f %.1f | %s | %.0f m from the point",q.x,q.y,q.z,spot.road and "road" or "open ground",off))
 j.dest={name="your GPS point",x=q.x,y=q.y,ground=q.ground,heading=spot.road and q.heading or nil};j.jam=nil;j.crowd=nil;set_stage(j,"arrive")
 C.say(off<30 and "Landing at your GPS point." or string.format("Landing %.0f m from your GPS point.",off),7)
end
function stages.arrive(j,p,at,dt)
 if not carried(j,p,at) then return end
 local r
 if can_glide(j) then
  j.crowd=below(j,nil,j.dest,dt)
  r=glide(j,{x=j.dest.x,y=j.dest.y,z=j.dest.ground,ground=j.dest.ground,heading=j.dest.heading},"land")
  if r=="done" then touch(j) end
 else
  local q=landing(j.dest,j.dest.ground);q.limit=90
  r=fly(j,q,land,at,dt)
 end
 if r=="done" then set_stage(j,"out");C.say("Landing complete. You can step out, Agent.",7) elseif r=="stuck" then controls(j,p,"no landing") end
end
-- The player was carried: this is the only place where money is taken, once.
function stages.out(j,p)
 j.near=N("PED::IS_PED_IN_VEHICLE",p.ped,j.heli,false,false,false)~=true
 if j.free then finish("There was no safe place to land near your GPS point. No charge.");return end
 if C.other_payment("extraction") then return end
 local b=C.balances()
 local text=j.end_text or "Extraction complete."
 if not b or b.bank<j.fee or b.spendable<j.fee then
  if j.age<5 then return end
  finish(text.." The fee could not be taken.");return
 end
 start_wait();j.bank=b.bank;j.text=text
 j.stage="paid";j.age=0;C.changed()
 local ok,paid=pcall(N,"VISE::_BANK_DEBIT",j.fee)
 log("EXTRACTION DEBIT | requested="..j.fee.." | result="..tostring(paid))
 if ok and (paid==0 or paid==-1) then j.declined=true end
end
-- Runs without the player checks: a payment must end whatever happens.
local function settle(j)
 local b=C.balances()
 if j.declined then finish(j.text.." The fee was declined, nothing was taken.")
 elseif b and b.bank==j.bank-j.fee then finish(j.text.." Fee: "..j.fee..".")
 elseif j.age>=5 then finish(j.text.." Check your balance: the fee could not be confirmed.") end
end
-- One pin, on the landing place, until the player is aboard. As for the crate, the game
-- only lets the script that made a pin remove it, so a refused removal is retried.
function L.pin(dt)
 L.pin_wait=L.pin_wait-dt;if L.pin_wait>0 or not C.map_enabled then return end
 L.pin_wait=0.75
 local m,j=L.marker,L.job
 local q=j and j.place and (j.stage=="model" or j.stage=="heli" or j.stage=="pilot" or j.stage=="approach" or j.stage=="descend" or j.stage=="board") and j.place or nil
 if m and m.q~=q then
  if (m.tries or 0)>=24 then return end
  m.tries=(m.tries or 0)+1
  local exists,x,y=pcall(N,"MAP::GET_BLIP_COORDS",m.id)
  -- Never touch a number the game has given to another pin.
  if exists and C.finite(x) and C.finite(y) and (x~=0 or y~=0) and C.dist({x=x,y=y},m.q)<2 then
   local buf=buffer.create(4);buffer.writei32(buf,0,m.id);pcall(N,"MAP::REMOVE_BLIP",buf)
  else L.marker=nil;log("EXTRACTION PIN | removed") end
  return
 end
 if not q or m or q.pin_failed or not C.player(false) then return end
 for _,n in ipairs({"MAP::BLIP_ADD_FOR_COORDS","MAP::GET_BLIP_COORDS","MAP::REMOVE_BLIP"}) do if not C.has_native(n) then return end end
 local ok,id=pcall(N,"MAP::BLIP_ADD_FOR_COORDS",C.pin_style(),q.x,q.y,q.ground)
 if ok and type(id)=="number" and id>0 then L.marker={id=id,q=q};C.dress_pin(id);log("EXTRACTION PIN | "..id)
 else q.pin_failed=true;log("EXTRACTION PIN FAILED | "..tostring(id)) end
end
-- Every game frame: the mod's own flight, and the button that would steal the helicopter.
local ENTER=0xCEFD9220
function L.frame(dt)
 local j=L.job
 -- No new traffic while it lands and waits. The cars already there are left alone.
 if j and j.pose and not L.busy_roads and (j.stage=="descend" or j.stage=="board" or j.stage=="arrive" or j.stage=="out") then
  local ok=try("VEHICLE::SET_VEHICLE_DENSITY_MULTIPLIER_THIS_FRAME",0.0)
  if not (ok and try("VEHICLE::_SET_VEHICLE_DENSITY_MULTIPLIER_ON_ROADS_THIS_FRAME",0.0)) then L.busy_roads=true end
 end
 local held=j and j.heli and j or L.last
 if held and held.near and C.has_native("PAD::DISABLE_CONTROL_ACTION") then pcall(N,"PAD::DISABLE_CONTROL_ACTION",0,ENTER,false) end
 if not (j and j.pose or L.last and L.last.pose) then return end
 for i=1,2 do
  local o=L.last
  if i==1 then o=j end
  if o and o.pose then
  local ok,why=pcall(glide_frame,o,dt)
  if not ok then log("EXTRACTION | scripted flight off | "..tostring(why));o.no_glide=true;o.leg=nil;pcall(release,o) end
 end end
end
-- After the ride: it waits for the player to step away, then flies off.
local function leave(dt)
 local o=L.last;if not o then return end
 o.age=o.age+dt
 local at=where(o.heli);if not at then L.last=nil;return end
 local p=C.player(false);if not p then return end
 local aboard=N("PED::IS_PED_IN_VEHICLE",p.ped,o.heli,false,false,false)==true
 local d=C.dist(p,at)
 o.near=not aboard and d<25
 if not aboard and not o.locked then secure(o,p.ped) end
 if o.leaving then
  o.leaving=o.leaving+dt
  -- Out of sight: back to the game, which clears its own traffic.
  if d>450 or o.leaving>60 or not o.pose then release(o);pcall(send_away,o);L.last=nil end
  return
 end
 -- The service stopped in mid-air with the player aboard: someone must fly it.
 if aboard and o.pose and not o.landed then
  if not C.phone_away() then L.give(o,p);L.last=nil;C.say("You have the controls.",6) end
  return
 end
 -- The partner gets out as well before it flies off.
 if not aboard and o.landed then
  local mate=partner(o,p.ped)
  if mate and riding(o,mate) then
   o.out=(o.out or 0)+dt
   if o.out>=2 and not o.asked then o.asked=true;log("EXTRACTION | partner asked to step out");try("TASK::TASK_LEAVE_ANY_VEHICLE",mate,0,0) end
   if o.out>=8 and (o.pulled or 0)<3 and o.out>=8+3*(o.pulled or 0) then o.pulled=(o.pulled or 0)+1;log("EXTRACTION | partner taken out");try("TASK::CLEAR_PED_TASKS_IMMEDIATELY",mate,false,false) end
   if o.out<20 then return end
  end
 end
 -- Without its pilot it stays where it is, locked and still.
 if (o.parked or o.pose) and not aboard and (d>12 or o.age>40) and o.pilot and where(o.pilot) and N("VEHICLE::GET_PED_IN_VEHICLE_SEAT",o.heli,-1)==o.pilot then send_away(o) end
 if o.age>300 or not aboard and d>150 and not o.leaving then release(o);unpark(o);L.last=nil end
end
function L.step(dt)
 L.pin(dt);leave(dt);watch_gps(dt)
 L.remaining=math.max(0,L.remaining-dt)
 local j=L.job;if not j then return end
 j.age=j.age+dt
 if j.stage=="paid" then settle(j);return end
 if j.track then
  local ok,no=pcall(C.untrack_tick,j.track,dt)
  if not ok then log("EXTRACTION | tracker "..tostring(no));j.track=nil end
 end
 local p,why=C.player(false)
 -- The player may switch to the partner: still the same two people.
 if p and p.ped~=j.ped and j.heli and partner(j,p.ped)==j.ped then
  log("EXTRACTION | the player switched to the partner");j.ped=p.ped
  if j.stage=="board" and not riding(j,p.ped) then secure(j,p.ped);j.entering=nil;j.placed=nil else lock(j,p.ped,false) end
 end
 if not p or p.ped~=j.ped then
  j.lost=(j.lost or 0)+dt
  if j.lost>=4 then
   if j.frozen and j.heli then set_down(j) end
   finish((why or "Player changed")..". Extraction ended. No charge.",true)
  end
  return
 end
 j.lost=0
 if (j.stage=="cruise" or j.stage=="search" or j.stage=="arrive") and
    (not j.chutes or not j.chutes[p.ped]) and riding(j,p.ped) then parachute(j,p.ped) end
 local check=j.check_chute
 if check then
  check.wait=check.wait-dt
  if check.wait<=0 then
   j.check_chute=nil
   if p.ped==check.ped and riding(j,p.ped) then
    local ok,owned=try("WEAPON::HAS_PED_GOT_WEAPON",p.ped,check.key,0,false)
    log("EXTRACTION | PARACHUTE | verified="..tostring(ok and owned==true))
    if not ok or owned~=true then C.say("Parachute unconfirmed. Stay aboard.",6) end
   end
  end
 end
 if j.landed and not j.solid and free_of(j) then solid(j,true) end
 local at
 if j.heli and j.stage~="pilot" and j.stage~="out" then
  at=where(j.heli)
  j.near=at and C.dist(p,at)<25 and N("PED::IS_PED_IN_VEHICLE",p.ped,j.heli,false,false,false)~=true
  if not at or N("ENTITY::IS_ENTITY_DEAD",j.heli)==true then finish("The helicopter was lost. No charge.",true);return end
  if j.pilot and (not where(j.pilot) or N("PED::IS_PED_DEAD_OR_DYING",j.pilot,true)==true) then
   if N("PED::IS_PED_IN_VEHICLE",p.ped,j.heli,false,false,false)==true then controls(j,p,"pilot lost") else finish("The pilot was lost. No charge.",true) end
   return
  end
 end
 if j.place and (L.fast() or j.stage=="model" or j.stage=="approach" or j.stage=="descend" or j.stage=="board") and C.dist(p,j.place)>L.REACH then
  if j.frozen and j.heli then set_down(j) else send_away(j) end
  finish("You went too far from the landing place. No charge.",true);return
 end
 -- Moved on the map: it follows, until it is landing. Removed: it keeps the last one.
 local g=L.point
 if g and j.stage~="arrive" and j.stage~="out" and C.dist(g,j.target)>25 then
  local flying=j.stage=="cruise" or j.stage=="search"
  log(string.format("EXTRACTION | GPS point moved to %.0f %.0f",g.x,g.y))
  j.target=g
  if flying then j.top=nil;j.checked=nil end
  local leg=j.leg;local held=j.glide
  gps_dest(j,0);if not flying then j.leg=leg;j.glide=held end
  C.changed()
  if flying then set_stage(j,"cruise");C.say(string.format("New destination, %.1f km.",C.dist(at,g)/1000),6) end
 end
 stages[j.stage](j,p,at,dt)
end
-- An error never charges and never leaves the player stuck in a frozen helicopter.
function L.failed_step(problem)
 log("EXTRACTION ERROR | "..tostring(problem))
 local j=L.job;if not j then return end
 if j.stage=="paid" then finish("Check your balance: the fee could not be confirmed.");return end
 if j.frozen and j.heli then pcall(set_down,j) end
 -- In the air, someone must fly it.
 if j.stage=="cruise" or j.stage=="search" or j.stage=="arrive" then
  pcall(function() local p=C.player(false);if p and N("PED::IS_PED_IN_VEHICLE",p.ped,j.heli,false,false,false)==true then controls(j,p,"error") end end)
  if not L.job then return end
 end
 finish("The extraction stopped on an error. No charge.",true)
end
function L.unload()
 -- Never left hanging frozen in the sky.
 for _,o in ipairs({L.job or false,L.last or false}) do if o then if o.pose then pcall(release,o);pcall(send_away,o) else pcall(unpark,o) end end end
 L.last=nil
 if L.job then pcall(stop,L.job);L.job=nil end
 L.pin_wait=0;pcall(L.pin,1) end
return L
end
