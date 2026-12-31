-- Rented vehicles stay rented: garages should neither store nor buy them.
-- No known native closes those two choices alone. Two means are used, on our own vehicles only:
-- the game's "can be resprayed" switch, set off at delivery, and next to a shop the military
-- tracker, which shops do not handle (the lighter ones are accepted later in the story). It is
-- taken off again on the way out, so the police never follow the vehicle elsewhere.
-- Seen in game: a shop turns away a rental carrying that tracker. The unmarked police cars never
-- get one. They already carry the police parts nobody sees (siren, plate) and shops still took
-- them, and no known native declares a vehicle to be the police's: they are kept out by hand.
-- So is any ground vehicle that refuses the tracker: pushed back in front of the shop door, then
-- put back where it was a moment before if the push does nothing (KEPT OUT lines in the log).
-- Last, should one get in anyway, the shop's menu does not take the "accept" button for it. The
-- "quit" button is left alone, so nobody is ever locked in.
return function(C)
 local M={cars={},age=0,near=false,DOOR=18,WIDE=7,CORE=8,BACK=24,PUSH=4,MENU=10}
 local N,log=C.N,C.log
 local TRACKER,SLOT,RANGE,KEEP=0x6CFDDD3E,0x8C570222,70,90
 local ADD,REMOVE="VEHICLE::_ADD_MOD_ITEM_TO_VEHICLE","VEHICLE::_REMOVE_MOD_ITEM_FROM_VEHICLE"
 local RESPRAY="VEHICLE::SET_CAN_RESPRAY_VEHICLE"
 -- Pay 'n' Spray and workshops (places from the VISE menu, MIT licence).
 M.SHOPS={
  {-6633.10,-133.90,7.00}, -- Capri Classic
  {-3092.30,-6616.10,2.40}, -- Coastal Auto Care
  {-1151.40,-126.50,3.50}, -- Euroform Automotive
  {-5520.90,6951.80,6.00}, -- Ledford Motorcycle Workshop
  {-2243.80,287.40,4.70}, -- Lowballers Customs
  {-3959.20,5004.60,18.40}, -- Mud Club Auto Repair
  {-1850.20,5649.40,28.70}, -- One-Eyed Willie's Auto Shop
  {-2703.90,4013.30,24.80}, -- Pay 'n' Spray - Ambrosia
  {-1828.90,357.10,3.40}, -- Pay 'n' Spray - Balsero
  {-632.40,-252.90,3.00}, -- Pay 'n' Spray - Downtown
  {-6302.80,-665.80,8.60}, -- Pay 'n' Spray - Grassrivers
  {-5746.90,6637.10,14.70}, -- Pay 'n' Spray - Grayson
  {-2965.90,-3442.30,9.00}, -- Pay 'n' Spray - Hamlet
  {-2479.00,-6044.70,3.10}, -- Pay 'n' Spray - Key Lento
  {-1134.30,1208.30,6.70}, -- Pay 'n' Spray - La Perle
  {-1077.50,6522.10,28.70}, -- Pay 'n' Spray - Millport
  {1823.70,917.30,3.90}, -- Pay 'n' Spray - Ocean Beach
  {-6584.70,3905.20,0.00}, -- Pay 'n' Spray - Port Gellhorn
  {-1572.70,-1630.20,3.70}, -- Pay 'n' Spray - Salton
  {-6428.30,-6280.70,3.20}, -- Pay 'n' Spray - Southwind
  {-443.70,1766.10,3.10}, -- Pay 'n' Spray - Stockyard
  {313.10,3752.30,10.00}, -- Pay 'n' Spray - Waning Sands
  {1488.30,2146.10,5.50}, -- Pay 'n' Spray - Washington Beach
  {-4980.50,-3443.70,4.50}, -- Pay 'n' Spray - Watson Bay
  {135.00,289.90,2.90}, -- Pay 'n' Spray - Waxman Island
  {-4206.40,-264.90,11.10}, -- Pay 'n' Spray - West Vice-Dale County
  {-872.30,975.00,4.80}, -- Rideout Customs
  {-250.40,1957.70,3.50}, -- Stockyard Speedshop
  {-1611.90,390.00,6.80}, -- Vice Auto Customs
  {-398.70,1686.50,10.30}, -- Vice Vinyl
  {-6291.90,4226.60,24.00}, -- Wasteland Off-Road
  {-6407.60,2615.10,17.10}, -- Whisler Motorsport
 }
 local function by_shop(x,y,range)
  for _,s in ipairs(M.SHOPS) do if (x-s[1])^2+(y-s[2])^2<=range*range then return s end end
 end
 local function barred(car)
  return car.o.v.kind=="ground" and not car.on and (car.o.v.police~=nil or (car.tries or 0)>=2)
 end
 -- A passing car goes by: only one heading for the door, or already on it, is stopped.
 local function keep_out(dt)
  local g=M.gate;if not g then return end
  g.t=g.t+dt;if g.t<0.05 then return end
  local t=g.t;g.t=0
  local car,s=g.car,g.shop
  if not C.same(car.o,car.h) then M.gate=nil;return end
  local x,y,z=N("ENTITY::GET_ENTITY_COORDS",car.h,true)
  local dx,dy=x-s[1],y-s[2];local d=math.sqrt(dx*dx+dy*dy)
  local vx,vy=g.x and (x-g.x)/t or 0,g.y and (y-g.y)/t or 0
  g.x,g.y=x,y
  g.d=d;g.since=(g.since or 99)+t
  if d>=M.BACK then
   local last=g.trail;if not last or (x-last.x)^2+(y-last.y)^2>=4 then g.trail={x=x,y=y,z=z} end
   g.stuck=nil;g.out=(g.out or 0)+t;if g.out>3 then g.puts,g.total=0,0;g.lost=nil end;return
  end
  g.out=0;g.high=math.abs(z-s[3])>6
  -- The shop holds the car whatever is done: no endless fight with its own scene.
  if g.high or g.lost or d<0.5 then return end
  local speed=math.sqrt(vx*vx+vy*vy)
  local closing=-(vx*dx+vy*dy)/d
  local side=speed>0.5 and math.abs(vx*dy-vy*dx)/speed or 0
  local coming=d<M.DOOR and closing>0.5 and side<M.WIDE
  if not coming and not (d<M.CORE and closing>-2) then if not (g.stuck and d<M.CORE) then g.stuck=nil end;return end
  local pushed=C.has("ENTITY::SET_ENTITY_VELOCITY") and pcall(N,"ENTITY::SET_ENTITY_VELOCITY",car.h,dx/d*M.PUSH,dy/d*M.PUSH,0)
  g.stuck=(g.stuck or 0)+t
  if not g.told then g.told=true;log(string.format("RENTAL LOCK | %s | KEPT OUT | %.1f m from the shop | push=%s",car.o.v.id,d,tostring(pushed)));C.notify("Shops do not take CIA vehicles.") end
  if (not pushed or g.stuck>=0.25) and g.trail and C.has("ENTITY::SET_ENTITY_COORDS_NO_OFFSET") then
   local b=g.trail
   local ok=pcall(N,"ENTITY::SET_ENTITY_COORDS_NO_OFFSET",car.h,b.x,b.y,b.z,false,false,false,0.0)
   if pushed then pcall(N,"ENTITY::SET_ENTITY_VELOCITY",car.h,0,0,0) end
   log(string.format("RENTAL LOCK | %s | KEPT OUT | put back from %.1f m | %s",car.o.v.id,d,tostring(ok)))
   g.stuck=nil;g.x,g.y=nil,nil
   -- Four in a row that did not hold, or many in a short time.
   g.total=(g.since<20 and g.total or 0)+1;g.puts=g.since<0.8 and (g.puts or 0)+1 or 0;g.since=0
   if g.puts>=3 or g.total>=12 then g.lost=true;log("RENTAL LOCK | "..car.o.v.id.." | the shop keeps it, only its menu stays locked") end
  end
 end
 -- Every tick, or the game reads the button: only next to the shop, in the vehicle or beside it.
 local ACCEPT=0x43DBF61F -- INPUT_GAME_MENU_ACCEPT
 local function lock_menu()
  local g=M.gate
  if not g or not g.d or g.d>M.MENU or g.high or not C.has("PAD::DISABLE_CONTROL_ACTION") or C.phone and C.phone() then return end
  local ok=pcall(N,"PAD::DISABLE_CONTROL_ACTION",0,ACCEPT,false)
  if not g.menu then g.menu=true;log(string.format("RENTAL LOCK | %s | %.1f m from the shop | menu locked=%s",g.car.o.v.id,g.d,tostring(ok))) end
 end
 local function switch(car)
  if not C.has(RESPRAY) then return "unavailable" end
  local ok,why=pcall(N,RESPRAY,car.h,false);return ok and "asked" or tostring(why)
 end
 local function fitted(car) return N("VEHICLE::_IS_MOD_INSTALLED_ON_VEHICLE",car.h,TRACKER)==true end
 -- Older rentals stay in the world, so every delivered vehicle is remembered, not only the last.
 function M.add(o,h)
  local car={o=o,h=h}
  M.cars[#M.cars+1]=car;if #M.cars>40 then table.remove(M.cars,1) end
  log("RENTAL LOCK | "..o.v.id.." | respray switch "..switch(car))
 end
 local function release(car)
  car.tries=0;if not car.on then return end
  car.on=false
  if C.same(car.o,car.h) then pcall(N,REMOVE,car.h,TRACKER);log("RENTAL LOCK | "..car.o.v.id.." | tracker off") end
 end
 local function aboard(ped)
  if N("PED::IS_PED_IN_ANY_VEHICLE",ped,true,false,false)~=true then return end
  for i=#M.cars,1,-1 do
   local car=M.cars[i]
   if not C.same(car.o,car.h) then table.remove(M.cars,i)
   elseif N("PED::IS_PED_IN_VEHICLE",ped,car.h,false,false,false)==true then return car end
  end
 end
 -- Every game tick: a quarter of a second between two pushes would let a car through.
 function M.frame(dt) if M.gate then keep_out(dt);lock_menu() end end
 function M.step(dt)
  M.age=M.age+dt;if M.age<0.3 or #M.cars==0 then return end
  M.age=0
  local ped=N("PLAYER::GET_PLAYER_PED",0);if not C.valid(ped) then return end
  local x,y=N("ENTITY::GET_ENTITY_COORDS",ped,true)
  local shop=by_shop(x,y,M.near and KEEP or RANGE)
  if not shop then
   M.gate=nil
   if M.near then M.near=false;for _,car in ipairs(M.cars) do release(car) end end
   return
  end
  M.near=true
  local car=aboard(ped)
  -- The shop's scene may take the player out of the seat: the car it holds is still ours.
  local g=M.gate
  if not car and g and g.shop==shop and g.d and g.d<=M.MENU and C.same(g.car.o,g.car.h) and (x-shop[1])^2+(y-shop[2])^2<=225 then return end
  if not car or not barred(car) then M.gate=nil
  elseif not M.gate or M.gate.car~=car or M.gate.shop~=shop then M.gate={car=car,shop=shop,t=0} end
  -- The delivery itself still takes trackers off for a few seconds: not before it is done.
  -- Never a tracker on an unmarked police car.
  if car and car.o.v.police then if not car.tries or car.tries==0 then car.tries=1;switch(car) end;return end
  if not car or car.on or car.o.tracker_stage or car.o.police or (car.tries or 0)>=3 then return end
  if (car.tries or 0)==0 then switch(car) end
  car.tries=(car.tries or 0)+1
  if not C.has(ADD) then car.tries=3;log("RENTAL LOCK | tracker unavailable");return end
  if fitted(car) then car.on=true;return end
  pcall(N,ADD,car.h,TRACKER)
  car.on=fitted(car)
  if car.on or car.tries==3 then log("RENTAL LOCK | "..car.o.v.id.." | next to a shop | tracker "..(car.on and "fitted" or "refused by the game")) end
 end
 function M.unload() for _,car in ipairs(M.cars) do pcall(release,car) end end
 return M
end
