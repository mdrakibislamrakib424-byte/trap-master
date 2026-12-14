extends RefCounted
## Phase 14: records of the game modes (speedrun times, endless distance, boss rush).
##
## The records have their own save file, so the adventure save (GameData) and the Phase 12
## backup system are never touched. A new file is written next to the old one and swapped in,
## the previous version is kept as a backup. A damaged file falls back to the backup and then
## to an empty record book, so a bad file can never crash the game.
##
## For the Phase 12 backup / restore: export_dict() and import_dict() move all records.
## For a full progress reset: reset_all().

const SAVE_PATH := "user://trap_master_modes.json"
const BACKUP_PATH := "user://trap_master_modes.bak"
const TEMP_PATH := "user://trap_master_modes.tmp"
const VERSION := 1
const MAX_TIME := 360000.0          # 100 hours; anything above is treated as damaged data
const MAX_DISTANCE := 100000000
const MAX_CUSTOM_RECORDS := 500

static var _data: Dictionary = {}
static var _loaded: bool = false


# ---------------------------------------------------------------- load / save
static func _fresh() -> Dictionary:
    return {
        "version": VERSION,
        "speedrun": {"levels": {}, "worlds": {}},
        "endless": {"best_distance": 0, "best_sections": 0, "best_seed": 0, "runs": 0, "total_distance": 0},
        "boss_rush": {"best_cleared": 0, "best_time": 0.0, "runs": 0, "clears": 0, "boss_times": {}},
        "custom": {"levels": {}},
    }


static func ensure_loaded() -> void:
    if _loaded:
        return
    _loaded = true
    _data = _fresh()
    for path in [SAVE_PATH, BACKUP_PATH]:
        var parsed: Variant = _read_json(str(path))
        if parsed is Dictionary:
            _data = _sanitize(parsed)
            return


## Reads the files again (used by the tests; the game itself loads once).
static func reload() -> void:
    _loaded = false
    ensure_loaded()


static func _read_json(path: String) -> Variant:
    if not FileAccess.file_exists(path):
        return null
    var f := FileAccess.open(path, FileAccess.READ)
    if f == null:
        return null
    var text: String = f.get_as_text()
    f.close()
    var json := JSON.new()
    if json.parse(text) != OK:
        return null
    return json.data


static func save() -> bool:
    ensure_loaded()
    var f := FileAccess.open(TEMP_PATH, FileAccess.WRITE)
    if f == null:
        push_error("ModeRecords: cannot write %s (%s)" % [TEMP_PATH, error_string(FileAccess.get_open_error())])
        return false
    f.store_string(JSON.stringify(_data, "  "))
    f.close()
    if FileAccess.file_exists(SAVE_PATH):
        DirAccess.copy_absolute(SAVE_PATH, BACKUP_PATH)
        DirAccess.remove_absolute(SAVE_PATH)
    var err := DirAccess.rename_absolute(TEMP_PATH, SAVE_PATH)
    if err != OK:
        push_error("ModeRecords: cannot replace the save file (%s)" % error_string(err))
        if FileAccess.file_exists(BACKUP_PATH):
            DirAccess.copy_absolute(BACKUP_PATH, SAVE_PATH)
        return false
    return true


# ---------------------------------------------------------------- cleaning (a record file can be edited or damaged)
static func _clean_int(value: Variant, low: int, high: int) -> int:
    if not (value is float or value is int):
        return low
    return clampi(int(value), low, high)


static func _clean_time(value: Variant) -> float:
    if not (value is float or value is int or value is String):
        return 0.0
    var secs := float(value)
    if secs <= 0.0 or secs >= MAX_TIME:
        return 0.0
    return snappedf(secs, 0.01)


static func _clean_splits(raw: Variant) -> Dictionary:
    var out: Dictionary = {}
    if not (raw is Dictionary):
        return out
    var src: Dictionary = raw
    for key in src:
        var secs := _clean_time(src[key])
        if secs > 0.0:
            out[str(key)] = secs
    return out


