------------------------------------------------------------
-- ui.lua
-- Public command API and HUD update (rendering orchestration).
-- This file is intentionally thin: settings live in settings.lua,
-- rendering helpers in render.lua, and the HUD/animation in hud.lua.
------------------------------------------------------------
local config = require('config')
local res    = require('resources')
local S      = require('settings')
local H      = require('hud')
local render = require('render')

local settings = S.settings
local defaults = S.defaults
local hud      = H.hud

local spacing = '  '  -- gap between columns in auto mode

local combat_active = false  -- tracks current engaged state

local ui = {}

local auto_filter_job_types = {
    SCH = { Scholar = true },
    DNC = {
        Step = true,
        Flourish1 = true,
        Flourish2 = true,
        Flourish3 = true,
        Samba = true,
        Waltz = true,
        Jig = true,
    },
    COR = { CorsairRoll = true },
}

local split_hint_job_names = {
    DNC = {
        ['saber dance'] = true,
        ['fan dance'] = true,
        ['no foot rise'] = true,
        ['presto'] = true,
        ['contradance'] = true,
    },
    COR = {
        ['phantom roll'] = true,
        ['double-up'] = true,
        ['random deal'] = true,
        ['snake eye'] = true,
        ['fold'] = true,
        ['crooked cards'] = true,
        ['loaded deck'] = true,
    },
}

local category_container_names = {
    sambas = true,
    waltzes = true,
    jigs = true,
    steps = true,
    ['flourishes i'] = true,
    ['flourishes ii'] = true,
}

local header_name_aliases = {
    ["Mighty Strikes"] = "MS",
    ["Hundred Fists"] = "HF",
    ["Benediction"] = "Bene",
    ["Manafont"] = "MF",
    ["Chainspell"] = "CS",
    ["Perfect Dodge"] = "PD",
    ["Invincible"] = "Inv",
    ["Blood Weapon"] = "BW",
    ["Familiar"] = "Fam",
    ["Soul Voice"] = "SV",
    ["Eagle Eye Shot"] = "EES",
    ["Meikyo Shisui"] = "MSui",
    ["Mijin Gakure"] = "MG",
    ["Spirit Surge"] = "SS",
    ["Astral Flow"] = "AF",
    ["Azure Lore"] = "AL",
    ["Wild Card"] = "WC",
    ["Overdrive"] = "OD",
    ["Trance"] = "Trance",
    ["Tabula Rasa"] = "TR",
    ["Brazen Rush"] = "BR",
    ["Inner Strength"] = "IS",
    ["Asylum"] = "Asy",
    ["Subtle Sorcery"] = "SSor",
    ["Stymie"] = "Sty",
    ["Larceny"] = "Lar",
    ["Intervene"] = "Int",
    ["Soul Enslavement"] = "SE",
    ["Unleash"] = "Unl",
    ["Clarion Call"] = "CC",
    ["Overkill"] = "OK",
    ["Yaegasumi"] = "Yae",
    ["Mikage"] = "Mik",
    ["Fly High"] = "FH",
    ["Astral Conduit"] = "AC",
    ["Unbridled Wisdom"] = "UW",
    ["Cutting Cards"] = "Cut",
    ["Heady Artifice"] = "HA",
    ["Grand Pas"] = "GP",
    ["Caper Emissarius"] = "CE",
    ["Bolster"] = "Bol",
    ["Elemental Sforzo"] = "ES",
}

local function header_ability_label(name)
    return header_name_aliases[name] or name
end

local function compute_col_widths(cells, per_line, min_widths)
    local col_widths = {}
    if min_widths then
        for i, mw in ipairs(min_widths) do
            local col = ((i - 1) % per_line) + 1
            col_widths[col] = math.max(col_widths[col] or 0, mw)
        end
    end
    for i, cell in ipairs(cells) do
        local col = ((i - 1) % per_line) + 1
        col_widths[col] = math.max(col_widths[col] or 0, render.visual_len(cell))
    end
    return col_widths
end

local function merge_col_widths(base, extra)
    if not extra then return base end
    base = base or {}
    for i, w in ipairs(extra) do
        base[i] = math.max(base[i] or 0, w)
    end
    return base
end

