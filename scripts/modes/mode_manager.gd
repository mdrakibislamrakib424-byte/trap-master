extends RefCounted
## Phase 14: the game modes. Registry (data/modes.json), unlock rules, scene paths and the
## state of the run that is in progress (speedrun, endless, boss rush).
##
## Only static functions: there is no autoload and project.godot is not touched.
## The run state lives here (not in a scene), because a world run or a boss rush goes through
## several scenes. Scenes read it with run_state() and change it only through the functions below.

const BossFactory = preload("res://scripts/bosses/boss_factory.gd")
const CustomLevels = preload("res://scripts/modes/custom_levels.gd")

const MODES_DATA := "res://data/modes.json"
const SCENE_MODES := "res://scenes/modes.tscn"
const SCENE_SPEEDRUN := "res://scenes/speedrun_level.tscn"
const SCENE_ENDLESS := "res://scenes/endless.tscn"
const SCENE_BOSS_RUSH := "res://scenes/boss_rush.tscn"
const SCENE_CUSTOM := "res://scenes/custom_level.tscn"

const ADVENTURE := "adventure"
const SPEEDRUN := "speedrun"
const ENDLESS := "endless"
const BOSS_RUSH := "boss_rush"
const CUSTOM := "custom"

static var _modes: Array = []
static var _config: Dictionary = {}
static var _loaded: bool = false
static var _run: Dictionary = {}
static var _debug_unlock: bool = false
static var _last_mode: String = "adventure"


# ---------------------------------------------------------------- data
static func _defaults(section: String) -> Dictionary:
    match section:
        "speedrun":
            return {"rewards": {"world_first": {"coins": 150, "xp": 300}, "level_first": {"coins": 10, "xp": 20}}}
        "endless":
            return {"start_lives": 3, "max_lives": 5, "checkpoint_every": 4, "px_per_meter": 50, "ramp_sections": 5,
                    "ahead_px": 3400, "behind_px": 1700, "rewards": []}
        "boss_rush":
            return {"order": ["root_golem", "sand_pharaoh", "magma_titan", "frost_queen", "devil_king"],
                    "start_lives": 5, "max_lives": 5, "heal_between": 1,
                    "rewards": {"boss": {"coins": 40, "xp": 80}, "clear": {"badge": "boss_rush_master", "coins": 500, "xp": 1000}},
                    "hints": {}}
    return {}


static func _fallback_modes() -> Array:
    var out: Array = []
    var names := {"adventure": "ADVENTURE", "speedrun": "SPEEDRUN", "endless": "ENDLESS", "boss_rush": "BOSS RUSH", "custom": "CUSTOM LEVELS"}
    for id in names:
        out.append({"id": id, "name": names[id], "tagline": "", "description": "", "color": "#ffffff",
                "available": true, "unlock": {"type": "free"}, "locked_text": ""})
    return out


static func _load() -> void:
    if _loaded:
        return
    _loaded = true
    _modes = []
    _config = {}
    var parsed: Variant = null
    if FileAccess.file_exists(MODES_DATA):
        parsed = JSON.parse_string(FileAccess.get_file_as_string(MODES_DATA))
    if parsed is Dictionary:
        var d: Dictionary = parsed
        _config = d
        var list: Variant = d.get("modes", [])
        if list is Array:
            for m in list:
                if m is Dictionary and (m as Dictionary).has("id"):
                    _modes.append(m)
    else:
        push_warning("ModeManager: %s is missing or invalid, using built-in defaults" % MODES_DATA)
    if _modes.is_empty():
        _modes = _fallback_modes()


static func modes() -> Array:
    _load()
    return _modes


static func mode(id: String) -> Dictionary:
    _load()
    for m in _modes:
        if str((m as Dictionary).get("id", "")) == id:
            return m
    return {}


## Settings of one mode ("speedrun", "endless", "boss_rush"): the file values on top of the built-in defaults.
static func config(section: String) -> Dictionary:
    _load()
    var out: Dictionary = _defaults(section)
    var over: Variant = _config.get(section, {})
    if over is Dictionary:
        out.merge(over, true)
    return out


static func rewards_enabled() -> bool:
    _load()
    return bool(_config.get("rewards_enabled", true))


