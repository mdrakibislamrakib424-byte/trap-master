extends RefCounted
## Picks the funny message shown after a death (data/death_messages.json).
## Priority: "almost" (died close to the next checkpoint), "rage" (many deaths in a row),
## a message for the trap that killed the player, then the default pool.
## The same message is never shown twice in a row.

const PATH := "res://data/death_messages.json"

static var _data: Dictionary = {}
static var _loaded := false
static var _last := ""


static func _ensure_loaded() -> void:
    if _loaded:
        return
    _loaded = true
    var f := FileAccess.open(PATH, FileAccess.READ)
    if f == null:
        push_warning("death_messages.json not found")
        return
    var parsed: Variant = JSON.parse_string(f.get_as_text())
    f.close()
    if typeof(parsed) == TYPE_DICTIONARY:
        _data = parsed


static func _list(key: String) -> Array:
    var v: Variant = _data.get(key, [])
    if v is Array:
        return v
    return []


static func pick(cause: String, almost: bool, rage: float) -> String:
    _ensure_loaded()
    var pool: Array = []
    if almost and randf() < 0.6:
        pool = _list("almost")
    elif rage >= 0.8 and randf() < 0.6:
        pool = _list("rage")
    else:
        var causes: Variant = _data.get("causes", {})
        if causes is Dictionary and (causes as Dictionary).has(cause) and randf() < 0.75:
            var cp: Variant = (causes as Dictionary)[cause]
            if cp is Array:
                pool = cp
        if pool.is_empty():
            pool = _list("default")
    return _choose(pool)


static func welcome_back() -> String:
    _ensure_loaded()
    return _choose(_list("welcome_back"))


static func _choose(pool: Array) -> String:
    if pool.is_empty():
        return "Nice Try!"
    var msg := str(pool[randi() % pool.size()])
    if pool.size() > 1:
        for attempt in 4:
            if msg != _last:
                break
            msg = str(pool[randi() % pool.size()])
    _last = msg
    return msg
