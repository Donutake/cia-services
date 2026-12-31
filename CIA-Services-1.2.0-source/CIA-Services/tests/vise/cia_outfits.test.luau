-- The outfit crate against a small copy of the game's outfit collections: what a
-- collection takes, what a ped wears, which model brings which piece. Not the game.
local T = require("vise_test")
local JASON, LUCIA = 0x072B3FF4, 0xD058819F
local NONE = string.rep("\0", 16)

local function world(who)
    local w = { loaded = {}, who = who, colls = {}, open = 0, next = 65536, logs = {}, said = {}, phone = false, held = 0, applied = 0, tagged = {}, locked = {}, natives = {} }
    w.me = T.handle(1); w.look = T.handle(2); w.model = T.handle(3)
    -- the player's own look: body first, then clothes
    w.worn = { "0x44E21C9000000001", "0x44E21C9000000002", "0x44E21C9000000003", "0x44E21C9000000004", "0x44E21C9000000005", "0x44E21C9000000006" }
    w.tagged = { ["00000001"] = "head", ["00000002"] = "basetops", ["00000003"] = "tshirts", ["00000004"] = "pants", ["00000005"] = "watches" }
    local fake = {}
    fake["PLAYER::_GET_PLAYER_CHARACTER_HASH"] = function() return w.who end
    fake["MISC::_REQUEST_OUTFIT_COLLECTION"] = function() w.next += 65537; w.open += 1; w.colls[w.next] = {}; return w.next end
    fake["MISC::_RELEASE_OUTFIT_COLLECTION"] = function(c) if w.colls[c] then w.open -= 1; w.colls[c] = nil end end
    fake["MISC::_COPY_PED_OUTFIT_TO_COLLECTION"] = function(ped, c) T.equal(ped, w.me); w.colls[c] = table.clone(w.worn); return true end
    fake["VISE::_GET_OUTFIT_COLLECTION_ITEM"] = function(c, i) return w.colls[c][i + 1] or "0x0000000000000000" end
    fake["MISC::_INSERT_OUTFIT_COLLECTION_ITEM"] = function(c, k)
        T.equal(#k, 18)
        local need = w.locked[k:sub(-8)]
        if need == true or need and not w.loaded[need] then return false end
        table.insert(w.colls[c], k); return true
    end
    fake["MISC::_REMOVE_OUTFIT_COLLECTION_ITEMS_WITH_TAG"] = function(c, tag)
        for i, k in w.colls[c] do
            local name = w.tagged[k:sub(-8)]
            if name and vise.joaat(name) == tag then table.remove(w.colls[c], i); return true end
        end
        return false
    end
    fake["VISE::_REQUEST_MODEL_OUTFIT"] = function(model, name)
        if name ~= vise.joaat("outfit_07") then return NONE end
        w.loaded[model] = true; w.held += 1; return w.model
    end
    fake["MISC::_RELEASE_OUTFIT_REQUEST"] = function() w.held -= 1 end
    fake["VISE::_LOAD_OUTFIT_COLLECTION"] = function(c) w.building = table.clone(w.colls[c]); return #w.building > 0 end
    fake["MISC::_GET_APPEARANCE_OF_OUTFIT_COLLECTION"] = function() return w.look end
    fake["MISC::_HAS_OUTFIT_REQUEST_LOADED"] = function() return true end
    fake["INVENTORY::_APPLY_INVENTORY_ITEM_TO_PED"] = function(ped, look, last)
        T.equal(look, w.look); T.equal(last, false); w.applied += 1
        if not w.ignore then w.worn = w.building end
        return true
    end
    w.fake = fake
    w.C = {
        finite = function(n) return type(n) == "number" and n == n end, sig = {}, N = function(n, ...) local f = fake[n]; if not f then error("no fake for " .. n) end; return f(...) end,
        log = function(s) table.insert(w.logs, s) end, say = function(s) table.insert(w.said, s) end, changed = function() end,
        has_native = function(n) return w.natives[n] ~= false end, player = function() return { ped = w.me, x = 0, y = 0, z = 0 } end,
        phone_up = function() return w.phone end, get = function(k) return pcall(vise.storage.get, k) end,
    }
    w.O = require("cia_services_outfits")(w.C)
    for _, h in { JASON, LUCIA } do vise.storage.set("cia_outfit_v1_" .. h, false) end
    w.go = function(n) for i = 1, n do w.O.step(0.25); if i % 20 == 0 then T.wait(0) end end end
    w.has = function(h) for _, k in w.worn do if k:sub(-8) == h then return true end end; return false end
    return w
end

T.test("puts every outfit on Jason and Lucia, keeps the body, and gives the own clothes back", function()
    for _, who in { JASON, LUCIA } do
        for _, k in world(who).O.kits do
            local w = world(who); local before = table.clone(w.worn)
            T.equal(w.O.prepare(k.id), nil); w.go(40)
            T.equal((w.O.ready(k.id)), true); T.equal(w.applied, 0)
            T.equal(w.O.wear(k.id), nil); T.equal((w.O.result(k.id)), nil); w.go(40)
            T.equal((w.O.result(k.id)), true)
            T.truthy(w.has("00000001") and w.has("00000002") and w.has("00000005"), "head, body and watch stay")
            T.truthy(w.has("00000006"), "an unknown piece stays")
            T.truthy(not w.has("00000003") and not w.has("00000004"), "own shirt and trousers are off")
            T.equal(w.O.state().wearing, k.name); T.equal(w.open, 0)
            T.equal(w.O.own_clothes(), nil); w.go(20)
            T.equal(table.concat(w.worn), table.concat(before)); T.equal(w.O.state().wearing, nil)
            T.equal(w.open, 0); T.equal(w.held, 0)
        end
    end
end)

T.test("a second outfit does not replace the list of own clothes, also after a restart", function()
    local w = world(JASON); local before = table.concat(w.worn)
    w.O.wear("police"); w.go(20); w.O.wear("mascot"); w.go(20)
    T.truthy(w.has("6DF7E091") and not w.has("24323A74"))
    w.O = require("cia_services_outfits")(w.C)
    T.equal(w.O.state().wearing, "Mascot")
    w.O.own_clothes(); w.go(20)
    T.equal(table.concat(w.worn), before)
end)

T.test("a missing piece comes with a model's outfit, which stays loaded while it is worn", function()
    local w = world(JASON); w.locked["5599FB5B"] = "0x45C68EFF553E0E5B"
    T.equal(w.O.prepare("swat"), nil); w.go(40)
    T.equal((w.O.ready("swat")), true); w.O.wear("swat"); w.go(40)
    T.truthy(w.has("5599FB5B")); T.truthy(w.held >= 1)
    w.O.own_clothes(); w.go(20); T.equal(w.held, 0); T.equal(w.open, 0)
end)

T.test("a main piece that never loads refuses the outfit and changes nothing; a small one is left out", function()
    local w = world(JASON); local before = table.concat(w.worn)
    w.locked["24323A74"] = true; w.O.prepare("police"); w.go(60)
    local ok, why = w.O.ready("police"); T.equal(ok, false); T.truthy(why:find("could not be loaded"))
    T.equal(table.concat(w.worn), before); T.equal(w.open, 0)
    w.locked["24323A74"] = nil; w.locked["7714CE5E"] = true
    w.O.wear("police"); w.go(40); T.equal((w.O.result("police")), true); T.truthy(not w.has("7714CE5E"))
end)

T.test("never dresses without the whole body, and says so when the game ignores the outfit", function()
    local w = world(LUCIA); w.locked["00000001"] = true
    w.O.wear("police"); w.go(30); T.equal((w.O.result("police")), false); T.equal(w.applied, 0); T.equal(w.open, 0)
    w = world(LUCIA); w.ignore = true
    w.O.wear("police"); w.go(30); T.equal((w.O.result("police")), false); T.equal(w.open, 0)
end)

T.test("waits for the phone, forgets the list when a shop dressed the player, refuses old VISE and other characters", function()
    local w = world(JASON); w.O.wear("hazmat"); w.go(20)
    w.phone = true; w.O.own_clothes(); w.go(20); T.equal(w.applied, 1); w.phone = false; w.go(20); T.equal(w.applied, 2)
    w.O.wear("hazmat"); w.go(20); w.tagged["00000009"] = "dress"; w.worn = { "0x44E21C9000000001", "0x44E21C9000000009" }; w.go(100)
    T.equal(w.O.state().wearing, nil); T.truthy(w.O.own_clothes():find("your own clothes"))
    w.natives["VISE::_LOAD_OUTFIT_COLLECTION"] = false; T.truthy(w.O.prepare("police"):find("not available"))
    w = world(0x1234); T.truthy(w.O.prepare("police"):find("Jason and Lucia"))
end)

T.test("bullets, wounds or another mod take the outfit off: the same one goes back on, own clothes are kept", function()
    local w = world(JASON); local before = table.clone(w.worn)
    w.O.wear("police"); w.go(20); local dressed = table.concat(w.worn)
    for _, left in { { "0x44E21C9000000001", "0x44E21C9000000002" }, before } do
        w.worn = table.clone(left); w.go(60)
        T.equal(table.concat(w.worn), dressed); T.equal(w.O.state().wearing, "Police")
    end
    -- one piece lost is enough
    w.worn = table.clone(w.worn); for i, k in w.worn do if k:sub(-8) == "7714CE5E" then table.remove(w.worn, i); break end end
    w.go(60); T.equal(table.concat(w.worn), dressed)
    -- wounded, while the game still lists every piece: once more, after the fight only
    local health, n = 200, w.applied
    w.fake["ENTITY::GET_ENTITY_HEALTH"] = function() return health end
    w.go(100); T.equal(w.applied, n)
    for _ = 1, 10 do health -= 5; w.go(8) end; T.equal(w.applied, n)
    w.go(40); T.equal(w.applied, n + 1); w.go(200); T.equal(w.applied, n + 1)
    w.O.own_clothes(); w.go(20); T.equal(table.concat(w.worn), table.concat(before))
    -- fought over: it gives up, and own clothes can still be asked for
    w.O.wear("police"); w.go(20); n = w.applied
    for _ = 1, 40 do w.worn = table.clone(before); w.go(40) end
    T.truthy(w.applied - n <= 5); T.equal(w.O.state().wearing, "Police"); T.equal(w.open, 0)
    w.O.own_clothes(); w.go(20); T.equal(table.concat(w.worn), table.concat(before)); T.equal(w.O.state().wearing, nil)
end)

T.test("after a restart in own clothes the outfit does not come back by itself", function()
    local w = world(JASON); local before = table.clone(w.worn)
    w.O.wear("police"); w.go(20); w.worn = before; w.O = require("cia_services_outfits")(w.C); w.go(60)
    T.equal(table.concat(w.worn), table.concat(before)); T.equal(w.O.state().wearing, nil)
end)

T.test("the crate checks the outfit before the payment and hands it over once open", function()
    for _, locked in { false, true } do
        local w = world(JASON); local C, bank, exists, debits = w.C, 100000, false, 0
        if locked then w.locked["6DF7E091"] = true end
        local at = { x = 0, y = 0, z = 1, ped = w.me }; local crate = T.handle(9); local spot
        local more = {
            ["STREAMING::IS_MODEL_VALID"] = function() return true end,
            ["MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD"] = function(_, _, _, z, n) buffer.writef32(z, 0, 0); buffer.writef32(n, 8, 1); return true end,
            ["OBJECT::GET_CLOSEST_OBJECT_OF_TYPE"] = function(x, y) if exists then spot = { x = x, y = y }; return crate end; return NONE end,
            ["ENTITY::DOES_ENTITY_EXIST"] = function() return exists end,
            ["ENTITY::GET_ENTITY_COORDS"] = function() return spot.x, spot.y, 0 end,
            ["VISE::_GIVE_ITEM_TO_PED"] = function() error("no weapon in this crate") end,
            ["WEAPON::HAS_PED_GOT_WEAPON"] = function() return false end,
            ["VISE::_CREATE_OBJECT"] = function() exists = true; return 1 end,
            ["VISE::_BANK_DEBIT"] = function(n) debits += 1; bank -= n; return n end,
        }
        for n, f in more do w.fake[n] = f end
        C.has_native = function(n) return w.fake[n] ~= nil end
        C.valid = function(h) return type(h) == "string" and h ~= NONE end
        C.finite = function(n) return type(n) == "number" and n == n end
        C.dist = function(a, b) return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2) end
        C.player = function() return at end; C.wall = function() return 1000 end
        C.fees = { level = 3, capped = function(l) return l[3] end }; C.balances = function() return { bank = bank, spendable = bank } end
        C.snapshot = function(m, s) return { state = s or "ok", message = m } end
        C.zone = { probes = function() return true end, on_roof = function() return false end, probe = function() return false end, open_ground = function() return true end, line = function() return nil end }
        C.clear_area = function() return true end; C.indoors = function() return false end
        C.locked = function() return false end; C.other_payment = function() return false end
        C.PromptHub = { register = function() end, unregister = function() end }; C.hub_ok = false; C.hub_off = function() return true end
        C.phone_away = C.phone_up; C.outfits = w.O
        for _, key in { "cia_crate_v1", "cia_outfit_crate_v1" } do vise.storage.set(key, false) end
        local K, G = require("cia_services_crate")(C, true), require("cia_services_crate")(C)
        K.other = G; G.other = K
        local function go(n) for _ = 1, n do w.O.step(0.25); K.step(0.25); if _ % 20 == 0 then T.wait(0) end end end
        local s = K.state(); T.equal(#s.kits, 5); T.equal(s.fee, 1000); T.equal(#G.state().kits, 7); T.equal(G.state().fee, 2500)
        T.equal(K.request("CONFIRM_CRATE", 2500, "mascot").state, "error")
        local first = K.request("CONFIRM_CRATE", 1000, "mascot"); T.equal(first.message, nil); T.equal(first.state, "ok"); go(60)
        if locked then
            T.equal(debits, 0); T.equal(exists, false); T.truthy(K.message:find("No charge"))
        else
            T.equal(debits, 1); T.equal(bank, 99000); T.truthy(K.box); T.equal(w.applied, 0)
            at.x, at.y = K.box.q.x + 1, K.box.q.y; T.equal(K.take(), nil); go(60)
            T.equal(K.box, nil); T.truthy(w.has("6DF7E091")); T.truthy(K.message:find("own clothes")); T.equal(w.open, 0)
            -- Its wait is its own: a weapons crate can be ordered at once.
            T.truthy(K.left() > 280); T.equal(G.left(), 0)
            T.equal(K.request("CONFIRM_CRATE", 1000, "police").state, "busy")
            T.equal(G.request("CONFIRM_CRATE", 2500, "forces").state, "ok")
            T.truthy(vise.storage.get("cia_outfit_crate_v1")); T.truthy(not vise.storage.get("cia_crate_v1"))
        end
    end
end)
