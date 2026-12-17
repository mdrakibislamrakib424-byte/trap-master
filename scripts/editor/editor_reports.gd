extends RefCounted
## Phase 16.8: reporting a level. There is no server yet (that comes with the online features of
## Phase 17), so a report is kept on the phone: the level is hidden from the list of custom levels
## and the reason is saved. The player can show a hidden level again at any time.
##
## File: user://level_editor/reports.json   {"<level key>": {"reason": id, "time": unix, "hidden": bool}}

const PATH := "user://level_editor/reports.json"
const MAX_ENTRIES := 500

const REASONS := [
    {"id": "impossible", "name": "Impossible or unfair"},
    {"id": "broken", "name": "Broken or crashes the game"},
    {"id": "offensive", "name": "Offensive name or text"},
    {"id": "copied", "name": "Copied from someone else"},
    {"id": "other", "name": "Something else"},
]

static var _data: Dictionary = {}
static var _loaded: bool = false


static func _load() -> void:
    if _loaded:
        return
    _loaded = true
    _data = {}
    if not FileAccess.file_exists(PATH):
        return
    var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
    if parsed is Dictionary:
        for key in (parsed as Dictionary):
            var e: Variant = (parsed as Dictionary)[key]
            if e is Dictionary and _data.size() < MAX_ENTRIES:
                var ed: Dictionary = e
                _data[str(key)] = {
                    "reason": str(ed.get("reason", "other")),
                    "time": int(ed.get("time", 0)),
                    "hidden": bool(ed.get("hidden", true)),
                }


static func _save() -> void:
    if not DirAccess.dir_exists_absolute(PATH.get_base_dir()):
        DirAccess.make_dir_recursive_absolute(PATH.get_base_dir())
    var temp := PATH + ".tmp"
    var f := FileAccess.open(temp, FileAccess.WRITE)
    if f == null:
        return
    f.store_string(JSON.stringify(_data, "  "))
    f.close()
    if FileAccess.file_exists(PATH):
        DirAccess.remove_absolute(PATH)
    DirAccess.rename_absolute(temp, PATH)


## Forgets everything that was loaded (the smoke test uses this).
static func reload() -> void:
    _loaded = false
    _load()


static func reason_name(id: String) -> String:
    for r in REASONS:
        if str((r as Dictionary)["id"]) == id:
            return str((r as Dictionary)["name"])
    return id


static func report(key: String, reason: String) -> void:
    _load()
    if _data.size() >= MAX_ENTRIES and not _data.has(key):
        return
    _data[key] = {"reason": reason, "time": int(Time.get_unix_time_from_system()), "hidden": true}
    _save()


static func is_reported(key: String) -> bool:
    _load()
    return _data.has(key)


static func is_hidden(key: String) -> bool:
    _load()
    if not _data.has(key):
        return false
    return bool((_data[key] as Dictionary).get("hidden", true))


static func reason_of(key: String) -> String:
    _load()
    if not _data.has(key):
        return ""
    return str((_data[key] as Dictionary).get("reason", "other"))


static func set_hidden(key: String, hidden: bool) -> void:
    _load()
    if not _data.has(key):
        _data[key] = {"reason": "other", "time": int(Time.get_unix_time_from_system()), "hidden": hidden}
        if not hidden:
            _data.erase(key)
    else:
        (_data[key] as Dictionary)["hidden"] = hidden
    _save()


## Takes the report back and shows the level again.
static func clear(key: String) -> void:
    _load()
    if _data.erase(key):
        _save()


static func count() -> int:
    _load()
    return _data.size()
