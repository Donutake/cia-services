-- Runs the shipped scripts in the real VISE Luau plugin with fake natives:
--   python3 tools/test_vise.py --vise <VISE checkout> --runner <vise-mod-test>
-- Runs twice: with the tracked creation natives of VISE 1.2.0, and without them
-- (the classic path VISE 0.9.9 uses).
-- Unlike tests/test_service.lua, signatures, handles and buffers go through
-- VISE's own marshalling here. It is still not the game.
local T = require("vise_test")

local CAR = "0xBF0A70C52349C98F" -- vise-validate: model-hash
local PX, PY, PZ = 565.192 + 165, -1449.708, 4.272 -- 165 m from Point 11, 1 m above the ground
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

-- What every probe line reports: the ground 3.272 and a vehicle, or nothing at all.
local function probes(hit)
    T.fake_out_buf("SHAPETEST::GET_SHAPE_TEST_RESULT", 2, "i32", hit)
    T.fake_out_buf("SHAPETEST::GET_SHAPE_TEST_RESULT", 3, "v3", 0, 0, 3.272)
    T.fake_out_buf("SHAPETEST::GET_SHAPE_TEST_RESULT", 5, "u32", 3)
end

local function world()
    T.fake("PLAYER::GET_PLAYER_PED", "h", 1)
    T.fake("ENTITY::DOES_ENTITY_EXIST", "b", true)
    T.fake("ENTITY::IS_ENTITY_A_VEHICLE", "b", true)
    fake_u64("ENTITY::GET_ENTITY_MODEL", CAR)
    T.fake("ENTITY::GET_ENTITY_COORDS", "v3", PX, PY, PZ)
    T.fake("STREAMING::IS_MODEL_VALID", "b", true)
    T.fake("STREAMING::IS_MODEL_A_VEHICLE", "b", true)
    T.fake("STREAMING::HAS_MODEL_LOADED", "b", true)
    T.fake("ITEMSETS::CREATE_ITEMSET", "u64", 1)
    T.fake("ITEMSETS::IS_ITEMSET_VALID", "b", true)
    T.fake("MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD", "b", true)
    T.fake_out_buf("MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD", 3, "f32", 3.272)
    T.fake_out_buf("MISC::GET_GROUND_Z_AND_NORMAL_FOR_3D_COORD", 4, "v3", 0, 0, 1)
    T.fake("SHAPETEST::START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE", "i32", 1)
    T.fake("SHAPETEST::GET_SHAPE_TEST_RESULT", "i32", 2)
    probes(1)
    T.fake("MAP::BLIP_ADD_FOR_COORDS", "i32", 77)
    T.fake("MAP::GET_BLIP_COORDS", "v3", 565.192, -1449.708, 3.772)
    if TRACKED then
        T.fake(CREATE, "u32", 5)
        T.fake("VISE::_CREATE_RESULT", "i32,h", 1, 0)
    else
        T.fake(CREATE, "i32", 1)
    end
    T.fake("VISE::_BANK_DEBIT", "i64", 2700)
    money(BANK)
end

T.test("an unmarked car is asked its siren, then its armor, opens without a key, and nothing refused is claimed", function()
    world()
    T.wait(3000)
    money(BANK)
    T.equal(rpc("rent", "stanier", "CONFIRM_RENT_RC16", 2700).state, "ok")
    money(BANK - 2700)
    -- Seen from above the place is flat ground; the lines across it must then meet nothing.
    for _ = 1, 400 do
        if T.call_count("SHAPETEST::GET_SHAPE_TEST_RESULT") >= 10 then break end
        T.wait(20)
    end
    probes(0)
    T.wait(12000)
    T.logged("NEAR | place 1 | 9 m")
    if TRACKED then
        T.fake("VISE::_CREATE_RESULT", "i32,h", 2, 2)
    else
        T.fake("ENTITY::GET_ENTITY_COORDS", "v3", PX, PY + 9, 3.772)
        T.fake("ITEMSETS::GET_ITEMSET_SIZE", "i32", 1)
        T.fake("ITEMSETS::GET_INDEXED_ITEM_IN_ITEMSET", "u64", 9)
        T.fake("MISC::_GET_ENTITY_FROM_ITEM", "h", 2)
    end
    T.wait(12000)
    T.logged("SPAWN_OK | stanier | near | " .. MODE)
    T.logged("RENTAL LOCK | stanier | respray switch asked")
    T.equal(T.calls("VEHICLE::SET_CAN_RESPRAY_VEHICLE", "h,b")[1][2], false)
    -- The fake game never confirms a part. The siren parts first, the known version, then each one.
    local presets = T.calls("VEHICLE::_APPLY_VEHICLE_PRESET_BY_HASH", "h,u32")
    T.equal(#presets, 5)
    T.equal(presets[1][2], 0xD75192A7)
    T.equal(presets[2][2], 0x8BDE041C)
    T.equal(presets[5][2], 0xD75192A7)
    T.equal(rpc("status").order.siren, "none")
    -- Then the armor: strongest body first, then the model's own.
    local asked = T.calls("VEHICLE::_ADD_MOD_ITEM_TO_VEHICLE", "h,u32")
    T.equal(#asked, 12)
    T.equal(asked[1][2], 0xE98F6CA0)
    T.equal(asked[2][2], 0x4FD248B1)
    T.equal(asked[3][2], 0xECEABCD5)
    T.equal(asked[4][2], 0x06F8B9A9)
    T.equal(asked[7][2], 0xDB37E224)
    T.equal(asked[5][2], 0x814A5969)
    T.equal(asked[6][2], 0xB8F23806)
    T.equal(T.calls("ENTITY::SET_ENTITY_PROOFS", "h,u32,b")[1][2], 1)
    T.equal(T.calls("VEHICLE::SET_VEHICLE_TYRES_CAN_BURST", "h,b")[1][2], false)
    T.equal(T.calls("VEHICLE::SET_VEHICLE_DOORS_LOCKED", "h,i32")[1][2], 1)
    T.equal(T.calls("VEHICLE::_SET_VEHICLE_NEEDS_KEYS", "h,b")[1][2], false)
    T.equal(rpc("status").order.armor, "noglass")
end)
