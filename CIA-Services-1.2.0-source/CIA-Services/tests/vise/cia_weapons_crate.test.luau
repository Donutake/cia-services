-- Runs the shipped scripts in the real VISE Luau plugin with fake natives:
--   python3 tools/test_vise.py --vise <VISE checkout> --runner <vise-mod-test>
-- Signatures, handles and buffers go through VISE's own marshalling here. It is
-- still not the game.
local T = require("vise_test")

local PX, PY, PZ = 565.192, -1449.708, 4.2
local GROUND = 3.272
local BANK = 90000
local reply
vise.events.on("phone_kit.reply", function(r) reply = r end)

local function rpc(fn, ...)
    reply = nil
    vise.events.emit("phone_kit.call", { id = 7, app = "cia-services", fn = "cia.services." .. fn, args = { ... } })
    T.wait(600)
    T.truthy(reply)
    return reply.v
end

local function money(n)
    T.fake("VISE::_ADD_CASH", "i64", n)
    T.fake("VISE::_GET_BANK_BALANCE", "i64", n)
end

T.test("looks for a place around the player and refuses for free when nothing answers", function()
    T.fake("PLAYER::GET_PLAYER_PED", "h", 1)
    T.fake("ENTITY::DOES_ENTITY_EXIST", "b", true)
    T.fake("ENTITY::GET_ENTITY_COORDS", "v3", PX, PY, PZ)
    T.fake("STREAMING::IS_MODEL_VALID", "b", true)
    T.fake("ITEMSETS::CREATE_ITEMSET", "u64", 1)
    T.fake("ITEMSETS::IS_ITEMSET_VALID", "b", true)
    T.fake("MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD", "b", true)
    T.fake_out_buf("MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD", 3, "f32", GROUND)
    T.fake_out_buf("MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD", 4, "v3", 0, 0, 1)
    T.fake("SHAPETEST::START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE", "i32", 1)
    T.fake("SHAPETEST::GET_SHAPE_TEST_RESULT", "i32", 2)
    T.fake("MAP::BLIP_ADD_FOR_COORDS", "i32", 77)
    T.fake("VISE::_CREATE_OBJECT", "i32", 1)
    T.fake("VISE::_BANK_DEBIT", "i64", 2500)
    money(BANK)
    T.wait(3000)
    local fee = rpc("status").crate.fee
    T.equal(fee, 2500)

    -- Every fake probe hits nothing, so the sky test finds no ground: free refusal.
    T.equal(rpc("crate", "CONFIRM_CRATE", fee, "stealth").state, "ok")
    T.wait(25000)
    T.truthy(string.find(rpc("status").crate.message, "No free place", 1, true))
    T.equal(T.call_count("VISE::_BANK_DEBIT"), 0)
    T.equal(T.call_count("VISE::_CREATE_OBJECT"), 0)
end)

