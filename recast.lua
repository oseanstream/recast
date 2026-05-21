_addon.name     = 'recast'
_addon.author   = 'Oseanstream'
_addon.version  = '1.0.0'
_addon.commands = {'recast', 'rc'}

local res = require('resources')
local ui  = require('ui')

local frame_count = 0
local throttle    = 20  -- poll every 20 prerender frames (~3x/sec at 60 fps)

-- Initialise combat state from current player status (1 = engaged)
do
    local player = windower.ffxi.get_player()
    local status = player and player.status or 0
    ui.on_combat_change(status == 1)
end

windower.register_event('status change', function(new_status)
    ui.on_combat_change(new_status == 1)
end)

windower.register_event('zone change', function()
    ui.reset_state()
end)

windower.register_event('prerender', function()
    frame_count = (frame_count + 1) % throttle
    if frame_count ~= 0 then return end

    local abil = windower.ffxi.get_abilities()
    if not abil or not abil.job_abilities then return end

    local recasts = windower.ffxi.get_ability_recasts()
    if not recasts then return end

    local all_abilities = {}
    local recast_map    = {}
    local ability_groups = { main = {}, sub = {} }

    for _, ability_id in ipairs(abil.job_abilities) do
        local ability = res.job_abilities[ability_id]
        if ability then
            local rid    = ability.recast_id
            local recast = (rid and recasts[rid]) or 0
            recast_map[ability_id] = recast
            table.insert(all_abilities, ability_id)
        end
    end

    if type(abil.main_job_abilities) == 'table' then
        for _, id in ipairs(abil.main_job_abilities) do
            ability_groups.main[id] = true
        end
    end

    if type(abil.sub_job_abilities) == 'table' then
        for _, id in ipairs(abil.sub_job_abilities) do
            ability_groups.sub[id] = true
        end
    end

    ui.update(all_abilities, recast_map, ability_groups)
end)

