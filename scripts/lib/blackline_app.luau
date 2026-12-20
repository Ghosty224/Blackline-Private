--!nonstrict
-- Phone Kit owns the tile and input. Only the driver tick reads or changes the game.
local Stats = require("blackline_stats")
local Text = require("blackline_text")
local Ride = require("blackline_ride")
local U = require("blackline_util")
local M = {}
local hooks, token
local queue, pending = {}, {}
local awaitingClose = false
local priorSave, priorReady, revision = nil, nil, 0

local function clock()
    if vise.time and vise.time.clock then return vise.time.clock() end
    if vise.perf and vise.perf.now_ms then return vise.perf.now_ms() / 1000 end
    return U.clock
end

local function updateRevision()
    local ready = hooks.ready()
    if priorSave ~= Stats.now or priorReady ~= ready then
        revision = revision + 1
        priorReady, priorSave = ready, Stats.now
    end
    if not ready then awaitingClose = false end
end

local function name(label)
    if not label or label == 0 then return "" end
    local text = Text.words_of(label) or ""
    return (text:gsub("~[^~]-~",""):gsub("[%c]"," "))
end

local function snapshot()
    updateRevision()
    local ready = hooks.ready()
    local phase, location, blocked = "offline", 0, ""
    if ready then
        phase, location = Ride.dispatch_status()
        if not Ride.in_own_car() then phase, location = "away", 0 end
    else
        local message, reason = hooks.refusal()
        if message then blocked = reason or "vehicle" end
    end
    local s = Stats.now
    local count, amount = Stats.today()
    local recent = {}
    for i, trip in ipairs(s.recent) do
        if i > 5 then break end
        recent[i] = {place=name(trip.label), stars=trip.stars, money=trip.money,
            meters=trip.meters, seconds=trip.seconds or 0}
    end
    return {revision=revision, ready=ready, blocked=blocked, phase=phase, place=name(location),
        today=amount, trips=count, total=s.money, rides=s.rides, meters=s.meters,
        rating=s.rating_count > 0 and s.rating_sum / s.rating_count or 0,
        ratings=s.rating_count, best=s.best, area=name(Stats.top_area()), recent=recent}
end

local function reply(id, ok, value)
    local sent, err = pcall(vise.events.emit, "phone_kit.reply", {id=id,ok=ok,v=value})
    if not sent then U.log("Blackline reply failed " .. tostring(err)) end
end

local function request(c)
    if type(c) ~= "table" or c.app ~= "blackline" or type(c.id) ~= "number" then return end
    if c.fn ~= "blackline.state" and c.fn ~= "blackline.shift" then return end
    if pending[c.id] then return end
    if #queue >= 8 then reply(c.id,false,"Try again in a moment.") return end
    pending[c.id] = true
    local args = type(c.args) == "table" and c.args or {}
    table.insert(queue,{id=c.id,fn=c.fn,want=args[1],rev=args[2],at=clock()})
end

local function visible()
    local phone = vise.gameui and vise.gameui.phone
    if not phone or not phone.is_open then return nil end
    local ok, value = pcall(phone.is_open)
    if ok and type(value) == "boolean" then return value end
    return nil
end

-- Wait one tick before forwarding a fallback press so Phone Kit gets priority.
-- Once Phone Kit has sent a direction, leave navigation to it until the next open.
-- No controls are blocked, and no accept/back commands are synthesised here.
local activeUntil, hostToken = 0, nil
local fallbackOK, received = true, false
local held, announced = {}, false
local sdkActive, queuedDirection = false, nil
local dirs = {"up", "down", "left", "right"}
local inputs = {}
fallbackOK = pcall(function()
for i, dir in ipairs(dirs) do
    local upper = string.upper(dir)
    inputs[i] = {"DPAD_"..upper, vise.joaat("INPUT_SCRIPT_PAD_"..upper),
        vise.joaat("INPUT_GAME_MENU_"..upper)}
end
end)

