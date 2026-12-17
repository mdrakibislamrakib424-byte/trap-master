extends RefCounted
## Phase 14.5: Custom Levels. Finds, checks, loads and saves levels that were not made by the
## game itself: the sample levels that come with the game and the levels of the player.
##
##   res://data/custom_levels/   the sample levels (listed in index.json)
##   user://custom_levels/       levels of the player. The Level Editor (Phase 16) saves here with
##                               save_user_level(); a .json file copied into the folder works too.
##
## A custom level is a normal level file (same format as data/levels/level_NN.json) without a
## "map" and without a "boss". Every file is checked before it can be played, with the same rules
## as tools/validate_levels.py: the exit must be reachable with the moves of the player, nothing
## dangerous at the spawn point, no floating spikes, and so on. A broken file never crashes the
## game: it is shown in the list with the reason and cannot be started.
##
## problems(data) returns every problem of a level (the editor can show them all and refuse to
## publish a level that has any), validate(data) returns the first one or "".

const TrapFactory = preload("res://scripts/traps/trap_factory.gd")
const EnemyFactory = preload("res://scripts/enemies/enemy_factory.gd")
const EditorReports = preload("res://scripts/editor/editor_reports.gd")

const SAMPLE_INDEX := "res://data/custom_levels/index.json"
const SAMPLE_DIR := "res://data/custom_levels"
const USER_DIR := "user://custom_levels"
const MAX_USER_FILES := 200
const MAX_FILE_BYTES := 500000
const MAX_NAME := 40
const MAX_PROBLEMS := 8
const COORD_LIMIT := 200000.0
const MAX_SPIKE_COUNT := 50
const LIMITS := {"blocks": 400, "spikes": 150, "traps": 300, "enemies": 60, "signs": 40, "secrets": 5, "hints": 20, "checkpoints": 40}

# the movement limits of the player: the same numbers as tools/validate_levels.py
const RUN_SPEED := 340.0
const GRAVITY_UP := 2100.0
const GRAVITY_DOWN := 2730.0
const JUMP_SPEED := 740.0
const DOUBLE_JUMP_SPEED := 680.0
const SAFETY := 0.85
const MAX_RISE_TIER1 := 104.0
const MAX_RISE_TIER2 := 200.0

# traps that must stand on a block
const STANDING_TRAPS := ["hidden_spike", "sudden_spike", "invisible_trap", "fake_door", "fake_exit", "fake_checkpoint",
        "fake_safe_zone", "time_bomb", "monster_trap", "teleport_trap", "moving_spikes", "flash_saw"]


# ------------------------------------------------------------------ files
static func user_dir_path() -> String:
    return ProjectSettings.globalize_path(USER_DIR)


static func ensure_user_dir() -> void:
    if not DirAccess.dir_exists_absolute(USER_DIR):
        DirAccess.make_dir_recursive_absolute(USER_DIR)


## {"data": Dictionary, "error": String}; error is "" when the level can be played.
@warning_ignore("integer_division")
static func load_file(path: String) -> Dictionary:
    if not FileAccess.file_exists(path):
        return {"data": {}, "error": "The file does not exist."}
    var f := FileAccess.open(path, FileAccess.READ)
    if f == null:
        return {"data": {}, "error": "The file cannot be opened."}
    if f.get_length() > MAX_FILE_BYTES:
        f.close()
        return {"data": {}, "error": "The file is too big (more than %d KB)." % (MAX_FILE_BYTES / 1000)}
    var text: String = f.get_as_text()
    f.close()
    var json := JSON.new()
    if json.parse(text) != OK:
        return {"data": {}, "error": "Not a level file (JSON error in line %d)." % json.get_error_line()}
    if not (json.data is Dictionary):
        return {"data": {}, "error": "Not a level file."}
    var data: Dictionary = json.data
    return {"data": data, "error": validate(data)}


static func _entry(source: String, dir: String, file: String) -> Dictionary:
    var stem := file.get_basename()
    var loaded := load_file(dir.path_join(file))
    var data: Dictionary = loaded["data"]
    var error := str(loaded["error"])
    return {
        "key": source + ":" + stem, "path": dir.path_join(file), "source": source, "file": file,
        "name": str(data.get("name", stem)), "author": str(data.get("author", "")).left(30),
        "world": int(data.get("world", 1)) if (data.get("world", 1) is float or data.get("world", 1) is int) else 1,
        "ok": error == "", "error": error,
    }