windower.register_event('addon command', function(cmd, ...)
    cmd = cmd and cmd:lower()
    local args = {...}

    -- Command aliases / typo-tolerant forms
    if cmd == 'piroity' then cmd = 'priority' end
    if cmd == 'colour'  then cmd = 'color' end
    if cmd == 'combathid' then cmd = 'combathide' end

    -- Support "buff cond ..." as an alias of "buffcond ..."
    if cmd == 'buff' and args[1] and args[1]:lower() == 'cond' then
        cmd = 'buffcond'
        table.remove(args, 1)
    end

    if cmd == 'toggle' then
        ui.toggle()
    elseif cmd == 'show' then
        ui.show_hud()
    elseif cmd == 'hide' then
        ui.hide_hud()
    elseif cmd == 'columns' then
        local n = tonumber((...) )
        if n and n >= 1 and n <= 10 then
            ui.set_columns(n)
            windower.add_to_chat(207, 'recast: columns set to ' .. n)
        else
            windower.add_to_chat(207, 'recast: //recast columns <1-10>')
        end
    elseif cmd == 'threshold' then
        local s = tonumber((...) )
        if s and s >= 5 and s <= 120 then
            ui.set_threshold(s)
            windower.add_to_chat(207, 'recast: approaching threshold set to ' .. s .. 's')
        else
            windower.add_to_chat(207, 'recast: //recast threshold <5-120>')
        end
    elseif cmd == 'pos' then
        local x = tonumber(args[1])
        local y = tonumber(args[2])
        if x and y then
            ui.set_pos(x, y)
            windower.add_to_chat(207, 'recast: position set to ' .. x .. ', ' .. y)
        else
            windower.add_to_chat(207, 'recast: //recast pos <x> <y>')
        end
    elseif cmd == 'filter' then
        local sub   = args[1] and args[1]:lower()
        if sub == 'add' then
            local name = table.concat({table.unpack(args, 2)}, ' ')
            if name == '' then
                windower.add_to_chat(207, 'recast: //recast filter add <ability name>')
            elseif ui.filter_add(name) then
                windower.add_to_chat(207, 'recast: filtered "' .. name .. '"')
            else
                windower.add_to_chat(207, 'recast: "' .. name .. '" is already filtered')
            end
        elseif sub == 'remove' then
            local name = table.concat({table.unpack(args, 2)}, ' ')
            if name == '' then
                windower.add_to_chat(207, 'recast: //recast filter remove <ability name>')
            elseif ui.filter_remove(name) then
                windower.add_to_chat(207, 'recast: unfiltered "' .. name .. '"')
            else
                windower.add_to_chat(207, 'recast: "' .. name .. '" not found in filter')
            end
        elseif sub == 'list' then
            local list = ui.filter_list()
            if #list == 0 then
                windower.add_to_chat(207, 'recast: no abilities filtered')
            else
                windower.add_to_chat(207, 'recast: filtered: ' .. table.concat(list, ', '))
            end
        else
            windower.add_to_chat(207, 'recast: //recast filter add|remove|list [ability name]')
        end
    elseif cmd == 'priority' then
        local sub  = args[1] and args[1]:lower()
        if sub == 'add' then
            local name = table.concat({table.unpack(args, 2)}, ' ')
            if name == '' then
                windower.add_to_chat(207, 'recast: //recast priority add <ability name>')
            elseif ui.priority_add(name) then
                windower.add_to_chat(207, 'recast: priority added "' .. name .. '"')
            else
                windower.add_to_chat(207, 'recast: "' .. name .. '" is already a priority')
            end
        elseif sub == 'remove' then
            local name = table.concat({table.unpack(args, 2)}, ' ')
            if name == '' then
                windower.add_to_chat(207, 'recast: //recast priority remove <ability name>')
            elseif ui.priority_remove(name) then
                windower.add_to_chat(207, 'recast: priority removed "' .. name .. '"')
            else
                windower.add_to_chat(207, 'recast: "' .. name .. '" not found in priority list')
            end
        elseif sub == 'list' then
            local list = ui.priority_list()
            if #list == 0 then
                windower.add_to_chat(207, 'recast: no priority abilities')
            else
                windower.add_to_chat(207, 'recast: priority: ' .. table.concat(list, ', '))
            end
        else
            windower.add_to_chat(207, 'recast: //recast priority add|remove|list [ability name]')
        end
    elseif cmd == 'fontsize' then
        local n = tonumber((...) )
        if n and n >= 6 and n <= 32 then
            ui.set_font_size(n)
            windower.add_to_chat(207, 'recast: font size set to ' .. n)
        else
            windower.add_to_chat(207, 'recast: //recast fontsize <6-32>')
        end
    elseif cmd == 'sound' then
        local sub  = args[1] and args[1]:lower()
        if sub == 'on' then
            ui.set_sound(true)
            windower.add_to_chat(207, 'recast: sound alerts enabled')
        elseif sub == 'off' then
            ui.set_sound(false)
            windower.add_to_chat(207, 'recast: sound alerts disabled')
        elseif sub == 'file' then
            local path = table.concat({table.unpack(args, 2)}, ' ')
            if path == '' then
                windower.add_to_chat(207, 'recast: //recast sound file <path>')
            else
                ui.set_sound(true, path)
                windower.add_to_chat(207, 'recast: sound file set to "' .. path .. '"')
            end
        else
            windower.add_to_chat(207, 'recast: //recast sound on|off|file <path>')
        end
    elseif cmd == 'combathide' then
        local sub = (...) and (...):lower()
        if sub == 'on' then
            ui.set_hide_out_of_combat(true)
            windower.add_to_chat(207, 'recast: hide out of combat enabled')
        elseif sub == 'off' then
            ui.set_hide_out_of_combat(false)
            windower.add_to_chat(207, 'recast: hide out of combat disabled')
        else
            windower.add_to_chat(207, 'recast: //recast combathide on|off')
        end
    elseif cmd == 'autofilter' then
        local sub = args[1] and args[1]:lower()
        if sub == 'on' then
            ui.set_auto_filter_categories(true)
            windower.add_to_chat(207, 'recast: job category auto-filter enabled')
        elseif sub == 'off' then
            ui.set_auto_filter_categories(false)
            windower.add_to_chat(207, 'recast: job category auto-filter disabled')
        else
            local state = ui.get_auto_filter_categories() and 'on' or 'off'
            windower.add_to_chat(207, 'recast: auto-filter is ' .. state)
            windower.add_to_chat(207, 'recast: //recast autofilter on|off')
        end
    elseif cmd == 'buffcond' then
        local sub  = args[1] and args[1]:lower()
        if sub == 'add' then
            -- //recast buffcond add <ability> <buff>
            -- ability and buff names may be multi-word; buff is last word, ability is everything before
            if #args < 3 then
                windower.add_to_chat(207, 'recast: //recast buffcond add <ability name> <buff name>')
            else
                local ability = table.concat({table.unpack(args, 2, #args - 1)}, ' ')
                local buff    = args[#args]
                ui.buffcond_add(ability, buff)
                windower.add_to_chat(207, 'recast: buff condition set: "' .. ability .. '" requires buff "' .. buff .. '"')
            end
        elseif sub == 'remove' then
            local ability = table.concat({table.unpack(args, 2)}, ' ')
            if ability == '' then
                windower.add_to_chat(207, 'recast: //recast buffcond remove <ability name>')
            elseif ui.buffcond_remove(ability) then
                windower.add_to_chat(207, 'recast: buff condition removed for "' .. ability .. '"')
            else
                windower.add_to_chat(207, 'recast: no buff condition found for "' .. ability .. '"')
            end
        elseif sub == 'list' then
            local list = ui.buffcond_list()
            if #list == 0 then
                windower.add_to_chat(207, 'recast: no buff conditions set')
            else
                windower.add_to_chat(207, 'recast: buff conditions:')
                for _, entry in ipairs(list) do
                    windower.add_to_chat(207, '  ' .. entry)
                end
            end
        else
            windower.add_to_chat(207, 'recast: //recast buffcond add <ability> <buff> | remove <ability> | list')
        end
    elseif cmd == 'reset' then
        ui.reset()
        windower.add_to_chat(207, 'recast: settings reset to defaults')
    elseif cmd == 'mode' then
        local m = (...)
        if m and ui.set_mode(m:lower()) then
            windower.add_to_chat(207, 'recast: mode set to ' .. m:lower())
        else
            windower.add_to_chat(207, 'recast: //recast mode auto|manual')
        end
    elseif cmd == 'column' then
        local col_n = tonumber(args[1])
        local sub   = args[2] and args[2]:lower()
        if not col_n or col_n < 1 or col_n > 10 then
            windower.add_to_chat(207, 'recast: //recast column <1-10> add|remove|clear|list [name]')
        elseif sub == 'add' then
            local name = table.concat({table.unpack(args, 3)}, ' ')
            if name == '' then
                windower.add_to_chat(207, 'recast: //recast column ' .. col_n .. ' add <ability name>')
            elseif ui.column_add(col_n, name) then
                windower.add_to_chat(207, 'recast: added "' .. name .. '" to column ' .. col_n)
            else
                windower.add_to_chat(207, 'recast: "' .. name .. '" already in column ' .. col_n)
            end
        elseif sub == 'remove' then
            local name = table.concat({table.unpack(args, 3)}, ' ')
            if name == '' then
                windower.add_to_chat(207, 'recast: //recast column ' .. col_n .. ' remove <ability name>')
            elseif ui.column_remove(col_n, name) then
                windower.add_to_chat(207, 'recast: removed "' .. name .. '" from column ' .. col_n)
            else
                windower.add_to_chat(207, 'recast: "' .. name .. '" not found in column ' .. col_n)
            end
        elseif sub == 'clear' then
            ui.column_clear(col_n)
            windower.add_to_chat(207, 'recast: column ' .. col_n .. ' cleared')
        elseif sub == 'list' then
            local list = ui.column_list(col_n)
            if not list then
                windower.add_to_chat(207, 'recast: column ' .. col_n .. ' is empty')
            elseif #list == 0 then
                windower.add_to_chat(207, 'recast: column ' .. col_n .. ' is empty')
            else
                windower.add_to_chat(207, 'recast: column ' .. col_n .. ': ' .. table.concat(list, ', '))
            end
        else
            windower.add_to_chat(207, 'recast: //recast column <1-10> add|remove|clear|list [name]')
        end
    elseif cmd == 'bg' then
        local a = tonumber((...))
        if a and a >= 0 and a <= 255 then
            ui.set_bg_alpha(a)
            windower.add_to_chat(207, 'recast: background alpha set to ' .. a)
        else
            windower.add_to_chat(207, 'recast: //recast bg <0-255>  (0 = off)')
        end
    elseif cmd == 'color' then
        local args  = {...}
        local slot  = args[1] and args[1]:lower()
        local r, g, b = tonumber(args[2]), tonumber(args[3]), tonumber(args[4])
        local valid_slots = { ready=1, ready_prio=1, approach=1, approach_prio=1, header=1 }
        if not slot or not valid_slots[slot] then
            windower.add_to_chat(207, 'recast: //recast color <slot> <r> <g> <b>')
            windower.add_to_chat(207, '  slots: ready | ready_prio | approach | approach_prio | header')
        elseif not r or not g or not b then
            windower.add_to_chat(207, 'recast: //recast color ' .. slot .. ' <r> <g> <b>')
        else
            r = math.max(0, math.min(255, r))
            g = math.max(0, math.min(255, g))
            b = math.max(0, math.min(255, b))
            ui.set_color(slot, r, g, b)
            windower.add_to_chat(207, 'recast: ' .. slot .. ' color set to ' .. r .. ',' .. g .. ',' .. b)
        end
    else
        windower.add_to_chat(207, 'recast commands:')
        windower.add_to_chat(207, '  show | hide | toggle')
        windower.add_to_chat(207, '  columns <1-10> | fontsize <6-32> | threshold <5-120>')
        windower.add_to_chat(207, '  pos <x> <y> | bg <0-255>')
        windower.add_to_chat(207, '  filter add|remove|list [name]')
        windower.add_to_chat(207, '  priority add|remove|list [name]')
        windower.add_to_chat(207, '  sound on|off|file <path>')
        windower.add_to_chat(207, '  mode auto|manual')
        windower.add_to_chat(207, '  column <1-10> add|remove|clear|list [name]')
        windower.add_to_chat(207, '  color <slot> <r> <g> <b>')
        windower.add_to_chat(207, '  combathide on|off')
        windower.add_to_chat(207, '  autofilter on|off')
        windower.add_to_chat(207, '  buffcond add <ability> <buff> | remove <ability> | list')
        windower.add_to_chat(207, '  reset')
    end
end)
