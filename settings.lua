------------------------------------------------------------
-- settings.lua
-- Loads, validates and saves addon configuration.
-- Returns: { settings, defaults }
-- Both recast.lua and all other modules require this to
-- share the same mutable settings table.
------------------------------------------------------------
local config = require('config')

local defaults = {
    pos              = { x = 960, y = 950 },
    visible          = true,
    per_line         = 6,
    approach_seconds = 30,
    font_size        = 12,
    filter           = {},
    priority         = {},
    sound_enabled    = false,
    sound_file       = '',
    auto_filter_categories = true,
    mode             = 'auto',
    manual_columns   = {},
    bg_alpha              = 160,   -- background panel alpha (0=off, 255=opaque)
    hide_out_of_combat   = false, -- auto-hide HUD when not engaged
    buff_conditions      = {},    -- ability name -> required buff name (show only when buff active + ready)
    colors = {
        ready         = { r=255, g=255, b=255 },
        ready_prio    = { r=255, g=140, b=0   },
        approach      = { r=120, g=200, b=255 },
        approach_prio = { r=255, g=200, b=100 },
        header        = { r=130, g=130, b=130 },
    },
}

local settings = config.load(defaults)

------------------------------------------------------------
-- TYPE SAFETY / NORMALISATION
------------------------------------------------------------

-- Re-index filter/priority into sequential integer-keyed arrays.
-- config.lua loads <1>, <2>... XML tags as string keys ("1","2"), but
-- table.insert() uses integer keys, causing a mixed-key table that crashes
-- set.sort() in nest_xml() with "attempt to compare string with number".
local function reindex_array(t)
    if type(t) ~= 'table' then return {} end
    local keys = {}
    for k in pairs(t) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b)
        local na, nb = tonumber(a), tonumber(b)
        if na and nb then return na < nb end
        return tostring(a) < tostring(b)
    end)
    local out = {}
    for _, k in ipairs(keys) do
        local v = t[k]
        if type(v) == 'string' then out[#out + 1] = v end
    end
    return out
end

if type(settings.filter)   ~= 'table' then settings.filter   = {}
else settings.filter   = reindex_array(settings.filter)   end
if type(settings.priority) ~= 'table' then settings.priority = {}
else settings.priority = reindex_array(settings.priority) end
if type(settings.manual_columns) ~= 'table'  then settings.manual_columns = {} end
if settings.mode ~= 'auto' and settings.mode ~= 'manual' then settings.mode = 'auto' end

if type(settings.colors) ~= 'table' then settings.colors = defaults.colors end
for k, v in pairs(defaults.colors) do
    if type(settings.colors[k]) ~= 'table' then settings.colors[k] = v end
    settings.colors[k].r = settings.colors[k].r or v.r
    settings.colors[k].g = settings.colors[k].g or v.g
    settings.colors[k].b = settings.colors[k].b or v.b
end

if type(settings.buff_conditions)    ~= 'table'   then settings.buff_conditions    = {}                           end
if type(settings.bg_alpha)            ~= 'number'  then settings.bg_alpha            = defaults.bg_alpha            end
if type(settings.hide_out_of_combat) ~= 'boolean' then settings.hide_out_of_combat = defaults.hide_out_of_combat end
if type(settings.auto_filter_categories) ~= 'boolean' then settings.auto_filter_categories = defaults.auto_filter_categories end
if (settings.approach_seconds or 30) <= 5 then settings.approach_seconds = 30 end

-- Normalise each manual column entry so hand-edited settings.xml is safe.
-- Expected XML structure per column:
--   <manual_columns>
--     <1>
--       <label>My Column</label>
--       <abilities>
--         <1>Provoke</1>
--         <2>Berserk</2>
--       </abilities>
--     </1>
--   </manual_columns>
for i, col in pairs(settings.manual_columns) do
    if type(col) ~= 'table' then
        settings.manual_columns[i] = { label = 'Col ' .. i, abilities = {} }
    else
        if type(col.label)     ~= 'string' then col.label     = 'Col ' .. i end
        if type(col.abilities) ~= 'table'  then col.abilities = {} end
        for j = #col.abilities, 1, -1 do
            if type(col.abilities[j]) ~= 'string' then
                table.remove(col.abilities, j)
            end
        end
    end
end

-- Write back so any new fields appear in settings.xml on first load
config.save(settings)

return { settings = settings, defaults = defaults }