static func _clean_entries(raw: Variant, with_splits: bool, max_entries: int = 100000) -> Dictionary:
    var out: Dictionary = {}
    if not (raw is Dictionary):
        return out
    var src: Dictionary = raw
    for key in src:
        if out.size() >= max_entries:
            break
        if str(key).length() > 100:
            continue
        var entry: Variant = src[key]
        if not (entry is Dictionary):
            continue
        var e: Dictionary = entry
        var secs := _clean_time(e.get("time", 0.0))
        if secs <= 0.0:
            continue
        var clean: Dictionary = {"time": secs, "deaths": _clean_int(e.get("deaths", 0), 0, 1000000)}
        if with_splits:
            clean["splits"] = _clean_splits(e.get("splits", {}))
        out[str(key)] = clean
    return out


static func _sanitize(raw: Dictionary) -> Dictionary:
    var out := _fresh()
    var sr: Variant = raw.get("speedrun", {})
    if sr is Dictionary:
        var srd: Dictionary = sr
        out["speedrun"]["levels"] = _clean_entries(srd.get("levels", {}), false)
        out["speedrun"]["worlds"] = _clean_entries(srd.get("worlds", {}), true)
    var cu: Variant = raw.get("custom", {})
    if cu is Dictionary:
        out["custom"]["levels"] = _clean_entries((cu as Dictionary).get("levels", {}), false, MAX_CUSTOM_RECORDS)
    var en: Variant = raw.get("endless", {})
    if en is Dictionary:
        var en_d: Dictionary = en
        for key in ["best_distance", "best_sections", "best_seed", "runs", "total_distance"]:
            out["endless"][key] = _clean_int(en_d.get(key, 0), 0, MAX_DISTANCE * 100)
    var br: Variant = raw.get("boss_rush", {})
    if br is Dictionary:
        var brd: Dictionary = br
        out["boss_rush"]["best_cleared"] = _clean_int(brd.get("best_cleared", 0), 0, 99)
        out["boss_rush"]["best_time"] = _clean_time(brd.get("best_time", 0.0))
        out["boss_rush"]["runs"] = _clean_int(brd.get("runs", 0), 0, 1000000)
        out["boss_rush"]["clears"] = _clean_int(brd.get("clears", 0), 0, 1000000)
        out["boss_rush"]["boss_times"] = _clean_splits(brd.get("boss_times", {}))
    return out


# ---------------------------------------------------------------- speedrun
static func speedrun_level(level: int) -> Dictionary:
    ensure_loaded()
    var levels: Dictionary = _data["speedrun"]["levels"]
    var entry: Variant = levels.get(str(level), null)
    if entry is Dictionary:
        return (entry as Dictionary).duplicate(true)
    return {}


static func speedrun_world(world: int) -> Dictionary:
    ensure_loaded()
    var worlds: Dictionary = _data["speedrun"]["worlds"]
    var entry: Variant = worlds.get(str(world), null)
    if entry is Dictionary:
        return (entry as Dictionary).duplicate(true)
    return {}


static func speedrun_level_count() -> int:
    ensure_loaded()
    return (_data["speedrun"]["levels"] as Dictionary).size()


static func speedrun_world_count() -> int:
    ensure_loaded()
    return (_data["speedrun"]["worlds"] as Dictionary).size()


## Returns {"record": bool, "first": bool, "old": float}.
static func submit_speedrun_level(level: int, seconds: float, deaths: int) -> Dictionary:
    ensure_loaded()
    var secs := _clean_time(seconds)
    var old := float(speedrun_level(level).get("time", 0.0))
    var record := secs > 0.0 and (old <= 0.0 or secs < old)
    if record:
        var levels: Dictionary = _data["speedrun"]["levels"]
        levels[str(level)] = {"time": secs, "deaths": clampi(deaths, 0, 1000000)}
        save()
    return {"record": record, "first": old <= 0.0, "old": old}


## splits: level number (as text) -> seconds of that level in this run.
static func submit_speedrun_world(world: int, seconds: float, deaths: int, splits: Dictionary) -> Dictionary:
    ensure_loaded()
    var secs := _clean_time(seconds)
    var old := float(speedrun_world(world).get("time", 0.0))
    var record := secs > 0.0 and (old <= 0.0 or secs < old)
    if record:
        var worlds: Dictionary = _data["speedrun"]["worlds"]
        worlds[str(world)] = {"time": secs, "deaths": clampi(deaths, 0, 1000000), "splits": _clean_splits(splits)}
        save()
    return {"record": record, "first": old <= 0.0, "old": old}


