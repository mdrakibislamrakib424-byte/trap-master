extends RefCounted
## Phase 16: the level that is being edited, and everything that can be done to it.
##
## The level is kept in the same format as a level file (see data/custom_levels/*.json), so
## "export_level()" can be handed straight to CustomLevels.problems() / save_user_level().
## All changes go through the functions of this file: they keep the undo history, keep the
## data valid (sizes, limits, sorted checkpoints) and tell the screen with the "changed" signal.
##
## A selection is a Dictionary {"kind": String, "index": int}. Kinds: block, spike, trap, enemy,
## checkpoint, secret, sign, spawn, exit.

const Catalog = preload("res://scripts/editor/editor_catalog.gd")
const CustomLevels = preload("res://scripts/modes/custom_levels.gd")

signal changed

const MAX_UNDO := 80
const NO_SURFACE := -99999999.0
const MIN_BLOCK := 10
const MAX_NAME := 40
const MAX_AUTHOR := 30
const SIGN_DEFAULT_SIZE := 24
const HIT_ORDER := ["exit", "spawn", "secret", "checkpoint", "sign", "enemy", "trap", "spike", "block"]
const LIST_KEY := {
    "block": "blocks", "spike": "spikes", "trap": "traps", "enemy": "enemies",
    "checkpoint": "checkpoints", "secret": "secrets", "sign": "signs",
}
const ALLOWED_KEYS := ["name", "author", "world", "max_tier", "kill_y", "bounds", "spawn", "exit", "blocks",
        "spikes", "traps", "enemies", "signs", "secrets", "checkpoints", "hints"]
## What decides if a level can be finished. Names, signs and hints are not part of it.
const GAMEPLAY_KEYS := ["world", "max_tier", "kill_y", "spawn", "exit", "blocks", "spikes", "traps",
        "enemies", "checkpoints", "secrets"]

var level: Dictionary = {}
var selection: Dictionary = {}
var dirty: bool = false

var _undo: Array = []
var _redo: Array = []
var _in_gesture: bool = false
var _gesture_pushed: bool = false


# ------------------------------------------------------------------ building and loading
static func new_level(level_name: String, world: int) -> Dictionary:
    return {
        "name": level_name, "author": "", "world": world, "max_tier": 1, "kill_y": 1000,
        "spawn": [80, 600], "exit": [1200, 600],
        "blocks": [[-400, 600, 1800, 500]],
        "spikes": [], "traps": [], "enemies": [], "signs": [], "secrets": [], "checkpoints": [], "hints": [],
    }


## Whole numbers become ints (a level read from JSON has only floats), so a level looks the same
## before and after saving. Anything that is not a finite number becomes 0.
static func normalize(v: Variant) -> Variant:
    if v is float:
        var f: float = v
        if is_nan(f) or is_inf(f):
            return 0
        if f == floorf(f) and absf(f) < 1.0e9:
            return int(f)
        return snappedf(f, 0.0001)
    if v is Array:
        var out: Array = []
        for x in v:
            out.append(normalize(x))
        return out
    if v is Dictionary:
        var d: Dictionary = {}
        for k in v:
            d[k] = normalize(v[k])
        return d
    return v


## Fills in everything a level file may leave out, and keeps only the parts the game knows.
static func ensure_shape(d: Dictionary) -> Dictionary:
    for key in d.keys():
        if not (str(key) in ALLOWED_KEYS):
            d.erase(key)
    for key in LIST_KEY.values():
        if not (d.get(key, null) is Array):
            d[key] = []
    if not (d.get("hints", null) is Array):
        d["hints"] = []
    if not (d.get("name", null) is String):
        d["name"] = "My Level"
    if not (d.get("author", null) is String):
        d["author"] = ""
    for key in ["world", "max_tier", "kill_y"]:
        var fallback: int = 1000 if key == "kill_y" else 1
        var cur: Variant = d.get(key, fallback)
        if not (cur is int or cur is float):
            d[key] = fallback
    for key in ["spawn", "exit"]:
        var p: Variant = d.get(key, null)
        if not (p is Array) or (p as Array).size() < 2:
            d[key] = [80, 600] if key == "spawn" else [1200, 600]
    return d


func load_level(data: Dictionary) -> void:
    var copy: Dictionary = data.duplicate(true)
    var norm: Variant = normalize(copy)
    level = ensure_shape(norm as Dictionary)
    selection = {}
    _undo.clear()
    _redo.clear()
    _in_gesture = false
    dirty = false
    changed.emit()


