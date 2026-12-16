extends "res://scripts/traps/trap_base.gd"
## Origin: bottom-centre of the trigger spot. A different trap fires on each visit:
## "variants" is a list of {"type": trap id or "none", "pos": [x, y], "params": {...}}.
## Visit 1 uses the first entry, visit 2 the second, and so on (the last one repeats).

const TrapFactory = preload("res://scripts/traps/trap_factory.gd")

var _spawned: Array = []


func _build() -> void:
    add_trigger(Rect2(-30.0, -130.0, 60.0, 140.0))


func _activate() -> void:
    var raw: Variant = data.get("variants", [])
    if typeof(raw) != TYPE_ARRAY or (raw as Array).is_empty():
        return
    var list: Array = raw
    var entry: Variant = list[clampi(_visits - 1, 0, list.size() - 1)]
    if typeof(entry) != TYPE_DICTIONARY:
        return
    var vd: Dictionary = entry
    var vid := str(vd.get("type", "none"))
    if vid == "none":
        return
    var pos := Vector2.ZERO
    var pv: Variant = vd.get("pos", [0, 0])
    if pv is Vector2:
        pos = pv
    elif pv is Array and (pv as Array).size() >= 2:
        pos = Vector2(float((pv as Array)[0]), float((pv as Array)[1]))
    var params: Dictionary = {}
    var pp: Variant = vd.get("params", {})
    if pp is Dictionary:
        params = (pp as Dictionary).duplicate()
    for key in ["fill", "top", "world", "theme"]:
        if data.has(key) and not params.has(key):
            params[key] = data[key]
    after(0.02, _spawn.bind(vid, pos, params))


## Runs outside the physics callback; after() cancels it if the trap is reset first.
func _spawn(vid: String, pos: Vector2, params: Dictionary) -> void:
    var child := TrapFactory.create(vid, pos, params)
    if child == null:
        return
    add_child(child)
    _spawned.append(child)
    child.trigger()


func _on_reset() -> void:
    for c in _spawned:
        if is_instance_valid(c):
            c.queue_free()
    _spawned.clear()
