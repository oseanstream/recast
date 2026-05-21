------------------------------------------------------------
-- hud.lua
-- Creates the texts HUD object and owns the animation loop
-- (fade-in, slide-up, position watcher).
-- Registers its own prerender event; recast.lua registers a
-- separate prerender for polling — Windower supports multiple
-- handlers for the same event.
------------------------------------------------------------
local texts  = require('texts')
local config = require('config')
local S      = require('settings')
local render = require('render')

local settings = S.settings

------------------------------------------------------------
-- HUD OBJECT
------------------------------------------------------------

local hud = texts.new({
    pos = { x = settings.pos.x, y = settings.pos.y },
    text = {
        font   = 'Consolas',
        size   = settings.font_size,
        alpha  = 0,
        red    = 255, green = 255, blue = 255,
        stroke = { width = 2, alpha = 180 },
    },
    bg = {
        visible = settings.bg_alpha > 0,
        alpha   = settings.bg_alpha,
        red     = 0, green = 0, blue = 0,
    },
    flags = {
        draggable = true,
        bold      = false,
    },
})

hud:pos(settings.pos.x, settings.pos.y)

if settings.visible then
    hud:show()
else
    hud:hide()
end

------------------------------------------------------------
-- POSITION WATCHER
------------------------------------------------------------

local last_x, last_y = hud:pos()

local function watch_position()
    local x, y = hud:pos()
    if x ~= last_x or y ~= last_y then
        last_x, last_y = x, y
        settings.pos.x = x
        settings.pos.y = y
        config.save(settings)
    end
end

------------------------------------------------------------
-- ANIMATION STATE
------------------------------------------------------------

local current_alpha    = 0
local target_alpha     = 255
local fade_speed       = 15

local current_y   = settings.pos.y + 130
local target_y    = settings.pos.y
local slide_speed = 6
local slide_lock  = true

local combat_suppressed = false  -- true when hide-out-of-combat is active

local function update_fade_and_slide()
    -- When combat-suppressed, keep the primitive hidden every frame regardless
    -- of any other state (alpha animation, text updates, etc.).
    if combat_suppressed then
        hud:hide()
        return
    end

    -- Fade alpha
    if current_alpha < target_alpha then
        current_alpha = math.min(current_alpha + fade_speed, target_alpha)
        hud:alpha(current_alpha)
    elseif current_alpha > target_alpha then
        current_alpha = math.max(current_alpha - fade_speed, target_alpha)
        hud:alpha(current_alpha)
    end

    -- Slide-up on show
    if slide_lock then
        if current_y > target_y then
            current_y = math.max(current_y - slide_speed, target_y)
            hud:pos_y(current_y)
            return  -- position watcher must not run during slide
        else
            settings.pos.y = target_y
            slide_lock = false
        end
    end

    watch_position()
    render.tick()  -- advance pulse/flash counter used by render_cell
end

windower.register_event('prerender', update_fade_and_slide)

------------------------------------------------------------
-- PUBLIC INTERFACE  (used by ui.lua)
------------------------------------------------------------

local M = {}

M.hud = hud

-- Call when showing the HUD to start the slide-in + fade-in animation
function M.trigger_show()
    target_y      = settings.pos.y
    current_y     = settings.pos.y + 130
    slide_lock    = true
    current_alpha = 0
    target_alpha  = 255
end

-- Call after manually repositioning so the watcher and slide stay in sync
function M.sync_pos(x, y)
    target_y   = y
    current_y  = y
    slide_lock = false
    last_x     = x
    last_y     = y
end

-- Suppress or restore the HUD for combat-hide feature.
-- When suppressed=true the animation loop hides the primitive every frame.
-- When suppressed=false the animation loop resumes normally and re-shows.
function M.set_suppressed(suppressed)
    combat_suppressed = suppressed
    if suppressed then
        hud:hide()
    else
        -- Restart fade-in so the HUD appears smoothly when combat begins
        current_alpha = 0
        target_alpha  = 255
        hud:show()
    end
end

return M
