extends Node
## Global game state and local save system.
## Phase 1: minimal progress + settings. Phase 12 expands this (stats, backup, restore).

signal data_changed

const SAVE_PATH := "user://trap_master_save.json"
const WORLDS_PATH := "res://data/worlds.json"
const SAVE_VERSION := 1
const LEVELS_PER_WORLD := 20
const TOTAL_LEVELS := 100
const SECRET_LEVEL := 101              # bonus level outside the 100
const MAX_LIVES := 5                    # per level; 5 fails in one level send the player back to level 1
const COINS_PER_NEW_LEVEL := 25
const SECRET_SOURCES := [13, 19]       # their stars open the secret level

# On-screen controls (Phase 3). x = distance from the anchor edge to the button centre,
# y = distance from the bottom edge to the button centre (viewport units).
const CONTROL_ACTIONS := ["move_left", "move_right", "jump", "dash"]
const CONTROL_DEFAULTS := {
    "move_left": {"anchor": "left", "x": 111.0, "y": 111.0},
    "move_right": {"anchor": "left", "x": 285.0, "y": 111.0},
    "jump": {"anchor": "right", "x": 122.0, "y": 122.0},
    "dash": {"anchor": "right", "x": 307.0, "y": 111.0},
}
const CONTROLS_SCALE_MIN := 0.7
const CONTROLS_SCALE_MAX := 1.5
const CONTROLS_OPACITY_MIN := 0.15
const CONTROLS_OPACITY_MAX := 1.0

var worlds: Array = []
var difficulty_curve: Array = []    # [{"from", "to", "name"}] loaded from worlds.json

const DEFAULT_THEME := {
    "bg_top": "#0d0e1c", "bg_bottom": "#0d0e1c", "block_fill": "#1b1d3a", "block_top": "#4a4f9c",
    "ambient": "", "ambient_color": "#ffffff", "music": "",
}

# Progress
var completed_levels: Array = []
var total_deaths: int = 0
var level_checkpoints: Dictionary = {}   # level key -> last checkpoint index (absent = start)
var best_times: Dictionary = {}          # level number (as text) -> best time in seconds
var secrets_found: Dictionary = {}       # level number (as text) -> true
var coins: int = 0                       # boss rewards (Phase 8)
var xp: int = 0
var badges: Array = []                   # badge ids
var level_fails: Dictionary = {}         # "level_06" -> lives lost in that level, until it is finished
var best_level: int = 0                  # highest level ever finished (kept after a game over)
var selected_character: String = "red"
var selected_skins: Dictionary = {}      # character id -> skin id
var owned: Array = []                    # things bought with coins ("character:skin")
var last_level: int = 0          # 0 = never played
var current_world: int = 1
var selected_level: int = 1      # level the game scene should load

# Settings
var music_on: bool = true
var sound_on: bool = true
var vibration_on: bool = true
var language: String = "en"
var high_quality: bool = true    # Phase 10: scenery, lights and particles

# Controls settings
var controls_scale: float = 1.0
var controls_opacity: float = 0.6
var control_layout: Dictionary = {}     # action -> {"anchor", "x", "y"}; missing = default
var controls_return_scene: String = "res://scenes/main_menu.tscn"


func _ready() -> void:
    _load_worlds()
    load_data()


# ---------------------------------------------------------------- worlds
func _load_worlds() -> void:
    worlds = _fallback_worlds()
    var f := FileAccess.open(WORLDS_PATH, FileAccess.READ)
    if f == null:
        push_warning("worlds.json not found, using fallback worlds")
        return
    var parsed: Variant = JSON.parse_string(f.get_as_text())
    f.close()
    if typeof(parsed) != TYPE_DICTIONARY:
        push_warning("worlds.json is invalid, using fallback worlds")
        return
    var d: Dictionary = parsed
    var list: Variant = d.get("worlds", [])
    if list is Array and not (list as Array).is_empty():
        worlds = list
    var diff: Variant = d.get("difficulty", [])
    if diff is Array:
        difficulty_curve = diff


