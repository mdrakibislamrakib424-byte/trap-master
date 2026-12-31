extends Node
## Global game state and local save system.
## Phase 12: safe saving (write to a temp file, check it, keep the last good copy as .bak),
## automatic recovery from a damaged save, statistics, accessibility settings,
## local backup and backup codes.

signal data_changed

const SAVE_PATH := "user://trap_master_save.json"
const SAVE_BACKUP_PATH := "user://trap_master_save.bak"        # last good copy, used if the save is damaged
const SAVE_TMP_PATH := "user://trap_master_save.tmp"
const SAVE_CORRUPT_PATH := "user://trap_master_save.corrupt"   # a damaged save is kept here, never deleted
const LOCAL_BACKUP_PATH := "user://trap_master_backup.json"    # made by the player (Settings > Backup)
const SAFETY_BACKUP_PATH := "user://trap_master_safety.json"   # made automatically before reset / restore
const SAVE_MAGIC := "TMSAVE2"
const BACKUP_CODE_PREFIX := "TM2"
const AUTOSAVE_SECONDS := 20.0
const WORLDS_PATH := "res://data/worlds.json"
const SAVE_VERSION := 2
const ReplayStore = preload("res://scripts/replay/replay_store.gd")
const LEVELS_PER_WORLD := 20
const TOTAL_LEVELS := 110
const SECRET_LEVEL := 111              # bonus level outside the 110 (101-110 are the "hard" world 6)
const MAX_LIVES := 100                  # per level; 100 fails in one level send the player back to level 1
const COINS_PER_NEW_LEVEL := 25
const SECRET_SOURCES := [33, 39]       # their stars open the secret level (the old levels 13 and 19, now numbers 33 and 39)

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
var premium := false                     # "no ads" plan bought: only one ad after each finished level
var ad_lock_level: int = 0                 # a level left after 5 deaths without watching the ad: locked until an ad is watched
var level_fails: Dictionary = {}         # "level_06" -> lives lost in that level, until it is finished
var best_level: int = 0                  # highest level ever finished (kept after a game over)
var selected_character: String = "red"
var selected_skins: Dictionary = {}      # character id -> skin id
var owned: Array = []                    # things bought with coins ("character:skin")
var last_level: int = 0          # 0 = never played
var current_world: int = 1
var selected_level: int = 1      # level the game scene should load
var tutorial_done: bool = false  # Phase 12: the practice course was finished (or skipped)

# Statistics (Phase 12). Counted in real levels only, never in the test rooms.
var play_seconds: float = 0.0
var jump_count: int = 0
var dash_count: int = 0
var trap_escapes: int = 0        # traps that went off while the player still reached the exit
var current_streak: int = 0      # levels in a row finished without a single death
var best_streak: int = 0
var flawless_levels: int = 0

# Settings
var music_on: bool = true
var sound_on: bool = true
var music_volume: float = 1.0    # Phase 11: 0.0 - 1.0, separate from the ON/OFF switches
var sfx_volume: float = 1.0
var vibration_on: bool = true
var language: String = "en"
const QUALITY_LOW := 0           # no scenery, lights or effects
const QUALITY_MEDIUM := 1        # scenery, weather, flashes and confetti, no lights or shadows
const QUALITY_HIGH := 2          # everything
var quality: int = QUALITY_HIGH
## Compatibility switch used by Phase 10 code: true from MEDIUM up.
var high_quality: bool:
    get:
        return quality >= QUALITY_MEDIUM
    set(value):
        quality = QUALITY_HIGH if value else QUALITY_LOW
# Phase 15: ghosts and death marks (replay system)
const GHOST_OFF := 0
const GHOST_BEST := 1
const GHOST_LAST := 2
const GHOST_BOTH := 3
const GHOST_NAMES := ["OFF", "BEST", "LAST", "BOTH"]
var ghost_mode: int = GHOST_BOTH    # which ghosts are drawn during a level
var death_marks: bool = true        # skulls where the player died before
var live_compare: bool = true       # "BEST +0.4s" in the HUD: time difference to the best run

var reduce_shake: bool = false   # Phase 12 accessibility: no camera shake
var reduce_flash: bool = false   # Phase 12 accessibility: no full screen flashes
var color_friendly: bool = false # Phase 12 accessibility: colour-blind safe colours + shapes
var fullscreen: bool = false     # desktop / browser only, phones are always full screen

