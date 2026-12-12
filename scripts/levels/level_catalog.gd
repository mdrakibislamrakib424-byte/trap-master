extends RefCounted
## Reads the small header of every built level: name, special flag and number of secrets.
## Used by the level select screen. Results are cached.

static var _cache := {}


static func info(number: int) -> Dictionary:
    if _cache.has(number):
        return _cache[number]
    var out := {"exists": false, "name": "", "special": false, "secrets": 0}
    var path := SceneManager.level_data_path(number)
    if FileAccess.file_exists(path):
        var f := FileAccess.open(path, FileAccess.READ)
        if f != null:
            var parsed: Variant = JSON.parse_string(f.get_as_text())
            f.close()
            if typeof(parsed) == TYPE_DICTIONARY:
                var d: Dictionary = parsed
                out["exists"] = true
                out["name"] = str(d.get("name", ""))
                out["special"] = bool(d.get("special", false))
                var s: Variant = d.get("secrets", [])
                if s is Array:
                    out["secrets"] = (s as Array).size()
    _cache[number] = out
    return out
