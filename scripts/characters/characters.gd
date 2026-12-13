extends RefCounted
## Reads data/characters.json (Phase 9). Add an entry there to add a character or a skin;
## no code has to change. Characters only differ in looks: movement is the same for all.

const DATA_PATH := "res://data/characters.json"

static var _list: Array = []


static func all() -> Array:
    if _list.is_empty():
        var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH))
        if parsed is Dictionary:
            var found: Variant = (parsed as Dictionary).get("characters", [])
            if found is Array:
                _list = found
        if _list.is_empty():
            push_error("characters.json is missing or invalid")
    return _list


static func get_character(id: String) -> Dictionary:
    for c in all():
        if str(c["id"]) == id:
            return c
    return all()[0] if not all().is_empty() else {}


static func get_skin(character_id: String, skin_id: String) -> Dictionary:
    var skins: Array = get_character(character_id).get("skins", [])
    var found: Dictionary = skins[0] if not skins.is_empty() else {}
    for s in skins:
        if str(s["id"]) == skin_id:
            found = s
    if found.is_empty():
        return found
    found = found.duplicate()
    found["sheet"] = "hero_%s_%s" % [str(get_character(character_id).get("id", "")), str(found.get("id", ""))]
    return found
