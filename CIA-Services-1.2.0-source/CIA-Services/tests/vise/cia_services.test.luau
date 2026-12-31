-- Runs the shipped scripts in the real VISE Luau plugin with fake natives:
--   python3 tools/test_vise.py --vise <VISE checkout> --runner <vise-mod-test>
-- Runs twice: with the tracked creation natives of VISE 1.2.0, and without them
-- (the classic path VISE 0.9.9 uses).
-- Unlike tests/test_service.lua, signatures, handles and buffers go through
-- VISE's own marshalling here. It is still not the game.
local T = require("vise_test")

local APC = "0x3E44C05A19E2EBBD" -- vise-validate: model-hash
local PX, PY, PZ = 565.192 + 165, -1449.708, 4.2 -- 165 m from Point 11
local BANK = 90000
local reply
local TRACKED = vise.native.resolve("VISE::_CREATE_VEHICLE_TRACKED") ~= nil
local MODE = if TRACKED then "tracked" else "classic"
local CREATE = if TRACKED then "VISE::_CREATE_VEHICLE_TRACKED" else "VISE::_CREATE_VEHICLE"

vise.events.on("phone_kit.reply", function(r) reply = r end)

-- T.fake takes numbers only and a model hash does not fit one: a v3's first cell
-- is two floats side by side, which carries all 64 bits exactly.
local function fake_u64(native, hex)
    local b = buffer.create(8)
    buffer.writeu32(b, 0, tonumber(string.sub(hex, 11, 18), 16) :: number)
    buffer.writeu32(b, 4, tonumber(string.sub(hex, 3, 10), 16) :: number)
    T.fake(native, "v3", buffer.readf32(b, 0), buffer.readf32(b, 4), 0)
end

local function rpc(fn, ...)
    reply = nil
    vise.events.emit("phone_kit.call", { id = 7, app = "cia-services", fn = "cia.services." .. fn, args = { ... } })
    T.wait(600)
    T.truthy(reply)
    T.equal(reply.id, 7)
    return reply.v
end

local function money(n)
    T.fake("VISE::_ADD_CASH", "i64", n)
    T.fake("VISE::_GET_BANK_BALANCE", "i64", n)
end

local function world()
    T.fake("PLAYER::GET_PLAYER_PED", "h", 1)
    T.fake("ENTITY::DOES_ENTITY_EXIST", "b", true)
    T.fake("ENTITY::IS_ENTITY_A_VEHICLE", "b", true)
    fake_u64("ENTITY::GET_ENTITY_MODEL", APC)
    T.fake("ENTITY::GET_ENTITY_COORDS", "v3", PX, PY, PZ)
    T.fake("STREAMING::IS_MODEL_VALID", "b", true)
    T.fake("STREAMING::IS_MODEL_A_VEHICLE", "b", true)
    T.fake("STREAMING::HAS_MODEL_LOADED", "b", true)
    T.fake("ITEMSETS::CREATE_ITEMSET", "u64", 1)
    T.fake("ITEMSETS::IS_ITEMSET_VALID", "b", true)
    T.fake("MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD", "b", true)
    T.fake_out_buf("MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD", 3, "f32", 3.272)
    T.fake_out_buf("MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD", 4, "v3", 0, 0, 1)
    T.fake("MAP::BLIP_ADD_FOR_COORDS", "i32", 77)
    T.fake("MAP::GET_BLIP_COORDS", "v3", 565.192, -1449.708, 3.772)
    if TRACKED then
        T.fake(CREATE, "u32", 5)
        T.fake("VISE::_CREATE_RESULT", "i32,h", 1, 0)
    else
        T.fake(CREATE, "i32", 1)
    end
    T.fake("VISE::_BANK_DEBIT", "i64", 3000)
    money(BANK)
end

T.test("starts on VISE and picks its creation mode (" .. MODE .. ")", function()
    world()
    T.wait(3000)
    T.logged("CIA 1.2.0")
    T.logged("CAPABILITIES | true | " .. MODE)
    local s = rpc("status")
    T.equal(s.release, "1.2.0")
    T.equal(s.locked, false)
    T.equal(s.order, nil)
    for _, step in { { 19999, 3000, 1500 }, { 20000, 4000, 2000 }, { 50000, 6000, 3000 }, { 99999, 6000, 3000 }, { 100000, 12000, 6000 }, { 150000, 18000, 9000 }, { 300000, 24000, 12000 }, { 500000, 33000, 18000 }, { 1000000, 45000, 27000 } } do
        money(step[1])
        local p = rpc("status").prices
        T.equal(p.rhino, step[2])
        T.equal(p.apc, step[3])
    end
    money(BANK)
    T.equal(rpc("rent", "apc", "CONFIRM_RENT_RC16", 2000).state, "error")
    T.equal(T.call_count("VISE::_BANK_DEBIT"), 0)
end)

