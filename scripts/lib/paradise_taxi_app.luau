--!strict
-- Blackline Private: separate tile using the official VISE Settings-clone API. No stock RydeMe interception.

local U = require("paradise_taxi_util")
local Text = require("paradise_taxi_text")
local Stats = require("paradise_taxi_stats")
local Screen = require("paradise_taxi_screen")

local call, log = U.call, U.log

local M = {}

export type Hooks = {
    ready: () -> boolean,
    locked: () -> boolean,
    refusal: () -> string?,
    toggle: () -> (),
    closed: () -> (),
}

local hooks: Hooks = {
    ready = function(): boolean
        return false
    end,
    locked = function(): boolean
        return true
    end,
    refusal = function(): string?
        return nil
    end,
    toggle = function() end,
    closed = function() end,
}

function M.init(h: Hooks)
    hooks = h
end

-- The phone app. VISE puts one tile of ours in the phone's home grid (phone.app_add). The grid shows no names; the
-- focused app's name is in the pill under it. The phone reports on UI channel 0xC44A10D7: type
-- 0x984750E7 = the highlight moved (+4 slot, +8 tile id; 0 for rows inside an app), type 0xB841988C = an action
-- (+8): 0xE15DE0A1 an app opened, 0x728E4B44 ("exit") going back, 0xDE4D21CB the phone closed.
local APP_NAME = "Blackline Private"
local APP_ICON = "media/paradise_taxi_icon.png"
local PHONE_CHANNEL = 0xC44A10D7
local MSG_FOCUS, MSG_ACTION, ACTION_OPEN, ACTION_CLOSE = 0x984750E7, 0xB841988C, 0xE15DE0A1, 0xDE4D21CB
local ACTION_BACK = 0x728E4B44
-- Rows of our screen (the borrowed Settings screen): the first one switches ready/inactive.
local ROW_STATUS = 3 -- the plug-in row (rows 0, 1, the section title 2, then 3)
-- Our tile is a clone of the Settings app: it carries Settings' id, so the phone opens the Settings screen from it
-- (the screen to borrow). VISE writes our name into the pill while our tile has the focus. Both tiles report the
-- same id, so ours is told apart at the launch: VISE counts a launch from our tile (phone.app_poll) when the launch
-- message is peeked, by us as by the phone script, so the count is taken right after our own peek.
local CLONE_OF = 0xA4FEB6F7
-- The Settings screen's words (label hashes), ours while our screen is open: the head (the
-- protagonist's name) and its second line, rows 0 and 1, the plug-in section's title and its first row (2).
local LBL_HEAD, LBL_SUB = 0x3E223E66, 0x8C61189D
-- the head shows the protagonist's name and picture (the field before the name label); this is the other one's name
local LBL_HEAD_2 = 0x49B643BB
local AVATARS = { "0xAFDFB932A8245058", "0x3A05722D58C81772" } -- vise-validate: ignore
local LBL_ROW0, LBL_ROW1, LBL_SECTION, LBL_ROW2 = 0xBF03BCA5, 0x26806143, 0x4E692A09, 0x22D8A919
-- The head's second line and the plug-in row are data-bound, so they can change while the screen is open: VISE puts
-- a second label (words set first) into their field and notifies (phone.label_watch / label_show). The second
-- labels are lent from texts only the Settings app's plug-in page uses.
local LBL_SUB_ALT, LBL_ROW2_ALT = 0xE9C3A573, 0x32045BA0
local SCREEN_LABELS = { LBL_HEAD, LBL_HEAD_2, LBL_SUB, LBL_ROW0, LBL_ROW1, LBL_SECTION, LBL_ROW2, LBL_SUB_ALT,
    LBL_ROW2_ALT }
-- The label each live field shows now (the watched one or its second).
local live_shown: { [number]: number } = {}
local app_retry_at = -1
local app_id: number? = nil
local app_icon: any = 0
local in_ours = false
local our_row = 0
local screen_ours = false
local was_phone = false
local opened_at = 0
local last_press = -1
local back_was = false
-- The cloned Settings shell has a light closing transition. Keep our glass
-- painted until the native home is ready, rather than exposing that shell.
local exit_deadline: number? = nil
-- Separate transition time from the paused gameplay clock. Held Back can
-- outlast the native close event, so never time out while the key is down.
local transition_clock = 0
local exit_started = 0
local release_not_before = 0
local long_back = false
local EXIT_FALLBACK, HOME_SETTLE, CLOSE_SETTLE = 0.50, 0.16, 0.40
local HOLD_THRESHOLD, HOLD_RELEASE_SETTLE = 0.25, 0.85
local TAP_RELEASE_SETTLE = 0.18
local lock_cached, lock_at = true, 0
local function locked_now(): boolean
    if U.clock >= lock_at then
        lock_cached = hooks.locked()
        lock_at = U.clock + 0.25
    end
    return lock_cached