# ------------------------------------------------------------------ undo / redo
func begin_gesture() -> void:
    _in_gesture = true
    _gesture_pushed = false


func end_gesture() -> void:
    _in_gesture = false
    _gesture_pushed = false


func can_undo() -> bool:
    return not _undo.is_empty()


func can_redo() -> bool:
    return not _redo.is_empty()


func _push_undo() -> void:
    _undo.append(JSON.stringify(level))
    if _undo.size() > MAX_UNDO:
        _undo.pop_front()


## Called before every change: remembers the level for undo (once per gesture) and marks it changed.
func _mutate() -> void:
    if not _in_gesture or not _gesture_pushed:
        _push_undo()
        _gesture_pushed = true
    _redo.clear()
    dirty = true


func undo() -> bool:
    if _undo.is_empty():
        return false
    _redo.append(JSON.stringify(level))
    _restore(str(_undo.pop_back()))
    return true


func redo() -> bool:
    if _redo.is_empty():
        return false
    _undo.append(JSON.stringify(level))
    _restore(str(_redo.pop_back()))
    return true


func _restore(text: String) -> void:
    var parsed: Variant = JSON.parse_string(text)
    if parsed is Dictionary:
        var norm: Variant = normalize(parsed)
        level = ensure_shape(norm as Dictionary)
    selection = {}
    dirty = true
    changed.emit()


# ------------------------------------------------------------------ selection
func select(kind: String, index: int) -> void:
    selection = {"kind": kind, "index": index}
    changed.emit()


func clear_selection() -> void:
    if selection.is_empty():
        return
    selection = {}
    changed.emit()


func has_selection() -> bool:
    return not selection.is_empty() and _obj(selection) != null


func same_selection(a: Dictionary, b: Dictionary) -> bool:
    return not a.is_empty() and not b.is_empty() and str(a.get("kind", "")) == str(b.get("kind", "")) \
            and int(a.get("index", -1)) == int(b.get("index", -2))


# ------------------------------------------------------------------ access to objects
func _obj(sel: Dictionary) -> Variant:
    var kind := str(sel.get("kind", ""))
    var index := int(sel.get("index", 0))
    if kind == "spawn" or kind == "exit":
        return level[kind]
    if not LIST_KEY.has(kind):
        return null
    var list: Array = level[LIST_KEY[kind]]
    if index < 0 or index >= list.size():
        return null
    return list[index]


func count_of(kind: String) -> int:
    if kind == "spawn" or kind == "exit":
        return 1
    if not LIST_KEY.has(kind):
        return 0
    return (level[LIST_KEY[kind]] as Array).size()


func type_of(sel: Dictionary) -> String:
    var kind := str(sel.get("kind", ""))
    if kind == "trap" or kind == "enemy":
        var o: Variant = _obj(sel)
        if o is Dictionary:
            return str((o as Dictionary).get("type", ""))
    return ""


func get_pos(sel: Dictionary) -> Vector2:
    var o: Variant = _obj(sel)
    if o == null:
        return Vector2.ZERO
    var kind := str(sel.get("kind", ""))
    var arr: Array = []
    if kind == "trap" or kind == "enemy" or kind == "sign":
        var d: Dictionary = o
        arr = d.get("pos", [0, 0])
    else:
        arr = o
    return Vector2(float(arr[0]), float(arr[1]))


func set_pos(sel: Dictionary, v: Vector2) -> void:
    var o: Variant = _obj(sel)
    if o == null:
        return
    var x := int(roundf(v.x))
    var y := int(roundf(v.y))
    var cur := get_pos(sel)
    if int(roundf(cur.x)) == x and int(roundf(cur.y)) == y:
        return
    _mutate()
    var kind := str(sel.get("kind", ""))
    if kind == "trap" or kind == "enemy" or kind == "sign":
        var d: Dictionary = o
        d["pos"] = [x, y]
    else:
        var a: Array = o
        a[0] = x
        a[1] = y
    if kind == "checkpoint":
        _resort_checkpoints()
    changed.emit()


func _resort_checkpoints() -> void:
    var list: Array = level["checkpoints"]
    var had := str(selection.get("kind", "")) == "checkpoint"
    var sx := 0
    var sy := 0
    if had:
        var cur: Array = list[int(selection["index"])]
        sx = int(cur[0])
        sy = int(cur[1])
    list.sort_custom(func(a: Variant, b: Variant) -> bool:
        var aa: Array = a
        var bb: Array = b
        return int(aa[0]) < int(bb[0]) or (int(aa[0]) == int(bb[0]) and int(aa[1]) < int(bb[1])))
    if had:
        for i in list.size():
            var c: Array = list[i]
            if int(c[0]) == sx and int(c[1]) == sy:
                selection["index"] = i
                break


