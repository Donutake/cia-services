-- Armored and unmarked cars: delivered at a free place next to the player, instead of the
-- surveyed pickup points. Uses the checks of the delivery zones (cia_services.luau).
return function(C)
 local N,log=C.N,C.log
 for n,s in pairs({["PATH::IS_POINT_ON_ROAD"]="v3->b",["WATER::GET_WATER_HEIGHT_NO_WAVES"]="v3,buf->b"}) do C.sig[n]=s end
 local L={off=false,FAST=5,AREA=4}
 -- Half length and half width kept free, as in cia_services.luau.
 local CAR={long=3.5,wide=1.75,gap=0.5,heights={0.5,1.4},above=4,flat=0.35}
 local TRUCK={long=4.25,wide=2,gap=0.5,heights={0.5,1.4,2.3},above=5,flat=0.35}
 local gz,normal,water=buffer.create(4),buffer.create(16),buffer.create(4)
 function L.site(p)
  return {id="near",name="Near you",category="near",near=true,interior=0,x=p.x,y=p.y,z=p.z,survey_z=p.z,ground=p.z-1,heading=0}
 end
 -- Off the road and in sight first, then on the road, then behind something.
 local BANDS={{sight=true,level=2.5},{sight=true,level=2.5,road=true},{level=4}}
 local RINGS={9,12,16,20,26,33,42,50}
 local TURNS={0,1,-1,2,-2,3,-3,4,-4,5,-5,6}
 local function facing(p)
  local ok,h=pcall(N,"ENTITY::GET_ENTITY_HEADING",p.ped)
  return ok and C.finite(h) and h or 0
 end
 -- Place number i around p, or nil after the last. Made one at a time: the search starts
 -- again whenever the player moves, long before it has seen all 288.
 local function place(p,h,i)
  local n=i-1
  local band=BANDS[math.floor(n/(#RINGS*#TURNS))+1];if not band then return nil end
  local ring=RINGS[math.floor(n/#TURNS)%#RINGS+1]
  local a=h+TURNS[n%#TURNS+1]*math.pi/6
  return {x=p.x-math.sin(a)*ring,y=p.y+math.cos(a)*ring,band=band}
 end
 -- What rules a place out whatever the direction of the car. Returns the place, or nil and why.
 local function look(c,p,road_known)
  local feet=p.z-1
  if N("MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD",c.x,c.y,feet+c.band.level+1,gz,normal)~=true then return nil,"ground not loaded" end
  local h,nz=buffer.readf32(gz,0),buffer.readf32(normal,8)
  if not C.finite(h) or not C.finite(nz) or nz<0.92 or math.abs(h-feet)>c.band.level then return nil,"other level or slope" end
  if road_known then
   local ok,road=pcall(N,"PATH::IS_POINT_ON_ROAD",c.x,c.y,h)
   if ok and c.band.sight and (road==true)~=(c.band.road==true) then return nil,"road" end
  elseif c.band.road then return nil,"road" end
  if C.has_native("WATER::GET_WATER_HEIGHT_NO_WAVES") then
   local ok,wet=pcall(N,"WATER::GET_WATER_HEIGHT_NO_WAVES",c.x,c.y,h+1,water)
   if ok and wet==true and buffer.readf32(water,0)>h-0.1 then return nil,"water" end
  end
  if C.indoors(p.ped,c.x,c.y,h+1) then return nil,"indoors" end
  local q={x=c.x,y=c.y,z=h+0.5,ground=h}
  if C.zone.on_roof(p,q,feet+c.band.level+1) then return nil,"roof" end
  if not C.clear_area(q,L.AREA) then return nil,"vehicle" end
  return q
 end
 -- One place, or a few probe lines, per call: VISE stops a script that works too long.
 -- Returns "found" and the place, "full", "fast" while the player drives, or "busy".
 function L.step(o,p,dt)
  local j=o.near
  if not j then j={clock=0,last=p,speed=0};o.near=j end
  j.clock=j.clock+dt
  if j.clock>=0.5 then j.speed=C.dist(p,j.last)/j.clock;j.last=p;j.clock=0 end
  if j.speed>L.FAST then j.from=nil;j.spot=nil;return "fast" end
  if not C.zone.probes() then error("no obstacle check on this VISE version",0) end
  if not j.from or C.dist(p,j.from)>8 then
   j.from=p;j.heading=facing(p);j.i=0;j.spot=nil;j.why={}
   j.road=C.has_native("PATH::IS_POINT_ON_ROAD")
  end
  local shape=o.v.id=="stockade" and TRUCK or CAR
  local function refuse(why)
   j.why[why]=(j.why[why] or 0)+1
   local q=j.spot
   -- The same place across, before the next one.
   if q and not q.across then q.across=true;q.heading=j.heading+math.pi/2;q.stage=nil;q.n=0 else j.spot=nil end
   return "busy"
  end
  if not j.spot then
   for _=1,3 do
    j.i=j.i+1
    local c=place(j.from,j.heading,j.i)
    if not c then
     local why={};for reason,n in pairs(j.why) do why[#why+1]=reason.." x"..n end;table.sort(why)
     local line="NEAR | no free place | "..table.concat(why,", ")
     if line~=L.last then L.last=line;log(line) end
     j.from=nil;return "full"
    end
    local q,why=look(c,p,j.road)
    if q then q.heading=j.heading;q.sight=c.band.sight;q.n=0;j.spot=q;return "busy" end
    j.why[why]=(j.why[why] or 0)+1
   end
   return "busy"
  end
  local q=j.spot
  if not q.stage then
   local good,why=C.zone.open_ground(q,shape,p,q.sight and {x=p.x,y=p.y,ground=p.z-1} or nil)
   if not good then return refuse(why) end
   q.stage="lines";return "busy"
  end
  for _=1,C.zone.LINES do
   q.n=q.n+1
   local x1,y1,x2,y2,h=C.zone.line(q,shape,q.n)
   if not x1 then
    log(string.format("NEAR | place %d | %.0f m | %.1f %.1f %.1f",j.i,C.dist(p,q),q.x,q.y,q.ground))
    return "found",{x=q.x,y=q.y,z=q.z,heading=q.heading}
   end
   if C.zone.probe(p.ped,x1,y1,h,x2,y2,h)~=false then return refuse("wall, tree or object") end
  end
  return "busy"
 end
 -- The player moved on, or stands where the car is about to be.
 function L.left(o,p) return p==nil or C.dist(p,o.point)>90 or C.dist(p,o.point)<6 or math.abs(p.z-o.point.z)>12 end
 -- Same model already in the street: it must never be taken for the new one.
 function L.remember(o)
  o.others={};C.nearby(o.point,40,function(h) o.others[h]=true end)
 end
 function L.where(p,q)
  local names={"N","NE","E","SE","S","SW","W","NW"}
  return string.format("%.0f m %s of you",C.dist(p,q),names[math.floor((math.deg(math.atan2(q.x-p.x,q.y-p.y))+382.5)%360/45)+1])
 end
 return L
end