## Pays a one-time reward through the adventure save (badge ids are paid once). False when
## rewards are switched off, the badge was paid before or the reward system is not there.
static func pay(badge: String, coins: int, xp: int) -> bool:
    if not rewards_enabled() or badge == "":
        return false
    if not GameData.has_method("claim_boss_reward"):
        return false
    return bool(GameData.call("claim_boss_reward", {"badge": badge, "coins": coins, "xp": xp}))


# ---------------------------------------------------------------- unlocking
static func is_available(id: String) -> bool:
    return bool(mode(id).get("available", true))


static func is_unlocked(id: String) -> bool:
    var m := mode(id)
    if m.is_empty() or not bool(m.get("available", true)):
        return false
    if _debug_unlock and OS.is_debug_build():
        return true
    var rule: Dictionary = {"type": "free"}
    var r: Variant = m.get("unlock", null)
    if r is Dictionary:
        rule = r
    return GameData.is_unlocked(id, rule)


static func locked_text(id: String) -> String:
    return str(mode(id).get("locked_text", "Locked."))


static func set_debug_unlock(on: bool) -> void:
    _debug_unlock = on and OS.is_debug_build()


static func debug_unlock_on() -> bool:
    return _debug_unlock


static func mode_color(id: String) -> Color:
    return Color.html(str(mode(id).get("color", "#ffffff")))


## Readable name of a boss ("Root Golem"), the id when it is unknown.
static func boss_name(id: String) -> String:
    var n := BossFactory.display_name(id)
    return n if n != "" else id


## The mode that was played last: the Game Modes screen opens on it.
static func last_mode() -> String:
    return _last_mode


static func open_modes() -> void:
    SceneManager.change_scene(SCENE_MODES)


# ---------------------------------------------------------------- the run in progress
## The state of the current run. The same Dictionary object for the whole run.
static func run_state() -> Dictionary:
    return _run


static func clear_run() -> void:
    _run.clear()


static func has_run(kind: String) -> bool:
    return not _run.is_empty() and str(_run.get("mode", "")) == kind


# ---------------------------------------------------------------- speedrun
## The built levels of a world, in order.
static func speedrun_levels(world: int) -> Array:
    var out: Array = []
    var w: Dictionary = GameData.get_world(world)
    if w.is_empty():
        return out
    for n in range(int(w["first_level"]), int(w["last_level"]) + 1):
        if SceneManager.level_exists(n):
            out.append(n)
    return out


static func level_run_available(level: int) -> bool:
    return level >= 1 and level <= GameData.TOTAL_LEVELS and SceneManager.level_exists(level) and GameData.is_level_unlocked(level)


## A world run needs the world to be unlocked and every built level of it to be finished.
static func world_run_available(world: int) -> bool:
    if not GameData.is_world_unlocked(world):
        return false
    var levels := speedrun_levels(world)
    if levels.is_empty():
        return false
    for n in levels:
        if not GameData.is_level_completed(int(n)):
            return false
    return true


## Sets the run up without opening a scene (used by the buttons and by the smoke test).
## world = 0 is a single level run.
static func prepare_speedrun(levels: Array, world: int) -> bool:
    if levels.is_empty():
        return false
    _run.clear()
    _run["mode"] = SPEEDRUN
    _run["scope"] = "world" if world > 0 else "level"
    _run["world"] = world
    _run["levels"] = levels.duplicate()
    _run["index"] = 0
    _run["base_time"] = 0.0       # time of the levels already finished
    _run["level_time"] = 0.0      # time in the level that is open now
    _run["deaths"] = 0
    _run["splits"] = {}           # level number (text) -> seconds
    GameData.selected_level = int(levels[0])
    return true


static func start_speedrun_level(level: int) -> void:
    if level_run_available(level) and prepare_speedrun([level], 0):
        _last_mode = SPEEDRUN
        SceneManager.change_scene(SCENE_SPEEDRUN)


static func start_speedrun_world(world: int) -> void:
    if world_run_available(world) and prepare_speedrun(speedrun_levels(world), world):
        _last_mode = SPEEDRUN
        SceneManager.change_scene(SCENE_SPEEDRUN)


## Starts the same speedrun again (result window: TRY AGAIN).
static func retry_speedrun() -> void:
    var levels: Array = _run.get("levels", [])
    var world := int(_run.get("world", 0))
    if prepare_speedrun(levels, world):
        SceneManager.change_scene(SCENE_SPEEDRUN)