end

local function gameui_phone(): any
    local gameui = (vise :: any).gameui
    return if gameui ~= nil then gameui.phone else nil
end

-- While the phone is closed VISE keeps the tile queued and still gives its id; it lands at the next fill.
local function add_app()
    local phone = gameui_phone()
    if phone == nil or phone.app_add == nil then
        log("phone app: no vise.gameui.phone.app_add")
        return
    end
    local ok, id, err = pcall(phone.app_add, APP_NAME, Text.TITLE, app_icon, CLONE_OF)
    if ok and type(id) == "number" and id ~= 0 then
        app_id = id
    end
    log(string.format("phone app %s: %s %s", APP_NAME, tostring(if ok then id else "error"),
        tostring(if ok then err else id)))
end

-- Reserve the home icon before loading dashboard graphics. Retry transient failures.
local function setup_app()
    if app_id ~= nil or U.clock < app_retry_at then return end
    if app_icon == 0 then
        local gameui = (vise :: any).gameui
        if gameui == nil or gameui.picture_load == nil then
            app_retry_at = U.clock + 5
            return
        end
        local ok, key, err = pcall(gameui.picture_load, APP_ICON, "paradise_taxi_icon")
        if ok and (type(key) == "string" or (type(key) == "number" and key ~= 0)) then
            app_icon = key
        end
        log(string.format("phone app icon: %s %s", tostring(if ok then key else "error"),
            tostring(if ok then err else key)))
        if app_icon == 0 then
            app_retry_at = U.clock + 5
            log("Blackline Private: icon unavailable; retrying registration")
            return
        end
    end
    if not Screen.available() then return end
    add_app()
    if app_id == nil then app_retry_at = U.clock + 5 end
end

-- Launches VISE counted from our tile.
local function launches(): number
    local phone = gameui_phone()
    if app_id == nil or phone == nil or phone.app_poll == nil then
        return 0
    end
    local n = 0
    for _ = 1, 8 do
        local ok, got = pcall(phone.app_poll, app_id)
        if not (ok and got == app_id) then
            break
        end
        n += 1
    end
    return n
end

-- Short words most languages share, so little needs translating.
local function status_words(): string
    return Text.get(if hooks.ready() then Text.AVAILABLE else Text.SIGNED_OUT)
end

local function button_words(): string
    return if hooks.ready() then "End shift" elseif hooks.locked() then "Driver unavailable" else "Start shift"
end

-- The two rows hold a block each, a title in capitals and one figure a line ("~n~"; a row grows with its text; two
-- figures on a line wrapped mid-figure): the game day's rides, and the save's totals and records. Words from the
-- game's own texts. The row is plain text: "~b~" showed as "<b>".
local function block(title: string, lines: { string }): string
    return Text.capitals(title) .. "~n~" .. table.concat(lines, "~n~")
end

local function line(label: Text.Label, value: string): string
    return string.format("%s: %s", Text.get(label), value)
end

local function today_words(): string
    local rides, money = Stats.today()
    return block(Text.get(Text.TODAY), {
        line(Text.JOBS_DONE, tostring(rides)),
        line(Text.EARNINGS, Text.money(money)),
    })
end

local function overview_words(): string
    local s = Stats.now
    local lines = {
        line(Text.JOBS_DONE, tostring(s.rides)),
        line(Text.EARNINGS, Text.money(s.money)),
        line(Text.DISTANCE_TRAVELED, Text.distance(s.meters)),
        "Driver rating: " .. Stats.rating(),
        string.format("Last ride: %s | %s", Text.money(s.last_fare),
            if s.last_rating > 0 then string.format("%d/5", s.last_rating) else "-"),
    }
    local top = Stats.top_area()
    local area = if top ~= 0 then Text.words_of(top) else nil
    if area ~= nil then
        table.insert(lines, line(Text.MOST_VISITED, area))
    end
    return block(Text.get(Text.OVERVIEW), lines)
end

local function set_words(label: number, words: string)
    call("VISE::_SET_TEXT_LABEL", "u32,str->b", label, words)
end

-- The live fields back to the game's labels (the Settings screen shares the data object).
local function live_restore()
    local phone = gameui_phone()
    for _, label in { LBL_SUB, LBL_ROW2 } do
        if live_shown[label] ~= nil and live_shown[label] ~= label and phone ~= nil and phone.label_show ~= nil then
            pcall(phone.label_show, label, label)
        end
        live_shown[label] = label
    end