local function clearPad()
    activeUntil = 0
    held = {}
    queuedDirection = nil
end

local function hostEvent(msg)
    if type(msg) ~= "table" then return end
    if msg.t == "open" or msg.t == "close" then
        clearPad()
        sdkActive = false
        announced = false
    elseif msg.t == "pad" and (msg.b == "up" or msg.b == "down" or msg.b == "left" or msg.b == "right") then
        if not sdkActive and not announced then
            sdkActive = true
            clearPad()
        end
    end
end

local function isDown(key)
    if vise.input and vise.input.pad_is_down then
        local ok, down = pcall(vise.input.pad_is_down, key[1])
        if ok and down then return true end
    end
    -- Alternate input mappings can still register with the game's script/menu controls.
    for j = 2, 3 do
        local ok, down = U.call("PAD::IS_CONTROL_PRESSED", "i32,u32->b", 0, key[j])
        if ok and down then return true end
    end
    return false
end

local function directionTick()
    if activeUntil == 0 then return end
    local now = clock()
    if now > activeUntil or visible() ~= true then clearPad() return end
    if queuedDirection then
        pcall(vise.events.emit, "phone_kit.to_page",
            {name="blackline.direction", v=queuedDirection})
        if not announced then
            U.log("Blackline 1.3.4 | backup D-pad active")
            announced = true
        end
        queuedDirection = nil
    end
    -- At most one movement per tick. A diagonal cannot move both a tab and a row.
    local nextPress, repeatPress
    for i, dir in ipairs(dirs) do
        local nextAt = held[i]
        if not isDown(inputs[i]) then
            held[i] = nil
        elseif not nextAt then
            held[i] = now + 0.44
            nextPress = nextPress or {b=dir, r=false}
        elseif now >= nextAt and (dir == "up" or dir == "down") then
            held[i] = now + 0.17
            repeatPress = repeatPress or {b=dir, r=true}
        end
    end
    queuedDirection = nextPress or repeatPress
end

local function answer(c)
    if clock() - c.at > 4 then return false,"Request expired. Try again." end
    if not received then
        U.log("Blackline 1.3.4 | first dashboard request")
        received = true
    end
    if fallbackOK and not sdkActive then activeUntil = clock() + 2.8 end
    if c.fn == "blackline.shift" then
        updateRevision()
        if type(c.want) ~= "boolean" or c.rev ~= revision then
            return false,"Shift changed. Try again."
        end
        if c.want ~= hooks.ready() then
            if visible() ~= true then return false,"Reopen your phone to change shifts." end
            if c.want and hooks.refusal() then return true,snapshot() end
            hooks.toggle()
            awaitingClose = hooks.ready()
        end
    end
    return true,snapshot()
end

function M.init(h)
    hooks = h
    token = vise.events.on("phone_kit.call", request)
    local ok, sub = pcall(vise.events.on, "phone_kit.to_host", hostEvent)
    if ok then hostToken = sub end
    U.log("Blackline Private 1.3.4 | Phone Kit bridge ready")
end

function M.tick(_dt)
    if fallbackOK and activeUntil ~= 0 then
        local ok, err = pcall(directionTick)
        if not ok then
            fallbackOK = false
            U.log("Blackline backup input disabled: " .. tostring(err))
        end
    end
    if awaitingClose then
        if not hooks.ready() then awaitingClose = false
        elseif visible() == false then
            awaitingClose = false
            hooks.closed()
        end
    end
    if #queue == 0 then return end
    local c = table.remove(queue,1)
    pending[c.id] = nil
    local ran, success, value = pcall(answer,c)
    if ran then reply(c.id,success,value)
    else
        U.log("Blackline bridge error " .. tostring(success))
        reply(c.id,false,"Driver data unavailable.")
    end
end

function M.unload()
    clearPad()
    if hostToken and vise.events.off then pcall(vise.events.off,hostToken) end
    if token and vise.events.off then pcall(vise.events.off,token) end
    queue, pending, awaitingClose = {}, {}, false
end
return M
