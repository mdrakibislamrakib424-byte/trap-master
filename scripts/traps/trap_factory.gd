extends RefCounted
## Creates traps from data/traps.json. To add a new trap: write a script that extends
## trap_base.gd, then add one entry to traps.json. No other code has to change.

const TRAPS_PATH := "res://data/traps.json"

static var _defs: Dictionary = {}
static var _order: Array = []
static var _loaded := false


static func _ensure_loaded() -> void:
    if _loaded:
        return
    _loaded = true
    var f := FileAccess.open(TRAPS_PATH, FileAccess.READ)
    if f == null:
        push_error("traps.json not found")
        return
    var parsed: Variant = JSON.parse_string(f.get_as_text())
    f.close()
    if typeof(parsed) != TYPE_DICTIONARY:
        push_error("traps.json is invalid")
        return
    var list: Variant = (parsed as Dictionary).get("traps", [])
    if list is Array:
        for entry in list:
            if typeof(entry) == TYPE_DICTIONARY and (entry as Dictionary).has("id"):
                var id := str(entry["id"])
                _defs[id] = entry
                _order.append(id)


static func ids() -> Array:
    _ensure_loaded()
    return _order.duplicate()


static func definition(id: String) -> Dictionary:
    _ensure_loaded()
    if _defs.has(id):
        return _defs[id]
    return {}


static func create(id: String, pos: Vector2, params: Dictionary = {}) -> Node2D:
    _ensure_loaded()
    if not _defs.has(id):
        push_error("Unknown trap id: %s" % id)
        return null
    var def: Dictionary = _defs[id]
    var script := load(str(def["script"])) as GDScript
    if script == null:
        push_error("Trap script missing for %s" % id)
        return null
    var node: Node2D = script.new()
    node.position = pos
    var merged: Dictionary = {}
    var defaults: Variant = def.get("defaults", {})
    if defaults is Dictionary:
        merged = (defaults as Dictionary).duplicate(true)
    merged.merge(params, true)
    node.call("configure", id, merged)
    return node
