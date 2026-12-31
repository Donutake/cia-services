-- CIA Services | outfits: what the outfit crate puts on, and the way back to the player's
-- own clothes. Loaded by cia_services.luau, which hands over its own checked helpers in C.
--
-- The clothes come from the game itself. An outfit is a list of pieces, each an item and
-- a variant, put into one of the game's outfit collections together with the player's own
-- head, body, hair and jewellery, then put on the player in one go. This is the way VISE
-- documents and has tested in game (docs/luau-cookbook.md). Nothing goes into the wardrobe
-- or the save: the player's own clothes are listed first, and come back when asked.
return function(C)
local N,log=C.N,C.log
local JASON,LUCIA=0x072B3FF4,0xD058819F
local NONE=string.rep("\0",16)
local O={KEY="cia_outfit_v1_",NAMES=40,WAIT=6,fees={500,750,1000,1000,1500,2000,3000,5000},held={},own={},loaded={},check=0,CHECK=2,clock=0}
for n,s in pairs({
 ["PLAYER::_GET_PLAYER_CHARACTER_HASH"]="i32->u32",
 ["ENTITY::GET_ENTITY_HEALTH"]="h->i32",
 ["MISC::_REQUEST_OUTFIT_COLLECTION"]="->i32",
 ["MISC::_RELEASE_OUTFIT_COLLECTION"]="i32->",
 ["MISC::_COPY_PED_OUTFIT_TO_COLLECTION"]="h,i32->b",
 ["MISC::_INSERT_OUTFIT_COLLECTION_ITEM"]="i32,u64->b",
 ["MISC::_REMOVE_OUTFIT_COLLECTION_ITEMS_WITH_TAG"]="i32,u32->b",
 ["MISC::_GET_APPEARANCE_OF_OUTFIT_COLLECTION"]="i32->h",
 ["MISC::_HAS_OUTFIT_REQUEST_LOADED"]="h->b",
 ["MISC::_RELEASE_OUTFIT_REQUEST"]="h->",
 ["INVENTORY::_APPLY_INVENTORY_ITEM_TO_PED"]="h,h,b->b",
 ["VISE::_LOAD_OUTFIT_COLLECTION"]="i32->b",
 ["VISE::_GET_OUTFIT_COLLECTION_ITEM"]="i32,i32->u64",
 ["VISE::_REQUEST_MODEL_OUTFIT"]="u64,u32->h",
}) do C.sig[n]=s end
-- Pieces: variant, item, true when the outfit is pointless without it, then the character
-- models that bring the piece along when the game has not loaded it yet.
-- Sources: Kerosene's clothing audit (MIT) and the game's own Soldier, SWAT, Police and
-- Mascot outfits.
-- vise-validate: ignore-start
local looks={
 [JASON]={
  police={{"44E21C90","24323A74",true},{"44E21C90","E928138C",true},{"44E21C90","C8D69F59",false,"67BDB9CC6A2F38BD","FBF1DAE41545B75D"},
   {"F4FA40F6","03B49E0F"},{"1E2F0834","CF058940",false,"FD6F254067700879","5892D5A63A127541"},{"44E21C90","7714CE5E"}},
  military={{"89D84801","6B6E1203",true,"FBF1DAE41545B75D"},{"44E21C90","82C4094B",true},{"CF0F312F","975DF912",true},{"1465A09B","404D9E19"},
   {"44E21C90","89174C8C"},{"FA6FCBE5","54C397B0",false,"68DB25F75050B20C","43DBA4A6E89C7E24"},{"1E2F0834","A66D06E4"},{"44E21C90","960AC1F8"}},
  swat={{"44E21C90","5599FB5B",true,"25AAF93C4A9F21E7","45C68EFF553E0E5B"},{"3B218482","FFFC9516",true},{"EB7FF01D","C3CFB786",true,"3276F5C8FE1C1571","187350F4DDBBC634"},
   {"44E21C90","F6343F87"},{"44E21C90","7824CA27"},{"1E2F0834","4EFA7DCE"}},
  mascot={{"44E21C90","6DF7E091",true},{"44E21C90","B6F2DA7A",true},{"44E21C90","ECD49679"},{"1E2F0834","37D14207"},{"44E21C90","918A3C27"}},
  hazmat={{"44E21C90","FE635241",true},{"44E21C90","0703D646"}},
 },
 [LUCIA]={
  police={{"44E21C90","A1F3E038",true},{"44E21C90","BC6FEC64",true},{"44E21C90","72E81543"},{"44E21C90","24FA27F3"},{"44E21C90","CCFFCEEF"},
   {"44E21C90","013863AC",false,"54A7776760096B0E","6B13B6B43F959856"},{"44E21C90","BC3515B9"}},
  military={{"44E21C90","B252A0DE",true,"2565FF1B35C166F7","4EB0B1C3241D1C65"},{"44E21C90","8026C797",true,"3812A0BCF4385975","F2C8F7E154CFC6B1"},
   {"EACFBA90","DF546B39",false,"2565FF1B35C166F7","4EB0B1C3241D1C65"},{"1465A09B","FAC06371",false,"F409F72CEE49EDE6","3276F5C8FE1C1571"},
   {"1E2F0834","F2590CD3",false,"EC06BDC661ABD630","3812A0BCF4385975"},{"44E21C90","14AB9757",false,"3812A0BCF4385975","FA25FE0CDAF5B302"}},
  swat={{"44E21C90","4012F4BE",true,"2565FF1B35C166F7","E9648A99E2870F62"},{"DD6CF7CC","00B5B40E",true,"2565FF1B35C166F7","4EB0B1C3241D1C65"},
   {"44E21C90","19C3A7A2",true,"3812A0BCF4385975","8EAF250247F58274"},{"44E21C90","AC14A1DB",false,"8EAF250247F58274","BDEE4EFC1DB696C3"},
   {"1E2F0834","F2590CD3",false,"EC06BDC661ABD630","3812A0BCF4385975"},{"44E21C90","14AB9757",false,"3812A0BCF4385975","FA25FE0CDAF5B302"}},
  mascot={{"44E21C90","AD37E894",true}},
  hazmat={{"44E21C90","DB6FFE03",true},{"44E21C90","E2473AE8"}},
 },
}
-- vise-validate: ignore-end
-- What the crate's kits show. The game has no mascot suit for Lucia: she gets the onesie.
O.kits={
 {id="police",name="Police",text="Officer uniform"},
 {id="military",name="Military",text="Soldier gear"},
 {id="swat",name="Special Forces",text="Tactical armour"},
 {id="mascot",name="Mascot",text="Full costume"},
 {id="hazmat",name="Hazmat",text="Protective suit and respirator"},
}
for _,k in ipairs(O.kits) do k.outfit=true;k.items={{name=k.text,outfit=k.id}} end
-- Kept on the player: the body, and what is worn on it. Everything else that carries a
-- clothing tag comes off. A piece with no known tag stays, and the log says so.
local KEEP={"head","heads","hair","hairstyles","hairstrands","eyes","skin","teeth","stubble","beard","basetops","basebottoms","bodyuppers","bodylowers","fullbody","fingernails","eyelashes",
 "piercings","necklaces","bracelets","watches","rings","undies"}
