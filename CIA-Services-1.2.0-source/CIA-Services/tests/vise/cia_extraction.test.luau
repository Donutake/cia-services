-- Emergency extraction in the real VISE Luau plugin: every native signature of the
-- flight goes through VISE's own marshalling. The game itself is not simulated.
local T = require("vise_test")

local function fake_u64(native, hex)
    local b = buffer.create(8)
    buffer.writeu32(b, 0, tonumber(string.sub(hex, 11, 18), 16) :: number)
    buffer.writeu32(b, 4, tonumber(string.sub(hex, 3, 10), 16) :: number)
    T.fake(native, "v3", buffer.readf32(b, 0), buffer.readf32(b, 4), 0)
end

T.test("orders the pilot, boards, flies and pays once through VISE's marshalling", function()
    for _, n in ipairs({ "ENTITY::DOES_ENTITY_EXIST", "STREAMING::IS_MODEL_VALID", "STREAMING::HAS_MODEL_LOADED", "PED::GET_CLOSEST_PED" }) do
        T.fake(n, "b", true)
    end
    T.fake("ENTITY::IS_ENTITY_DEAD", "b", false)
    T.fake("PED::IS_PED_DEAD_OR_DYING", "b", false)
    T.fake("PED::IS_PED_IN_VEHICLE", "b", false)
    T.fake("ENTITY::GET_ENTITY_SPEED", "f32", 0)
    T.fake("INTERIOR::GET_INTERIOR_AT_COORDS", "i32", 0)
    T.fake("VISE::_CREATE_VEHICLE", "i32", 1)
    T.fake("VISE::_CREATE_PED", "i32", 1)
    T.fake("PLAYER::GET_PLAYER_PED", "h", 1)
    local bank, sig, logs = 100000, {}, {}
    T.fake("VISE::_BANK_DEBIT", "i64", 5000)
    for n, s in pairs({
        ["ENTITY::DOES_ENTITY_EXIST"] = "h->b", ["ENTITY::GET_ENTITY_COORDS"] = "h,b->v3", ["ENTITY::GET_ENTITY_MODEL"] = "h->u64",
        ["ENTITY::IS_ENTITY_DEAD"] = "h->b", ["STREAMING::IS_MODEL_VALID"] = "u64->b", ["STREAMING::REQUEST_MODEL"] = "u64->",
        ["STREAMING::HAS_MODEL_LOADED"] = "u64->b", ["STREAMING::SET_MODEL_AS_NO_LONGER_NEEDED"] = "u64->", ["VISE::_CREATE_VEHICLE"] = "u64,v3,f32->i32",
        ["PED::IS_PED_IN_VEHICLE"] = "h,h,b,b,b->b", ["INTERIOR::GET_INTERIOR_AT_COORDS"] = "v3->i32", ["VISE::_BANK_DEBIT"] = "i64->i64",
    }) do sig[n] = s end
    local function N(n, ...)
        return vise.native.call(n, assert(sig[n], n), ...)
    end
    T.fake("ENTITY::GET_ENTITY_COORDS", "v3", 0, 0, 0)
    local me = vise.native.call("PLAYER::GET_PLAYER_PED", "i32->h", 0)
    T.fake("PLAYER::GET_PLAYER_PED", "h", 2)
    local heli = vise.native.call("PLAYER::GET_PLAYER_PED", "i32->h", 0)
    local at = { x = 0, y = 0, z = 1, ped = me }
    local seen = false
    local L = require("cia_services_extraction")({
        N = N, sig = sig, log = function(s) logs[#logs + 1] = s end,
        valid = function(h) return type(h) == "string" and vise.native.handle_valid(h) end,
        finite = function(n) return type(n) == "number" and n == n and math.abs(n) < math.huge end,
        dist = function(a, b) return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2) end,
        has_native = function() return true end, wall = function() return 1000 end, get = function() return true, nil end,
        fees = { level = 3, capped = function(list) return list[3] end }, player = function() return at end, balances = function() return { bank = bank, spendable = bank } end,
        snapshot = function(m, s) return { state = s or "ok", message = m } end, changed = function() end,
        zone = { probes = function() return true end, on_roof = function() return false end, built = function() return nil end, open_ground = function() return true end, -- Only the second look from above meets the ground: 12 m above it to 1.5 m below.
            probe = function(_, x1, y1, z1, x2, y2, z2) if x1 == x2 and y1 == y2 and math.abs(z1 - z2 - 13.5) < 0.01 then return true, z2 + 1.5 end; return false end,
            spot = function(q, ahead, side) return q.x + side, q.y + ahead end,
            step = function(o) return "found", { x = o.site.id == "gps" and 2000 or 30, y = 0, z = 0.5, heading = 0 } end },
        clear_area = function() return true end, creation_mode = function() return "classic" end,
        nearby = function(_, _, each) if seen then each(heli) end; seen = true end,
        sites = { { id = "p01", name = "Point 01", x = 2000, y = 0, ground = 5, heli = true, interior = 0 } }, retired = {},
        indoors = function() return false, 0 end, phone_up = function() return false end, phone_away = function() return false end,
        without_phone = function(f) return f() end, hub_ok = false, hub_off = function() return true end, current = function() return nil end, locked = function() return false end,
        other_payment = function() return false end, untrack = function() return {} end, untrack_tick = function() end, say = function() end,
    })
    local function go(n) for _ = 1, n do for _ = 1, 5 do L.frame(0.05) end; L.step(0.25) end end
    sig["PAD::DISABLE_CONTROL_ACTION"] = "i32,u32,b->"
    T.fake("ENTITY::GET_ENTITY_HEADING", "f32", 1)
    T.fake("MISC::GET_MODEL_DIMENSIONS", "b", true)
    T.fake_out_buf("MISC::GET_MODEL_DIMENSIONS", 2, "v3", -2, -4, -1.25)
    T.fake("PATH::GET_CLOSEST_VEHICLE_NODE_WITH_HEADING", "b", true)
    T.fake_out_buf("PATH::GET_CLOSEST_VEHICLE_NODE_WITH_HEADING", 3, "v3", 44, 4, 1)
    T.fake_out_buf("PATH::GET_CLOSEST_VEHICLE_NODE_WITH_HEADING", 4, "f32", 0.75)
    T.fake("VEHICLE::GET_VEHICLE_MAX_NUMBER_OF_PASSENGERS", "i32", 3)
    T.fake("MAP::IS_WAYPOINT_ACTIVE", "b", false)
    T.truthy(string.find(L.request("CONFIRM_EXTRACTION", 5000).message, "Set a GPS point", 1, true))
    T.fake("MAP::IS_WAYPOINT_ACTIVE", "b", true)
    T.fake("MAP::_GET_WAYPOINT_COORDS", "v3", 2000, 0, 0)
    T.equal(L.request("CONFIRM_EXTRACTION", 5000).message, nil)
    T.near(L.job.target.x, 2000, 0.1)
    local street = L.job.pickup.zone.list[1]
    T.truthy(street.road); T.near(street.x, 44, 0.01); T.near(street.ground, 1, 0.01); T.near(street.heading, 0.75, 0.01)
    T.equal(T.calls("PATH::GET_CLOSEST_VEHICLE_NODE_WITH_HEADING", "v3,u64,u64,i32")[1][4], 1)
    go(2)
    fake_u64("ENTITY::GET_ENTITY_MODEL", "0x964E35F77D2E6F77") -- vise-validate: model-hash
    T.fake("ENTITY::GET_ENTITY_COORDS", "v3", 180, 0, 70)
    go(1)
    T.equal(L.job.stage, "pilot")
    T.equal(T.call_count("VISE::_CREATE_VEHICLE"), 1)
    fake_u64("ENTITY::GET_ENTITY_MODEL", "0x6CDD53B4F85A54FC") -- vise-validate: model-hash
    T.fake_out_buf("PED::GET_CLOSEST_PED", 6, "u64", 3)
    T.fake("VEHICLE::GET_PED_IN_VEHICLE_SEAT", "h", 3)
    go(3)
    T.equal(L.job.stage, "approach")
    T.equal(T.calls("VEHICLE::_SET_VEHICLE_DOORS_LOCKED_FOR_PED", "h,h,b")[1][3], true)
    T.equal(T.calls("PED::SET_PED_CONFIG_FLAG", "h,i32,b")[1][2], 215)
    go(2)
    -- Frozen once, never solid in the air, level, and moved a little at every frame.
    T.equal(L.job.belly, 1.25)
    T.equal(T.calls("ENTITY::SET_ENTITY_COLLISION", "h,b,b,b")[1][2], false)
    local r = T.calls("ENTITY::SET_ENTITY_ROTATION", "h,v3,i32,b")[1]
    T.equal(r[1], 2); T.equal(r[2].x, 0); T.equal(r[2].y, 0); T.equal(r[3], 2)
    local w = T.calls("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32")
    T.truthy(#w >= 5); T.equal(w[1][1], 2); T.truthy(w[#w][2].x < w[1][2].x and w[1][2].x > 179); T.equal(w[1][3], false)
    -- The world of this test does not move: tell the mod where its helicopter is.
    local track = true
    local function follow(n)
        for _ = 1, n do
            for _ = 1, 5 do
                L.frame(0.05)
                local s = L.job and L.job.pose
                if s and track then T.fake("ENTITY::GET_ENTITY_COORDS", "v3", s.x, s.y, s.z) end
            end
            L.step(0.25); T.wait(0)
        end
    end
    for _ = 1, 400 do if L.job.stage == "board" then break end; follow(1) end
    T.equal(L.job.stage, "board")
    at.x = 28
    T.fake("VEHICLE::GET_PED_IN_VEHICLE_SEAT", "h", 0)
    T.equal(L.board(), nil)
    T.equal(T.call_count("TASK::TASK_ENTER_VEHICLE"), 0)
    T.fake("VEHICLE::GET_PED_IN_VEHICLE_SEAT", "h", 3)
    T.fake("PLAYER::_GET_PARTNER_PED", "h", 4)
    T.fake("PED::IS_PED_IN_VEHICLE", "b", true)
    follow(1)
    T.equal(L.job.stage, "cruise")
    T.equal(T.call_count("VISE::_BANK_DEBIT"), 0)
    for _ = 1, 600 do if L.job.stage ~= "cruise" then break end; follow(1) end
    T.equal(L.job.stage, "search")
    follow(1)
    T.equal(L.job.stage, "arrive")
    for _ = 1, 400 do if L.job.stage ~= "arrive" then break end; follow(1) end
    follow(4)
    T.assert_called("PLAYER::_GET_PARTNER_PED")
    -- The pilot never gets an order: the game would fly it in its own way.
    T.equal(T.call_count("TASK::TASK_HELI_MISSION"), 0)
    T.equal(T.call_count("VISE::_BANK_DEBIT"), 1)
    bank -= 5000
    go(4)
    T.equal(L.job, nil)
    T.equal(L.message, "Extraction complete. Fee: 5000.")
    T.equal(T.call_count("VISE::_BANK_DEBIT"), 1)
    for _, n in { "HUD::_SET_NEW_WAYPOINT_AT_COORD", "MAP::SET_WAYPOINT_OFF", "MAP::CLEAR_GPS_PLAYER_WAYPOINT" } do T.assert_not_called(n) end
end)