local function center_cell_text(text, width)
    local text_w = render.visual_len(text)
    if text_w >= width then return text end
    local left  = math.floor((width - text_w) / 2)
    local right = width - text_w - left
    return string.rep(' ', left) .. text .. string.rep(' ', right)
end

local function build_special_header_line(header_text, col_widths, spacing_text, twohour_text, onehour_text)
    if not col_widths or #col_widths < 5 then return nil end

    local column_starts = {}
    local cursor = 1
    for col, width in ipairs(col_widths) do
        column_starts[col] = cursor
        cursor = cursor + width
        if col < #col_widths then
            cursor = cursor + #spacing_text
        end
    end

    local segments = {
        { start_pos = 1, text = header_text },
    }

    if twohour_text and twohour_text ~= '' then
        local width = col_widths[3]
        local start_pos = column_starts[3] + math.floor((width - render.visual_len(twohour_text)) / 2)
        table.insert(segments, { start_pos = math.max(column_starts[3], start_pos), text = twohour_text })
    end

    if onehour_text and onehour_text ~= '' then
        local width = col_widths[5]
        local start_pos = column_starts[5] + math.floor((width - render.visual_len(onehour_text)) / 2)
        table.insert(segments, { start_pos = math.max(column_starts[5], start_pos), text = onehour_text })
    end

    table.sort(segments, function(a, b) return a.start_pos < b.start_pos end)

    local line = ''
    local visual_cursor = 1
    for _, segment in ipairs(segments) do
        if segment.start_pos < visual_cursor then
            return nil
        end
        line = line .. string.rep(' ', segment.start_pos - visual_cursor) .. segment.text
        visual_cursor = segment.start_pos + render.visual_len(segment.text)
    end

    return line
end

local function format_special_header_ability(ability)
    if not ability then return nil end

    local label = header_ability_label(ability.name)
    if ability.recast == 0 then
        return '\\cs(255,215,0)[' .. label .. ':RDY]\\cr'
    end
    return '\\cs(160,160,160)[' .. label .. ':' .. render.format_timer(ability.recast) .. ']\\cr'
end

------------------------------------------------------------
-- DISPLAY SETTINGS
------------------------------------------------------------

function ui.approach_threshold()
    return settings.approach_seconds
end

function ui.set_columns(n)
    settings.per_line = n
    config.save(settings)
end

function ui.set_threshold(s)
    settings.approach_seconds = s
    config.save(settings)
end

function ui.set_font_size(n)
    settings.font_size = n
    config.save(settings)
    hud:size(n)
end

function ui.set_bg_alpha(a)
    settings.bg_alpha = a
    config.save(settings)
    if a > 0 then
        hud:bg_alpha(a)
        hud:bg_visible(true)
    else
        hud:bg_visible(false)
    end
end

function ui.set_color(slot, r, g, b)
    if not settings.colors[slot] then return false end
    settings.colors[slot] = { r = r, g = g, b = b }
    config.save(settings)
    return true
end

function ui.set_pos(x, y)
    settings.pos.x = x
    settings.pos.y = y
    H.sync_pos(x, y)
    config.save(settings)
    hud:pos(x, y)
end

function ui.set_auto_filter_categories(enabled)
    settings.auto_filter_categories = enabled and true or false
    config.save(settings)
end

function ui.get_auto_filter_categories()
    return settings.auto_filter_categories and true or false
end

------------------------------------------------------------
-- FILTER LIST
------------------------------------------------------------

function ui.filter_add(name)
    local key = name:lower()
    for _, v in pairs(settings.filter) do
        if type(v) == 'string' and v:lower() == key then return false end
    end
    table.insert(settings.filter, name)
    config.save(settings)
    return true
end

function ui.filter_remove(name)
    local key = name:lower()
    for i, v in ipairs(settings.filter) do
        if type(v) == 'string' and v:lower() == key then
            table.remove(settings.filter, i)
            config.save(settings)
            return true
        end
    end
    return false
end

function ui.filter_list()
    return settings.filter
end

------------------------------------------------------------
-- PRIORITY LIST
------------------------------------------------------------

function ui.priority_add(name)
    local key = name:lower()
    for _, v in ipairs(settings.priority) do
        if v:lower() == key then return false end
    end
    table.insert(settings.priority, name)
    config.save(settings)
    return true
