extends RefCounted
## Mirrors TrapFactory for bosses. Reads res://data/bosses.json.

const DATA_PATH := "res://data/bosses.json"

static var _defs: Dictionary = {}
static var _order: Array = []
static var _loaded: bool = false


static func _load() -> void:
    if _loaded:
        return
    _loaded = true
    if not FileAccess.file_exists(DATA_PATH):
        push_warning("BossFactory: missing " + DATA_PATH)
        return
    var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
    if not (parsed is Dictionary):
        push_warning("BossFactory: bad json in " + DATA_PATH)
        return
    var list: Variant = (parsed as Dictionary).get("bosses", [])
    if not (list is Array):
        return
    for entry in list:
        if entry is Dictionary and entry.has("id"):
            var id: String = str(entry["id"])
            _defs[id] = entry
            _order.append(id)


static func ids() -> Array:
    _load()
    return _order.duplicate()


static func definition(id: String) -> Dictionary:
    _load()
    var d: Variant = _defs.get(id, {})
    if d is Dictionary:
        return d
    return {}


## Readable name for death messages. Empty string when id is not a boss.
static func display_name(id: String) -> String:
    var d: Dictionary = definition(id)
    return str(d.get("name", ""))


static func create(id: String, pos: Vector2, params: Dictionary = {}) -> Node2D:
    var def: Dictionary = definition(id)
    if def.is_empty():
        push_warning("BossFactory: unknown boss '%s'" % id)
        return null
    var script_res: GDScript = load(str(def.get("script", ""))) as GDScript
    if script_res == null:
        push_warning("BossFactory: cannot load script for '%s'" % id)
        return null
    var merged: Dictionary = {}
    var defaults: Variant = def.get("defaults", {})
    if defaults is Dictionary:
        merged = (defaults as Dictionary).duplicate(true)
    for k in params:
        merged[k] = params[k]
    var node: Node2D = script_res.new()
    node.call("configure", id, merged)
    node.position = pos
    return node