## All levels: the samples first, then the levels of the player (by file name).
static func list_levels() -> Array:
    var out: Array = []
    var json := JSON.new()
    if FileAccess.file_exists(SAMPLE_INDEX) and json.parse(FileAccess.get_file_as_string(SAMPLE_INDEX)) == OK and json.data is Dictionary:
        var names: Variant = (json.data as Dictionary).get("levels", [])
        if names is Array:
            for n in names:
                out.append(_entry("sample", SAMPLE_DIR, str(n)))
    ensure_user_dir()
    var files := Array(DirAccess.get_files_at(USER_DIR))
    files.sort()
    var count := 0
    for f in files:
        var file := str(f)
        if file.get_extension().to_lower() != "json":
            continue
        count += 1
        if count > MAX_USER_FILES:
            break
        out.append(_entry("user", USER_DIR, file))
    return out


## list_levels() without the levels that the player reported and hid (Phase 16.8).
static func visible_levels() -> Array:
    var out: Array = []
    for e in list_levels():
        if not EditorReports.is_hidden(str((e as Dictionary).get("key", ""))):
            out.append(e)
    return out


static func find(key: String) -> Dictionary:
    for e in list_levels():
        if str((e as Dictionary).get("key", "")) == key:
            return e
    return {}


## The key of the next playable level after `key`, "" when there is none.
static func next_key(key: String) -> String:
    var found := false
    for e in visible_levels():
        var d: Dictionary = e
        if found and bool(d.get("ok", false)):
            return str(d.get("key", ""))
        if str(d.get("key", "")) == key:
            found = true
    return ""


static func _clean_stem(text: String) -> String:
    var out := ""
    for ch in text.strip_edges().to_lower():
        if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") or ch == "_" or ch == "-":
            out += ch
        elif ch == " ":
            out += "_"
    return out.left(40)


## For the Level Editor: checks the level and writes user://custom_levels/<name>.json.
## Returns "" when saved, otherwise the reason why not.
static func save_user_level(file_name: String, data: Dictionary) -> String:
    var stem := _clean_stem(file_name)
    if stem == "":
        return "Give the file a name (letters, numbers, - and _)."
    var found := problems(data)
    if not found.is_empty():
        return str(found[0])
    ensure_user_dir()
    var path := USER_DIR.path_join(stem + ".json")
    var temp := path + ".tmp"
    var f := FileAccess.open(temp, FileAccess.WRITE)
    if f == null:
        return "The file cannot be written."
    f.store_string(JSON.stringify(data, "  "))
    f.close()
    if FileAccess.file_exists(path):
        DirAccess.remove_absolute(path)
    if DirAccess.rename_absolute(temp, path) != OK:
        return "The file cannot be saved."
    return ""


static func delete_user_level(file_name: String) -> bool:
    var path := USER_DIR.path_join(_clean_stem(file_name) + ".json")
    return FileAccess.file_exists(path) and DirAccess.remove_absolute(path) == OK


# ------------------------------------------------------------------ checking a level
static func validate(data: Dictionary) -> String:
    var found := problems(data)
    return "" if found.is_empty() else str(found[0])


static func problems(data: Dictionary) -> Array:
    var out := _structure_problems(data)
    if not out.is_empty():
        return out
    return _geometry_problems(data)


static func _is_num(v: Variant) -> bool:
    return v is float or v is int


static func _is_pos(v: Variant) -> bool:
    if not (v is Array) or (v as Array).size() < 2:
        return false
    var a: Array = v
    return _is_num(a[0]) and _is_num(a[1]) and absf(float(a[0])) <= COORD_LIMIT and absf(float(a[1])) <= COORD_LIMIT


static func _list(data: Dictionary, key: String) -> Array:
    var v: Variant = data.get(key, [])
    if v is Array:
        return v
    return []


static func _params_ok(params: Variant, definition: Dictionary) -> bool:
    if not (params is Dictionary):
        return false
    var defaults: Variant = definition.get("defaults", {})
    var allowed: Dictionary = defaults if defaults is Dictionary else {}
    for k in (params as Dictionary):
        if not allowed.has(k):
            return false
    return true