# Save system state
var load_status: String = "new"  # new, ok, restored (from .bak), damaged (started fresh)
var _dirty := false
var _autosave_left := AUTOSAVE_SECONDS

# Controls settings
var controls_scale: float = 1.0
var controls_opacity: float = 0.6
var control_layout: Dictionary = {}     # action -> {"anchor", "x", "y"}; missing = default
var controls_return_scene: String = "res://scenes/main_menu.tscn"


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS     # keeps autosaving while the game is paused
    _load_worlds()
    load_data()
    apply_display()


func _process(delta: float) -> void:
    if not _dirty:
        return
    _autosave_left -= delta
    if _autosave_left <= 0.0:
        save_data()


## Writes the save now if counters (jumps, play time) changed since the last save.
func flush() -> void:
    if _dirty:
        save_data()


## Counters (jumps, play time ...) change many times a second, so they are only marked as
## "dirty" and written by the autosave, when the app goes to the background or on any save.
func _notification(what: int) -> void:
    if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT \
            or what == NOTIFICATION_WM_CLOSE_REQUEST:
        if _dirty:
            save_data()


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
    for i in range(1, 7):
        out.append({
            "id": i,
            "name": "World %d" % i,
            "short": "W%d" % i,
            "subtitle": "",
            "first_level": (i - 1) * LEVELS_PER_WORLD + 1,
            "last_level": mini(i * LEVELS_PER_WORLD, TOTAL_LEVELS),
            "color": "#ffffff",
        })
    return out


## How many levels a world has (world 6 has ten, the others twenty).
func world_size(id: int) -> int:
    var w := get_world(id)
    if w.is_empty():
        return LEVELS_PER_WORLD
    return int(w["last_level"]) - int(w["first_level"]) + 1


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


## TEST SWITCH: true = every level is open (for testing). Set it to false to lock levels again like a real game.
const TEST_UNLOCK_ALL := true


func is_level_unlocked(level: int) -> bool:
    if TEST_UNLOCK_ALL:
        return level >= 1 and level <= TOTAL_LEVELS
    return level >= 1 and level <= highest_unlocked_level()


func is_level_completed(level: int) -> bool:
    return completed_levels.has(level)


func set_last_level(level: int) -> void:
    last_level = clampi(level, 1, TOTAL_LEVELS)
    current_world = get_world_of_level(last_level)
    save_data()


func complete_level(level: int) -> void:
    level_fails.erase("level_%02d" % level)    # a finished level gives fresh lives next time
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
    current_streak = 0
    save_data()


# ---------------------------------------------------------------- statistics (Phase 12)
func note_jump() -> void:
    jump_count += 1
    _dirty = true


func note_dash() -> void:
    dash_count += 1
    _dirty = true


func add_play_time(seconds: float) -> void:
    if seconds <= 0.0 or seconds > 5.0:     # a long frame (app in the background) is not play time
        return
    play_seconds += seconds
    _dirty = true


## Called when a real level is finished. `deaths` = deaths in that run, `escapes` = traps that
## went off while the player still made it.
func note_level_finished(deaths: int, escapes: int) -> void:
    trap_escapes += maxi(0, escapes)
    if deaths <= 0:
        flawless_levels += 1
        current_streak += 1
        best_streak = maxi(best_streak, current_streak)
    else:
        current_streak = 0


## Fastest finished level: [level, seconds], or an empty array if there is none.
func fastest_level() -> Array:
    var best: Array = []
    for key in best_times:
        var secs := float(best_times[key])
        if secs > 0.0 and (best.is_empty() or secs < float(best[1])):
            best = [int(key), secs]
    return best


func format_time(seconds: float) -> String:
    return "%02d:%04.1f" % [int(seconds / 60.0), fmod(seconds, 60.0)]


func format_duration(seconds: float) -> String:
    var total := int(seconds)
    var h := floori(total / 3600.0)
    var m := floori((total % 3600) / 60.0)
    var sec := total % 60
    if h > 0:
        return "%dh %02dm" % [h, m]
    if m > 0:
        return "%dm %02ds" % [m, sec]
    return "%ds" % sec