## Moves a world run on to its next level. False when there is none.
static func advance_speedrun() -> bool:
    var levels: Array = _run.get("levels", [])
    var next_index := int(_run.get("index", 0)) + 1
    if next_index >= levels.size():
        return false
    _run["index"] = next_index
    _run["level_time"] = 0.0
    GameData.selected_level = int(levels[next_index])
    SceneManager.change_scene(SCENE_SPEEDRUN)
    return true


# ---------------------------------------------------------------- endless
static func _new_seed() -> int:
    var mixed := int(Time.get_unix_time_from_system()) * 7919 + int(Time.get_ticks_usec())
    return absi(mixed) % 1000000000 + 1


## run_seed = 0 picks a new random seed. The same seed always builds the same course.
static func prepare_endless(run_seed: int) -> void:
    _run.clear()
    _run["mode"] = ENDLESS
    _run["seed"] = run_seed if run_seed > 0 else _new_seed()


static func start_endless(run_seed: int = 0) -> void:
    prepare_endless(run_seed)
    _last_mode = ENDLESS
    SceneManager.change_scene(SCENE_ENDLESS)


# ---------------------------------------------------------------- boss rush
## The bosses of the rush that really exist in data/bosses.json.
static func boss_rush_order() -> Array:
    var out: Array = []
    var order: Variant = config("boss_rush").get("order", [])
    if order is Array:
        for id in order:
            if not BossFactory.definition(str(id)).is_empty():
                out.append(str(id))
    return out


static func prepare_boss_rush() -> bool:
    var order := boss_rush_order()
    if order.is_empty():
        return false
    var cfg := config("boss_rush")
    _run.clear()
    _run["mode"] = BOSS_RUSH
    _run["order"] = order
    _run["index"] = 0
    _run["lives"] = int(cfg.get("start_lives", 5))
    _run["base_time"] = 0.0
    _run["level_time"] = 0.0
    _run["deaths"] = 0
    _run["times"] = {}            # boss id -> seconds
    return true


static func start_boss_rush() -> void:
    if prepare_boss_rush():
        _last_mode = BOSS_RUSH
        SceneManager.change_scene(SCENE_BOSS_RUSH)


## Heals the player a little and opens the next boss. False when the rush is over.
static func advance_boss_rush() -> bool:
    var order: Array = _run.get("order", [])
    var next_index := int(_run.get("index", 0)) + 1
    if next_index >= order.size():
        return false
    var cfg := config("boss_rush")
    _run["index"] = next_index
    _run["level_time"] = 0.0
    _run["lives"] = mini(int(_run.get("lives", 0)) + int(cfg.get("heal_between", 1)), int(cfg.get("max_lives", 5)))
    SceneManager.change_scene(SCENE_BOSS_RUSH)
    return true


# ---------------------------------------------------------------- custom levels
## key = the "key" of an entry of CustomLevels.list_levels(). False when the level cannot be played.
static func prepare_custom(key: String) -> bool:
    var entry := CustomLevels.find(key)
    if entry.is_empty() or not bool(entry.get("ok", false)):
        return false
    _run.clear()
    _run["mode"] = CUSTOM
    _run["key"] = key
    return true


static func start_custom(key: String) -> void:
    if prepare_custom(key):
        _last_mode = CUSTOM
        SceneManager.change_scene(SCENE_CUSTOM)


## Phase 16.4: sets up a test run of the Level Editor (the level as it is now, not saved as a custom level).
## Returns false when the level has problems.
static func prepare_editor_test(data: Dictionary, stem: String, partial: bool = false) -> bool:
    if not CustomLevels.problems(data).is_empty():
        return false
    _run.clear()
    _run["mode"] = CUSTOM
    _run["key"] = "editor:" + stem
    _run["editor_test"] = true
    _run["partial"] = partial
    _run["stem"] = stem
    _run["data"] = data.duplicate(true)
    return true


## Starts the test run. The editor gets its level back when the test is left.
static func start_editor_test(data: Dictionary, stem: String, partial: bool = false) -> bool:
    if not prepare_editor_test(data, stem, partial):
        return false
    SceneManager.change_scene(SCENE_CUSTOM)
    return true


## A test run that started at a flag: it does not count as "finished the level".
static func is_editor_partial() -> bool:
    return is_editor_test() and bool(_run.get("partial", false))


static func is_editor_test() -> bool:
    return has_run(CUSTOM) and bool(_run.get("editor_test", false))