func _fallback_worlds() -> Array:
    var out: Array = []
    for i in range(1, 6):
        out.append({
            "id": i,
            "name": "World %d" % i,
            "short": "W%d" % i,
            "subtitle": "",
            "first_level": (i - 1) * LEVELS_PER_WORLD + 1,
            "last_level": i * LEVELS_PER_WORLD,
            "color": "#ffffff",
        })
    return out


func get_world(id: int) -> Dictionary:
    for w in worlds:
        if int(w["id"]) == id:
            return w
    return {}


@warning_ignore("integer_division")
func get_world_of_level(level: int) -> int:
    return clampi((level - 1) / LEVELS_PER_WORLD + 1, 1, maxi(1, worlds.size()))


func is_world_unlocked(id: int) -> bool:
    if id <= 1:
        return true
    return is_level_unlocked((id - 1) * LEVELS_PER_WORLD + 1)


func completed_in_world(id: int) -> int:
    var w := get_world(id)
    if w.is_empty():
        return 0
    var count := 0
    for n in completed_levels:
        if n >= int(w["first_level"]) and n <= int(w["last_level"]):
            count += 1
    return count


# ---------------------------------------------------------------- progress
func highest_unlocked_level() -> int:
    if completed_levels.is_empty():
        return 1
    return mini(int(completed_levels.max()) + 1, TOTAL_LEVELS)


func is_level_unlocked(level: int) -> bool:
    return level >= 1 and level <= highest_unlocked_level()


func is_level_completed(level: int) -> bool:
    return completed_levels.has(level)


func set_last_level(level: int) -> void:
    last_level = clampi(level, 1, TOTAL_LEVELS)
    current_world = get_world_of_level(last_level)
    save_data()


func complete_level(level: int) -> void:
    level_fails.erase("level_%02d" % level)    # a finished level gives 5 fresh lives next time
    if level < 1 or level > TOTAL_LEVELS:
        return
    if level > best_level:      # first time this far: pays for the skins
        coins += COINS_PER_NEW_LEVEL * (level - best_level)
        best_level = level
    if not completed_levels.has(level):
        completed_levels.append(level)
        completed_levels.sort()
    last_level = level
    current_world = get_world_of_level(highest_unlocked_level())
    save_data()


func add_death() -> void:
    total_deaths += 1
    save_data()


func reset_progress() -> void:
    completed_levels.clear()
    total_deaths = 0
    secrets_found.clear()
    level_fails.clear()
    best_level = 0
    selected_character = "red"
    selected_skins.clear()
    owned.clear()
    coins = 0
    xp = 0
    badges.clear()
    best_times.clear()
    level_checkpoints.clear()
    last_level = 0
    current_world = 1
    selected_level = 1
    save_data()


# ---------------------------------------------------------------- save / load
func save_data() -> void:
    var data := {
        "version": SAVE_VERSION,
        "completed_levels": completed_levels,
        "total_deaths": total_deaths,
        "last_level": last_level,
        "current_world": current_world,
        "settings": {
            "music_on": music_on,
            "sound_on": sound_on,
            "vibration_on": vibration_on,
            "language": language,
            "high_quality": high_quality,
        },
        "level_checkpoints": level_checkpoints,
        "best_times": best_times,
        "secrets_found": secrets_found,
        "coins": coins,
        "xp": xp,
        "badges": badges,
        "level_fails": level_fails,
        "best_level": best_level,
        "character": selected_character,
        "skins": selected_skins,
        "owned": owned,
        "controls": {
            "scale": controls_scale,
            "opacity": controls_opacity,
            "layout": control_layout,
        },
    }
    var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
    if f == null:
        push_error("Cannot write save file: %s" % error_string(FileAccess.get_open_error()))
        return
    f.store_string(JSON.stringify(data, "  "))
    f.close()
    data_changed.emit()