func reset_progress() -> void:
    _write_text(SAFETY_BACKUP_PATH, _encode_save(_build_save_dict()))     # an accidental reset can be undone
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
    play_seconds = 0.0
    jump_count = 0
    dash_count = 0
    trap_escapes = 0
    current_streak = 0
    best_streak = 0
    flawless_levels = 0
    tutorial_done = false
    var records: Variant = _mode_records()
    if records != null:
        records.reset_all()
    ReplayStore.clear_all()          # Phase 15: ghosts and death marks belong to the progress
    save_data()


# ---------------------------------------------------------------- display (Phase 12)
## Applies the screen settings. Phones are always full screen, so this only matters on a PC or
## in a browser.
func apply_display() -> void:
    if OS.has_feature("android") or OS.has_feature("ios") or DisplayServer.get_name() == "headless":
        return
    var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
    if DisplayServer.window_get_mode() != mode:
        DisplayServer.window_set_mode(mode)


func is_phone() -> bool:
    return OS.has_feature("android") or OS.has_feature("ios")


# ---------------------------------------------------------------- effects by graphics quality
## Weather, scenery, flashes and confetti.
func fx_scenery() -> bool:
    return quality >= QUALITY_MEDIUM


## Lights, glows, shadows and the vignette: the most expensive effects, HIGH only.
func fx_lights() -> bool:
    return quality >= QUALITY_HIGH


## Camera shake: off on LOW graphics and when the player asked for less motion.
func fx_shake() -> bool:
    return quality >= QUALITY_MEDIUM and not reduce_shake


## Full screen colour flashes: off on LOW graphics and for players who are sensitive to flashing.
func fx_flash() -> bool:
    return quality >= QUALITY_MEDIUM and not reduce_flash


## Colour-blind friendly palette (Phase 12): danger turns bright orange, "good" things turn blue,
## so nothing depends on telling red from green. The alpha of the colour is kept.
func danger_color(normal: Color) -> Color:
    if not color_friendly:
        return normal
    return Color(Color("ff9f1c"), normal.a)


func safe_color(normal: Color) -> Color:
    if not color_friendly:
        return normal
    return Color.from_hsv(0.58, 0.75, maxf(normal.v, 0.55), normal.a)


# ---------------------------------------------------------------- save / load
## Phase 13 (rewards, achievements, daily challenge) keeps its own save file. Its state is also
## put into every backup, so a restore brings both back together.
func _phase13() -> Node:
    return get_node_or_null("/root/Phase13")


## Phase 14 (game modes) keeps its records in its own file too (ModeRecords). They are put into
## every backup as well. The script is loaded when needed, so GameData does not depend on it.
const MODE_RECORDS_PATH := "res://scripts/modes/mode_records.gd"


func _mode_records() -> Variant:
    if not ResourceLoader.exists(MODE_RECORDS_PATH):
        return null
    return load(MODE_RECORDS_PATH)


func _build_save_dict() -> Dictionary:
    var out := _build_main_dict()
    var p13 := _phase13()
    if p13 != null:
        out["phase13"] = p13.call("export_state")
    var records: Variant = _mode_records()
    if records != null:
        out["modes"] = records.export_dict()
    return out