T.test("rents, debits once, pins the pickup and creates one vehicle", function()
    local r = rpc("rent", "apc", "CONFIRM_RENT_RC16", 3000)
    T.equal(r.state, "ok")
    T.equal(T.call_count("VISE::_BANK_DEBIT"), 1)
    money(BANK - 3000)
    T.wait(12000)
    T.logged("PAYMENT CONFIRMED")
    T.logged("ASSIGNMENT | apc | p11")
    local pins = T.calls("MAP::BLIP_ADD_FOR_COORDS", "u32,v3")
    T.equal(#pins, 1)
    T.near(pins[1][2].x, 565.192, 0.01)
    local made = T.calls(CREATE, "u64,v3,f32")
    T.equal(#made, 1)
    T.near(made[1][2].z, 3.772, 0.01)
    T.near(made[1][3], 4.901332, 0.001)
    T.equal(rpc("status").order.phase, "pending")
end)

T.test("delivers the tracked entity and releases the request", function()
    if TRACKED then
        T.fake("VISE::_CREATE_RESULT", "i32,h", 2, 2)
    else
        T.fake("ENTITY::GET_ENTITY_COORDS", "v3", 565.192, -1449.708, 3.772)
        T.fake("ITEMSETS::GET_ITEMSET_SIZE", "i32", 1)
        T.fake("ITEMSETS::GET_INDEXED_ITEM_IN_ITEMSET", "u64", 9)
        T.fake("MISC::_GET_ENTITY_FROM_ITEM", "h", 2)
    end
    T.wait(8000)
    T.logged("SPAWN_OK | apc | p11 | " .. MODE)
    if TRACKED then
        T.equal(T.call_count("VISE::_CREATE_RELEASE"), 1)
    end
    T.truthy(T.call_count("VEHICLE::_REMOVE_MOD_ITEM_FROM_VEHICLE") > 0)
    local s = rpc("status")
    T.equal(s.order.phase, "active")
    T.truthy(s.cooldown > 200 and s.cooldown <= 300)
    T.equal(rpc("rent", "apc", "CONFIRM_RENT_RC16", 3000).state, "busy")
end)

T.test("removes the pin with the 4-byte id VISE expects, and retries", function()
    T.equal(rpc("clearmap").state, "ok")
    T.wait(6000)
    T.truthy(T.call_count("MAP::REMOVE_BLIP") >= 5)
    T.fake("MAP::GET_BLIP_COORDS", "v3", 0, 0, 0)
    T.wait(2000)
    T.equal(rpc("status").order.marker, false)
end)

T.test("ends the rental and leaves the vehicle in the world", function()
    local token = rpc("status").order.token
    T.equal(rpc("endrental", "CONFIRM_END_RC16", token + 1).state, "busy")
    T.equal(rpc("endrental", "CONFIRM_END_RC16", token).order, nil)
    T.logged("RENTAL ENDED | ended | vehicle left in world")
    for _, n in { "ENTITY::_DELETE_ENTITY_DEFERRED", "ENTITY::DELETE_ENTITY", "VEHICLE::DELETE_VEHICLE", "ENTITY::SET_ENTITY_AS_MISSION_ENTITY" } do
        T.assert_not_called(n)
    end
    T.equal(T.call_count("VISE::_BANK_DEBIT"), 1)
end)

T.test("a reload ends the session rental, keeps the cooldown and never debits", function()
    T.reload("cia_services")
    T.wait(4000)
    local s = rpc("status")
    T.equal(s.order, nil)
    T.truthy(s.cooldown > 0)
    T.equal(T.call_count("VISE::_BANK_DEBIT"), 1)
    T.equal(rpc("gps").state, "error")
    for _, n in { "HUD::_SET_NEW_WAYPOINT_AT_COORD", "MAP::SET_WAYPOINT_OFF", "MAP::IS_WAYPOINT_ACTIVE", "MAP::_GET_WAYPOINT_COORDS" } do
        T.assert_not_called(n)
    end
end)