## Structure: are all the parts there, of the right kind and size? Returns at most one message.
static func _structure_problems(data: Dictionary) -> Array:
    var level_name: Variant = data.get("name", "")
    if not (level_name is String) or str(level_name).strip_edges() == "" or str(level_name).length() > MAX_NAME:
        return ["The level needs a name of 1 to %d letters." % MAX_NAME]
    if data.has("map"):
        return ["Maze levels (\"map\") are not supported in Custom Levels."]
    if data.has("boss"):
        return ["Boss levels are not supported in Custom Levels yet."]
    var world: Variant = data.get("world", 1)
    if not _is_num(world) or int(world) < 1 or int(world) > maxi(GameData.worlds.size(), 1):
        return ["\"world\" must be a number from 1 to %d." % maxi(GameData.worlds.size(), 1)]
    if not _is_pos(data.get("spawn", null)):
        return ["\"spawn\" is missing. It must be [x, y]."]
    if not _is_pos(data.get("exit", null)):
        return ["\"exit\" is missing. It must be [x, y]."]
    var kill_y: Variant = data.get("kill_y", 1000.0)
    if not _is_num(kill_y) or absf(float(kill_y)) > COORD_LIMIT:
        return ["\"kill_y\" must be a number."]
    var tier: Variant = data.get("max_tier", 1)
    if not _is_num(tier) or int(tier) < 1 or int(tier) > 2:
        return ["\"max_tier\" must be 1 or 2."]
    var bounds: Variant = data.get("bounds", null)
    if bounds != null:
        if not (bounds is Array) or (bounds as Array).size() < 4:
            return ["\"bounds\" must be [x, y, width, height]."]
        for v in bounds:
            if not _is_num(v) or absf(float(v)) > COORD_LIMIT * 2.0:
                return ["\"bounds\" must be numbers."]
        if float((bounds as Array)[2]) <= 0.0 or float((bounds as Array)[3]) <= 0.0:
            return ["\"bounds\" needs a width and a height above 0."]
    for key in LIMITS:
        var v: Variant = data.get(key, [])
        if not (v is Array):
            return ["\"%s\" must be a list." % key]
        if (v as Array).size() > int(LIMITS[key]):
            return ["Too many \"%s\" (at most %d)." % [key, int(LIMITS[key])]]
    if _list(data, "blocks").is_empty():
        return ["The level has no blocks to stand on."]
    for b in _list(data, "blocks"):
        if not (b is Array) or (b as Array).size() < 4:
            return ["A block must be [x, y, width, height]."]
        var ba: Array = b
        for i in 4:
            if not _is_num(ba[i]) or absf(float(ba[i])) > COORD_LIMIT:
                return ["A block has a bad number."]
        if float(ba[2]) <= 0.0 or float(ba[3]) <= 0.0:
            return ["A block needs a width and a height above 0."]
    for sp in _list(data, "spikes"):
        if not _is_pos(sp) or (sp as Array).size() < 3 or not _is_num((sp as Array)[2]) \
                or int((sp as Array)[2]) < 1 or int((sp as Array)[2]) > MAX_SPIKE_COUNT:
            return ["Spikes must be [x, y, count] with a count from 1 to %d." % MAX_SPIKE_COUNT]
    for t in _list(data, "traps"):
        if not (t is Dictionary):
            return ["Every trap must be an object with \"type\" and \"pos\"."]
        var td: Dictionary = t
        var def := TrapFactory.definition(str(td.get("type", "")))
        if def.is_empty():
            return ["Unknown trap \"%s\"." % str(td.get("type", ""))]
        if not _is_pos(td.get("pos", null)):
            return ["Trap \"%s\" has no valid \"pos\"." % str(td.get("type", ""))]
        if td.has("params") and not _params_ok(td["params"], def):
            return ["Trap \"%s\" has a setting that does not exist." % str(td.get("type", ""))]
    for e in _list(data, "enemies"):
        if not (e is Dictionary):
            return ["Every enemy must be an object with \"type\" and \"pos\"."]
        var ed: Dictionary = e
        var edef := EnemyFactory.definition(str(ed.get("type", "")))
        if edef.is_empty():
            return ["Unknown enemy \"%s\"." % str(ed.get("type", ""))]
        if not _is_pos(ed.get("pos", null)):
            return ["Enemy \"%s\" has no valid \"pos\"." % str(ed.get("type", ""))]
        if ed.has("params") and not _params_ok(ed["params"], edef):
            return ["Enemy \"%s\" has a setting that does not exist." % str(ed.get("type", ""))]
    for s in _list(data, "signs"):
        if not (s is Dictionary) or not _is_pos((s as Dictionary).get("pos", null)):
            return ["Every sign needs a \"pos\"."]
        var sd: Dictionary = s
        if not (sd.get("text", "") is String) or str(sd.get("text", "")).length() > 80:
            return ["A sign text can have 80 letters at most."]
        var size: Variant = sd.get("size", 22)
        if not _is_num(size) or int(size) < 10 or int(size) > 60:
            return ["A sign size must be from 10 to 60."]
    for key in ["secrets", "checkpoints"]:
        for p in _list(data, key):
            if not _is_pos(p):
                return ["Every entry of \"%s\" must be [x, y]." % key]
    for h in _list(data, "hints"):
        if not (h is String) or str(h).length() > 120:
            return ["A hint can have 120 letters at most."]
    return []


