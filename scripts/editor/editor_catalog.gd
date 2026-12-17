extends RefCounted
## Phase 16: what the Level Editor knows about the traps and enemies of the game.
##
## Everything is read from data/traps.json and data/enemies.json, so a new trap that is added
## to the game appears in the editor by itself. This file only adds what the data files do not
## say: where the "pos" of a trap sits on its body (the origin, see the top of each trap script),
## the size of bodies that have no "w"/"h", and the range and step of each setting.

const TrapFactory = preload("res://scripts/traps/trap_factory.gd")
const EnemyFactory = preload("res://scripts/enemies/enemy_factory.gd")

const SPIKE_W := 32.0
const SPIKE_H := 34.0

const CATEGORIES := [
    {"id": "surprise", "name": "SURPRISE"},
    {"id": "moving", "name": "MOVING"},
    {"id": "timed", "name": "TIMED"},
    {"id": "floor", "name": "FLOOR"},
    {"id": "zone", "name": "ZONES"},
    {"id": "secret", "name": "SECRET"},
]

const CATEGORY_COLORS := {
    "surprise": "e63946", "moving": "ff8a3d", "timed": "ffd23f",
    "floor": "c9a27a", "zone": "4cc9f0", "secret": "b388ff",
}

## Where "pos" is on the body of a trap: tl = top-left, bl = bottom-left, bc = bottom-centre, c = centre.
const TRAP_ANCHOR := {
    "hidden_spike": "bl", "invisible_trap": "bl", "sudden_spike": "bl", "moving_spikes": "bl",
    "fake_door": "bl", "fake_safe_zone": "bl", "flash_saw": "bl", "monster_trap": "bl", "surprise_monster": "bl",
    "fake_checkpoint": "bc", "clone_trap": "bc", "fake_exit": "bc", "teleport_trap": "bc", "time_bomb": "bc", "visit_trap": "bc",
    "crushing_trap": "tl", "disappearing_platform": "tl", "fake_ground": "tl", "falling_ceiling": "tl",
    "moving_wall": "tl", "sudden_wall": "tl", "secret_wall": "tl",
    "reverse_gravity": "tl", "wind_trap": "tl", "water_trap": "tl", "ice_trap": "bl",
    "falling_rock": "c", "falling_trap": "c", "moving_saw": "c", "surprise_saw": "c",
    "laser_trap": "c", "electric_trap": "c", "rotating_platform": "c",
}

## Traps that are a zone (a rectangle in "zone"); their body in the editor is a small marker.
const ZONE_TRAPS := ["reverse_gravity", "wind_trap", "ice_trap", "water_trap"]
const SPIKE_ROW_TRAPS := ["hidden_spike", "invisible_trap", "sudden_spike", "moving_spikes"]
const ROUND_TRAPS := ["falling_rock", "falling_trap", "moving_saw", "surprise_saw"]
const BEAM_TRAPS := ["laser_trap", "electric_trap"]
## Things that stand on the floor: the editor snaps them onto the block under the finger.
const STANDING_EXTRA := ["clone_trap", "visit_trap"]

const VECTOR_KEYS := ["to", "walk", "target"]
const RECT_KEYS := ["zone", "trigger_rect"]
const ENUMS := {"dir": ["right", "left", "up", "down"], "mode": ["patrol", "trigger"]}
## The words shown for the values of the "enum" settings (translated by the editor).
const ENUM_NAMES := {"patrol": "PATROL", "trigger": "TRIGGER", "right": "RIGHT", "left": "LEFT", "up": "UP", "down": "DOWN"}
const DIR_VECTORS := [[1, 0], [-1, 0], [0, -1], [0, 1]]
const DIR_NAMES := ["RIGHT", "LEFT", "UP", "DOWN"]

const TIME_KEYS := ["delay", "fall_time", "rise_time", "on_time", "off_time", "warn_time", "phase", "fuse",
        "blast_time", "drown_time", "lag", "duration", "interval", "cycle", "pause", "give_up", "sample"]

## key -> [min, max, step]
const SPECS := {
    "count": [1.0, 50.0, 1.0],
    "radius": [8.0, 160.0, 2.0],
    "w": [8.0, 1200.0, 10.0],
    "h": [8.0, 800.0, 10.0],
    "length": [40.0, 1600.0, 10.0],
    "thickness": [6.0, 80.0, 2.0],
    "fall": [20.0, 1200.0, 10.0],
    "drop": [20.0, 800.0, 10.0],
    "trigger_margin": [0.0, 600.0, 10.0],
    "trigger_radius": [20.0, 600.0, 10.0],
    "blast_radius": [20.0, 400.0, 10.0],
    "trigger": [20.0, 600.0, 10.0],
    "trigger_range": [60.0, 1200.0, 10.0],
    "range": [40.0, 1500.0, 10.0],
    "amplitude": [10.0, 300.0, 10.0],
    "altitude": [70.0, 500.0, 10.0],
    "active_range": [300.0, 2000.0, 50.0],
    "lunge": [20.0, 600.0, 10.0],
    "height": [40.0, 600.0, 10.0],
    "span": [60.0, 800.0, 10.0],
    "apex": [40.0, 500.0, 10.0],
    "hop_height": [30.0, 300.0, 10.0],
    "hop_len": [20.0, 400.0, 10.0],
    "shot_speed": [60.0, 800.0, 10.0],
    "shot_radius": [6.0, 40.0, 2.0],
    "max_shots": [1.0, 10.0, 1.0],
    "force": [-2000.0, 2000.0, 50.0],
    "start_angle": [0.0, 6.28, 0.1],
}