end

function ui.priority_remove(name)
    local key = name:lower()
    for i, v in ipairs(settings.priority) do
        if v:lower() == key then
            table.remove(settings.priority, i)
            config.save(settings)
            return true
        end
    end
    return false
end

function ui.priority_list()
    return settings.priority
end

------------------------------------------------------------
-- BUFF CONDITIONS
------------------------------------------------------------

function ui.buffcond_add(ability, buff)
    if type(settings.buff_conditions) ~= 'table' then
        settings.buff_conditions = {}
    end
    local akey = ability:lower()
    settings.buff_conditions[akey] = buff
    config.save(settings)
end

function ui.buffcond_remove(ability)
    if type(settings.buff_conditions) ~= 'table' then
        settings.buff_conditions = {}
    end
    local akey = ability:lower()
    if settings.buff_conditions[akey] == nil then return false end
    settings.buff_conditions[akey] = nil
    config.save(settings)
    return true
end

function ui.buffcond_list()
    if type(settings.buff_conditions) ~= 'table' then
        settings.buff_conditions = {}
    end
    local out = {}
    for a, b in pairs(settings.buff_conditions) do
        table.insert(out, a .. ' -> ' .. b)
    end
    table.sort(out)
    return out
end

------------------------------------------------------------
-- SOUND
------------------------------------------------------------

function ui.set_sound(enabled, file)
    settings.sound_enabled = enabled
    if file then settings.sound_file = file end
    config.save(settings)
end

------------------------------------------------------------
-- MODE
------------------------------------------------------------

function ui.set_mode(m)
    if m ~= 'auto' and m ~= 'manual' then return false end
    settings.mode = m
    config.save(settings)
    return true
end

------------------------------------------------------------
-- MANUAL COLUMNS
------------------------------------------------------------

local function ensure_column(n)
    for i = #settings.manual_columns + 1, n do
        settings.manual_columns[i] = { label = 'Col ' .. i, abilities = {} }
    end
end

function ui.column_add(col_n, name)
    ensure_column(col_n)
    local col = settings.manual_columns[col_n]
    local key = name:lower()
    for _, v in ipairs(col.abilities) do
        if v:lower() == key then return false end
    end
    table.insert(col.abilities, name)
    config.save(settings)
    return true
end

function ui.column_remove(col_n, name)
    if not settings.manual_columns[col_n] then return false end
    local col = settings.manual_columns[col_n]
    local key = name:lower()
    for i, v in ipairs(col.abilities) do
        if v:lower() == key then
            table.remove(col.abilities, i)
            config.save(settings)
            return true
        end
    end
    return false
end

function ui.column_clear(col_n)
    if not settings.manual_columns[col_n] then return false end
    settings.manual_columns[col_n].abilities = {}
    config.save(settings)
    return true
end

function ui.column_list(col_n)
    if col_n then
        if not settings.manual_columns[col_n] then return nil end
        return settings.manual_columns[col_n].abilities
    end
    return settings.manual_columns
end

------------------------------------------------------------
-- VISIBILITY
------------------------------------------------------------

function ui.show_hud()
    if settings.visible then return end
    settings.visible = true
    config.save(settings)
    if settings.hide_out_of_combat and not combat_active then
        -- Will be shown once the player engages; keep suppressed
        H.set_suppressed(true)
    else
        H.set_suppressed(false)
        H.trigger_show()
    end
end

function ui.hide_hud()
    if not settings.visible then return end
    settings.visible = false
    config.save(settings)
    H.set_suppressed(false)
    hud:hide()
end

function ui.toggle()
    if settings.visible then
        ui.hide_hud()
    else
        ui.show_hud()
    end
end

function ui.set_hide_out_of_combat(enabled)
    settings.hide_out_of_combat = enabled
    config.save(settings)
    if not enabled then
        -- Restore the HUD if it was suppressed
        if settings.visible then
            H.set_suppressed(false)
        end
    elseif not combat_active and settings.visible then
        H.set_suppressed(true)
    end
end

function ui.on_combat_change(in_combat)
    combat_active = in_combat
    if not settings.hide_out_of_combat then return end
    if not settings.visible then return end
    if in_combat then
        H.set_suppressed(false)
    else
        H.set_suppressed(true)
    end