# --- geometry: the same checks as tools/validate_levels.py
static func _reach_distance(rise: float, tier: int) -> float:
    var h1 := JUMP_SPEED * JUMP_SPEED / (2.0 * GRAVITY_UP)
    var h := h1
    var t_up := JUMP_SPEED / GRAVITY_UP
    if tier >= 2:
        h = h1 + DOUBLE_JUMP_SPEED * DOUBLE_JUMP_SPEED / (2.0 * GRAVITY_UP)
        t_up += DOUBLE_JUMP_SPEED / GRAVITY_UP
    if h - rise < 0.0:
        return -1.0
    return SAFETY * RUN_SPEED * (t_up + sqrt(2.0 * (h - rise) / GRAVITY_DOWN))


static func _can_reach(a: Array, b: Array, tier: int) -> bool:
    var gap := maxf(0.0, maxf(float(b[0]) - float(a[1]), float(a[0]) - float(b[1])))
    var rise := float(a[2]) - float(b[2])
    var max_rise := MAX_RISE_TIER1 if tier == 1 else MAX_RISE_TIER2
    if rise > max_rise:
        return false
    return gap <= _reach_distance(rise, tier)


static func _reachable(surfs: Array, start: int, tier: int) -> Dictionary:
    var seen: Dictionary = {}
    seen[start] = true
    var queue: Array = [start]
    var head := 0
    while head < queue.size():
        var i: int = queue[head]
        head += 1
        for j in surfs.size():
            if not seen.has(j) and _can_reach(surfs[i], surfs[j], tier):
                seen[j] = true
                queue.append(j)
    return seen


## Standing surfaces: [x0, x1, y] of every block top and every disappearing platform, touching pieces merged.
static func _surfaces(blocks: Array, traps: Array) -> Array:
    var segs: Array = []
    for b in blocks:
        var ba: Array = b
        segs.append([float(ba[0]), float(ba[0]) + float(ba[2]), float(ba[1])])
    for t in traps:
        var td: Dictionary = t
        if str(td.get("type", "")) == "disappearing_platform":
            var width := 128.0
            var p: Variant = td.get("params", {})
            if p is Dictionary:
                width = float((p as Dictionary).get("w", 128.0))
            var pos: Array = td["pos"]
            segs.append([float(pos[0]), float(pos[0]) + width, float(pos[1])])
    segs.sort_custom(func(a: Array, b: Array) -> bool: return a[2] < b[2] or (a[2] == b[2] and a[0] < b[0]))
    var merged: Array = []
    for s in segs:
        var sa: Array = s
        if not merged.is_empty():
            var last: Array = merged[merged.size() - 1]
            if is_equal_approx(float(last[2]), float(sa[2])) and float(sa[0]) <= float(last[1]) + 0.5:
                last[1] = maxf(float(last[1]), float(sa[1]))
                continue
        merged.append([float(sa[0]), float(sa[1]), float(sa[2])])
    return merged


static func _surface_at(surfs: Array, x: float, y: float) -> int:
    for i in surfs.size():
        var s: Array = surfs[i]
        if float(s[0]) - 1.0 <= x and x <= float(s[1]) + 1.0 and absf(float(s[2]) - y) <= 2.0:
            return i
    return -1


static func _pf(params: Dictionary, key: String, fallback: float) -> float:
    var v: Variant = params.get(key, fallback)
    return float(v) if _is_num(v) else fallback


static func _to_x(params: Dictionary, fallback: float) -> float:
    var v: Variant = params.get("to", null)
    if v is Array and (v as Array).size() > 0 and _is_num((v as Array)[0]):
        return float((v as Array)[0])
    return fallback