# ---------------------------------------------------------------- endless
static func endless_stats() -> Dictionary:
    ensure_loaded()
    return (_data["endless"] as Dictionary).duplicate(true)


## Returns {"record": bool, "old": int}. Every run counts, even a short one.
static func submit_endless(distance: int, sections: int, run_seed: int) -> Dictionary:
    ensure_loaded()
    var stats: Dictionary = _data["endless"]
    var old := int(stats.get("best_distance", 0))
    var dist := clampi(distance, 0, MAX_DISTANCE)
    stats["runs"] = int(stats.get("runs", 0)) + 1
    stats["total_distance"] = clampi(int(stats.get("total_distance", 0)) + dist, 0, MAX_DISTANCE)
    var record := dist > old
    if record:
        stats["best_distance"] = dist
        stats["best_sections"] = clampi(sections, 0, MAX_DISTANCE)
        stats["best_seed"] = clampi(run_seed, 0, MAX_DISTANCE * 100)
    save()
    return {"record": record, "old": old}


# ---------------------------------------------------------------- boss rush
static func boss_rush_stats() -> Dictionary:
    ensure_loaded()
    return (_data["boss_rush"] as Dictionary).duplicate(true)


## cleared = bosses defeated in this run, total = bosses in the rush.
## Returns {"record_cleared": bool, "record_time": bool, "completed": bool}.
static func submit_boss_rush(cleared: int, total: int, seconds: float, boss_times: Dictionary) -> Dictionary:
    ensure_loaded()
    var stats: Dictionary = _data["boss_rush"]
    var completed := total > 0 and cleared >= total
    var secs := _clean_time(seconds)
    var record_cleared := cleared > int(stats.get("best_cleared", 0))
    var old_time := float(stats.get("best_time", 0.0))
    var record_time := completed and secs > 0.0 and (old_time <= 0.0 or secs < old_time)
    stats["runs"] = int(stats.get("runs", 0)) + 1
    if completed:
        stats["clears"] = int(stats.get("clears", 0)) + 1
    if record_cleared:
        stats["best_cleared"] = clampi(cleared, 0, 99)
    if record_time:
        stats["best_time"] = secs
    var best: Dictionary = stats["boss_times"]
    for id in boss_times:
        var t := _clean_time(boss_times[id])
        var prev := float(best.get(str(id), 0.0))
        if t > 0.0 and (prev <= 0.0 or t < prev):
            best[str(id)] = t
    save()
    return {"record_cleared": record_cleared, "record_time": record_time, "completed": completed}


# ---------------------------------------------------------------- custom levels
## key = "sample:sample_01" or "user:my_level" (see custom_levels.gd).
static func custom_level(key: String) -> Dictionary:
    ensure_loaded()
    var levels: Dictionary = _data["custom"]["levels"]
    var entry: Variant = levels.get(key, null)
    if entry is Dictionary:
        return (entry as Dictionary).duplicate(true)
    return {}


static func custom_count() -> int:
    ensure_loaded()
    return (_data["custom"]["levels"] as Dictionary).size()


## Returns {"record": bool, "first": bool, "old": float}.
static func submit_custom(key: String, seconds: float, deaths: int) -> Dictionary:
    ensure_loaded()
    var secs := _clean_time(seconds)
    var levels: Dictionary = _data["custom"]["levels"]
    var old := float(custom_level(key).get("time", 0.0))
    var room := levels.has(key) or levels.size() < MAX_CUSTOM_RECORDS
    var record := room and key.length() <= 100 and secs > 0.0 and (old <= 0.0 or secs < old)
    if record:
        levels[key] = {"time": secs, "deaths": clampi(deaths, 0, 1000000)}
        save()
    return {"record": record, "first": old <= 0.0, "old": old}


# ---------------------------------------------------------------- backup / reset (for Phase 12)
static func export_dict() -> Dictionary:
    ensure_loaded()
    return _data.duplicate(true)


static func import_dict(raw: Dictionary) -> bool:
    _loaded = true
    _data = _sanitize(raw)
    return save()


static func reset_all() -> void:
    _loaded = true
    _data = _fresh()
    save()
