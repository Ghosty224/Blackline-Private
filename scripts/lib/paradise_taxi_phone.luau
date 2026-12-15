--!strict
-- Ober's screen inside the phone: a display surface of ours put on the phone in the hand, drawn every frame with
-- sprites of our own pictures (as VICEHUSTLING's TRAP app does). Needs VISE ticking every game frame (0.6.0,
-- game_tick = frame): a frame without the sprites shows the surface empty.
-- 1.0.2.1: _ALLOCATE_RENDER_TARGET i32,i32,i32,b->i32 (690 x 1206 as the phone's), _UPDATE_RENDER_TARGET_ON_ENTITY
-- h,i32,i32 (entity, 0, surface), HUD::_GET_ENTITY_RENDER_TARGET_ID h,i32->i32 (the phone's own, given back),
-- HUD::SET_TEXT_RENDER_ID i32 (0: the screen), _DRAW_SCRIPT_SPRITE_WITH_UV (picture's store key, its name hash, middle
-- x, y, w, h in parts of the surface, turn, r, g, b, a 0..255, u1, v1, u2, v2).

local U = require("paradise_taxi_util")
local Glyphs = require("paradise_taxi_glyphs")
local Theme = require("paradise_taxi_theme")

local call, log = U.call, U.log

local M = {}

M.W, M.H = 690, 1206
-- Frames drawn into the surface before it goes on the phone (an empty one showed the phone's lock screen).
local WARM = 3

export type Colour = { number }
type Pic = { key: string, hash: number, w: number, h: number }
local pics: { [string]: Pic } = {}
type Face = { px: number, ascent: number, descent: number, glyphs: { [number]: { number } } }
local FACES = (Glyphs.faces :: any) :: { [string]: Face }
local loaded = false
local load_retry_at = -1
-- All dashboard artwork shares one dictionary; the VISE picture registry has 16 slots.
local ATLAS_W, ATLAS_H = 1280, 800
local atlas_regions: { [string]: { number } } = {
    paradise_taxi_logo = { 650, 4, 512, 512 },
    paradise_taxi_card_focus = { 4, 4, 638, 210 },
    paradise_taxi_history_panel = { 4, 222, 638, 414 },
    paradise_taxi_footer_panel = { 4, 644, 638, 105 },
    paradise_taxi_metric = { 650, 524, 311, 190 },
    paradise_taxi_ui_pin = { 650, 724, 64, 64 },
    paradise_taxi_ui_car = { 722, 724, 64, 64 },
    paradise_taxi_ui_wallet = { 794, 724, 64, 64 },
    paradise_taxi_ui_star = { 866, 724, 64, 64 },
    paradise_taxi_ui_history = { 938, 724, 64, 64 },
    paradise_taxi_ui_chevron = { 1010, 724, 64, 64 },
}

local rt, rt_was, phone: string?, linked, drawn = -1, -1, nil, false, 0
-- Hold released surfaces for several script frames so the renderer can finish sampling them.
local RETIRE_FRAMES = 12
local retired: { { id: number, frames: number } } = {}
local restore_warning = false
local function retire(id: number)
    table.insert(retired, { id = id, frames = RETIRE_FRAMES })
end
function M.cleanup()
    for i = #retired, 1, -1 do
        local item = retired[i]
        item.frames -= 1
        if item.frames <= 0 then
            local ok = call("GRAPHICS::_DEALLOCATE_RENDER_TARGET", "i32->", item.id)
            if ok then table.remove(retired, i) end
        end
    end
end

local function load(path: string, name: string, w: number, h: number)
    if pics[name] ~= nil then return end
    local g = (vise :: any).gameui
    if g == nil or g.picture_load == nil then
        return
    end
    local ok, key, err = pcall(g.picture_load, path, name)
    if ok and (type(key) == "string" or (type(key) == "number" and key ~= 0)) then
        pics[name] = { key = tostring(key), hash = vise.joaat(name), w = w, h = h }
    else
        log(string.format("phone screen: picture %s not loaded: %s", name, tostring(if ok then err else key)))
    end
end

-- Load only four dashboard pictures, retrying missing entries on the game thread.
function M.load()
    if loaded or U.clock < load_retry_at then return end
    load_retry_at = U.clock + 5
    load("media/paradise_taxi_px.png", "paradise_taxi_px", 8, 8)
    load("media/paradise_taxi_round.png", "paradise_taxi_round", 256, 256)
    load("media/paradise_taxi_glyphs.png", "paradise_taxi_glyphs", Glyphs.width, Glyphs.height)
    load("media/paradise_taxi_dashboard_atlas.png", "paradise_taxi_dashboard_atlas", ATLAS_W, ATLAS_H)
    loaded = M.ready()
    if loaded then log("Blackline Private: dashboard textures ready (4 slots)") end
end

function M.ready(): boolean
    return pics.paradise_taxi_px ~= nil and pics.paradise_taxi_round ~= nil
        and pics.paradise_taxi_glyphs ~= nil and pics.paradise_taxi_dashboard_atlas ~= nil
end

local function find_phone(me: string): string?
    local okm, model = call("MOBILE::_GET_MOBILE_PHONE_MODEL_FOR_PED", "h->u32", me)
    if not okm then
        return nil
    end
    local hands = { "ENTITY::_GET_ENTITY_ATTACHED_TO_PED_RIGHT_HAND", "ENTITY::_GET_ENTITY_ATTACHED_TO_PED_LEFT_HAND" }
    for _, name in hands do
        local ok, e = call(name, "h->h", me)
        if ok and e ~= nil and vise.native.handle_valid(e) then
            local ok2, m = call("ENTITY::GET_ENTITY_MODEL", "h->u32", e)
            if ok2 and m == model then
                return e
            end
        end
    end
    return nil
end

-- Restore the binding first; only then retire the texture. The getter is useful for diagnostics,
-- but must not veto restoration: a model can report its default target rather than the override.
function M.detach(): boolean
    if rt >= 0 then
        if linked and phone ~= nil and vise.native.handle_valid(phone :: string) and rt_was >= 0 then
            local ok_current, current = call("HUD::_GET_ENTITY_RENDER_TARGET_ID", "h,i32->i32", phone, 0)
            local ok_restore = call("GRAPHICS::_UPDATE_RENDER_TARGET_ON_ENTITY", "h,i32,i32->i32", -- vise-validate: ignore
                phone, 0, rt_was)
            if not ok_restore then
                if not restore_warning then log("phone handoff: restore failed; keeping custom target alive"); restore_warning = true end
                return false
            end
            log(string.format("phone handoff: restored stock=%d custom=%d previous read=%s", rt_was, rt,
                if ok_current then tostring(current) else "unavailable"))
        end
        retire(rt)
    end
    rt, rt_was, phone, linked, drawn = -1, -1, nil, false, 0
    restore_warning = false
    return true
end

-- A surface ready to draw into for the phone in the hand; false when there is no phone in a hand.
local function attach(me: string?, existing_only: boolean?): boolean
    if existing_only then
        -- During a long-press dismissal the phone can stop being reported as
        -- attached before it leaves the frame. Draw the already-linked target
        -- directly; never allocate or bind a different phone while closing.
        return rt >= 0 and linked and phone ~= nil and vise.native.handle_valid(phone :: string)
    end
    if me == nil then return false end
    local p = find_phone(me)
    if p == nil then
        return false
    end
    if phone ~= nil and p ~= phone then
        if not M.detach() then return false end
    end
    if rt < 0 then
        -- Read the game's target before allocating anything of our own.
        local okw, was = call("HUD::_GET_ENTITY_RENDER_TARGET_ID", "h,i32->i32", p, 0)
        if not okw or type(was) ~= "number" or was < 0 then return false end
        local ok, id = call("GRAPHICS::_ALLOCATE_RENDER_TARGET", "i32,i32,i32,b->i32", M.W, M.H, 28, false)
        if not ok or type(id) ~= "number" or id < 0 then
            return false
        end
        rt, phone, linked, drawn = id, p, false, 0
        rt_was = was
        -- Do not replace the stock surface without a known restoration target.
        if rt_was < 0 or rt_was == rt then
            M.detach()
            return false
        end
    end
    return true
end

-- Draws a frame with `paint` into the phone's display; false when there is none to draw into.
function M.frame(me: string?, paint: () -> (), existing_only: boolean?): boolean
    if not M.ready() or not attach(me, existing_only) then
        return false
    end
    call("HUD::SET_TEXT_RENDER_ID", "i32->", rt)
    local ok, err = pcall(paint)
    call("HUD::SET_TEXT_RENDER_ID", "i32->", 0)
    if not ok then
        log("phone screen: " .. tostring(err))
        return false
    end
    drawn += 1
    if not linked and drawn >= WARM then
        -- The game may have finished a transition during warmup; capture its latest target.
        local ok_stock, stock = call("HUD::_GET_ENTITY_RENDER_TARGET_ID", "h,i32->i32", phone, 0)
        if ok_stock and type(stock) == "number" and stock >= 0 and stock ~= rt then
            rt_was = stock
        end
        local ok_link = call("GRAPHICS::_UPDATE_RENDER_TARGET_ON_ENTITY", "h,i32,i32->i32", phone, 0, rt) -- vise-validate: ignore
        if not ok_link then return false end
        linked = true
        log(string.format("phone handoff: bound custom=%d stock=%d", rt, rt_was))
    end
    return true
end

-- ---- drawing, in surface pixels (690 x 1206, y down) ----

local N = vise.native.call
local SPRITE = "GRAPHICS::_DRAW_SCRIPT_SPRITE_WITH_UV"
local SIG = "u64,u32,f32,f32,f32,f32,f32,i32,i32,i32,i32,f32,f32,f32,f32->"

local function sprite(p: Pic, x: number, y: number, w: number, h: number, c: Colour, a: number, u1: number,
    v1: number, u2: number, v2: number)
    N(SPRITE, SIG, p.key, p.hash, (x + w / 2) / M.W, (y + h / 2) / M.H, w / M.W, h / M.H, 0,
        math.floor(math.clamp(c[1] * Theme.brightness, 0, 255) + 0.5),
        math.floor(math.clamp(c[2] * Theme.brightness, 0, 255) + 0.5),
        math.floor(math.clamp(c[3] * Theme.brightness, 0, 255) + 0.5),
        math.floor(a * 255 + 0.5), u1, v1, u2, v2)
end

function M.rect(x: number, y: number, w: number, h: number, c: Colour, a: number?)
    sprite(pics.paradise_taxi_px, x, y, w, h, c, a or 1, 0.25, 0.25, 0.75, 0.75)
end

function M.circle(cx: number, cy: number, r: number, c: Colour, a: number?)
    sprite(pics.paradise_taxi_round, cx - r, cy - r, 2 * r, 2 * r, c, a or 1, 0, 0, 1, 1)
end

-- A box with round corners of radius r: the middle as three boxes, the corners as quarters of the disc.
function M.round_rect(x: number, y: number, w: number, h: number, r: number, c: Colour, a: number?)
    local al = a or 1
    r = math.min(r, w / 2, h / 2)
    if r < 1 then
        M.rect(x, y, w, h, c, al)
        return
    end
    M.rect(x + r, y, w - 2 * r, h, c, al)
    M.rect(x, y + r, r, h - 2 * r, c, al)
    M.rect(x + w - r, y + r, r, h - 2 * r, c, al)
    local d = pics.paradise_taxi_round
    sprite(d, x, y, r, r, c, al, 0, 0, 0.5, 0.5)
    sprite(d, x + w - r, y, r, r, c, al, 0.5, 0, 1, 0.5)
    sprite(d, x, y + h - r, r, r, c, al, 0, 0.5, 0.5, 1)
    sprite(d, x + w - r, y + h - r, r, r, c, al, 0.5, 0.5, 1, 1)
end

function M.image(name: string, x: number, y: number, w: number, h: number, a: number?)
    local region = atlas_regions[name]
    local p = pics.paradise_taxi_dashboard_atlas
    if region ~= nil and p ~= nil then
        sprite(p, x, y, w, h, { 255, 255, 255 }, a or 1,
            region[1] / ATLAS_W, region[2] / ATLAS_H,
            (region[1] + region[3]) / ATLAS_W, (region[2] + region[4]) / ATLAS_H)
    end
end

-- The character codes of a UTF-8 text (one and two byte forms; others are left out). VISE's Luau has no utf8.
local function codes(s: string): { number }
    local out = {}
    local i, n = 1, #s
    while i <= n do
        local b = string.byte(s, i)
        if b < 0x80 then
            table.insert(out, b)
            i += 1
        elseif b >= 0xC2 and b <= 0xDF and i < n then
            table.insert(out, (b - 0xC0) * 64 + (string.byte(s, i + 1) - 0x80))
            i += 2
        else
            i += if b >= 0xF0 then 4 elseif b >= 0xE0 then 3 else 1
        end
    end
    return out
end

-- The width of a text in a face ("regular", "semibold", "bold", "black") at `size` pixels.
function M.width(s: string, face: string, size: number): number
    local f = FACES[face]
    local scale = size / f.px
    local w = 0
    for _, code in codes(s) do
        local g = f.glyphs[code]
        if g ~= nil then
            w += g[7] * scale
        end
    end
    return w
end

-- Text with its top-left at x, y (`align` "right" or "center": x is that edge or the middle); its width.
function M.text(x: number, y: number, s: string, face: string, size: number, c: Colour, a: number?,
    align: string?): number
    local f = FACES[face]
    local p = pics.paradise_taxi_glyphs
    local scale = size / f.px
    local w = M.width(s, face, size)
    local pen = if align == "right" then x - w elseif align == "center" then x - w / 2 else x
    local aw, ah = Glyphs.width, Glyphs.height
    for _, code in codes(s) do
        local g = f.glyphs[code]
        if g ~= nil then
            if g[3] > 0 then
                sprite(p, pen + g[5] * scale, y + g[6] * scale, g[3] * scale, g[4] * scale, c, a or 1, g[1] / aw,
                    g[2] / ah, (g[1] + g[3]) / aw, (g[2] + g[4]) / ah)
            end
            pen += g[7] * scale
        end
    end
    return w
end

function M.unload()
    M.detach()
    -- Runtime unload cannot schedule additional frames. Do not free a target if restore failed.
    -- Retired targets are already unbound; the engine owns their underlying lifetime.
    for _, item in retired do
        call("GRAPHICS::_DEALLOCATE_RENDER_TARGET", "i32->", item.id)
    end
    table.clear(retired)
end
return M
