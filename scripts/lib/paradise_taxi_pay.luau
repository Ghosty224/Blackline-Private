--!strict
-- Fares use the planned route and estimated journey time; tips use passenger comfort.

local U = require("paradise_taxi_util")
local call, log = U.call, U.log

local M = {}

local Rating = require("paradise_taxi_rating")
local Config = require("blackline_config")
-- Random base fare, rolled once when a passenger journey begins.
local BASE_MIN, BASE_MAX = Config.base_min, Config.base_max
local PER_KM = Config.per_mile / 1.609344
local PER_MINUTE = Config.per_estimated_minute
local MAX_PAYOUT = Config.max_payout
local REF_SPEED, PULL_AWAY = 16, 25
local SAMPLE_INTERVAL = 0.25
local SPEED_THRESHOLD = 29 -- about 65 mph; not a map-specific speed limit
local BRAKE_THRESHOLD = 6 -- m/s^2

type Ride = { base_fare: number, route_m: number, t: number, body: number, engine: number, sample_t: number,
    last_speed: number?, speeding: number, brakes: number, last_brake: number }
local ride: Ride? = nil

local function health(cab: string): (number, number)
    local okb, body = call("VEHICLE::GET_VEHICLE_BODY_HEALTH", "h->f32", cab)
    local oke, engine = call("VEHICLE::GET_VEHICLE_ENGINE_HEALTH", "h->f32", cab)
    return if okb and type(body) == "number" then body else -1, if oke and type(engine) == "number" then engine else -1
end

function M.start(cab: string, route_m: number)
    local body, engine = health(cab)
    ride = { base_fare = math.random(BASE_MIN, BASE_MAX), route_m = route_m, t = 0, body = body, engine = engine, sample_t = 0,
        last_speed = nil, speeding = 0, brakes = 0, last_brake = -10 }
end

function M.tick(dt: number, cab: string)
    local r = ride
    if r == nil or dt <= 0 then return end
    r.t += dt
    r.sample_t += dt
    if r.sample_t < SAMPLE_INTERVAL then return end
    local elapsed = r.sample_t
    r.sample_t = 0
    local ok, speed = call("ENTITY::GET_ENTITY_SPEED", "h->f32", cab)
    if not ok or type(speed) ~= "number" or speed < 0 or speed > 150 then
        r.last_speed = nil
        return
    end
    if elapsed <= 1 then
        if speed > SPEED_THRESHOLD then r.speeding += elapsed end
        local last = r.last_speed
        if last ~= nil and (last - speed) / elapsed >= BRAKE_THRESHOLD and r.t - r.last_brake >= 2 then
            r.brakes += 1
            r.last_brake = r.t
        end
    end
    r.last_speed = speed
end

function M.cancel()
    ride = nil
end

-- Never reward detours or intentionally slow driving: price uses planned distance and estimated time.
function M.finish(cab: string, route_m: number): (number, number, number, number)
    -- Use the planned route recorded at boarding, never actual detours.
    local r = ride
    local planned_m = if r ~= nil then r.route_m else route_m
    local billable_m = math.clamp(planned_m, 0, Config.max_route_m)
    local target = billable_m / REF_SPEED + PULL_AWAY
    local base = if r ~= nil then r.base_fare else math.random(BASE_MIN, BASE_MAX)
    local fare = math.clamp(math.floor(base + billable_m / 1000 * PER_KM + target / 60 * PER_MINUTE + 0.5), 0, MAX_PAYOUT)
    ride = nil
    if r == nil or r.t <= 0 then return fare, 0, 0, 0 end
    local body, engine = health(cab)
    local damage = 0
    if r.body >= 0 and body >= 0 then damage += math.max(0, r.body - body) end
    if r.engine >= 0 and engine >= 0 then damage += math.max(0, r.engine - engine) end
    local stars = Rating.score(r.t, r.speeding, r.brakes, damage, target)
    -- Cap the combined payout, not just the pre-tip fare. Keep the fare/tip
    -- breakdown consistent with the actual bank credit and statistics.
    local tip = math.min(Rating.tip(fare, stars), MAX_PAYOUT - fare)
    log(string.format("rating: %d/5, fare $%d, tip $%d, %.1fs speeding, %d hard brakes, damage %.3f, %.1fs trip",
        stars, fare, tip, r.speeding, r.brakes, damage, r.t))
    return fare, tip, stars, r.t
end

-- The pay goes to the bank account (the shared account the pay app's income notice stands for).
local BANK, WALLET = 0x545AA73A, 0x96F2DE61

-- Books `amount` to the player's BuckMe account; before the story opens it (no account item: -1) as cash in hand.
-- False when VISE lacks VISE::_ADD_CASH or neither is found; second, whether it went to the cash in hand.
function M.credit(amount: number): (boolean, boolean)
    local n = math.clamp(math.floor(amount + 0.5), 0, MAX_PAYOUT)
    local ok, balance = call("VISE::_ADD_CASH", "u32,i64->i64", BANK, n)
    if not ok then
        log("pay not booked: no VISE::_ADD_CASH")
        return false, false
    end
    if type(balance) == "number" and balance >= 0 then
        log(string.format("pay booked: %d, bank %d", n, balance))
        return true, false
    end
    local okw, cash = call("VISE::_ADD_CASH", "u32,i64->i64", WALLET, n)
    if okw and type(cash) == "number" and cash >= 0 then
        log(string.format("pay booked: %d, paid in cash (no BuckMe account), cash %d", n, cash))
        return true, true
    end
    log(string.format("pay not booked: bank %s, cash %s", tostring(balance), tostring(if okw then cash else "?")))
    return false, false
end

return M