## The x range around a trap in which a respawning player would be in trouble. [] = not known.
static func _danger_interval(kind: String, x: float, params: Dictionary) -> Array:
    match kind:
        "hidden_spike", "sudden_spike":
            var sudden := kind == "sudden_spike"
            var m := _pf(params, "trigger_margin", 40.0 if sudden else 110.0)
            return [x - m, x + 32.0 * _pf(params, "count", 2.0 if sudden else 3.0) + m]
        "fake_door":
            return [x - 110.0, x + 64.0 + 110.0]
        "fake_exit":
            return [x - 90.0, x + 90.0]
        "time_bomb":
            return [x - 170.0, x + 170.0]
        "fake_checkpoint":
            return [x - 80.0, x + 80.0]
        "fake_safe_zone":
            return [x, x + _pf(params, "w", 200.0)]
        "moving_saw":
            return [x - 26.0, x + maxf(0.0, _to_x(params, 260.0)) + 26.0]
        "moving_wall":
            return [x, x + _to_x(params, 320.0) + _pf(params, "w", 40.0)]
        "laser_trap":
            return [x - 10.0, x + 10.0]
        "electric_trap":
            return [x, x + _pf(params, "length", 240.0)]
        "crushing_trap":
            return [x, x + _pf(params, "w", 130.0)]
        "falling_rock", "falling_trap":
            return [x - 70.0, x + 70.0]
        "falling_ceiling":
            return [x - 20.0, x + _pf(params, "w", 200.0) + 20.0]
        "monster_trap", "surprise_monster":
            return [x - 170.0, x + 44.0 + 170.0]
        "teleport_trap":
            return [x - 30.0, x + 30.0]
        "moving_spikes":
            return [x, x + _to_x(params, 300.0) + 32.0 * _pf(params, "count", 4.0)]
        "flash_saw":
            return [x, x + _pf(params, "w", 72.0)]
        "sudden_wall":
            return [x - 120.0, x + _pf(params, "w", 40.0)]
        "surprise_saw":
            return [x - 446.0, x + 26.0]
        "visit_trap":
            return [x - 30.0, x + 250.0]
        "invisible_trap":
            return [x, x + 32.0 * _pf(params, "count", 4.0)]
    return []


static func _add(out: Array, message: String) -> void:
    if out.size() < MAX_PROBLEMS:
        out.append(message)