func _build_main_dict() -> Dictionary:
    return {
        "version": SAVE_VERSION,
        "saved_unix": int(Time.get_unix_time_from_system()),
        "completed_levels": completed_levels,
        "total_deaths": total_deaths,
        "last_level": last_level,
        "current_world": current_world,
        "tutorial_done": tutorial_done,
        "settings": {
            "music_on": music_on,
            "sound_on": sound_on,
            "music_volume": music_volume,
            "sfx_volume": sfx_volume,
            "vibration_on": vibration_on,
            "language": language,
            "quality": quality,
            "reduce_shake": reduce_shake,
            "reduce_flash": reduce_flash,
            "color_friendly": color_friendly,
            "fullscreen": fullscreen,
            "ghost_mode": ghost_mode,
            "death_marks": death_marks,
            "live_compare": live_compare,
        },
        "stats": {
            "play_seconds": snappedf(play_seconds, 0.1),
            "jumps": jump_count,
            "dashes": dash_count,
            "trap_escapes": trap_escapes,
            "current_streak": current_streak,
            "best_streak": best_streak,
            "flawless_levels": flawless_levels,
        },
        "level_checkpoints": level_checkpoints,
        "best_times": best_times,
        "secrets_found": secrets_found,
        "coins": coins,
        "xp": xp,
        "badges": badges,
        "level_fails": level_fails,
        "ad_lock_level": ad_lock_level,
        "premium": premium,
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


## File format: the first line holds a check sum of the rest, so a half-written or damaged file
## is noticed. Older saves (plain JSON) are still read.
func _encode_save(data: Dictionary) -> String:
    var body := JSON.stringify(data, "  ")
    return "%s %s\n%s" % [SAVE_MAGIC, body.md5_text(), body]


## Returns the save as a Dictionary, or an empty Dictionary if the text is damaged.
func _decode_save(text: String) -> Dictionary:
    var body := text
    if text.begins_with(SAVE_MAGIC + " "):
        var nl := text.find("\n")
        if nl < 0:
            return {}
        var want := text.substr(SAVE_MAGIC.length() + 1, nl - SAVE_MAGIC.length() - 1).strip_edges()
        body = text.substr(nl + 1)
        if body.md5_text() != want:
            return {}
    var parsed: Variant = JSON.parse_string(body)
    if typeof(parsed) != TYPE_DICTIONARY:
        return {}
    var d: Dictionary = parsed
    if not d.has("version") or not d.has("completed_levels"):
        return {}
    return d


func _read_text(path: String) -> String:
    if not FileAccess.file_exists(path):
        return ""
    var f := FileAccess.open(path, FileAccess.READ)
    if f == null:
        return ""
    var text := f.get_as_text()
    f.close()
    return text


func _write_text(path: String, text: String) -> bool:
    var f := FileAccess.open(path, FileAccess.WRITE)
    if f == null:
        return false
    f.store_string(text)
    f.flush()
    f.close()
    return true


func _read_valid(path: String) -> Dictionary:
    return _decode_save(_read_text(path))


## The new save is written to a temp file and checked before it replaces the old one, and the old
## one (if it was good) becomes the .bak copy. A crash or a full disk can never leave the player
## without a readable save.
func save_data() -> void:
    _dirty = false
    _autosave_left = AUTOSAVE_SECONDS
    var text := _encode_save(_build_save_dict())
    if not _write_text(SAVE_TMP_PATH, text) or _decode_save(_read_text(SAVE_TMP_PATH)).is_empty():
        push_error("Cannot write the save file safely: %s" % error_string(FileAccess.get_open_error()))
        return
    if FileAccess.file_exists(SAVE_PATH) and not _read_valid(SAVE_PATH).is_empty():
        DirAccess.copy_absolute(SAVE_PATH, SAVE_BACKUP_PATH)
    var err := DirAccess.rename_absolute(SAVE_TMP_PATH, SAVE_PATH)
    if err != OK:      # some systems cannot rename over a file: write it directly instead
        if not _write_text(SAVE_PATH, text):
            push_error("Cannot write the save file: %s" % error_string(err))
            return
    data_changed.emit()


func load_data() -> void:
    load_status = "new"
    if not FileAccess.file_exists(SAVE_PATH) and not FileAccess.file_exists(SAVE_BACKUP_PATH):
        return
    var d := _read_valid(SAVE_PATH)
    if not d.is_empty():
        _apply_save(d)
        load_status = "ok"
        return
    push_warning("Save file is damaged, trying the backup copy")
    if FileAccess.file_exists(SAVE_PATH):
        DirAccess.copy_absolute(SAVE_PATH, SAVE_CORRUPT_PATH)      # keep it, so it can be inspected
    d = _read_valid(SAVE_BACKUP_PATH)
    if not d.is_empty():
        _apply_save(d)
        load_status = "restored"
        save_data()
        return
    load_status = "damaged"


func _num_int(d: Dictionary, key: String, fallback: int, lo: int, hi: int) -> int:
    var v: Variant = d.get(key, fallback)
    if typeof(v) != TYPE_INT and typeof(v) != TYPE_FLOAT:
        return fallback
    return clampi(int(v), lo, hi)


func _num_float(d: Dictionary, key: String, fallback: float, lo: float, hi: float) -> float:
    var v: Variant = d.get(key, fallback)
    if typeof(v) != TYPE_INT and typeof(v) != TYPE_FLOAT:
        return fallback
    return clampf(float(v), lo, hi)


func _flag(d: Dictionary, key: String, fallback: bool) -> bool:
    var v: Variant = d.get(key, fallback)
    if typeof(v) == TYPE_BOOL:
        return v
    return fallback


## Reads every value of a save dictionary, with limits, so a hand-edited or old save can never
## put the game in an impossible state.
func _apply_save(d: Dictionary) -> void:
    completed_levels.clear()
    var raw: Variant = d.get("completed_levels", [])
    if raw is Array:
        for v in raw:
            var n := int(v)
            if n >= 1 and n <= TOTAL_LEVELS and not completed_levels.has(n):
                completed_levels.append(n)
        completed_levels.sort()

    total_deaths = _num_int(d, "total_deaths", 0, 0, 2000000000)
    last_level = _num_int(d, "last_level", 0, 0, TOTAL_LEVELS)
    current_world = _num_int(d, "current_world", 1, 1, maxi(1, worlds.size()))
    tutorial_done = _flag(d, "tutorial_done", false)

    var s: Variant = d.get("settings", {})
    if s is Dictionary:
        var sd: Dictionary = s
        music_on = _flag(sd, "music_on", true)
        sound_on = _flag(sd, "sound_on", true)
        music_volume = _num_float(sd, "music_volume", 1.0, 0.0, 1.0)
        sfx_volume = _num_float(sd, "sfx_volume", 1.0, 0.0, 1.0)
        vibration_on = _flag(sd, "vibration_on", true)
        language = str(sd.get("language", "en"))
        if sd.has("quality"):
            quality = _num_int(sd, "quality", QUALITY_HIGH, QUALITY_LOW, QUALITY_HIGH)
        else:                                       # saves of version 1 only had High Graphics ON/OFF
            quality = QUALITY_HIGH if _flag(sd, "high_quality", true) else QUALITY_LOW
        reduce_shake = _flag(sd, "reduce_shake", false)
        reduce_flash = _flag(sd, "reduce_flash", false)
        color_friendly = _flag(sd, "color_friendly", false)
        fullscreen = _flag(sd, "fullscreen", false)
        ghost_mode = _num_int(sd, "ghost_mode", GHOST_BOTH, GHOST_OFF, GHOST_BOTH)
        death_marks = _flag(sd, "death_marks", true)
        live_compare = _flag(sd, "live_compare", true)

    var st: Variant = d.get("stats", {})
    if st is Dictionary:
        var std: Dictionary = st
        play_seconds = _num_float(std, "play_seconds", 0.0, 0.0, 3.0e8)
        jump_count = _num_int(std, "jumps", 0, 0, 2000000000)
        dash_count = _num_int(std, "dashes", 0, 0, 2000000000)
        trap_escapes = _num_int(std, "trap_escapes", 0, 0, 2000000000)
        best_streak = _num_int(std, "best_streak", 0, 0, 100000)
        current_streak = mini(_num_int(std, "current_streak", 0, 0, 100000), best_streak)
        flawless_levels = _num_int(std, "flawless_levels", 0, 0, 2000000000)

    _load_controls(d.get("controls", {}))

    ad_lock_level = _num_int(d, "ad_lock_level", 0, 0, 1000)
    premium = bool(d.get("premium", false))
    level_fails.clear()
    var lf: Variant = d.get("level_fails", {})
    if lf is Dictionary:
        for key in lf:
            level_fails[str(key)] = clampi(int(lf[key]), 0, MAX_LIVES - 1)
    var finished: int = 0 if completed_levels.is_empty() else int(completed_levels.max())
    best_level = maxi(finished, _num_int(d, "best_level", 0, 0, TOTAL_LEVELS))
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

    coins = _num_int(d, "coins", 0, 0, 2000000000)
    xp = _num_int(d, "xp", 0, 0, 2000000000)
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
                var found_key := str(key)
                if found_key == "13" or found_key == "19":      # saved before the levels moved up by 20
                    found_key = str(int(found_key) + 20)
                secrets_found[found_key] = true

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


# ---------------------------------------------------------------- backup + restore (Phase 12)
## Short summary of a save (for the Backup screen): {levels, coins, play_seconds, saved_unix}.
func summarize_save(d: Dictionary) -> Dictionary:
    var out := {"levels": 0, "coins": 0, "play_seconds": 0.0, "saved_unix": 0}
    var cl: Variant = d.get("completed_levels", [])
    if cl is Array:
        out["levels"] = (cl as Array).size()
    out["coins"] = _num_int(d, "coins", 0, 0, 2000000000)
    out["saved_unix"] = _num_int(d, "saved_unix", 0, 0, 4000000000)
    var st: Variant = d.get("stats", {})
    if st is Dictionary:
        out["play_seconds"] = _num_float(st, "play_seconds", 0.0, 0.0, 3.0e8)
    return out


func format_unix(unix: int) -> String:
    if unix <= 0:
        return "-"
    var bias: int = int(Time.get_time_zone_from_system().get("bias", 0))
    return Time.get_datetime_string_from_unix_time(unix + bias * 60, true)


## A copy of the save inside the app's own storage. Returns true on success.
func create_local_backup() -> bool:
    save_data()
    return _write_text(LOCAL_BACKUP_PATH, _encode_save(_build_save_dict()))


func local_backup_info() -> Dictionary:
    var d := _read_valid(LOCAL_BACKUP_PATH)
    if d.is_empty():
        return {}
    return summarize_save(d)


func restore_local_backup() -> bool:
    var d := _read_valid(LOCAL_BACKUP_PATH)
    if d.is_empty():
        return false
    return _restore_from_dict(d)


func safety_backup_info() -> Dictionary:
    var d := _read_valid(SAFETY_BACKUP_PATH)
    if d.is_empty():
        return {}
    return summarize_save(d)


func restore_safety_backup() -> bool:
    var d := _read_valid(SAFETY_BACKUP_PATH)
    if d.is_empty():
        return false
    return _restore_from_dict(d)


func _restore_from_dict(d: Dictionary) -> bool:
    _write_text(SAFETY_BACKUP_PATH, _encode_save(_build_save_dict()))
    _apply_save(d)
    var p13 := _phase13()
    if p13 != null:
        var saved: Variant = d.get("phase13", {})
        p13.call("import_from_backup", saved if saved is Dictionary else {})
    # A backup made before Phase 14 has no mode records: the current ones are kept then.
    var modes_saved: Variant = d.get("modes", null)
    if modes_saved is Dictionary:
        var records: Variant = _mode_records()
        if records != null:
            records.import_dict(modes_saved)
    save_data()
    return true


## A text the player can copy and keep anywhere (notes, chat, e-mail) to move the progress to
## another phone. Format: TM2.<size>.<base64 of the deflated save file>.
func make_backup_code() -> String:
    save_data()
    var bytes := _encode_save(_build_save_dict()).to_utf8_buffer()
    var packed := bytes.compress(FileAccess.COMPRESSION_DEFLATE)
    return "%s.%d.%s" % [BACKUP_CODE_PREFIX, bytes.size(), Marshalls.raw_to_base64(packed)]


## Returns {"ok": bool, "error": String, "info": Dictionary}. With apply = false nothing is changed:
## the code is only checked (used for the confirmation screen).
func restore_from_code(code: String, apply: bool = true) -> Dictionary:
    var clean := code.strip_edges().replace("\n", "").replace(" ", "")
    var parts := clean.split(".", false, 2)
    if parts.size() != 3 or parts[0] != BACKUP_CODE_PREFIX or not parts[1].is_valid_int():
        return {"ok": false, "error": "This is not a TRAP MASTER backup code."}
    var size := int(parts[1])
    if size <= 0 or size > 2000000:
        return {"ok": false, "error": "This backup code is damaged."}
    var packed := Marshalls.base64_to_raw(parts[2])
    if packed.is_empty():
        return {"ok": false, "error": "This backup code is damaged."}
    var bytes := packed.decompress(size, FileAccess.COMPRESSION_DEFLATE)
    if bytes.size() != size:
        return {"ok": false, "error": "This backup code is damaged."}
    var d := _decode_save(bytes.get_string_from_utf8())
    if d.is_empty():
        return {"ok": false, "error": "This backup code is damaged."}
    var info := summarize_save(d)
    if apply:
        _restore_from_dict(d)
    return {"ok": true, "error": "", "info": info}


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
    var p13 := _phase13()
    if p13 != null and bool(p13.call("has_bonus", "secret_level")):     # Phase 13 reward (player level 15)
        return true
    for n in SECRET_SOURCES:
        if not has_secret(n):
            return false
    return true


# ---------------------------------------------------------------- lives
func set_premium(on: bool) -> void:
    premium = on
    save_data()


## A level can be locked by the ad rule (5 deaths, ad not watched). Watching an ad opens it again.
func set_ad_lock(level: int) -> void:
    ad_lock_level = level
    save_data()


## Every level has its own MAX_LIVES lives. Failing keeps the count for that level only.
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
