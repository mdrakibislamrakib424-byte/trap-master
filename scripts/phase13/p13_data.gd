extends RefCounted
## Reads the Phase 13 data files in data/phase13/. All rewards, rules and challenges live there,
## so they can be tuned without touching any code.

const DIR := "res://data/phase13/"

static var _cache: Dictionary = {}


static func load_file(file_name: String) -> Dictionary:
    if _cache.has(file_name):
        return _cache[file_name]
    var out: Dictionary = {}
    var path := DIR + file_name
    if FileAccess.file_exists(path):
        var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
        if parsed is Dictionary:
            out = parsed
        else:
            push_error("Phase 13: %s is not valid JSON" % path)
    else:
        push_error("Phase 13: missing data file %s" % path)
    _cache[file_name] = out
    return out


static func list(file_name: String, key: String) -> Array:
    var v: Variant = load_file(file_name).get(key, [])
    if v is Array:
        return v
    return []


static func dict(file_name: String, key: String) -> Dictionary:
    var v: Variant = load_file(file_name).get(key, {})
    if v is Dictionary:
        return v
    return {}