## The rectangle an object takes in the world (to draw it and to find it with a finger).
func sel_rect(sel: Dictionary) -> Rect2:
    var o: Variant = _obj(sel)
    if o == null:
        return Rect2()
    var kind := str(sel.get("kind", ""))
    var pos := get_pos(sel)
    match kind:
        "block":
            var b: Array = o
            return Rect2(float(b[0]), float(b[1]), float(b[2]), float(b[3]))
        "spike":
            var s: Array = o
            return Rect2(pos.x, pos.y - Catalog.SPIKE_H, float(s[2]) * Catalog.SPIKE_W, Catalog.SPIKE_H)
        "trap", "enemy":
            var d: Dictionary = o
            return Catalog.body_rect(kind, str(d.get("type", "")), pos, _params_of(d))
        "checkpoint":
            return Rect2(pos.x - 14.0, pos.y - 64.0, 28.0, 64.0)
        "secret":
            return Rect2(pos.x - 16.0, pos.y - 34.0, 32.0, 34.0)
        "sign":
            var sg: Dictionary = o
            var size := float(sg.get("size", SIGN_DEFAULT_SIZE))
            var text := str(sg.get("text", ""))
            return Rect2(pos.x, pos.y, maxf(60.0, float(text.length()) * size * 0.58), size * 1.4)
        "spawn":
            return Rect2(pos.x - 18.0, pos.y - 52.0, 36.0, 52.0)
        "exit":
            return Rect2(pos.x - 32.0, pos.y - 100.0, 64.0, 100.0)
    return Rect2()


func _params_of(d: Dictionary) -> Dictionary:
    var p: Variant = d.get("params", {})
    if p is Dictionary:
        return p
    return {}


## Finds the object under a world position. tol = how many world pixels around a small object still count.
func hit_test(p: Vector2, tol: float) -> Dictionary:
    for kind in HIT_ORDER:
        var k := str(kind)
        var n := count_of(k)
        for i in range(n - 1, -1, -1):
            var sel := {"kind": k, "index": i}
            var r := sel_rect(sel)
            if k != "block":
                r = r.grow(tol)
            if r.has_point(p):
                return sel
    # zones (wind, water ...) are big and thin: they are found only when nothing else is there
    var traps: Array = level["traps"]
    for i in range(traps.size() - 1, -1, -1):
        var sel2 := {"kind": "trap", "index": i}
        for z in zone_rects(sel2):
            if (z as Rect2).has_point(p):
                return sel2
    return {}


## The zone and trigger rectangles of a trap or enemy, in world coordinates.
func zone_rects(sel: Dictionary) -> Array:
    var out: Array = []
    var kind := str(sel.get("kind", ""))
    if kind != "trap" and kind != "enemy":
        return out
    var o: Variant = _obj(sel)
    if not (o is Dictionary):
        return out
    var d: Dictionary = o
    var id := str(d.get("type", ""))
    var pos := get_pos(sel)
    for key in Catalog.RECT_KEYS:
        if Catalog.has_param(kind, id, str(key)):
            var r := Catalog.rect_param(kind, id, pos, _params_of(d), str(key))
            if r.size.x > 0.0 and r.size.y > 0.0:
                out.append(r)
    return out


## The union of everything in the level, to fit it on the screen.
func content_rect() -> Rect2:
    var first := true
    var out := Rect2()
    for kind in HIT_ORDER:
        for i in count_of(str(kind)):
            var r := sel_rect({"kind": str(kind), "index": i})
            if r.size == Vector2.ZERO:
                continue
            if first:
                out = r
                first = false
            else:
                out = out.merge(r)
    return out


# ------------------------------------------------------------------ surfaces (for snapping onto the floor)
## The top of the block under (x, y_hint), within `up` pixels above and `down` pixels below y_hint.
## Returns NO_SURFACE when there is none.
func find_surface(x: float, y_hint: float, up: float, down: float) -> float:
    var best := NO_SURFACE
    var best_dist := INF
    for b in level["blocks"]:
        var ba: Array = b
        var bx := float(ba[0])
        var by := float(ba[1])
        if x < bx or x > bx + float(ba[2]):
            continue
        if by < y_hint - up or by > y_hint + down:
            continue
        var dist := absf(by - y_hint)
        if dist < best_dist:
            best_dist = dist
            best = by
    return best