# ------------------------------------------------------------------ definitions
static func definition(kind: String, id: String) -> Dictionary:
    if kind == "enemy":
        return EnemyFactory.definition(id)
    return TrapFactory.definition(id)


static func defaults(kind: String, id: String) -> Dictionary:
    var d: Variant = definition(kind, id).get("defaults", {})
    if d is Dictionary:
        return (d as Dictionary).duplicate(true)
    return {}


## The settings of an object: the defaults of its type with the changed values on top.
static func merged(kind: String, id: String, params: Dictionary) -> Dictionary:
    var out: Dictionary = defaults(kind, id)
    out.merge(params, true)
    return out


static func display_name(kind: String, id: String) -> String:
    var n: Variant = definition(kind, id).get("name", id)
    return str(n)


static func description(kind: String, id: String) -> String:
    return str(definition(kind, id).get("description", ""))


static func tell(kind: String, id: String) -> String:
    return str(definition(kind, id).get("tell", ""))


static func category(kind: String, id: String) -> String:
    return str(definition(kind, id).get("category", ""))


## [{"id", "name"}] of the traps of one category, in the order of traps.json.
static func traps_in(category_id: String) -> Array:
    var out: Array = []
    for id in TrapFactory.ids():
        var tid := str(id)
        if category("trap", tid) == category_id:
            out.append({"id": tid, "name": display_name("trap", tid)})
    return out


static func enemies_in(category_id: String) -> Array:
    var out: Array = []
    for id in EnemyFactory.ids():
        var eid := str(id)
        if category("enemy", eid) == category_id:
            out.append({"id": eid, "name": display_name("enemy", eid)})
    return out


static func color_of(kind: String, id: String) -> Color:
    if kind == "enemy":
        return Color("ff4d9a")
    return Color(str(CATEGORY_COLORS.get(category("trap", id), "ffffff")))


static func is_standing(kind: String, id: String) -> bool:
    if kind == "enemy":
        return true
    return id in ["hidden_spike", "sudden_spike", "invisible_trap", "fake_door", "fake_exit", "fake_checkpoint",
            "fake_safe_zone", "time_bomb", "monster_trap", "teleport_trap", "moving_spikes", "flash_saw",
            "clone_trap", "visit_trap", "surprise_monster"]


# ------------------------------------------------------------------ settings (parameters)
static func is_hidden_param(key: String) -> bool:
    return key.begins_with("sfx_") or key == "variants"


## "number", "bool", "enum", "dirvec", "vector" (an offset [x, y]), "rect" ([x, y, w, h]) or "" (not editable).
static func param_type(key: String, default_value: Variant) -> String:
    if is_hidden_param(key):
        return ""
    if default_value is bool:
        return "bool"
    if default_value is Array:
        if key in VECTOR_KEYS and (default_value as Array).size() == 2:
            return "vector"
        if key in RECT_KEYS and (default_value as Array).size() == 4:
            return "rect"
        if key == "dir" and (default_value as Array).size() == 2:
            return "dirvec"
        return ""
    if default_value is String:
        return "enum" if ENUMS.has(key) else ""
    if default_value is float or default_value is int:
        return "number"
    return ""


## The editable settings of a type, in the order of the data file.
static func param_keys(kind: String, id: String) -> Array:
    var out: Array = []
    var d: Dictionary = defaults(kind, id)
    for key in d:
        if param_type(str(key), d[key]) != "":
            out.append(str(key))
    return out


## [min, max, step] of a number setting.
static func number_spec(key: String, default_value: float) -> Array:
    var spec: Array = _base_spec(key, default_value)
    # the step must fit the default, so a default is never changed by its own range
    var step := float(spec[2])
    var lo := float(spec[0])
    var hi := float(spec[1])
    if default_value >= lo and default_value <= hi and not is_equal_approx(snappedf(default_value, step), default_value):
        var fine: Array = [1.0, 0.5, 0.1, 0.05, 0.01, 0.001]
        for f in fine:
            if float(f) < step and is_equal_approx(snappedf(default_value, float(f)), default_value):
                spec[2] = float(f)
                break
    return spec