local OFF={"tops","tshirts","tanktops","shirts","shirts_full","sweatshirts","hoodies","jackets","coats","vests","gilets","bras","bikini","lingerie","swimsuit","dress","costume",
 "bottoms","pants","shorts","skirts","shoes","footwear","boots","socks","hats","helmets","haircaps","bandanas","masks","shades","goggles","eyewear","headphones","gloves","neckwear","wraps",
 "armortorso","armorarm","armorleg","holstersarm","holstersleg","holstersshoulder","suspenders","backpacks","dufflebags","handbags","slings","badges","outfits"}
local function tags(list) local r={};for i,n in ipairs(list) do r[i]=vise.joaat(n) end;return r end
KEEP=tags(KEEP);OFF=tags(OFF)
-- The first of them are what a person changes when dressing: tops, dresses and trousers.
local DRESS=21
local needed={"PLAYER::_GET_PLAYER_CHARACTER_HASH","MISC::_REQUEST_OUTFIT_COLLECTION","MISC::_RELEASE_OUTFIT_COLLECTION","MISC::_COPY_PED_OUTFIT_TO_COLLECTION","MISC::_INSERT_OUTFIT_COLLECTION_ITEM",
 "MISC::_REMOVE_OUTFIT_COLLECTION_ITEMS_WITH_TAG","MISC::_GET_APPEARANCE_OF_OUTFIT_COLLECTION","MISC::_HAS_OUTFIT_REQUEST_LOADED","INVENTORY::_APPLY_INVENTORY_ITEM_TO_PED","VISE::_LOAD_OUTFIT_COLLECTION","VISE::_GET_OUTFIT_COLLECTION_ITEM"}
