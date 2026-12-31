-- Update notice in the real VISE Luau plugin, with fake natives.
local T = require("vise_test")
local reply
vise.events.on("phone_kit.reply", function(r) reply = r end)
local function rpc(fn, ...)
    reply = nil
    vise.events.emit("phone_kit.call", { id = 7, app = "cia-services", fn = "cia.services." .. fn, args = { ... } })
    T.wait(600)
    T.truthy(reply)
    return reply.v
end
local function world()
    T.fake("PLAYER::GET_PLAYER_PED", "h", 1)
    T.fake("ENTITY::DOES_ENTITY_EXIST", "b", true)
    T.fake("ENTITY::GET_ENTITY_COORDS", "v3", 10, 20, 3)
    T.fake("VISE::_ADD_CASH", "i64", 100000)
    T.fake("VISE::_GET_BANK_BALANCE", "i64", 100000)
end
local function latest() local u = rpc("status").update; return u and u.latest end

T.test("only a newer official version is announced, and it is remembered", function()
    world()
    T.wait(3000)
    T.equal(latest(), nil)
    for _, tag in ipairs({ "v1.0.0", "v1.1.0-rc2", "garbage", "v99.0", "99.0.0; hi", string.rep("9", 40) .. ".0.0" }) do
        T.equal(rpc("latest", tag).state, "ok")
        T.equal(latest(), nil)
    end
    rpc("latest"); rpc("latest", { 1 })
    T.equal(latest(), nil)
    rpc("latest", "v99.10.0")
    T.equal(latest(), "99.10.0")
    T.equal(rpc("status").update.at, "github.com/Donutake/cia-services")
    T.reload("cia_services")
    world()
    T.wait(4000)
    T.equal(latest(), "99.10.0")
    -- A withdrawn release is forgotten.
    rpc("latest", "v1.0.0")
    T.equal(latest(), nil)
end)