static func _base_spec(key: String, default_value: float) -> Array:
    if key in TIME_KEYS:
        return [0.0, 10.0, 0.05]
    if key == "speed":
        if absf(default_value) <= 5.0:
            return [0.1, 5.0, 0.1]
        return [10.0, 1200.0, 10.0]
    if SPECS.has(key):
        return (SPECS[key] as Array).duplicate()
    if default_value != floorf(default_value):
        return [0.0, 100.0, 0.05]
    return [0.0, 2000.0, 10.0 if absf(default_value) >= 100.0 else 1.0]


static func clamp_number(key: String, default_value: float, value: float) -> float:
    var spec: Array = number_spec(key, default_value)
    var v := clampf(value, float(spec[0]), float(spec[1]))
    var step := float(spec[2])
    v = snappedf(v, step)
    return snappedf(clampf(v, float(spec[0]), float(spec[1])), 0.0001)


static func format_number(v: float) -> String:
    if v == floorf(v) and absf(v) < 1.0e9:
        return str(int(v))
    var s := "%.2f" % v
    while s.ends_with("0"):
        s = s.left(s.length() - 1)
    if s.ends_with("."):
        s = s.left(s.length() - 1)
    return s


# ------------------------------------------------------------------ shapes
static func anchor(kind: String, id: String) -> String:
    if kind == "enemy":
        return "bc"
    return str(TRAP_ANCHOR.get(id, "c"))


static func _n(p: Dictionary, key: String, fallback: float) -> float:
    var v: Variant = p.get(key, fallback)
    if v is float or v is int:
        return float(v)
    return fallback


static func body_size(kind: String, id: String, p: Dictionary) -> Vector2:
    if kind == "trap":
        if id in SPIKE_ROW_TRAPS:
            return Vector2(maxf(_n(p, "count", 3.0), 1.0) * SPIKE_W, SPIKE_H)
        if id in ROUND_TRAPS:
            var d := maxf(_n(p, "radius", 26.0), 8.0) * 2.0
            return Vector2(d, d)
        if id in BEAM_TRAPS:
            return Vector2(28.0, 28.0)
        if id in ZONE_TRAPS:
            return Vector2(36.0, 36.0)
        match id:
            "rotating_platform":
                return Vector2(maxf(_n(p, "length", 220.0), 20.0), maxf(_n(p, "thickness", 20.0), 6.0))
            "fake_checkpoint":
                return Vector2(26.0, 64.0)
            "clone_trap":
                return Vector2(36.0, 56.0)
            "fake_exit":
                return Vector2(70.0, 100.0)
            "teleport_trap":
                return Vector2(50.0, maxf(_n(p, "h", 86.0), 30.0))
            "time_bomb":
                return Vector2(36.0, 40.0)
            "visit_trap":
                return Vector2(40.0, 40.0)
            "flash_saw":
                return Vector2(maxf(_n(p, "w", 72.0), 20.0), 16.0)
            "fake_safe_zone":
                return Vector2(maxf(_n(p, "w", 200.0), 20.0), 20.0)
    if p.has("w") and p.has("h"):
        return Vector2(maxf(_n(p, "w", 40.0), 8.0), maxf(_n(p, "h", 40.0), 8.0))
    return Vector2(40.0, 40.0)


## The body of a trap or an enemy in world coordinates.
static func body_rect(kind: String, id: String, pos: Vector2, params: Dictionary) -> Rect2:
    var p: Dictionary = merged(kind, id, params)
    var s: Vector2 = body_size(kind, id, p)
    match anchor(kind, id):
        "tl":
            return Rect2(pos, s)
        "bl":
            return Rect2(pos + Vector2(0.0, -s.y), s)
        "bc":
            return Rect2(pos + Vector2(-s.x * 0.5, -s.y), s)
    return Rect2(pos - s * 0.5, s)


## A relative rectangle setting ("zone", "trigger_rect") in world coordinates. Empty Rect2 when the type has none.
static func rect_param(kind: String, id: String, pos: Vector2, params: Dictionary, key: String) -> Rect2:
    var p: Dictionary = merged(kind, id, params)
    var v: Variant = p.get(key, null)
    if not (v is Array) or (v as Array).size() < 4:
        return Rect2()
    var a: Array = v
    return Rect2(pos + Vector2(float(a[0]), float(a[1])), Vector2(float(a[2]), float(a[3])))


static func vector_param(kind: String, id: String, params: Dictionary, key: String) -> Vector2:
    var p: Dictionary = merged(kind, id, params)
    var v: Variant = p.get(key, null)
    if not (v is Array) or (v as Array).size() < 2:
        return Vector2.ZERO
    var a: Array = v
    return Vector2(float(a[0]), float(a[1]))


static func has_param(kind: String, id: String, key: String) -> bool:
    return defaults(kind, id).has(key)


## The direction a beam (laser, electric) points to, as a unit vector.
static func beam_direction(params: Dictionary) -> Vector2:
    match str(params.get("dir", "right")):
        "left":
            return Vector2.LEFT
        "up":
            return Vector2.UP
        "down":
            return Vector2.DOWN
    return Vector2.RIGHT