## A position for a new or moved object: on the grid, and standing on the floor if it is a thing that stands.
func snap_position(kind: String, id: String, raw: Vector2, grid: float) -> Vector2:
    var g := maxf(grid, 1.0)
    var p := Vector2(snappedf(raw.x, g), snappedf(raw.y, g))
    var standing := kind in ["spawn", "exit", "checkpoint", "secret", "spike"]
    if kind == "trap" or kind == "enemy":
        standing = Catalog.is_standing(kind, id)
    if standing:
        var sy := find_surface(p.x, raw.y, 90.0, 90.0)
        if sy > NO_SURFACE + 1.0:
            p.y = sy
    return p


# ------------------------------------------------------------------ adding
## "" when one more of this kind fits, otherwise the reason why not.
func can_add(kind: String) -> String:
    if not LIST_KEY.has(kind):
        return ""
    var key := str(LIST_KEY[kind])
    var limit := int(CustomLevels.LIMITS.get(key, 9999))
    if (level[key] as Array).size() >= limit:
        return Loc.t("Limit reached: at most %d of this kind.") % limit
    return ""


func add_block(r: Rect2) -> int:
    if can_add("block") != "":
        return -1
    _mutate()
    var x := int(roundf(r.position.x))
    var y := int(roundf(r.position.y))
    var w := maxi(int(roundf(r.size.x)), MIN_BLOCK)
    var h := maxi(int(roundf(r.size.y)), MIN_BLOCK)
    (level["blocks"] as Array).append([x, y, w, h])
    var index := (level["blocks"] as Array).size() - 1
    changed.emit()
    return index


func add_spike(pos: Vector2, count: int) -> int:
    if can_add("spike") != "":
        return -1
    _mutate()
    (level["spikes"] as Array).append([int(roundf(pos.x)), int(roundf(pos.y)), clampi(count, 1, CustomLevels.MAX_SPIKE_COUNT)])
    var index := (level["spikes"] as Array).size() - 1
    changed.emit()
    return index


func add_trap(id: String, pos: Vector2) -> int:
    if can_add("trap") != "" or Catalog.definition("trap", id).is_empty():
        return -1
    _mutate()
    (level["traps"] as Array).append({"type": id, "pos": [int(roundf(pos.x)), int(roundf(pos.y))]})
    var index := (level["traps"] as Array).size() - 1
    changed.emit()
    return index


func add_enemy(id: String, pos: Vector2) -> int:
    if can_add("enemy") != "" or Catalog.definition("enemy", id).is_empty():
        return -1
    _mutate()
    (level["enemies"] as Array).append({"type": id, "pos": [int(roundf(pos.x)), int(roundf(pos.y))]})
    var index := (level["enemies"] as Array).size() - 1
    changed.emit()
    return index


## Checkpoints are kept from left to right. Returns the index the new one got.
func add_checkpoint(pos: Vector2) -> int:
    if can_add("checkpoint") != "":
        return -1
    _mutate()
    var x := int(roundf(pos.x))
    var y := int(roundf(pos.y))
    var list: Array = level["checkpoints"]
    list.append([x, y])
    var saved := selection
    selection = {"kind": "checkpoint", "index": list.size() - 1}
    _resort_checkpoints()
    var index := int(selection["index"])
    selection = saved
    changed.emit()
    return index


func add_secret(pos: Vector2) -> int:
    if can_add("secret") != "":
        return -1
    _mutate()
    (level["secrets"] as Array).append([int(roundf(pos.x)), int(roundf(pos.y))])
    var index := (level["secrets"] as Array).size() - 1
    changed.emit()
    return index


func add_sign(pos: Vector2, text: String) -> int:
    if can_add("sign") != "":
        return -1
    _mutate()
    (level["signs"] as Array).append({"pos": [int(roundf(pos.x)), int(roundf(pos.y))], "text": text.left(80), "size": SIGN_DEFAULT_SIZE})
    var index := (level["signs"] as Array).size() - 1
    changed.emit()
    return index


# ------------------------------------------------------------------ deleting and copying
func can_delete(sel: Dictionary) -> bool:
    var kind := str(sel.get("kind", ""))
    return kind != "spawn" and kind != "exit" and _obj(sel) != null