func load_data() -> void:
    if not FileAccess.file_exists(SAVE_PATH):
        return
    var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
    if f == null:
        return
    var parsed: Variant = JSON.parse_string(f.get_as_text())
    f.close()
    if typeof(parsed) != TYPE_DICTIONARY:
        push_warning("Save file is corrupted, starting with a fresh save")
        return
    var d: Dictionary = parsed

    completed_levels.clear()
    var raw: Variant = d.get("completed_levels", [])
    if raw is Array:
        for v in raw:
            var n := int(v)
            if n >= 1 and n <= TOTAL_LEVELS and not completed_levels.has(n):
                completed_levels.append(n)
        completed_levels.sort()

    total_deaths = maxi(0, int(d.get("total_deaths", 0)))
    last_level = clampi(int(d.get("last_level", 0)), 0, TOTAL_LEVELS)
    current_world = clampi(int(d.get("current_world", 1)), 1, maxi(1, worlds.size()))

    var s: Variant = d.get("settings", {})
    if s is Dictionary:
        var sd: Dictionary = s
        music_on = bool(sd.get("music_on", true))
        sound_on = bool(sd.get("sound_on", true))
        vibration_on = bool(sd.get("vibration_on", true))
        language = str(sd.get("language", "en"))
        high_quality = bool(sd.get("high_quality", true))

    _load_controls(d.get("controls", {}))

    level_fails.clear()
    var lf: Variant = d.get("level_fails", {})
    if lf is Dictionary:
        for key in lf:
            level_fails[str(key)] = clampi(int(lf[key]), 0, MAX_LIVES - 1)
    var finished: int = 0 if completed_levels.is_empty() else int(completed_levels.max())
    best_level = maxi(finished, int(d.get("best_level", 0)))
    selected_character = str(d.get("character", "red"))
    selected_skins.clear()
    var sk: Variant = d.get("skins", {})
    if sk is Dictionary:
        for key in sk:
            selected_skins[str(key)] = str(sk[key])
    owned.clear()
    var ow: Variant = d.get("owned", [])
    if ow is Array:
        for v in ow:
            owned.append(str(v))

    coins = maxi(0, int(d.get("coins", 0)))
    xp = maxi(0, int(d.get("xp", 0)))
    badges.clear()
    var bg: Variant = d.get("badges", [])
    if bg is Array:
        for v in bg:
            badges.append(str(v))

    secrets_found.clear()
    var sf: Variant = d.get("secrets_found", {})
    if typeof(sf) == TYPE_DICTIONARY:
        var sfd: Dictionary = sf
        for key in sfd:
            if bool(sfd[key]):
                secrets_found[str(key)] = true

    best_times.clear()
    var bt: Variant = d.get("best_times", {})
    if typeof(bt) == TYPE_DICTIONARY:
        var btd: Dictionary = bt
        for key in btd:
            var secs := float(btd[key])
            if secs > 0.0 and secs < 360000.0:
                best_times[str(key)] = secs

    level_checkpoints.clear()
    var lc: Variant = d.get("level_checkpoints", {})
    if typeof(lc) == TYPE_DICTIONARY:
        var lcd: Dictionary = lc
        for key in lcd:
            var idx := int(lcd[key])
            if idx > 0 and idx < 10000:
                level_checkpoints[str(key)] = idx


# ---------------------------------------------------------------- controls settings
func get_control(action: String) -> Dictionary:
    var saved: Variant = control_layout.get(action, null)
    if saved is Dictionary:
        return saved
    var fallback: Dictionary = CONTROL_DEFAULTS[action]
    return fallback


func set_control(action: String, anchor: String, x: float, y: float) -> void:
    control_layout[action] = {"anchor": anchor, "x": x, "y": y}


func set_controls_scale(value: float) -> void:
    controls_scale = clampf(value, CONTROLS_SCALE_MIN, CONTROLS_SCALE_MAX)


func set_controls_opacity(value: float) -> void:
    controls_opacity = clampf(value, CONTROLS_OPACITY_MIN, CONTROLS_OPACITY_MAX)


func reset_controls() -> void:
    control_layout.clear()
    controls_scale = 1.0
    controls_opacity = 0.6
    save_data()


func _load_controls(raw: Variant) -> void:
    if typeof(raw) != TYPE_DICTIONARY:
        return
    var c: Dictionary = raw
    set_controls_scale(float(c.get("scale", 1.0)))
    set_controls_opacity(float(c.get("opacity", 0.6)))
    control_layout.clear()
    var layout: Variant = c.get("layout", {})
    if typeof(layout) != TYPE_DICTIONARY:
        return
    var ld: Dictionary = layout
    for action in CONTROL_ACTIONS:
        var entry: Variant = ld.get(action, null)
        if typeof(entry) != TYPE_DICTIONARY:
            continue
        var e: Dictionary = entry
        var anchor := str(e.get("anchor", "left"))
        if anchor != "left" and anchor != "right":
            continue
        control_layout[action] = {
            "anchor": anchor,
            "x": clampf(float(e.get("x", 100.0)), 0.0, 2400.0),
            "y": clampf(float(e.get("y", 100.0)), 0.0, 1200.0),
        }


