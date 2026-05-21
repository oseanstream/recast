------------------------------------------------------------
-- render.lua
-- Visual helpers, cell renderer, row layout, and per-session
-- render state (flash timers, ready tracking, pulse counter).
-- Owns all logic that turns raw recast numbers into display text.
------------------------------------------------------------
local res = require('resources')
local S   = require('settings')

local settings = S.settings

------------------------------------------------------------
-- RENDER STATE
------------------------------------------------------------

local flash_duration = 45    -- frames for gold flash on newly-ready ability
local fade_window    = 5     -- seconds before ready: fade-in begins

local last_seen  = {}   -- name -> remaining flash frames
local prev_ready = {}   -- name -> true  (previous frame's ready set)
local pulse_tick = 0    -- incremented each animation frame (by hud.lua)

local M = {}

------------------------------------------------------------
-- STATE ACCESSORS
------------------------------------------------------------

-- Called each animation frame by hud.lua
function M.tick()
    pulse_tick = pulse_tick + 1
end

function M.get_fade_window()
    return fade_window
end

-- Clear per-session tracking without touching saved settings
function M.reset_state()
    last_seen  = {}
    prev_ready = {}
end

------------------------------------------------------------
-- VISUAL HELPERS
------------------------------------------------------------

-- Strip color codes to get printable display length
function M.visual_len(s)
    s = s:gsub('\\cs%(%d+,%d+,%d+%)', '')
    s = s:gsub('\\cr', '')
    s = s:gsub('\xE2\x80\x82', ' ')  -- en-space fallback
    return #s
end

local function format_seconds(s)
    if s >= 3600 then
        return string.format('%dh%02dm%02ds', math.floor(s / 3600), math.floor((s % 3600) / 60), s % 60)
    elseif s >= 60 then
        return string.format('%dm%02ds', math.floor(s / 60), s % 60)
    else
        return string.format('%ds', s)
    end
end

-- Compact countdown: no padding, columns stabilised via max_cell_byte_width
function M.format_timer(s)
    return format_seconds(s)
end

-- Byte width of the widest timer string possible for a given max_recast
local function max_timer_len(max_recast)
    if max_recast >= 3600 then return 9   -- "99h59m59s"
    elseif max_recast >= 60 then return 5 -- "59m59s"
    else return #tostring(max_recast) + 1 -- e.g. "30s" = 3
    end
end

-- Returns open-bracket + fill only; caller appends timer then ']'
-- e.g.  '[' .. blocks .. spaces  (no closing bracket)
function M.progress_bar(recast, max_recast, width)
    width = width or 6
    if not max_recast or max_recast <= 0 then
        return '['
    end
    local pct    = math.max(0, math.min(1, (max_recast - recast) / max_recast))
    local filled = math.floor(pct * width)
    -- \226\150\136 = UTF-8 for U+2588 FULL BLOCK (█)
    return '[' .. string.rep('\226\150\136', filled)
end

-- Maximum byte-counted width a cell can ever reach across all render states.
-- Approaching state is widest: ' [' + 6×3-byte block chars + compact timer + ']'
function M.max_cell_byte_width(name, max_recast)
    if max_recast and max_recast > fade_window then
        return #name + 1 + 1 + 18 + max_timer_len(max_recast) + 1
        -- 1(sp) + 1([) + 18(6 blocks×3B) + timer + 1(])
    end
    return #name
end

------------------------------------------------------------
-- ROW LAYOUT
------------------------------------------------------------

-- Groups flat cell list into padded rows.
-- min_widths: optional parallel array of per-cell byte-width floors;
-- seeded before scanning live content so columns stay stable between states.
function M.layout_rows(cells, per_line, spacing, min_widths)
    local rows    = {}
    local current = {}
    for _, cell in ipairs(cells) do
        table.insert(current, cell)
        if #current == per_line then
            table.insert(rows, current)
            current = {}
        end
    end
    if #current > 0 then table.insert(rows, current) end

    local col_widths = {}
    if min_widths then
        for i, mw in ipairs(min_widths) do
            local col = ((i - 1) % per_line) + 1
            col_widths[col] = math.max(col_widths[col] or 0, mw)
        end
    end
    for _, row in ipairs(rows) do
        for col, cell in ipairs(row) do
            col_widths[col] = math.max(col_widths[col] or 0, M.visual_len(cell))
        end
    end

    local lines = {}
    for _, row in ipairs(rows) do
        local padded = {}
        for col, cell in ipairs(row) do
            local pad = col_widths[col] - M.visual_len(cell)
            table.insert(padded, cell .. string.rep(' ', pad))
        end
        table.insert(lines, table.concat(padded, spacing))
    end
    return lines
end

------------------------------------------------------------
-- CELL RENDERER
------------------------------------------------------------

-- Returns a formatted, color-coded string for one ability slot.
function M.render_cell(name, recast, max_recast, is_prio, threshold)
    local c = settings.colors
    if recast == 0 then
        -- Newly ready: gold flash for flash_duration frames, then steady color
        if last_seen[name] == nil then
            last_seen[name] = flash_duration
        end
        local r, g, b
        if last_seen[name] > 0 then
            r, g, b = 255, 215, 0
            last_seen[name] = last_seen[name] - 1
        else
            local base = is_prio and c.ready_prio or c.ready
            r, g, b = base.r, base.g, base.b
        end
        return '\\cs(' .. r .. ',' .. g .. ',' .. b .. ')' .. name .. '\\cr'

    elseif recast <= fade_window then
        -- Fade-in: brighten from dim gray (or dim prio color) to full base color
        local t = (fade_window - recast) / fade_window
        if is_prio then
            local base = c.ready_prio
            local r = math.floor(base.r * (0.2 + 0.8 * t))
            local g = math.floor(base.g * (0.2 + 0.8 * t))
            local b = math.floor(base.b * (0.2 + 0.8 * t))
            return '\\cs(' .. r .. ',' .. g .. ',' .. b .. ')' .. name .. '\\cr'
        else
            local v = math.floor(55 + 200 * t)
            return '\\cs(' .. v .. ',' .. v .. ',' .. v .. ')' .. name .. '\\cr'
        end

    elseif recast <= threshold then
        -- Approaching: [progress-bar  timer]
        local base  = is_prio and c.approach_prio or c.approach
        local bar   = M.progress_bar(recast, max_recast)
        local timer = M.format_timer(recast)
        return '\\cs(' .. base.r .. ',' .. base.g .. ',' .. base.b .. ')' ..
               name .. ' ' .. bar .. timer .. ']\\cr'

    else
        -- On cooldown: blank placeholder preserving column width
        return string.rep(' ', #name)
    end
end

------------------------------------------------------------
-- READY-ABILITY SCAN
-- Detects newly ready abilities, fires sound, prunes last_seen.
-- Returns: ready_count (number)
------------------------------------------------------------
function M.update_ready(all_abilities, recast_map, filter_set)
    local current_ready = {}
    local ready_count   = 0

    for _, id in ipairs(all_abilities) do
        local recast = tonumber(recast_map[id]) or 0
        if recast == 0 then
            local ability = res.job_abilities[id]
            local name    = ability and ability.en or ('ID:' .. tostring(id))
            if not filter_set[name:lower()] then
                current_ready[name] = true
                ready_count = ready_count + 1
                if not prev_ready[name] then
                    last_seen[name] = flash_duration
                    if settings.sound_enabled and settings.sound_file ~= '' then
                        windower.play_sound(settings.sound_file)
                    end
                end
            end
        end
    end

    -- Prune last_seen entries for abilities no longer ready
    for name in pairs(last_seen) do
        if not current_ready[name] then last_seen[name] = nil end
    end

    prev_ready = current_ready
    return ready_count
end

return M