static func _geometry_problems(data: Dictionary) -> Array:
    var out: Array = []
    var blocks: Array = _list(data, "blocks")
    var traps: Array = _list(data, "traps")
    var surfs := _surfaces(blocks, traps)
    var tier := int(data.get("max_tier", 1))
    var spawn: Array = data["spawn"]
    var exit_pos: Array = data["exit"]

    for i in blocks.size():
        var a: Array = blocks[i]
        for j in range(i + 1, blocks.size()):
            var b: Array = blocks[j]
            if float(a[0]) < float(b[0]) + float(b[2]) and float(b[0]) < float(a[0]) + float(a[2]) \
                    and float(a[1]) < float(b[1]) + float(b[3]) and float(b[1]) < float(a[1]) + float(a[3]):
                _add(out, "Two blocks overlap (near x=%d)." % int(a[0]))

    var s_i := _surface_at(surfs, float(spawn[0]), float(spawn[1]))
    var e_i := _surface_at(surfs, float(exit_pos[0]), float(exit_pos[1]))
    if s_i < 0:
        _add(out, "The spawn point is not standing on a block.")
    if e_i < 0:
        _add(out, "The exit is not standing on a block.")

    var checkpoints: Array = _list(data, "checkpoints")
    var xs: Array = []
    for c in checkpoints:
        var ca: Array = c
        xs.append(float(ca[0]))
        if _surface_at(surfs, float(ca[0]), float(ca[1])) < 0:
            _add(out, "A checkpoint is not on a block (x=%d)." % int(ca[0]))
    for i in xs.size():
        if (i > 0 and float(xs[i]) < float(xs[i - 1])) or float(xs[i]) >= float(exit_pos[0]):
            _add(out, "Checkpoints must go from left to right and stay before the exit.")
            break

    var safe_points: Array = [float(spawn[0])]
    safe_points.append_array(xs)

    for sp in _list(data, "spikes"):
        var spa: Array = sp
        var floating := spa.size() < 4 and _surface_at(surfs, float(spa[0]) + 16.0, float(spa[1])) < 0
        if floating:
            _add(out, "Spikes at x=%d are floating." % int(spa[0]))
        for px in safe_points:
            if float(spa[0]) - 90.0 < float(px) and float(px) < float(spa[0]) + 32.0 * float(spa[2]) + 90.0:
                _add(out, "Spikes at x=%d are too close to the spawn point or a checkpoint." % int(spa[0]))
                break

    for t in traps:
        var td: Dictionary = t
        var kind := str(td["type"])
        var pos: Array = td["pos"]
        var params: Dictionary = {}
        if td.get("params", null) is Dictionary:
            params = td["params"]
        if STANDING_TRAPS.has(kind) and _surface_at(surfs, float(pos[0]) + 8.0, float(pos[1])) < 0:
            _add(out, "Trap \"%s\" at x=%d is not on a block." % [kind, int(pos[0])])
        var iv := _danger_interval(kind, float(pos[0]), params)
        if not iv.is_empty():
            for px in safe_points:
                if float(iv[0]) - 70.0 < float(px) and float(px) < float(iv[1]) + 70.0:
                    _add(out, "Trap \"%s\" at x=%d is too close to the spawn point or a checkpoint." % [kind, int(pos[0])])
                    break

    for e in _list(data, "enemies"):
        var ed: Dictionary = e
        var epos: Array = ed["pos"]
        for px in safe_points:
            if absf(float(epos[0]) - float(px)) < 300.0:
                _add(out, "Enemy \"%s\" at x=%d is too close to the spawn point or a checkpoint." % [str(ed["type"]), int(epos[0])])
                break

    for sc in _list(data, "secrets"):
        var sca: Array = sc
        if _surface_at(surfs, float(sca[0]), float(sca[1])) < 0:
            _add(out, "A secret star is not standing on a block (x=%d)." % int(sca[0]))

    if s_i >= 0 and e_i >= 0:
        var r1 := _reachable(surfs, s_i, 1)
        var r2 := _reachable(surfs, s_i, 2)
        var need := 0
        if r1.has(e_i):
            need = 1
        elif r2.has(e_i):
            need = 2
        if need == 0:
            _add(out, "The exit cannot be reached, even with a double jump.")
        elif need > tier:
            _add(out, "The exit needs a double jump: set \"max_tier\" to 2.")
        var reach: Dictionary = r1 if tier == 1 else r2
        for c in checkpoints:
            var ca2: Array = c
            var k := _surface_at(surfs, float(ca2[0]), float(ca2[1]))
            if k >= 0 and not reach.has(k):
                _add(out, "A checkpoint cannot be reached (x=%d)." % int(ca2[0]))
        for sc in _list(data, "secrets"):
            var sc2: Array = sc
            var k2 := _surface_at(surfs, float(sc2[0]), float(sc2[1]))
            if k2 >= 0 and not reach.has(k2):
                _add(out, "A secret star cannot be reached (x=%d)." % int(sc2[0]))
    return out


# ------------------------------------------------------------------ for the level scene
## The level as the level scene needs it: every list present, the camera bounds filled in.
static func runtime_data(data: Dictionary) -> Dictionary:
    var d: Dictionary = data.duplicate(true)
    d["id"] = 0
    d["world"] = int(d.get("world", 1))
    for key in ["checkpoints", "spikes", "traps", "signs", "secrets", "hints", "enemies"]:
        if not (d.get(key, null) is Array):
            d[key] = []
    if not (d.get("bounds", null) is Array) or (d["bounds"] as Array).size() < 4:
        d["bounds"] = _default_bounds(d)
    return d


static func _default_bounds(d: Dictionary) -> Array:
    var spawn: Array = d["spawn"]
    var exit_pos: Array = d["exit"]
    var min_x := minf(float(spawn[0]), float(exit_pos[0]))
    var max_x := maxf(float(spawn[0]), float(exit_pos[0]))
    var min_y := 0.0
    for b in d["blocks"]:
        var ba: Array = b
        min_x = minf(min_x, float(ba[0]))
        max_x = maxf(max_x, float(ba[0]) + float(ba[2]))
        min_y = minf(min_y, float(ba[1]))
    var top := minf(-896.0, min_y - 500.0)
    var bottom := maxf(1152.0, float(d.get("kill_y", 1000.0)) + 150.0)
    var left := min_x - 48.0
    return [left, top, (max_x + 600.0) - left, bottom - top]
