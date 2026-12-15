--!strict
-- Blackline Private dashboard, drawn on the native phone glass. No changes to phone navigation.
local H = require("vise_helpers")
local U = require("paradise_taxi_util")
local Intro = require("paradise_taxi_intro")
local Text = require("paradise_taxi_text")
local Stats = require("paradise_taxi_stats")
local Phone = require("paradise_taxi_phone")

local M = {}
-- Source values are intentionally low: the in-world phone lifts dark colours.
local BG = { 1, 2, 4 }
local WHITE = { 201, 197, 189 }
local MUTED = { 132, 136, 145 }
local GOLD = { 196, 158, 99 }
local LINE = { 22, 24, 30 }
local X, W, END_X = 26, 638, 638
local view_open, online = false, false
local locked = false
local opened_at = 0

function M.mode(next_mode: string, row: number, unavailable: boolean)
    locked = unavailable
end
function M.available(): boolean return Phone.ready() end
function M.show(open: boolean, ready: boolean)
    if open and not view_open then opened_at = U.clock end
    view_open, online = open, ready
end

local function fit(x: number, y: number, s: string, face: string, size: number, limit: number,
    c: { number }, align: string?)
    local actual = math.min(size, size * limit / math.max(1, Phone.width(s, face, size)))
    Phone.text(x, y, s, face, actual, c, 1, align)
end
local function icon(name: string, x: number, y: number, size: number)
    Phone.image("paradise_taxi_ui_" .. name, x, y, size, size)
end
local function divider(x: number, y: number, w: number)
    Phone.rect(x, y, w, 2, LINE)
end
local function count(n: number): string
    return string.format("%d %s", n, if n == 1 then "trip" else "trips")
end

-- Cache native text lookups and money/distance formatting. No per-frame native label queries.
type TripRow = { name: string, detail: string, amount: string }
local rows: { TripRow } = {}
local daily, daily_count, rating, rating_count, total, lifetime = "$0", "0 trips", "--", "No ratings yet", "$0", "0 trips"
local refreshed = -10
local function refresh()
    if U.clock >= refreshed and U.clock - refreshed < 0.5 then return end
    refreshed = U.clock
    local rides, money = Stats.today()
    local s = Stats.now
    daily, daily_count = Text.money(money), count(rides) .. " today"
    rating = if s.rating_count > 0 then string.format("%.2f", s.rating_sum / s.rating_count) else "--"
    rating_count = if s.rating_count > 0 then string.format("%d %s", s.rating_count, if s.rating_count == 1 then "rating" else "ratings") else "No ratings yet"
    total, lifetime = Text.money(s.money), count(s.rides) .. " / " .. Text.distance(s.meters)
    table.clear(rows)
    for i = 1, math.min(3, #s.recent) do
        local trip = s.recent[i]
        local label = trip.label or 0
        local place = if label ~= 0 then Text.words_of(label) else nil
        local name = if place ~= nil then (string.gsub(place, "~[^~]*~", "")) else "Private trip"
        if name == "" then name = "Private trip" end
        local detail = Text.trip_distance(trip.meters)
        local seconds = trip.seconds or 0
        if seconds > 0 then
            detail = (if seconds < 60 then string.format("%d sec", seconds) else string.format("%d min", math.floor(seconds / 60 + 0.5))) .. " / " .. detail
        end
        if trip.stars > 0 then detail ..= string.format(" / %d/5", trip.stars) end
        table.insert(rows, { name = name, detail = detail, amount = Text.money(trip.money) })
    end
end

local function metric(x: number, name: string, title: string, value: string, detail: string)
    Phone.image("paradise_taxi_metric", x, 372, 311, 190)
    icon(name, x + 22, 386, 40)
    fit(x + 24, 430, title, "regular", 30, 265, MUTED)
    fit(x + 24, 466, value, "bold", 52, 265, WHITE)
    fit(x + 24, 526, detail, "regular", 22, 265, MUTED)
end

local function dashboard()
    refresh()
    local shift = if locked then "Driver unavailable" elseif online then "End Shift" else "Start Shift"
    local status = if locked then "Available in a suitable vehicle" elseif online then "Online / accepting bookings" else "Go online and accept private bookings"
    Phone.image("paradise_taxi_card_focus", X, 164, W, 184)
    icon("car", 51, 209, 72)
    fit(145, 194, shift, "bold", 46, 430, WHITE)
    fit(145, 259, status, "regular", 28, 433, MUTED)
    icon("chevron", 598, 231, 32)
    metric(26, "wallet", "Today's Earnings", daily, daily_count)
    metric(353, "star", "Driver Rating", rating, rating_count)

    Phone.image("paradise_taxi_history_panel", X, 584, W, 414)
    icon("history", 49, 606, 43)
    Phone.text(108, 610, "Recent Trips", "bold", 37, WHITE)
    divider(48, 673, 594)
    if #rows == 0 then
        fit(345, 785, "No completed trips yet", "regular", 33, 530, MUTED, "center")
    else
        for i, trip in rows do
            local y = 687 + (i - 1) * 100
            icon("pin", 49, y + 19, 35)
            fit(104, y + 3, trip.name, "semibold", 33, 377, WHITE)
            fit(104, y + 46, trip.detail, "regular", 25, 377, MUTED)
            fit(END_X, y + 24, trip.amount, "semibold", 33, 150, GOLD, "right")
            if i < #rows then divider(49, y + 92, 590) end
        end
    end
    Phone.image("paradise_taxi_footer_panel", X, 1022, W, 105)
    fit(49, 1035, "Lifetime earnings", "semibold", 29, 385, WHITE)
    fit(49, 1077, lifetime, "regular", 24, 385, MUTED)
    fit(END_X, 1053, total, "semibold", 36, 190, GOLD, "right")
end

local function paint()
    Phone.rect(0, 0, Phone.W, Phone.H, BG, 1)
    if Intro.enabled and U.clock - opened_at < math.clamp(Intro.seconds, 0, 0.75) then
        local a = math.min(1, (U.clock - opened_at) / 0.18)
        Phone.image("paradise_taxi_logo", 210, 400, 270, 270, a)
        Phone.text(345, 710, "BLACKLINE PRIVATE", "bold", 43, WHITE, a, "center")
        Phone.text(345, 775, "PRIVATE CHAUFFEUR SERVICE", "semibold", 22, GOLD, a, "center")
        return
    end
    Phone.image("paradise_taxi_logo", 34, 30, 103, 103)
    Phone.rect(151, 38, 2, 86, LINE)
    fit(174, 35, "Blackline Private", "bold", 47, 480, WHITE)
    fit(176, 96, "PRIVATE CHAUFFEUR SERVICE", "semibold", 23, 475, GOLD)
    dashboard()
end

function M.tick(closing: boolean?): boolean
    Phone.load()
    Phone.cleanup()
    if not view_open then Phone.detach(); return false end
    if closing then
        return Phone.frame(nil, paint, true)
    end
    local me = H.player_ped()
    if me == nil or not Phone.frame(me, paint) then Phone.detach(); return false end
    return true
end
function M.restore(): boolean return Phone.detach() end
function M.unload() Phone.unload() end
return M
