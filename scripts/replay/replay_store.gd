extends RefCounted
## Files of the replay system (Phase 15). Everything lives in user://replays/ and is kept apart
## from the main save, so a big ghost file can never damage the save.
##
##   level_005_best.tmg   best run of level 5 (compressed binary, see _write_file)
##   level_005_last.tmg   last attempt of level 5 (finished or died)
##   deaths_005.json      where the player died in level 5 (heat map data)
##   index.json           small list used by the Replays screen (times, deaths, dates)
##
## A file is only trusted when its magic number, version, check sum and level fingerprint are
## right. The fingerprint is the hash of the level file: if the level is changed in an update,
## the old ghosts and death marks (which would no longer fit) are ignored.

const ReplayData = preload("res://scripts/replay/replay_data.gd")

const DIR := "user://replays"
const INDEX_PATH := "user://replays/index.json"
const LEVEL_PATH := "res://data/levels/level_%02d.json"
const MAGIC := 0x54474D54           # "TMGT"
const FORMAT_VERSION := 1
const COORD_OFFSET := 16384
const KIND_BEST := "best"
const KIND_LAST := "last"

const DEATH_CELL := 80.0            # death spots are grouped in squares of this size (px)
const MAX_DEATH_CELLS := 150

## Set by request_replay(), read once by the level that opens in replay mode.
static var request: Dictionary = {}

static var _index: Dictionary = {}
static var _index_loaded := false
static var _fp_cache: Dictionary = {}


# ------------------------------------------------------------------ paths and fingerprint
static func ghost_path(level: int, kind: String) -> String:
    return "%s/level_%03d_%s.tmg" % [DIR, level, kind]


static func deaths_path(level: int) -> String:
    return "%s/deaths_%03d.json" % [DIR, level]


static func _ensure_dir() -> void:
    if not DirAccess.dir_exists_absolute(DIR):
        DirAccess.make_dir_recursive_absolute(DIR)


static func fingerprint(level: int) -> int:
    if _fp_cache.has(level):
        return int(_fp_cache[level])
    var path := LEVEL_PATH % level
    var fp := 0
    if FileAccess.file_exists(path):
        fp = FileAccess.get_file_as_string(path).hash() & 0x7FFFFFFF
    _fp_cache[level] = fp
    return fp


# ------------------------------------------------------------------ ghost files
## Saves a run as the "best" or the "last" run of its level. The file is written to a temporary
## name, read back and only then put in place.
static func save_run(d, kind: String) -> bool:
    if d == null or not d.is_valid() or d.level < 1:
        return false
    _ensure_dir()
    var path := ghost_path(d.level, kind)
    var tmp := path + ".tmp"
    if not _write_file(d, tmp):
        return false
    if load_file(tmp) == null:
        DirAccess.remove_absolute(tmp)
        push_warning("Replay file could not be verified: %s" % path)
        return false
    var err := DirAccess.rename_absolute(tmp, path)
    if err != OK:
        DirAccess.remove_absolute(path)
        err = DirAccess.rename_absolute(tmp, path)
        if err != OK:
            DirAccess.remove_absolute(tmp)
            return false
    _index_set(d, kind)
    return true