func delete_object(sel: Dictionary) -> bool:
    if not can_delete(sel):
        return false
    _mutate()
    var kind := str(sel.get("kind", ""))
    var index := int(sel.get("index", 0))
    (level[LIST_KEY[kind]] as Array).remove_at(index)
    if same_selection(selection, sel):
        selection = {}
    elif str(selection.get("kind", "")) == kind and int(selection.get("index", -1)) > index:
        selection["index"] = int(selection["index"]) - 1
    changed.emit()
    return true


## Copies an object a little to the right. Returns the selection of the copy or {}.
func duplicate_object(sel: Dictionary) -> Dictionary:
    var kind := str(sel.get("kind", ""))
    if kind == "spawn" or kind == "exit" or _obj(sel) == null:
        return {}
    if can_add(kind) != "":
        return {}
    _mutate()
    var copy: Variant = (_obj(sel) as Variant).duplicate(true)
    var list: Array = level[LIST_KEY[kind]]
    var offset := 60
    if kind == "block":
        offset = int((copy as Array)[2])
    if kind == "trap" or kind == "enemy" or kind == "sign":
        var d: Dictionary = copy
        var pa: Array = d["pos"]
        d["pos"] = [int(pa[0]) + offset, int(pa[1])]
    else:
        var a: Array = copy
        a[0] = int(a[0]) + offset
    list.append(copy)
    var out := {"kind": kind, "index": list.size() - 1}
    if kind == "checkpoint":
        var saved := selection
        selection = out
        _resort_checkpoints()
        out = selection.duplicate()
        selection = saved
    changed.emit()
    return out


# ------------------------------------------------------------------ blocks and spikes
func get_block(index: int) -> Rect2:
    return sel_rect({"kind": "block", "index": index})


func set_block(index: int, r: Rect2) -> void:
    var list: Array = level["blocks"]
    if index < 0 or index >= list.size():
        return
    var x := int(roundf(r.position.x))
    var y := int(roundf(r.position.y))
    var w := maxi(int(roundf(r.size.x)), MIN_BLOCK)
    var h := maxi(int(roundf(r.size.y)), MIN_BLOCK)
    var b: Array = list[index]
    if int(b[0]) == x and int(b[1]) == y and int(b[2]) == w and int(b[3]) == h:
        return
    _mutate()
    b[0] = x
    b[1] = y
    b[2] = w
    b[3] = h
    changed.emit()


func get_spike_count(index: int) -> int:
    var list: Array = level["spikes"]
    if index < 0 or index >= list.size():
        return 0
    return int((list[index] as Array)[2])


func set_spike_count(index: int, count: int) -> void:
    var list: Array = level["spikes"]
    if index < 0 or index >= list.size():
        return
    var c := clampi(count, 1, CustomLevels.MAX_SPIKE_COUNT)
    var s: Array = list[index]
    if int(s[2]) == c:
        return
    _mutate()
    s[2] = c
    changed.emit()


# ------------------------------------------------------------------ settings of traps and enemies
func get_param(sel: Dictionary, key: String) -> Variant:
    var o: Variant = _obj(sel)
    if not (o is Dictionary):
        return null
    var d: Dictionary = o
    var kind := str(sel.get("kind", ""))
    var merged: Dictionary = Catalog.merged(kind, str(d.get("type", "")), _params_of(d))
    return merged.get(key, null)


func default_param(sel: Dictionary, key: String) -> Variant:
    var o: Variant = _obj(sel)
    if not (o is Dictionary):
        return null
    var d: Dictionary = o
    return Catalog.defaults(str(sel.get("kind", "")), str(d.get("type", ""))).get(key, null)


func has_overrides(sel: Dictionary) -> bool:
    var o: Variant = _obj(sel)
    if not (o is Dictionary):
        return false
    return not _params_of(o as Dictionary).is_empty()


## 3 and 3.0 are the same setting.
static func _same(a: Variant, b: Variant) -> bool:
    return str(normalize(a)) == str(normalize(b))


## Writes a setting. A value equal to the default is removed again, so a file only holds what was changed.
func set_param(sel: Dictionary, key: String, value: Variant) -> void:
    var o: Variant = _obj(sel)
    if not (o is Dictionary):
        return
    var d: Dictionary = o
    var current: Variant = get_param(sel, key)
    var norm: Variant = normalize(value)
    if _same(current, norm):
        return
    _mutate()
    var params: Dictionary = {}
    if d.get("params", null) is Dictionary:
        params = d["params"]
    var def: Variant = default_param(sel, key)
    if _same(def, norm):
        params.erase(key)
    else:
        params[key] = norm
    if params.is_empty():
        d.erase("params")
    else:
        d["params"] = params
    changed.emit()


