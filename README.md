# recast

A Windower 4 addon that displays a live HUD of all your job ability recast timers, with priority highlighting, filtering, column layouts, and buff-gated visibility.

**Author:** Oseanstream  
**Version:** 1.0.0  
**Commands:** `//recast`, `//rc`

---

## Features

- Live recast timer display for all current job abilities, updated ~3×/sec
- Color-coded states: **ready**, **approaching ready**, and **priority** variants of each
- Drag-to-reposition HUD (click and drag in-game)
- Auto-hide when out of combat (optional)
- Two layout modes: **auto** (grouped by recast category) and **manual** (user-defined columns)
- Per-ability **priority** flag — highlighted in a distinct color so critical abilities stand out
- Per-ability **filter** — permanently hide abilities you never care about
- Automatic job-category filtering for SCH, DNC, and COR shared-category abilities
- **Buff conditions** — show an ability only when a specific buff is active and the ability is ready
- Customizable colors, font size, background alpha, column count, and approach threshold
- Sound alert when a priority ability becomes ready
- Settings persist automatically via `data/settings.xml`

---

## Commands

All commands support the short alias `//rc`.

### Visibility

| Command | Description |
|---|---|
| `//recast toggle` | Toggle HUD on/off |
| `//recast show` | Show HUD |
| `//recast hide` | Hide HUD |

### Position

| Command | Description |
|---|---|
| `//recast pos <x> <y>` | Move HUD to screen coordinates |

The HUD is also drag-to-reposition with the mouse. Position is saved automatically.

### Layout

| Command | Description |
|---|---|
| `//recast columns <1-10>` | Set number of abilities per row (auto mode) |
| `//recast mode auto` | Auto layout: abilities grouped by recast category |
| `//recast mode manual` | Manual layout: use user-defined columns |

### Manual Columns (manual mode only)

| Command | Description |
|---|---|
| `//recast column <n> add <ability>` | Add ability to column n |
| `//recast column <n> remove <ability>` | Remove ability from column n |
| `//recast column <n> clear` | Remove all abilities from column n |
| `//recast column <n> list` | List abilities in column n |

Column numbers are 1–10.

### Priority

Priority abilities are highlighted in a distinct color and can trigger sound alerts when ready.

| Command | Description |
|---|---|
| `//recast priority add <ability>` | Mark ability as priority |
| `//recast priority remove <ability>` | Remove priority flag |
| `//recast priority list` | List all priority abilities |

Alias: `//recast piroity` is accepted (typo-tolerant).

### Filter

Filtered abilities are permanently hidden from the HUD.

| Command | Description |
|---|---|
| `//recast filter add <ability>` | Hide ability from HUD |
| `//recast filter remove <ability>` | Unhide ability |
| `//recast filter list` | List all filtered abilities |

### Auto Category Filter

Automatically hides selected category-type abilities for the current main job to reduce clutter.

Applies in both auto and manual display paths.

Covered categories:

- SCH: `Scholar` abilities (Stratagem category)
- DNC: `Step`, `Flourish1`, `Flourish2`, `Flourish3`, `Samba`, `Waltz`, `Jig`
- COR: `CorsairRoll`

Uses your current main job for filtering categories.

| Command | Description |
|---|---|
| `//recast autofilter on` | Enable automatic category filtering |
| `//recast autofilter off` | Disable automatic category filtering |

### Buff Conditions

Show an ability on the HUD **only** when a specific buff is active and the ability is ready. Useful for conditional abilities like Feint (requires Sneak Attack) or similar.

| Command | Description |
|---|---|
| `//recast buffcond add <ability> <buff>` | Show ability only when buff is active |
| `//recast buffcond remove <ability>` | Remove buff condition |
| `//recast buffcond list` | List all buff conditions |

Aliases: `//recast buff cond add ...` (space-separated form) is also accepted.

Example:
```
//recast buffcond add Feint Sneak Attack
```

### Appearance

| Command | Description |
|---|---|
| `//recast fontsize <6-32>` | Set font size |
| `//recast bg <0-255>` | Background panel alpha (0 = off, 255 = opaque) |
| `//recast threshold <5-120>` | Seconds before ready to show "approaching" color |
| `//recast color <slot> <r> <g> <b>` | Set color for a display slot |

Color slots:

| Slot | Description |
|---|---|
| `ready` | Ability is off cooldown (default: white) |
| `ready_prio` | Priority ability is off cooldown (default: orange) |
| `approach` | Ability is nearing ready (default: light blue) |
| `approach_prio` | Priority ability is nearing ready (default: yellow-orange) |
| `header` | Column header labels (default: grey) |

Example:
```
//recast color ready_prio 255 80 0
```

Alias: `//recast colour` is accepted.

### Sound

Sound alerts fire when a **priority** ability becomes ready.

| Command | Description |
|---|---|
| `//recast sound on` | Enable sound alerts |
| `//recast sound off` | Disable sound alerts |
| `//recast sound file <path>` | Set custom sound file path and enable |

### Combat Hide

| Command | Description |
|---|---|
| `//recast combathide on` | Auto-hide HUD when not engaged in combat |
| `//recast combathide off` | Always show HUD regardless of combat state |

Alias: `//recast combathid` is accepted (typo-tolerant).

### Misc

| Command | Description |
|---|---|
| `//recast reset` | Reset all settings to defaults |

---

## Settings

Settings are stored in `data/settings.xml` and saved automatically on any change.

| Setting | Default | Description |
|---|---|---|
| `pos.x` / `pos.y` | 960 / 950 | HUD screen position |
| `visible` | true | HUD visibility on load |
| `per_line` | 6 | Abilities per row (auto mode) |
| `approach_seconds` | 30 | Seconds threshold for "approaching" color |
| `font_size` | 12 | HUD font size |
| `bg_alpha` | 160 | Background panel opacity |
| `mode` | auto | Layout mode (`auto` or `manual`) |
| `hide_out_of_combat` | false | Hide HUD when not engaged |
| `sound_enabled` | false | Sound alerts on priority ready |
| `sound_file` | _(empty)_ | Path to custom alert sound |
| `auto_filter_categories` | true | Auto-hide SCH/DNC/COR category-type abilities |
| `filter` | _(empty)_ | Abilities hidden from display |
| `priority` | _(empty)_ | Abilities flagged as priority |
| `buff_conditions` | _(empty)_ | Per-ability buff requirements |
| `manual_columns` | _(empty)_ | Column definitions for manual mode |
| `colors.*` | _(see above)_ | Per-slot RGB colors |

---

## Notes

- Ability names are case-insensitive in commands.
- The HUD uses **Consolas** font for clean timer alignment.
- Two-hour and one-hour abilities are shown with abbreviated labels in the header row (e.g. `[Invincible:RDY]`, `[MF:1:23]`).
- Zone changes reset display state automatically.
- The position watcher saves drag movements to `settings.xml` automatically.