end

------------------------------------------------------------
-- RESET
------------------------------------------------------------

function ui.reset_state()
    render.reset_state()
end

function ui.reset()
    settings.filter           = {}
    settings.priority         = {}
    settings.manual_columns   = {}
    settings.mode             = defaults.mode
    settings.per_line         = defaults.per_line
    settings.approach_seconds    = defaults.approach_seconds
    settings.font_size           = defaults.font_size
    settings.sound_enabled       = defaults.sound_enabled
    settings.sound_file          = defaults.sound_file
    settings.auto_filter_categories = defaults.auto_filter_categories
    settings.hide_out_of_combat  = defaults.hide_out_of_combat
    settings.buff_conditions     = {}
    config.save(settings)
    hud:size(settings.font_size)
    render.reset_state()
end

------------------------------------------------------------
-- UPDATE  (called each poll from recast.lua)
------------------------------------------------------------

function ui.update(all_abilities, recast_map, ability_groups)
    local filter_set   = {}
    for _, v in ipairs(settings.filter)   do filter_set[v:lower()]   = true end
    local priority_set = {}
    for _, v in ipairs(settings.priority) do priority_set[v:lower()] = true end

    local buff_conditions = type(settings.buff_conditions) == 'table' and settings.buff_conditions or {}
    local buff_res = type(res.buffs) == 'table' and res.buffs or {}

    -- Build active buff set (buff name lowercase -> true)
    local active_buffs = {}
    local player = windower.ffxi.get_player()
    if player and player.buffs then
        for _, bid in ipairs(player.buffs) do
            local b = buff_res[bid]
            if b and type(b.en) == 'string' then
                active_buffs[b.en:lower()] = true
            end
        end
    end

    -- Returns true if the ability should be hidden due to an unmet buff condition
    local function buff_hidden(aname_lower, recast)
        local req = buff_conditions[aname_lower]
        if not req then return false end
        if type(req) ~= 'string' or req == '' then return false end
        return recast ~= 0 or not active_buffs[req:lower()]
    end

    local per_line  = settings.per_line
    local threshold = math.max(settings.approach_seconds, render.get_fade_window() + 1)

    local player = windower.ffxi.get_player()
    local sub_type_hint = auto_filter_job_types[player and player.sub_job] or {}
    local sub_name_hint = split_hint_job_names[player and player.sub_job] or {}

    local active_auto_types = {}
    if settings.auto_filter_categories then
        local main_job_types = player and player.main_job and auto_filter_job_types[player.main_job]
        if main_job_types then
            for ability_type in pairs(main_job_types) do
                active_auto_types[ability_type] = true
            end
        end
    end

    local main_id_set = (ability_groups and type(ability_groups.main) == 'table') and ability_groups.main or {}
    local sub_id_set  = (ability_groups and type(ability_groups.sub)  == 'table') and ability_groups.sub  or {}
    local has_split_groups = (next(main_id_set) ~= nil) or (next(sub_id_set) ~= nil)

    -- Build set of 1h/2h ability IDs — shown in the header bar, excluded from grid
    local header_id_set   = {}
    local header_name_set = {}
    for _, id in ipairs(all_abilities) do
        local ab = res.job_abilities[id]
        if ab and (ab.recast_id == 0 or ab.recast_id == 254) then
            header_id_set[id]          = true
            header_name_set[ab.en:lower()] = true
        end
        if ab and category_container_names[ab.en:lower()] then
            filter_set[ab.en:lower()] = true
        end
        if ab and active_auto_types[ab.type] then
            filter_set[ab.en:lower()] = true
        end
    end

    -- Sort: priority first, then alphabetical
    table.sort(all_abilities, function(a, b)
        local na = (res.job_abilities[a] and res.job_abilities[a].en or ''):lower()
        local nb = (res.job_abilities[b] and res.job_abilities[b].en or ''):lower()
        local pa = priority_set[na] and 1 or 0
        local pb = priority_set[nb] and 1 or 0
        if pa ~= pb then return pa > pb end
        return na < nb
    end)

    -- Detect newly-ready abilities, fire sound, prune last_seen
    local ready_count = render.update_ready(all_abilities, recast_map, filter_set)

    -- Build name -> {id, max_recast} lookup
    local name_to_info = {}
    for _, id in ipairs(all_abilities) do
        local ab = res.job_abilities[id]
        if ab then
            name_to_info[ab.en:lower()] = { id = id, max_recast = ab.recast or 0 }
        end
    end

    local output_parts = {}
    local has_grid     = false
    local layout_col_widths

    if settings.mode == 'manual' and #settings.manual_columns > 0 then
        --------------------------------------------------------
        -- MANUAL MODE: fixed column layout with header row
        --------------------------------------------------------
        local max_rows = 0
        for _, col in ipairs(settings.manual_columns) do
            if #col.abilities > max_rows then max_rows = #col.abilities end
        end

        if max_rows > 0 then
            has_grid = true
            local hc = settings.colors.header

            -- Pre-compute column widths using max-possible cell size as floor
            local col_widths = {}
            local manual_cells = {}
            for c, col in ipairs(settings.manual_columns) do
                local w = render.visual_len(col.label)
                manual_cells[c] = {}
                for _, aname in ipairs(col.abilities) do
                    local info    = name_to_info[aname:lower()]
                    local recast  = info and (tonumber(recast_map[info.id]) or 0) or 0
                    local max_r   = info and info.max_recast or 0
                    local is_prio = priority_set[aname:lower()]
                    local floor_w = render.max_cell_byte_width(aname, max_r)
                    local cell    = (buff_hidden(aname:lower(), recast)
                                     or header_name_set[aname:lower()])
                                     and ''
                                     or render.render_cell(aname, recast, max_r, is_prio, threshold)
                    local vl      = render.visual_len(cell)
                    manual_cells[c][aname:lower()] = cell
                    w = math.max(w, floor_w, vl)
                end
                col_widths[c] = w
            end

            -- Column header row
            local header_parts = {}
            for c, col in ipairs(settings.manual_columns) do
                local lbl = '\\cs(' .. hc.r .. ',' .. hc.g .. ',' .. hc.b .. ')' .. col.label .. '\\cr'
                local pad = col_widths[c] - render.visual_len(lbl)
                table.insert(header_parts, lbl .. string.rep(' ', math.max(pad, 0)))
            end
            layout_col_widths = col_widths
            table.insert(output_parts, table.concat(header_parts, spacing))

            -- Ability rows
            for r = 1, max_rows do
                local parts = {}
                for c, col in ipairs(settings.manual_columns) do
                    local aname = col.abilities[r]
                    local cell
                    if aname then
                        cell = manual_cells[c][aname:lower()] or ''
                    else
                        cell = ''
                    end
                    local pad = col_widths[c] - render.visual_len(cell)
                    table.insert(parts, cell .. string.rep(' ', math.max(pad, 0)))
                end
                table.insert(output_parts, table.concat(parts, spacing))
            end
        end
    else
        --------------------------------------------------------
        -- AUTO MODE: priority-first alphabetical list (split main/sub when available)
        --------------------------------------------------------
        local cells_main       = {}
        local min_widths_main  = {}
        local cells_sub        = {}
        local min_widths_sub   = {}
        local use_split_layout = has_split_groups or (next(sub_type_hint) ~= nil)

        for _, id in ipairs(all_abilities) do
            local ability = res.job_abilities[id]
            local name    = ability and ability.en or ('ID:' .. tostring(id))
            local recast  = tonumber(recast_map[id]) or 0
            if not filter_set[name:lower()] and not buff_hidden(name:lower(), recast) and not header_id_set[id] then
                has_grid      = true
                local max_r   = ability and ability.recast or 0
                local is_prio = priority_set[name:lower()]
                local cell    = render.render_cell(name, recast, max_r, is_prio, threshold)
                local min_w   = render.max_cell_byte_width(name, max_r)

                local is_sub = false
                if has_split_groups then
                    if sub_id_set[id] then
                        is_sub = true
                    elseif main_id_set[id] then
                        is_sub = false
                    elseif ability and (sub_type_hint[ability.type] or sub_name_hint[name:lower()]) then
                        -- Some clients provide partial split sets; fall back to hinting.
                        is_sub = true
                    end
                elseif ability and (sub_type_hint[ability.type] or sub_name_hint[name:lower()]) then
                    is_sub = true
                end

                if is_sub then
                    table.insert(cells_sub, cell)
                    table.insert(min_widths_sub, min_w)
                else
                    table.insert(cells_main, cell)
                    table.insert(min_widths_main, min_w)
                end
            end
        end

        if has_grid then
            local hc = settings.colors.header

            if use_split_layout then
                if #cells_main > 0 then
                    table.insert(output_parts, '\\cs(' .. hc.r .. ',' .. hc.g .. ',' .. hc.b .. ')Main Job\\cr')
                    local col_main = compute_col_widths(cells_main, per_line, min_widths_main)
                    layout_col_widths = merge_col_widths(layout_col_widths, col_main)
                    for _, line in ipairs(render.layout_rows(cells_main, per_line, spacing, min_widths_main)) do
                        table.insert(output_parts, line)
                    end
                end

                if #cells_sub > 0 then
                    if #cells_main > 0 then table.insert(output_parts, '') end
                    table.insert(output_parts, '\\cs(' .. hc.r .. ',' .. hc.g .. ',' .. hc.b .. ')Sub Job\\cr')
                    local col_sub = compute_col_widths(cells_sub, per_line, min_widths_sub)
                    layout_col_widths = merge_col_widths(layout_col_widths, col_sub)
                    for _, line in ipairs(render.layout_rows(cells_sub, per_line, spacing, min_widths_sub)) do
                        table.insert(output_parts, line)
                    end
                end
            else
                layout_col_widths = compute_col_widths(cells_main, per_line, min_widths_main)
                for _, line in ipairs(render.layout_rows(cells_main, per_line, spacing, min_widths_main)) do
                    table.insert(output_parts, line)
                end
            end
        end
    end

    if has_grid or #output_parts > 0 then
        has_grid = true
        -- One-hour and two-hour ability status in header
        local header_abilities = {}
        for _, id in ipairs(all_abilities) do
            local ab = res.job_abilities[id]
            if ab and ab.type == 'JobAbility' and (ab.recast_id == 0 or ab.recast_id == 254) then
                table.insert(header_abilities, {
                    name = ab.en,
                    recast = tonumber(recast_map[id]) or 0,
                    tier = ab.recast_id == 254 and 3600 or 7200,
                })
            end
        end
        table.sort(header_abilities, function(a, b)
            if a.tier ~= b.tier then return a.tier > b.tier end
            return a.name < b.name
        end)

        local twohour_ability, onehour_ability
        for _, ability in ipairs(header_abilities) do
            if ability.tier == 7200 and not twohour_ability then
                twohour_ability = ability
            elseif ability.tier == 3600 and not onehour_ability then
                onehour_ability = ability
            end
        end

        local hc       = settings.colors.header
        local mode_tag = settings.mode == 'manual' and 'Manual' or 'Recast'
        -- \226\148\128 = UTF-8 for U+2500 BOX DRAWINGS LIGHT HORIZONTAL (─)
        local header = '\\cs(' .. hc.r .. ',' .. hc.g .. ',' .. hc.b .. ')\226\148\128\226\148\128 ' ..
                       mode_tag .. ' (' .. ready_count .. ') \226\148\128\226\148\128\\cr'

        local special_line = build_special_header_line(
            header,
            layout_col_widths,
            spacing,
            format_special_header_ability(twohour_ability),
            format_special_header_ability(onehour_ability)
        )

        if special_line then
            table.insert(output_parts, 1, special_line)
        else
            for _, ability in ipairs(header_abilities) do
                local label = header_ability_label(ability.name)
                if ability.recast == 0 then
                    header = header .. '  \\cs(255,215,0)[' .. label .. ':RDY]\\cr'
                else
                    header = header .. '  \\cs(160,160,160)[' .. label .. ':' ..
                             render.format_timer(ability.recast) .. ']\\cr'
                end
            end
            table.insert(output_parts, 1, header)
        end
    end

    hud:text(table.concat(output_parts, '\n'))

    -- Belt-and-suspenders: if suppressed, immediately re-hide after text is set
    -- in case the C-level text update re-shows the primitive.
    if settings.hide_out_of_combat and not combat_active then
        hud:hide()
    end
end

return ui