func reset_params(sel: Dictionary) -> void:
    var o: Variant = _obj(sel)
    if not (o is Dictionary) or not has_overrides(sel):
        return
    _mutate()
    (o as Dictionary).erase("params")
    changed.emit()


func set_sign_text(index: int, text: String) -> void:
    var list: Array = level["signs"]
    if index < 0 or index >= list.size():
        return
    var d: Dictionary = list[index]
    var t := text.left(80)
    if str(d.get("text", "")) == t:
        return
    _mutate()
    d["text"] = t
    changed.emit()


func set_sign_size(index: int, size: int) -> void:
    var list: Array = level["signs"]
    if index < 0 or index >= list.size():
        return
    var d: Dictionary = list[index]
    var s := clampi(size, 10, 60)
    if int(d.get("size", SIGN_DEFAULT_SIZE)) == s:
        return
    _mutate()
    d["size"] = s
    changed.emit()


# ------------------------------------------------------------------ handles (the dots that are dragged to resize)
## [{"id": String, "pos": Vector2}] of the selected object.
func handles(sel: Dictionary) -> Array:
    var out: Array = []
    var kind := str(sel.get("kind", ""))
    var o: Variant = _obj(sel)
    if o == null:
        return out
    var r := sel_rect(sel)
    if kind == "block":
        out.append({"id": "tl", "pos": r.position})
        out.append({"id": "tr", "pos": Vector2(r.end.x, r.position.y)})
        out.append({"id": "bl", "pos": Vector2(r.position.x, r.end.y)})
        out.append({"id": "br", "pos": r.end})
        return out
    if kind == "spike":
        out.append({"id": "count", "pos": Vector2(r.end.x, r.position.y + r.size.y * 0.5)})
        return out
    if kind != "trap" and kind != "enemy":
        return out
    var d: Dictionary = o
    var id := str(d.get("type", ""))
    var params := _params_of(d)
    var merged: Dictionary = Catalog.merged(kind, id, params)
    var pos := get_pos(sel)
    for key in Catalog.VECTOR_KEYS:
        if merged.has(key) and merged[key] is Array:
            out.append({"id": "v:" + str(key), "pos": pos + Catalog.vector_param(kind, id, params, str(key))})
    for key in Catalog.RECT_KEYS:
        if merged.has(key) and merged[key] is Array:
            var zr := Catalog.rect_param(kind, id, pos, params, str(key))
            out.append({"id": "rtl:" + str(key), "pos": zr.position})
            out.append({"id": "rbr:" + str(key), "pos": zr.end})
    if kind == "trap" and id in Catalog.SPIKE_ROW_TRAPS:
        out.append({"id": "count", "pos": Vector2(r.end.x, r.position.y + r.size.y * 0.5)})
    elif id in Catalog.BEAM_TRAPS and kind == "trap":
        var dir := Catalog.beam_direction(merged)
        out.append({"id": "length", "pos": pos + dir * float(merged.get("length", 250))})
    elif id == "rotating_platform" and kind == "trap":
        out.append({"id": "length", "pos": Vector2(r.end.x, pos.y)})
    elif id in Catalog.ROUND_TRAPS and kind == "trap":
        out.append({"id": "radius", "pos": pos + Vector2(float(merged.get("radius", 26)), 0.0)})
    elif merged.has("w") and merged.has("h") and not (id in Catalog.ZONE_TRAPS):
        out.append({"id": "size", "pos": _size_handle_pos(kind, id, r)})
    elif merged.has("w") and (id == "flash_saw" or id == "fake_safe_zone"):
        out.append({"id": "width", "pos": Vector2(r.end.x, r.position.y + r.size.y * 0.5)})
    if kind == "enemy" and merged.has("range"):
        out.append({"id": "range", "pos": pos + Vector2(float(merged.get("range", 160)) * 0.5, 0.0)})
    return out


func _size_handle_pos(kind: String, id: String, r: Rect2) -> Vector2:
    match Catalog.anchor(kind, id):
        "tl":
            return r.end
        "bl":
            return Vector2(r.end.x, r.position.y)
        "bc":
            return Vector2(r.end.x, r.position.y)
    return r.end