function O.usable()
 for _,n in ipairs(needed) do if not C.has_native(n) then return false,n end end
 return true
end
local function who()
 local ok,h=pcall(N,"PLAYER::_GET_PLAYER_CHARACTER_HASH",0)
 if ok and looks[h] then return h end
end
-- Collections come from a small pool shared with the game's own scripts: each one taken
-- is given back, also when a call in between fails.
local function open()
 local c=N("MISC::_REQUEST_OUTFIT_COLLECTION")
 if type(c)~="number" or c==0 or c%65536==65535 then error("no outfit collection",0) end
 return c
end
local function close(c) if c then pcall(N,"MISC::_RELEASE_OUTFIT_COLLECTION",c) end end
local function with(task)
 local c=open();local ok,r=pcall(task,c);close(c)
 if not ok then error(r,0) end
 return r
end
local function insert(c,piece) return N("MISC::_INSERT_OUTFIT_COLLECTION_ITEM",c,piece)==true end
local function key(p) return "0x"..p[1]..p[2] end
local function item_of(k) return tostring(k):sub(-8):upper() end
local function worn(ped)
 return with(function(c)
  if N("MISC::_COPY_PED_OUTFIT_TO_COLLECTION",ped,c)~=true then return nil end
  local r={}
  for i=0,255 do
   local k=N("VISE::_GET_OUTFIT_COLLECTION_ITEM",c,i)
   if type(k)~="string" or k:match("^0x0+$") then break end
   r[#r+1]=k
  end
  return #r>0 and r or nil
 end)
end
-- True when the outfit on the player still shows one of its main pieces.
local function shows(list,look)
 local on={};for _,k in ipairs(list) do on[item_of(k)]=true end
 for _,p in ipairs(look) do if p[3] and on[p[2]] then return true end end
 return false
end
-- Every piece that was put on is still there.
local function whole(list,put)
 local on={};for _,k in ipairs(list) do on[item_of(k)]=true end
 for _,i in ipairs(put) do if not on[i] then return false end end
 return true
end
-- Clothes that are neither the outfit nor the player's own: a shop, a wardrobe or a
-- mission dressed the player since.
local function foreign(list,own)
 local known={};for _,k in ipairs(own.items) do known[item_of(k)]=true end;for _,i in ipairs(own.put or {}) do known[i]=true end
 local looked=0
 for _,k in ipairs(list) do if not known[item_of(k)] and looked<8 then
  looked=looked+1
  if with(function(c)
   if not insert(c,k) then return false end
   for i=1,DRESS do if N("MISC::_REMOVE_OUTFIT_COLLECTION_ITEMS_WITH_TAG",c,OFF[i])==true then return true end end
   return false
  end) then return true end
 end end
 return false
end
local function save(w)
 if type(vise.storage)~="table" or type(vise.storage.set)~="function" then return end
 local own=O.own[w]
 local ok,saved=pcall(vise.storage.set,O.KEY..w,own and {id=own.id,items=own.items,put=own.put} or false)
 if not ok or saved==false then log("OUTFIT | own clothes not saved") end
end
local function restore_saved(w)
 if O.loaded[w] then return end
 local ok,r=C.get(O.KEY..w);if not ok then return end
 O.loaded[w]=true
 if type(r)=="table" and type(r.items)=="table" and #r.items>0 and looks[w][r.id] then O.own[w]={id=r.id,items=r.items,put=type(r.put)=="table" and r.put or nil,old=true} end
end
local function free_models(keep)
 for model,req in pairs(O.held) do
  if not (keep and keep[model]) then pcall(N,"MISC::_RELEASE_OUTFIT_REQUEST",req);O.held[model]=nil end
 end
end
local function finish(j,ok,why)
 close(j.coll);j.coll=nil;O.job=nil
 -- Put back on by itself: no answer that the crate waits for may change.
 if j.what~="again" then O.done={ok=ok,why=why,what=j.what,id=j.id} end
 log("OUTFIT | "..j.what.." "..tostring(j.id or "own clothes").." | "..(ok and "done" or "failed: "..tostring(why)))
 C.changed()
end
local steps={}
-- 1. Every piece must be known to the game. The missing ones come with the outfit of a
-- character model that has them, and stay loaded as long as they may be worn.
function steps.try(j)
 local missing,must={},nil
 with(function(c)
  for _,p in ipairs(j.look) do
   p.ok=insert(c,key(p))
   if not p.ok then missing[#missing+1]=p;must=must or p[3] and p end
  end
 end)
 -- A piece that is there only because someone nearby wears it would go with them: the
 -- models of all pieces are asked for, not only those of the missing ones.
 if C.has_native("VISE::_REQUEST_MODEL_OUTFIT") then
  for _,p in ipairs(j.look) do
   local held=false;for i=4,#p do held=held or O.held["0x"..p[i]]~=nil end
   if not p.ok or not held then for i=4,#p do
    local model="0x"..p[i]
    if not j.tried[model] then
     j.tried[model]=true
     if not O.held[model] then j.model=model;j.n=-1;j.step="name";return end
    end
   end end
  end
 end
 for _,p in ipairs(missing) do log("OUTFIT PIECE | "..j.id.." | "..p[2].." not available") end
 if must then finish(j,false,"This outfit could not be loaded.");return end
 if j.what=="load" then finish(j,true) else j.step="list" end
end
-- A model's outfits are called outfit_00, outfit_01... VISE refuses a name it does not have.
function steps.name(j)
 for _=1,6 do
  j.n=j.n+1
  if j.n>O.NAMES then j.step="try";log("OUTFIT MODEL | "..j.model.." | no outfit found");return end
  local req=N("VISE::_REQUEST_MODEL_OUTFIT",j.model,vise.joaat(string.format("outfit_%02d",j.n)))
  if type(req)=="string" and req~=NONE then O.held[j.model]=req;j.age=0;j.step="stream";return end
 end
end
function steps.stream(j)
 if N("MISC::_HAS_OUTFIT_REQUEST_LOADED",O.held[j.model])==true or j.age>O.WAIT then
  log(string.format("OUTFIT MODEL | %s | outfit_%02d | %.1f s",j.model,j.n,j.age));j.step="try"
 end
end
-- 2. What the player wears. Their own clothes are listed once: not over another CIA outfit.
function steps.list(j)
 local list=worn(j.ped);if not list then finish(j,false,"Your clothes could not be read.");return end
 local own=O.own[j.who]
 if own and j.what~="again" and not shows(list,looks[j.who][own.id]) and foreign(list,own) then own=nil end
 j.own=own and own.items or list
 j.base={};j.i=0;j.step="sort"
end
function steps.sort(j)
 for _=1,3 do
  j.i=j.i+1
  local k=j.own[j.i]
  if not k then j.step="build";return end
  local keep=with(function(c)
   if not insert(c,k) then return "refused" end
   for _,t in ipairs(KEEP) do if N("MISC::_REMOVE_OUTFIT_COLLECTION_ITEMS_WITH_TAG",c,t)==true then return "body" end end
   for _,t in ipairs(OFF) do if N("MISC::_REMOVE_OUTFIT_COLLECTION_ITEMS_WITH_TAG",c,t)==true then return nil end end
   return "no known tag"
  end)
  if keep then j.base[#j.base+1]=k;if keep~="body" then log("OUTFIT KEPT | "..k.." | "..keep) end end
 end
end
-- 3. Body and outfit together. Without every piece of the body the player would lose a
-- part of it, so then nothing is put on.
function steps.build(j)
 j.coll=open();j.put={}
 for _,k in ipairs(j.base) do if not insert(j.coll,k) then log("OUTFIT | refused "..k);finish(j,false,"Your look could not be rebuilt. Nothing was changed.");return end end
 for _,p in ipairs(j.look or {}) do if p.ok and not insert(j.coll,key(p)) then
  if p[3] then finish(j,false,"This outfit could not be loaded.");return end
  log("OUTFIT PIECE | "..j.id.." | "..p[2].." left out")
 elseif p.ok then j.put[#j.put+1]=p[2] end end
 if N("VISE::_LOAD_OUTFIT_COLLECTION",j.coll)~=true then finish(j,false,"The game refused the outfit.");return end
 j.step="wear";j.age=0
end
function steps.wear(j)
 j.request=j.request or N("MISC::_GET_APPEARANCE_OF_OUTFIT_COLLECTION",j.coll)
 if N("MISC::_HAS_OUTFIT_REQUEST_LOADED",j.request)~=true then
  if j.age>O.WAIT then finish(j,false,"The outfit did not load in time.") end
  return
 end
 -- Stored before the change: a stop right after it must not lose the player's clothes.
 if j.what=="wear" then O.own[j.who]={id=j.id,items=j.own,put=j.put};save(j.who) end
 if N("INVENTORY::_APPLY_INVENTORY_ITEM_TO_PED",j.ped,j.request,false)~=true then finish(j,false,"The game refused the outfit.");return end
 j.step="look";j.age=0
end
-- 4. The game's own answer decides, a moment later.
function steps.look(j)
 if j.age<1 then return end
 local list=worn(j.ped)
 if j.what=="own" then
  if list and shows(list,looks[j.who][O.own[j.who].id]) then finish(j,false,"Your clothes could not be put back. Try again.");return end
  O.own[j.who]=nil;save(j.who);free_models();finish(j,true);return
 end
 local own=O.own[j.who];if list and own then
  -- Only what the game really shows is watched afterwards.
  local on={};for _,k in ipairs(list) do on[item_of(k)]=true end
  local put={};for _,i in ipairs(j.put) do if on[i] then put[#put+1]=i end end
  own.put=put;save(j.who)
 end
 if not list or not shows(list,j.look) then finish(j,false,"The outfit does not show. Try again.");return end
 -- The models may have been loaded by the check before the payment: go by the outfit's own.
 local keep={};for _,p in ipairs(j.look) do for i=4,#p do keep["0x"..p[i]]=true end end
 free_models(keep);finish(j,true)
end
local function start(what,id)
 local ok,missing=O.usable()
 if not ok then log("OUTFIT UNAVAILABLE | "..tostring(missing));return "Outfits are not available on this VISE version." end
 -- A check for an order that was cancelled gives way.
 if O.job and O.job.what=="load" then O.job=nil end
 if O.job then return "An outfit is already being changed." end
 local w=who();if not w then return "Outfits are only for Jason and Lucia." end
 local p,why=C.player(what~="load");if not p then return (why or "Player unavailable").."." end
 restore_saved(w)
 if what=="own" and not O.own[w] then return "You are wearing your own clothes." end
 if what~="again" then O.done=nil;O.message=nil end
 local j={what=what,id=id,who=w,ped=p.ped,age=0,total=0,tried={}}
 if what=="own" then j.base=O.own[w].items;j.step="build" else j.look=looks[w][id];j.step="try" end
 O.job=j;C.changed();return nil
end
-- Before the crate is paid for: is every main piece there? Then ready() answers.
function O.prepare(id) return start("load",id) end
-- Only the answer for this very outfit counts: another change may have come in between.
local function answer(what,id)
 if O.job then return nil end
 local d=O.done;local mine=d~=nil and d.what==what and d.id==id
 return mine and d.ok,mine and d.why or "The outfit could not be loaded."
end
function O.ready(id) return answer("load",id) end
-- Once the crate is open. result() stays nil until the game has answered.
function O.wear(id) return start("wear",id) end
function O.result(id) return answer("wear",id) end
function O.own_clothes()
 local no=start("own");if no then return no end
 O.asked=true;return nil
end
function O.state()
 local w=who();if w then restore_saved(w) end
 local own=w and O.own[w];local name
 for _,k in ipairs(O.kits) do if own and k.id==own.id then name=k.name end end
 return {wearing=name,busy=O.job~=nil and O.job.what~="load" and O.job.what~="again",message=O.message,failed=O.failed==true}
end
local function told()
 if not O.asked or O.job then return end
 O.asked=nil;O.failed=not O.done.ok
 O.message=O.done.ok and "You are wearing your own clothes again." or O.done.why
 C.say(O.message,6);C.changed()
end
-- The outfit stays on until the player asks for their own clothes. Bullets and wounds make
-- the game rebuild the player's look, and another mod can do it too: then the same outfit
-- goes back on. Only real other clothes (a shop, the wardrobe, a mission) end it, and the
-- list of own clothes with it, which would be out of date.
local function verify(dt)
 O.clock=O.clock+dt
 O.check=O.check+dt;if O.check<O.CHECK then return end
 O.check=0
 local w=who();if not w or not O.usable() then return end
 restore_saved(w)
 local own=O.own[w];if not own then return end
 local p=C.player(false);if not p then return end
 if C.has_native("ENTITY::GET_ENTITY_HEALTH") then
  local ok,health=pcall(N,"ENTITY::GET_ENTITY_HEALTH",p.ped)
  if ok and C.finite(health) then
   if own.health and health<own.health-1 then own.hurt=O.clock end
   own.health=health
  end
 end
 local list=worn(p.ped);if not list then return end
 local on=shows(list,looks[w][own.id]) and whole(list,own.put or {})
 if on then own.old=nil;own.gone=0
 else
  own.gone=(own.gone or 0)+1;if own.gone<2 then return end
  -- The game was closed meanwhile: it starts again with the player's own clothes.
  local why=own.old and "a new game session" or foreign(list,own) and "other clothes"
  if why then O.own[w]=nil;save(w);free_models();log("OUTFIT | ended by "..why..", own clothes forgotten");C.changed();return end
 end
 -- After a fight it is put on anew even when the game still lists it: a list does not
 -- tell what is seen.
 local wounded=own.hurt~=nil and O.clock-own.hurt>=4
 if on and not wounded or own.stop then return end
 if own.last and O.clock-own.last<(on and 20 or 5) or C.phone_up() or not C.player(true) then return end
 if own.last and O.clock-own.last<60 and not on then own.tries=(own.tries or 0)+1 elseif not on then own.tries=0 end
 if (own.tries or 0)>=5 then
  own.stop=true;log("OUTFIT | taken off again and again, left as it is")
  C.say("Something else keeps changing your clothes. Order the outfit again if you want it.",8);return
 end
 own.last=O.clock;own.hurt=nil
 log("OUTFIT | "..(on and "after wounds" or "no longer on").." | put on again")
 local no=start("again",own.id);if no then log("OUTFIT | "..no) end
end
function O.step(dt)
 local j=O.job
 if not j then verify(dt);return end
 -- The phone is in the player's hand: change once it is away.
 if (j.what=="own" or j.what=="again") and C.phone_up() then return end
 j.age=j.age+dt;j.total=j.total+dt
 local p=C.player(false)
 if not p or p.ped~=j.ped or who()~=j.who then
  j.lost=(j.lost or 0)+dt;if j.lost>=2 then finish(j,false,"The change was interrupted.") end
 elseif j.total>60 then finish(j,false,"The outfit did not load in time.")
 else j.lost=0;steps[j.step](j) end
 told()
end
function O.failed_step(problem)
 log("OUTFIT ERROR | "..tostring(problem))
 if O.job then finish(O.job,false,"The outfit stopped on an error.") end
 told()
end
function O.unload()
 if O.job then close(O.job.coll);O.job=nil end
 free_models()
end
return O
end