end

-- Our icon in place of the protagonist's picture while our screen is up (an account, not a person).
local function avatars_ours(on: boolean)
    local gameui = (vise :: any).gameui
    if gameui == nil or gameui.picture_bind == nil or app_icon == nil or app_icon == 0 then
        return
    end
    for _, key in AVATARS do
        local ok, done, err = pcall(gameui.picture_bind, key, if on then app_icon else nil)
        if not (ok and done) and on then
            log(string.format("avatar %s not replaced: %s", key, tostring(if ok then err else done)))
        end
    end
end

-- Our words onto the Settings screen's labels before it is built, or the game's words back.
local function set_screen_ours(on: boolean)
    if on then
        local phone = gameui_phone()
        if phone ~= nil and phone.label_watch ~= nil then
            pcall(phone.label_watch, LBL_SUB, true)
            pcall(phone.label_watch, LBL_ROW2, true)
        end
        -- The Start row is the first plug-in row, which a save without plug-ins hides: VISE shows it for us.
        if phone ~= nil and phone.label_rows ~= nil then
            local ok, done, err = pcall(phone.label_rows, LBL_ROW2, true)
            if not ok or not done then
                log("plug-in row not forced: " .. tostring(if ok then err else done))
            end
        end
        live_shown[LBL_SUB] = LBL_SUB
        live_shown[LBL_ROW2] = LBL_ROW2
        set_words(LBL_HEAD, Text.TITLE)
        set_words(LBL_HEAD_2, Text.TITLE)
        set_words(LBL_SUB, status_words())
        set_words(LBL_ROW0, today_words())
        set_words(LBL_ROW1, overview_words())
        set_words(LBL_SECTION, Text.get(Text.STATUS))
        set_words(LBL_ROW2, button_words())
        avatars_ours(true)
        Screen.mode("driver", 1, hooks.locked())
        Screen.show(true, hooks.ready())
    elseif screen_ours then
        Screen.show(false, hooks.ready())
        Screen.restore()
        live_restore()
        local phone = gameui_phone()
        if phone ~= nil and phone.label_rows ~= nil then
            pcall(phone.label_rows, LBL_ROW2, false)
        end
        if phone ~= nil and phone.label_watch ~= nil then
            pcall(phone.label_watch, LBL_SUB, false)
            pcall(phone.label_watch, LBL_ROW2, false)
        end
        for _, label in SCREEN_LABELS do
            call("VISE::_CLEAR_TEXT_LABEL", "u32->b", label)
        end
        avatars_ours(false)
    end
    screen_ours = on
end

-- A live field to new words: the label it does not show now gets them, then VISE puts that label into the field.
local function live_set(label: number, alt: number, words: string): boolean
    local phone = gameui_phone()
    if phone == nil or phone.label_show == nil then
        return false
    end
    local next_label = if live_shown[label] == alt then label else alt
    set_words(next_label, words)
    local ok, done, err = pcall(phone.label_show, label, next_label)
    if ok and done == true then
        live_shown[label] = next_label
        return true
    end
    log(string.format("live words %08X: %s %s", label, tostring(if ok then done else "error"),
        tostring(if ok then err else done)))
    return false
end

-- No synthetic Back events or RydeMe hooks. The Settings clone supplies native Back navigation.
local function leave()
    exit_deadline = nil
    exit_started = 0
    release_not_before = 0
    long_back = false
    in_ours = false
    set_screen_ours(false)
end

-- Begin once. Home/close confirmation may shorten the deadline, never extend it.
-- Back is still processed by the original phone script, not replayed by us.
local function begin_exit(reason: string, settle: number)
    if not in_ours then return end
    local deadline = transition_clock + settle
    if exit_deadline == nil then
        exit_deadline = deadline
        exit_started = transition_clock
        release_not_before = 0
        long_back = false
        log("Blackline Private: exit transition " .. reason)
    else
        exit_deadline = math.min(exit_deadline :: number, deadline)
    end
end

local function phone_closed()
    if was_phone then
        begin_exit("phone closed", CLOSE_SETTLE)
        if exit_deadline ~= nil then
            release_not_before = math.max(release_not_before, transition_clock + CLOSE_SETTLE)
        end
        was_phone = false
        hooks.closed()
    end
end

local function opened()
    -- A genuine new launch can arrive during the previous closing transition.
    if exit_deadline ~= nil then leave() end
    if in_ours then return end
    in_ours = true
    our_row = 0
    opened_at = U.clock
    last_press = -1
    set_screen_ours(true)
    log("Blackline Private opened via official VISE clone")
end