## Moves one handle to a world position (already snapped by the caller where that makes sense).
func drag_handle(sel: Dictionary, handle_id: String, world: Vector2, grid: float) -> void:
    var kind := str(sel.get("kind", ""))
    var g := maxf(grid, 1.0)
    if kind == "block":
        var index := int(sel.get("index", 0))
        var r := get_block(index)
        var tl := r.position
        var br := r.end
        var p := Vector2(snappedf(world.x, g), snappedf(world.y, g))
        match handle_id:
            "tl":
                tl = p
            "tr":
                br.x = p.x
                tl.y = p.y
            "bl":
                tl.x = p.x
                br.y = p.y
            "br":
                br = p
        var nx := minf(tl.x, br.x)
        var ny := minf(tl.y, br.y)
        var nw := maxf(absf(br.x - tl.x), float(MIN_BLOCK))
        var nh := maxf(absf(br.y - tl.y), float(MIN_BLOCK))
        set_block(index, Rect2(nx, ny, nw, nh))
        return
    if kind == "spike":
        var si := int(sel.get("index", 0))
        var start := get_pos(sel)
        set_spike_count(si, int(roundf((world.x - start.x) / Catalog.SPIKE_W)))
        return
    if kind != "trap" and kind != "enemy":
        return
    var o: Variant = _obj(sel)
    if not (o is Dictionary):
        return
    var d: Dictionary = o
    var id := str(d.get("type", ""))
    var pos := get_pos(sel)
    var rel := world - pos
    var rsnap := Vector2(snappedf(rel.x, g), snappedf(rel.y, g))
    var merged: Dictionary = Catalog.merged(kind, id, _params_of(d))
    if handle_id.begins_with("v:"):
        var key := handle_id.substr(2)
        set_param(sel, key, [int(rsnap.x), int(rsnap.y)])
    elif handle_id.begins_with("rtl:") or handle_id.begins_with("rbr:"):
        var rkey := handle_id.substr(4)
        var cur: Array = merged.get(rkey, [0, 0, 100, 100])
        var x0 := float(cur[0])
        var y0 := float(cur[1])
        var x1 := x0 + float(cur[2])
        var y1 := y0 + float(cur[3])
        if handle_id.begins_with("rtl:"):
            x0 = rsnap.x
            y0 = rsnap.y
        else:
            x1 = rsnap.x
            y1 = rsnap.y
        var nx0 := minf(x0, x1)
        var ny0 := minf(y0, y1)
        set_param(sel, rkey, [int(nx0), int(ny0), int(maxf(absf(x1 - x0), 10.0)), int(maxf(absf(y1 - y0), 10.0))])
    else:
        match handle_id:
            "count":
                var r2 := sel_rect(sel)
                set_param(sel, "count", clampi(int(roundf((world.x - r2.position.x) / Catalog.SPIKE_W)), 1, CustomLevels.MAX_SPIKE_COUNT))
            "length":
                var dir := Catalog.beam_direction(merged)
                var len_value := rel.dot(dir)
                if id == "rotating_platform":
                    len_value = absf(rel.x) * 2.0
                set_param(sel, "length", Catalog.clamp_number("length", 250.0, snappedf(len_value, g)))
            "radius":
                set_param(sel, "radius", Catalog.clamp_number("radius", 26.0, absf(rel.x)))
            "range":
                set_param(sel, "range", Catalog.clamp_number("range", 160.0, snappedf(absf(rel.x) * 2.0, g)))
            "width":
                var r3 := sel_rect(sel)
                set_param(sel, "w", Catalog.clamp_number("w", 72.0, snappedf(world.x - r3.position.x, g)))
            "size":
                _drag_size(sel, kind, id, world, g)


func _drag_size(sel: Dictionary, kind: String, id: String, world: Vector2, g: float) -> void:
    var pos := get_pos(sel)
    var w := 0.0
    var h := 0.0
    match Catalog.anchor(kind, id):
        "tl":
            w = world.x - pos.x
            h = world.y - pos.y
        "bl":
            w = world.x - pos.x
            h = pos.y - world.y
        "bc":
            w = (world.x - pos.x) * 2.0
            h = pos.y - world.y
        _:
            w = absf(world.x - pos.x) * 2.0
            h = absf(world.y - pos.y) * 2.0
    set_param(sel, "w", Catalog.clamp_number("w", 100.0, snappedf(w, g)))
    set_param(sel, "h", Catalog.clamp_number("h", 40.0, snappedf(h, g)))


# ------------------------------------------------------------------ level settings
func set_level_name(value: String) -> void:
    var v := value.strip_edges().left(MAX_NAME)
    if str(level.get("name", "")) == v:
        return
    _mutate()
    level["name"] = v
    changed.emit()