static func _write_file(d, path: String) -> bool:
    var f := FileAccess.open_compressed(path, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
    if f == null:
        return false
    f.store_32(MAGIC)
    f.store_16(FORMAT_VERSION)
    f.store_16(d.level)
    f.store_32(d.fingerprint & 0x7FFFFFFF)
    f.store_8(d.result)
    f.store_pascal_string(d.cause)
    f.store_float(d.duration)
    f.store_float(d.time)
    f.store_16(clampi(d.deaths, 0, 65535))
    f.store_32(d.created & 0x7FFFFFFF)
    f.store_pascal_string(d.character)
    f.store_pascal_string(d.skin)
    f.store_32(d.count())
    for i in d.count():
        f.store_16(d.xs[i] + COORD_OFFSET)
        f.store_16(d.ys[i] + COORD_OFFSET)
        f.store_8(d.flags[i])
    f.store_32(d.checksum())
    f.close()
    return true


## Reads one ghost file. Returns null when the file is missing, damaged or from another version.
static func load_file(path: String):
    if not FileAccess.file_exists(path):
        return null
    var f := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
    if f == null:
        return null
    if f.get_32() != MAGIC or f.get_16() != FORMAT_VERSION:
        return null
    var d := ReplayData.new()
    d.level = f.get_16()
    d.fingerprint = f.get_32()
    d.result = f.get_8()
    d.cause = f.get_pascal_string()
    d.duration = f.get_float()
    d.time = f.get_float()
    d.deaths = f.get_16()
    d.created = f.get_32()
    d.character = f.get_pascal_string()
    d.skin = f.get_pascal_string()
    var n := f.get_32()
    if n < ReplayData.MIN_SAMPLES or n > ReplayData.MAX_SAMPLES or f.get_error() != OK:
        return null
    d.xs.resize(n)
    d.ys.resize(n)
    d.flags.resize(n)
    for i in n:
        d.xs[i] = f.get_16() - COORD_OFFSET
        d.ys[i] = f.get_16() - COORD_OFFSET
        d.flags[i] = f.get_8()
    var sum := f.get_32()
    if f.get_error() != OK or sum != d.checksum():
        return null
    if d.result != ReplayData.RESULT_FINISHED and d.result != ReplayData.RESULT_DIED:
        return null
    if d.duration < 0.0 or d.duration > 1200.0 or d.time < 0.0 or d.time > 1200.0:
        return null
    return d


## The saved run of a level, or null if there is none (or the level has changed since).
static func load_run(level: int, kind: String):
    var path := ghost_path(level, kind)
    if not FileAccess.file_exists(path):
        return null
    var d = load_file(path)
    if d == null or d.level != level or d.fingerprint != fingerprint(level):
        return null
    if meta(level, kind).is_empty():       # the index was lost: put the run back in it
        _index_set(d, kind)
    return d


# ------------------------------------------------------------------ index (fast list for the screens)
static func _load_index() -> void:
    if _index_loaded:
        return
    _index_loaded = true
    _index = {}
    if FileAccess.file_exists(INDEX_PATH):
        var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(INDEX_PATH))
        if typeof(parsed) == TYPE_DICTIONARY and (parsed as Dictionary).get("levels") is Dictionary:
            _index = (parsed as Dictionary)["levels"]
            return
    _rebuild_index()


## The index is only a cache of the ghost files. If it is missing or damaged it is rebuilt.
static func _rebuild_index() -> void:
    if not DirAccess.dir_exists_absolute(DIR):
        return
    for file in DirAccess.get_files_at(DIR):
        if not file.ends_with(".tmg"):
            continue
        var d = load_file(DIR + "/" + file)
        if d == null:
            continue
        var kind := KIND_BEST if file.ends_with("_best.tmg") else KIND_LAST
        _index_set(d, kind, false)
    _save_index()


static func _index_set(d, kind: String, write: bool = true) -> void:
    _load_index()
    var key := str(d.level)
    var entry: Dictionary = {}
    if _index.get(key) is Dictionary:
        entry = _index[key]
    entry[kind] = {
        "time": snappedf(d.time, 0.01),
        "duration": snappedf(d.duration, 0.01),
        "deaths": d.deaths,
        "result": d.result,
        "cause": d.cause,
        "unix": d.created,
        "fp": d.fingerprint,
    }
    _index[key] = entry
    if write:
        _save_index()


static func _save_index() -> void:
    _ensure_dir()
    var f := FileAccess.open(INDEX_PATH, FileAccess.WRITE)
    if f == null:
        return
    f.store_string(JSON.stringify({"v": 1, "levels": _index}))
    f.close()


## Short facts about a saved run: {time, duration, deaths, result, cause, unix}. Empty if there is none.
static func meta(level: int, kind: String) -> Dictionary:
    _load_index()
    var entry: Variant = _index.get(str(level))
    if not entry is Dictionary:
        return {}
    var m: Variant = (entry as Dictionary).get(kind)
    if not m is Dictionary or (m as Dictionary).is_empty():
        return {}
    if int((m as Dictionary).get("fp", 0)) != fingerprint(level):
        return {}
    if not FileAccess.file_exists(ghost_path(level, kind)):
        return {}
    return m


static func has_run(level: int, kind: String) -> bool:
    return not meta(level, kind).is_empty()


## Levels that have at least one usable ghost, in order.
static func levels() -> Array:
    _load_index()
    var out: Array = []
    for key in _index:
        var n := int(key)
        if has_run(n, KIND_BEST) or has_run(n, KIND_LAST):
            out.append(n)
    out.sort()
    return out


static func used_bytes() -> int:
    var total := 0
    if not DirAccess.dir_exists_absolute(DIR):
        return 0
    for file in DirAccess.get_files_at(DIR):
        var f := FileAccess.open(DIR + "/" + file, FileAccess.READ)
        if f != null:
            total += int(f.get_length())
            f.close()
    return total