local function phone_tick()
    local phone = gameui_phone()
    if phone == nil or phone.is_open == nil then return end
    local op, visible = pcall(phone.is_open)
    if not op then return end
    if not visible then
        if was_phone then phone_closed() end
        launches() -- discard only while the phone is actually closed
        return
    end
    was_phone = true
    -- The game may peek before our tick. Do not discard counted launches.
    local pending_launch = launches() > 0
    local okp, pending = pcall(vise.native.call, "UIEVENTS::EVENTS_UI_IS_PENDING", "u32->b", PHONE_CHANNEL)
    if not okp or not pending then
        if pending_launch then opened() end
        return
    end
    local msg = buffer.create(128)
    local ok, got = pcall(vise.native.call, "UIEVENTS::EVENTS_UI_PEEK_MESSAGE", "u32,buf->b", PHONE_CHANNEL, msg)
    if not ok or not got then
        if pending_launch then opened() end
        return
    end
    pending_launch = (launches() > 0) or pending_launch
    local kind, arg = buffer.readu32(msg, 0), buffer.readu32(msg, 8)
    if kind == MSG_ACTION and arg == ACTION_CLOSE then
        phone_closed()
        return
    end
    if kind == MSG_ACTION and arg == ACTION_BACK then
        begin_exit("native Back", EXIT_FALLBACK)
        return -- let the game's own Back event through
    end
    if pending_launch then
        opened()
        return -- let the stock Settings shell launch, never relaunch it ourselves
    end
    if not in_ours then return end
    if kind == MSG_FOCUS then
        -- Settings rows report zero; a home tile's nonzero id means we left.
        if arg ~= 0 then
            begin_exit("home focus", HOME_SETTLE)
        elseif exit_deadline == nil then
            our_row = buffer.readu32(msg, 4)
        end
    elseif exit_deadline ~= nil then
        return -- never consume native events during the handoff
    elseif kind == MSG_ACTION and arg ~= ACTION_OPEN then
        -- Consume actions only inside our clone; do not let Settings plug-in actions run.
        call("UIEVENTS::EVENTS_UI_POP_MESSAGE", "u32->", PHONE_CHANNEL)
        if U.clock - opened_at < 0.85 or U.clock - last_press < 0.22 then return end
        if Screen.available() or our_row == ROW_STATUS then
            last_press = U.clock
            if not hooks.locked() then hooks.toggle()
            else log("shift unavailable: " .. tostring(hooks.refusal())) end
            Screen.show(true, hooks.ready())
            live_set(LBL_SUB, LBL_SUB_ALT, status_words())
            live_set(LBL_ROW2, LBL_ROW2_ALT, button_words())
        end
    end
end

function M.tick(dt: number?)
    transition_clock += math.clamp(dt or 1 / 30, 0, 0.10)
    setup_app() -- reserve the icon first; Screen.tick below loads the atlas
    phone_tick()
    -- Also observe the physical Back edge: the game's own script may have
    -- consumed its UI event before this tick. Never inject or replay Back.
    local ok1, kb = pcall(vise.input.is_key_down, 0x08)
    local ok2, esc = pcall(vise.input.is_key_down, 0x1B)
    local ok3, pad_b = pcall(vise.input.pad_is_down, "B")
    local back = (ok1 and kb == true) or (ok2 and esc == true) or (ok3 and pad_b == true)
    if in_ours and back and not back_was and U.clock - opened_at > 0.2 then
        begin_exit("physical Back", EXIT_FALLBACK)
    end
    if exit_deadline ~= nil then
        if back then
            if not long_back and transition_clock - exit_started >= HOLD_THRESHOLD then
                long_back = true
                log("Blackline Private: held Back; retaining display through close")
            end
            -- Native home/close notifications can arrive before the physical
            -- close animation. Keep the old surface alive until release.
        elseif back_was then
            local settle = if long_back then HOLD_RELEASE_SETTLE else TAP_RELEASE_SETTLE
            release_not_before = math.max(release_not_before, transition_clock + settle)
            if long_back then log("Blackline Private: Back released; waiting for phone animation") end
        elseif transition_clock >= math.max(exit_deadline :: number, release_not_before) then
            leave()
            log("Blackline Private: exit transition restored stock display")
        end
    end
    back_was = back
    if in_ours and exit_deadline == nil then
        Screen.mode("driver", 1, locked_now())
        Screen.show(true, hooks.ready())
    end
    Screen.tick(exit_deadline ~= nil)
end

function M.unload()
    pcall(leave)
    pcall(Screen.unload)
    local phone = gameui_phone()
    if app_id ~= nil and phone ~= nil and phone.app_remove ~= nil then pcall(phone.app_remove, app_id) end
end

return M