func set_author(value: String) -> void:
    var v := value.strip_edges().left(MAX_AUTHOR)
    if str(level.get("author", "")) == v:
        return
    _mutate()
    level["author"] = v
    changed.emit()


func set_world(world: int, world_count: int) -> void:
    var w := clampi(world, 1, maxi(world_count, 1))
    if int(level.get("world", 1)) == w:
        return
    _mutate()
    level["world"] = w
    changed.emit()


func set_tier(tier: int) -> void:
    var t := clampi(tier, 1, 2)
    if int(level.get("max_tier", 1)) == t:
        return
    _mutate()
    level["max_tier"] = t
    changed.emit()


func set_kill_y(value: int) -> void:
    var v := clampi(value, -2000, 20000)
    if int(level.get("kill_y", 1000)) == v:
        return
    _mutate()
    level["kill_y"] = v
    changed.emit()


func hints() -> Array:
    return level["hints"]


func set_hint(index: int, text: String) -> void:
    var list: Array = level["hints"]
    if index < 0 or index >= list.size() or str(list[index]) == text.left(120):
        return
    _mutate()
    list[index] = text.left(120)
    changed.emit()


func add_hint() -> bool:
    var list: Array = level["hints"]
    if list.size() >= int(CustomLevels.LIMITS["hints"]):
        return false
    _mutate()
    list.append("")
    changed.emit()
    return true


func remove_hint(index: int) -> void:
    var list: Array = level["hints"]
    if index < 0 or index >= list.size():
        return
    _mutate()
    list.remove_at(index)
    changed.emit()


# ------------------------------------------------------------------ export, checking, verifying
## The level as it is written to a level file: clean, sorted, without anything the game does not know.
func export_level() -> Dictionary:
    return export_data(level)


static func export_data(src: Dictionary) -> Dictionary:
    var out: Dictionary = src.duplicate(true)
    var norm: Variant = normalize(out)
    out = ensure_shape(norm as Dictionary)
    out.erase("bounds")
    out["name"] = str(out["name"]).strip_edges().left(MAX_NAME)
    out["author"] = str(out["author"]).strip_edges().left(MAX_AUTHOR)
    for key in ["traps", "enemies"]:
        var kind := "trap" if key == "traps" else "enemy"
        for item in out[key]:
            var d: Dictionary = item
            if not (d.get("params", null) is Dictionary):
                d.erase("params")
                continue
            var params: Dictionary = d["params"]
            var def: Dictionary = Catalog.defaults(kind, str(d.get("type", "")))
            for pk in params.keys():
                if not def.has(pk) or _same(def[pk], params[pk]):
                    params.erase(pk)
            if params.is_empty():
                d.erase("params")
    (out["checkpoints"] as Array).sort_custom(func(a: Variant, b: Variant) -> bool:
        var aa: Array = a
        var bb: Array = b
        return int(aa[0]) < int(bb[0]) or (int(aa[0]) == int(bb[0]) and int(aa[1]) < int(bb[1])))
    var cleaned: Array = []
    for h in out["hints"]:
        if str(h).strip_edges() != "":
            cleaned.append(str(h).strip_edges())
    out["hints"] = cleaned
    return out


## Every problem of the level (see CustomLevels.problems). Empty = the level can be played.
func problems() -> Array:
    return CustomLevels.problems(export_level())


## A fingerprint of everything that decides whether the level can be finished.
static func hash_of(data: Dictionary) -> String:
    var core: Dictionary = {}
    for key in GAMEPLAY_KEYS:
        var fallback: Variant = []
        if key == "kill_y":
            fallback = 1000
        elif key == "max_tier" or key == "world":
            fallback = 1
        core[key] = data.get(key, fallback)
    var norm: Variant = normalize(core)
    return JSON.stringify(norm, "", true).sha256_text()


func gameplay_hash() -> String:
    return hash_of(export_level())


## A fingerprint of the whole level file (also the name, the author, the signs and the hints).
## The published level is only "the same" as the draft when this one is the same too.
static func full_hash_of(data: Dictionary) -> String:
    var norm: Variant = normalize(export_data(data))
    return JSON.stringify(norm, "", true).sha256_text()


func full_hash() -> String:
    return full_hash_of(level)


## Short text for the status line: how many things are in the level.
func summary() -> String:
    return Loc.t("%d blocks, %d spikes, %d traps, %d enemies") % [
        count_of("block"), count_of("spike"), count_of("trap"), count_of("enemy")]