T.test("creates the crate, pays once, leaves the long gun limit alone and gives the kit", function()
    local bank, sig, logs = 100000, {}, {}
    for n, v in pairs({
        ["ENTITY::DOES_ENTITY_EXIST"] = "h->b", ["ENTITY::GET_ENTITY_COORDS"] = "h,b->v3", ["STREAMING::IS_MODEL_VALID"] = "u64->b",
        ["INTERIOR::GET_INTERIOR_AT_COORDS"] = "v3->i32", ["VISE::_BANK_DEBIT"] = "i64->i64",
    }) do sig[n] = v end
    local function N(n, ...) return vise.native.call(n, assert(sig[n], n), ...) end
    T.fake("ENTITY::DOES_ENTITY_EXIST", "b", true)
    T.fake("STREAMING::IS_MODEL_VALID", "b", true)
    T.fake("VISE::_CREATE_OBJECT", "i32", 1)
    T.fake("VISE::_BANK_DEBIT", "i64", 2500)
    T.fake("PLAYER::GET_PLAYER_PED", "h", 1)
    local at = { x = 0, y = 0, z = 1, ped = vise.native.call("PLAYER::GET_PLAYER_PED", "i32->h", 0) }
    local real = N
    N = function(n, ...)
        if n == "MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD" then
            local _, _, _, z, normal = ...
            buffer.writef32(z, 0, 0); buffer.writef32(normal, 8, 1)
            return true
        end
        return real(n, ...)
    end
    local K = require("cia_services_crate")({
        N = function(...) return N(...) end, sig = sig, log = function(s) logs[#logs + 1] = s end,
        valid = function(h) return type(h) == "string" and vise.native.handle_valid(h) end,
        finite = function(n) return type(n) == "number" and n == n and math.abs(n) < math.huge end,
        dist = function(a, b) return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2) end,
        has_native = function() return true end, wall = function() return 1000 end, get = function() return true, nil end,
        fees = { level = 3, capped = function(list) return list[3] end }, player = function() return at end, balances = function() return { bank = bank, spendable = bank } end,
        snapshot = function(m, s) return { state = s or "ok", message = m } end, changed = function() end,
        zone = { probes = function() return true end, on_roof = function() return false end, probe = function() return false end,
            open_ground = function() return true end, line = function() return nil end },
        clear_area = function(q) return type(q.z) == "number" end, indoors = function() return false, 0 end, phone_up = function() return false end, phone_away = function() return false end,
        without_phone = function(f) return f() end, hub_ok = false, hub_off = function() return true end,
        locked = function() return false end, other_payment = function() return false end, say = function() end, map_enabled = false,
    })
    local function go(n) for _ = 1, n do K.step(0.25) end end
    T.equal(K.request("CONFIRM_CRATE", 2500, "forces").message, nil)
    go(2)
    T.equal(K.job.stage, "create")
    local q = K.job.place
    go(1)
    local made = T.calls("VISE::_CREATE_OBJECT", "u64,v3,b")[1]
    T.near(made[2].x, q.x, 0.01)
    T.equal(made[3], false)
    go(2)
    T.equal(T.call_count("VISE::_BANK_DEBIT"), 0)
    T.fake("OBJECT::GET_CLOSEST_OBJECT_OF_TYPE", "h", 2)
    T.fake("ENTITY::GET_ENTITY_COORDS", "v3", q.x, q.y, 0)
    go(1)
    T.equal(T.call_count("VISE::_BANK_DEBIT"), 1)
    T.equal(T.calls("OBJECT::PLACE_OBJECT_ON_GROUND_PROPERLY", "h,b,b")[1][1], 2)
    T.truthy(#T.calls("PATH::IS_POINT_ON_ROAD", "v3") > 0)
    T.truthy(#T.calls("WATER::GET_WATER_HEIGHT_NO_WAVES", "v3,u64") > 0)
    bank -= 2500
    go(1)
    T.truthy(K.box)
    local crate = K.box.handle
    T.truthy(K.take())
    at.x, at.y = q.x + 1, q.y
    T.fake("VISE::_GIVE_ITEM_TO_PED", "i32", 1)
    T.fake("PED::_GET_PED_MAX_ARMOUR_ON_BODY_PART", "f32", 50)
    T.fake("PED::_GET_PED_TOTAL_ARMOUR", "f32", 300)
    T.fake("WEAPON::GET_CURRENT_PED_WEAPON", "b", true)
    T.fake_out_buf("WEAPON::GET_CURRENT_PED_WEAPON", 3, "u32", 0x9B877501)
    T.fake("WEAPON::_IS_WEAPON_A_LONGARM", "b", true)
    T.equal(K.take(), nil)
    go(3)
    T.equal(T.call_count("TASK::TASK_START_SCENARIO_IN_PLACE_HASH"), 0)
    local vest = T.calls("PED::_FORCE_SET_PED_ARMOUR_ON_BODY_PART", "h,f32,i32,b")
    T.equal(#vest, 6); T.equal(vest[1][2], 50); T.equal(vest[6][3], 5)
    go(4)
    local gives = T.calls("VISE::_GIVE_ITEM_TO_PED", "h,u32,i32,i32")
    T.equal(gives[1][2], 0x298D4E30); T.equal(gives[1][4], 0)
    local points = T.calls("WEAPON::GET_CURRENT_PED_WEAPON", "h,u64,i32,b")
    T.equal(points[1][3], 0); T.equal(points[2][3], 9); T.equal(points[3][3], 10)
    T.fake("WEAPON::HAS_PED_GOT_WEAPON", "b", true)
    T.fake("WEAPON::GET_PED_AMMO_TYPE_FROM_WEAPON", "u32", 77)
    T.fake("WEAPON::GET_PED_AMMO_BY_TYPE", "i32", 5)
    T.fake("WEAPON::GET_MAX_AMMO_BY_TYPE", "b", true)
    T.fake_out_buf("WEAPON::GET_MAX_AMMO_BY_TYPE", 3, "i32", 9999)
    go(40)
    local filled = T.calls("WEAPON::SET_PED_AMMO_BY_TYPE", "h,u32,i32,u32")
    T.equal(#filled, 4); for _, f in filled do T.equal(f[3], 9999) end
    T.equal(T.call_count("INVENTORY::_SET_LONGARM_CARRY_LIMIT"), 0)
    T.equal(K.box, nil)
    T.equal(T.call_count("VISE::_BANK_DEBIT"), 1)

    -- The suppressors: every call goes through VISE's marshalling, the records are ours.
    local hand, on, worn = 0, {}, {}
    local SUPPRESSOR = { [0x2F824957] = 0xC434F4E4, [0x362C337E] = 0x42B2465F }
    local before = N
    N = function(n, ...)
        local a, b, c, d = ...
        if n == "ENTITY::GET_ENTITY_COORDS" then return before(n, ...) end
        local r = before(n, ...)
        if n == "WEAPON::SET_CURRENT_PED_WEAPON" then hand = b
        elseif n == "WEAPON::GET_CURRENT_PED_WEAPON" then buffer.writeu32(b, 0, hand); return c == 0 and hand ~= 0
        elseif n == "WEAPON::_IS_PED_CURRENT_WEAPON_SILENCED" then return worn[hand] == true
        elseif n == "WEAPON::GET_PED_WEAPON_GUID_AT_ATTACH_POINT" then return true
        elseif n == "INVENTORY::_INVENTORY_GET_INVENTORY_ID_FROM_PED" then return 7
        elseif n == "INVENTORY::INVENTORY_GET_INVENTORY_ITEM" then
            buffer.writeu32(c, 0x10, hand); buffer.writeu32(c, 0x38, on[hand] and 1 or 0); return true
        elseif n == "INVENTORY::_INVENTORY_GET_INVENTORY_ITEM_CHILD" then
            buffer.writeu32(d, 0x10, SUPPRESSOR[hand]); buffer.writeu32(d, 0x24, 5); buffer.writeu8(d, 0x28, worn[hand] and 1 or 0); return true
        elseif n == "INVENTORY::_INVENTORY_EQUIP_ITEM_WITH_GUID" then worn[hand] = c; return 1
        -- The FF-SR gets its suppressor on the object in hand, not through the inventory.
        elseif n == "WEAPON::GET_CURRENT_PED_WEAPON_ENTITY_INDEX" then return crate
        elseif n == "WEAPON::_GET_WEAPON_TYPE_FROM_OBJECT" then return hand
        elseif n == "WEAPON::_IS_WEAPON_MOD_ON_WEAPON_OBJECT" then return b == SUPPRESSOR[hand] and worn[hand] == true
        elseif n == "WEAPON::_ADD_WEAPON_OBJECT_COMPONENTS" then
            T.equal(buffer.readu32(b, 40), SUPPRESSOR[hand]); worn[hand] = true; return true
        elseif n == "VISE::_GIVE_ITEM_TO_PED" and b == SUPPRESSOR[hand] then on[hand] = true end
        return r
    end
    K.box = { handle = crate, q = q, kit = { name = "Assassin" }, left = table.clone(K.kits[1].items), missing = 0, respawns = 0 }
    T.equal(K.take(), nil)
    go(80)
    T.equal(K.box, nil)
    T.equal(K.message, "All weapons taken. Suppressor on: FF-SR, Girardi ES9. Internal Affairs variant unconfirmed.")
    T.truthy(worn[0x2F824957] and worn[0x362C337E])
    local put = T.calls("INVENTORY::_INVENTORY_EQUIP_ITEM_WITH_GUID", "i32,u64,b,u32")
    T.equal(T.call_count("WEAPON::_ADD_WEAPON_OBJECT_COMPONENTS"), 1)
    T.equal(#put, 1); T.equal(put[1][1], 7); T.equal(put[1][3], true); T.equal(put[1][4], 5)
    local hold = T.calls("WEAPON::SET_CURRENT_PED_WEAPON", "h,u32,b,i32,b,b,i32")
    T.equal(hold[1][2], 0x2F824957); T.equal(hold[1][3], true)
end)