# ---------------------------------------------------------------- level checkpoints
func get_checkpoint(key: String) -> int:
    return int(level_checkpoints.get(key, 0))


func set_checkpoint(key: String, index: int) -> void:
    if index <= 0:
        level_checkpoints.erase(key)
    else:
        level_checkpoints[key] = index
    save_data()


# ---------------------------------------------------------------- best times
func get_best_time(level: int) -> float:
    return float(best_times.get(str(level), 0.0))


## Stores the time if it is the first one or faster than the old record. Returns true if stored.
func record_time(level: int, seconds: float) -> bool:
    var key := str(level)
    var old := float(best_times.get(key, 0.0))
    if old <= 0.0 or seconds < old:
        best_times[key] = snappedf(seconds, 0.01)
        save_data()
        return true
    return false


# ---------------------------------------------------------------- secrets
func has_secret(level: int) -> bool:
    return secrets_found.has(str(level))


## Returns true if this is the first time the secret of the level is found.
func mark_secret(level: int) -> bool:
    var key := str(level)
    if secrets_found.has(key):
        return false
    secrets_found[key] = true
    save_data()
    return true


func secret_level_open() -> bool:
    for n in SECRET_SOURCES:
        if not has_secret(n):
            return false
    return true


# ---------------------------------------------------------------- lives
## Every level has its own 5 lives. Failing keeps the count for that level only.
func lives_left(level: int) -> int:
    return MAX_LIVES - int(level_fails.get("level_%02d" % level, 0))


## Takes one life of this level. At zero the run starts over from level 1 and true is
## returned. Characters, skins, coins, badges, stars and best times are kept.
func lose_life(level: int) -> bool:
    if lives_left(level) > 1:
        level_fails["level_%02d" % level] = MAX_LIVES - lives_left(level) + 1
        save_data()
        return false
    level_fails.clear()
    completed_levels.clear()
    level_checkpoints.clear()
    last_level = 0
    current_world = 1
    selected_level = 1
    save_data()
    return true


# ---------------------------------------------------------------- characters (Phase 9)
func is_unlocked(key: String, rule: Dictionary) -> bool:
    match str(rule.get("type", "free")):
        "free":
            return true
        "level":
            return best_level >= int(rule.get("value", 0))
        "boss":
            return badges.has(str(rule.get("value", "")))
        "stars":
            return secrets_found.size() >= int(rule.get("value", 0))
        "coins":
            return owned.has(key)
    return false


func buy(key: String, price: int) -> void:
    if owned.has(key) or coins < price:
        return
    coins -= price
    owned.append(key)
    save_data()


func selected_skin(character_id: String) -> String:
    return str(selected_skins.get(character_id, "classic"))


func select_look(character_id: String, skin_id: String) -> void:
    selected_character = character_id
    selected_skins[character_id] = skin_id
    save_data()


# ---------------------------------------------------------------- boss rewards
## Pays coins, XP and the badge once per boss. Returns true if it was paid now.
func claim_boss_reward(reward: Dictionary) -> bool:
    var badge := str(reward.get("badge", ""))
    if badge == "" or badges.has(badge):
        return false
    badges.append(badge)
    coins += int(reward.get("coins", 0))
    xp += int(reward.get("xp", 0))
    save_data()
    return true


# ---------------------------------------------------------------- difficulty + world themes
func difficulty_name(level: int) -> String:
    for e in difficulty_curve:
        if level >= int(e["from"]) and level <= int(e["to"]):
            return str(e["name"])
    return ""


## Colours, ambient effect and music of a world. World 0 (test rooms) uses the neutral theme.
func get_world_theme(id: int) -> Dictionary:
    var out: Dictionary = DEFAULT_THEME.duplicate()
    var t: Variant = get_world(id).get("theme", null)
    if t is Dictionary:
        out.merge(t, true)
    return out