static func clear_all() -> void:
    _index = {}
    _index_loaded = true
    _fp_cache.clear()
    request = {}
    if DirAccess.dir_exists_absolute(DIR):
        for file in DirAccess.get_files_at(DIR):
            DirAccess.remove_absolute(DIR + "/" + file)


# ------------------------------------------------------------------ opening a replay
## Opens the level in replay mode. `back` is the scene the EXIT button of the replay returns to.
static func request_replay(level: int, kind: String, back: String) -> void:
    set_request(level, kind, back)
    SceneManager.play_level(level)


static func set_request(level: int, kind: String, back: String) -> void:
    request = {"level": level, "kind": kind, "back": back}


## Called by the level when it opens. Returns the request once, and only for the right level.
static func take_request(level: int) -> Dictionary:
    var r := request
    request = {}
    if int(r.get("level", 0)) != level:
        return {}
    return r


# ------------------------------------------------------------------ death locations (15.4)
## Death data of one level:
##   total  = all deaths ever counted in this level
##   causes = {trap id: deaths}
##   cells  = {"gx,gy": [deaths, sum of x, sum of y]}  (the mean of a cell is the skull position)
static func new_deaths(level: int) -> Dictionary:
    return {"v": 1, "fp": fingerprint(level), "total": 0, "causes": {}, "cells": {}}


static func load_deaths(level: int) -> Dictionary:
    var path := deaths_path(level)
    if FileAccess.file_exists(path):
        var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
        if typeof(parsed) == TYPE_DICTIONARY:
            var d: Dictionary = parsed
            if int(d.get("fp", 0)) == fingerprint(level) and d.get("cells") is Dictionary and d.get("causes") is Dictionary:
                d["total"] = int(d.get("total", 0))
                return d
    return new_deaths(level)


static func save_deaths(level: int, d: Dictionary) -> bool:
    _ensure_dir()
    var path := deaths_path(level)
    var tmp := path + ".tmp"
    var f := FileAccess.open(tmp, FileAccess.WRITE)
    if f == null:
        return false
    f.store_string(JSON.stringify(d))
    f.close()
    var err := DirAccess.rename_absolute(tmp, path)
    if err != OK:
        DirAccess.remove_absolute(path)
        err = DirAccess.rename_absolute(tmp, path)
    return err == OK


static func record_death(d: Dictionary, pos: Vector2, cause: String) -> void:
    d["total"] = int(d.get("total", 0)) + 1
    var causes: Dictionary = d["causes"]
    if cause != "":
        causes[cause] = int(causes.get(cause, 0)) + 1
    var key := "%d,%d" % [floori(pos.x / DEATH_CELL), floori(pos.y / DEATH_CELL)]
    var cells: Dictionary = d["cells"]
    var old: Variant = cells.get(key)
    var n := 0
    var sx := 0.0
    var sy := 0.0
    if old is Array and (old as Array).size() >= 3:
        n = int(old[0])
        sx = float(old[1])
        sy = float(old[2])
    cells[key] = [n + 1, sx + pos.x, sy + pos.y]
    if cells.size() > MAX_DEATH_CELLS:       # forget the least deadly spot (never the one just changed)
        var weakest := ""
        var weakest_n := 1 << 30
        for k in cells:
            if str(k) == key:
                continue
            var c: Variant = cells[k]
            var cn := int(c[0]) if (c is Array and (c as Array).size() >= 1) else 0
            if cn < weakest_n:
                weakest_n = cn
                weakest = str(k)
        if weakest != "":
            cells.erase(weakest)


## Death spots, deadliest first: [{"pos": Vector2, "count": int}].
static func hot_spots(d: Dictionary) -> Array:
    var out: Array = []
    var cells: Variant = d.get("cells", {})
    if not cells is Dictionary:
        return out
    for k in cells:
        var c: Variant = (cells as Dictionary)[k]
        if not c is Array or (c as Array).size() < 3:
            continue
        var n := int(c[0])
        if n <= 0:
            continue
        out.append({"pos": Vector2(float(c[1]) / n, float(c[2]) / n), "count": n})
    out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["count"]) > int(b["count"]))
    return out


## The trap or enemy that killed the player most often in this level: [id, deaths] or [].
static func top_cause(d: Dictionary) -> Array:
    var best: Array = []
    var causes: Variant = d.get("causes", {})
    if not causes is Dictionary:
        return best
    for k in causes:
        var n := int((causes as Dictionary)[k])
        if n > 0 and (best.is_empty() or n > int(best[1])):
            best = [str(k), n]
    return best
