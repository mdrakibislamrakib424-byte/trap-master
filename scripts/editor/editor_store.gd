extends RefCounted
## Phase 16.5: where the Level Editor keeps its files.
##
##   user://level_editor/drafts/<name>.json   a level in work. It may have problems; it is never played.
##   user://custom_levels/<name>.json         a published level (CustomLevels). Same <name> as its draft.
##
## A draft file is {"format": 1, "level": {...}, "meta": {...}}. meta remembers
##   verified_hash   the fingerprint (Model.hash_of) of the level when its author finished it in a test run
##   published_hash  the fingerprint of the level when it was published
## so the editor knows if the level was finished, published, and changed since.
## All writes go to a temporary file first, so a crash never leaves half a file.

const CustomLevels = preload("res://scripts/modes/custom_levels.gd")
const Model = preload("res://scripts/editor/editor_model.gd")

const ROOT := "user://level_editor"
const DRAFT_DIR := "user://level_editor/drafts"
const FORMAT := 1
const MAX_DRAFTS := 100
const MAX_FILE_BYTES := 600000


const HELP_FLAG := "user://level_editor/help_seen"


## The short help window is shown the first time the editor is opened.
static func help_seen() -> bool:
    return FileAccess.file_exists(HELP_FLAG)


static func mark_help_seen() -> void:
    ensure_dirs()
    var f := FileAccess.open(HELP_FLAG, FileAccess.WRITE)
    if f != null:
        f.store_string("1")
        f.close()


static func ensure_dirs() -> void:
    if not DirAccess.dir_exists_absolute(DRAFT_DIR):
        DirAccess.make_dir_recursive_absolute(DRAFT_DIR)


static func clean_stem(text: String) -> String:
    var out := ""
    for ch in text.strip_edges().to_lower():
        if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") or ch == "_" or ch == "-":
            out += ch
        elif ch == " ":
            out += "_"
    return out.left(40)


static func draft_path(stem: String) -> String:
    return DRAFT_DIR.path_join(clean_stem(stem) + ".json")


static func draft_exists(stem: String) -> bool:
    return FileAccess.file_exists(draft_path(stem))


static func published_path(stem: String) -> String:
    return CustomLevels.USER_DIR.path_join(clean_stem(stem) + ".json")


## A file name that is free in the drafts and in the published levels.
static func new_stem(level_name: String) -> String:
    var base := clean_stem(level_name)
    if base == "":
        base = "level"
    base = base.left(36)
    var stem := base
    var n := 2
    while draft_exists(stem) or FileAccess.file_exists(published_path(stem)):
        stem = "%s_%d" % [base, n]
        n += 1
        if n > 999:
            break
    return stem


static func default_meta() -> Dictionary:
    var now := int(Time.get_unix_time_from_system())
    return {"verified_hash": "", "published_hash": "", "published_full": "", "created": now, "modified": now}


static func _clean_meta(raw: Variant) -> Dictionary:
    var meta := default_meta()
    if raw is Dictionary:
        var r: Dictionary = raw
        meta["verified_hash"] = str(r.get("verified_hash", "")).left(80)
        meta["published_hash"] = str(r.get("published_hash", "")).left(80)
        meta["published_full"] = str(r.get("published_full", "")).left(80)
        meta["created"] = int(r.get("created", meta["created"]))
        meta["modified"] = int(r.get("modified", meta["modified"]))
    return meta


static func _write_json(path: String, data: Variant) -> bool:
    var temp := path + ".tmp"
    var f := FileAccess.open(temp, FileAccess.WRITE)
    if f == null:
        return false
    f.store_string(JSON.stringify(data, "  "))
    f.close()
    if FileAccess.file_exists(path):
        DirAccess.remove_absolute(path)
    return DirAccess.rename_absolute(temp, path) == OK


# ------------------------------------------------------------------ drafts
## {"ok": bool, "level": Dictionary, "meta": Dictionary, "error": String}
static func load_draft(stem: String) -> Dictionary:
    var path := draft_path(stem)
    var fail := {"ok": false, "level": {}, "meta": default_meta(), "error": ""}
    if not FileAccess.file_exists(path):
        fail["error"] = Loc.t("This level file does not exist.")
        return fail
    var f := FileAccess.open(path, FileAccess.READ)
    if f == null:
        fail["error"] = Loc.t("This level file cannot be opened.")
        return fail
    if f.get_length() > MAX_FILE_BYTES:
        f.close()
        fail["error"] = Loc.t("This level file is too big.")
        return fail
    var text: String = f.get_as_text()
    f.close()
    var parsed: Variant = JSON.parse_string(text)
    if not (parsed is Dictionary) or not ((parsed as Dictionary).get("level", null) is Dictionary):
        fail["error"] = Loc.t("This level file is damaged.")
        return fail
    var raw: Dictionary = parsed
    var norm: Variant = Model.normalize((raw["level"] as Dictionary).duplicate(true))
    var level: Dictionary = Model.ensure_shape(norm as Dictionary)
    return {"ok": true, "level": level, "meta": _clean_meta(raw.get("meta", {})), "error": ""}


static func save_draft(stem: String, level: Dictionary, meta: Dictionary) -> bool:
    ensure_dirs()
    var m: Dictionary = _clean_meta(meta)
    m["modified"] = int(Time.get_unix_time_from_system())
    return _write_json(draft_path(stem), {"format": FORMAT, "level": level, "meta": m})


## All drafts, newest first. Every entry: stem, name, world, modified, status, problems, objects.
static func list_drafts() -> Array:
    ensure_dirs()
    var out: Array = []
    var files := Array(DirAccess.get_files_at(DRAFT_DIR))
    files.sort()
    for f in files:
        var file := str(f)
        if file.get_extension().to_lower() != "json":
            continue
        var stem := file.get_basename()
        var loaded := load_draft(stem)
        if not bool(loaded["ok"]):
            out.append({"stem": stem, "name": stem, "world": 1, "modified": 0, "status": "broken",
                    "problems": 0, "objects": 0, "error": str(loaded["error"])})
            continue
        var level: Dictionary = loaded["level"]
        var meta: Dictionary = loaded["meta"]
        var data := Model.export_data(level)
        out.append({
            "stem": stem, "name": str(level.get("name", stem)), "world": int(level.get("world", 1)),
            "modified": int(meta.get("modified", 0)), "status": status_of(meta, Model.hash_of(data), Model.full_hash_of(data)),
            "problems": CustomLevels.problems(data).size(), "level": level,
            "objects": (level["blocks"] as Array).size() + (level["spikes"] as Array).size()
                    + (level["traps"] as Array).size() + (level["enemies"] as Array).size(),
            "error": "",
        })
    out.sort_custom(func(a: Variant, b: Variant) -> bool:
        return int((a as Dictionary)["modified"]) > int((b as Dictionary)["modified"]))
    return out


## "published" (the published level is the same as the draft), "changed" (the draft was changed after
## publishing), "verified" (finished by the author, not published) or "draft".
static func status_of(meta: Dictionary, current_hash: String, full_hash: String = "") -> String:
    var published := str(meta.get("published_hash", ""))
    if published != "":
        var saved_full := str(meta.get("published_full", ""))
        var same := published == current_hash and (saved_full == "" or full_hash == "" or saved_full == full_hash)
        return "published" if same else "changed"
    if str(meta.get("verified_hash", "")) == current_hash:
        return "verified"
    return "draft"


static func draft_count() -> int:
    ensure_dirs()
    var n := 0
    for f in DirAccess.get_files_at(DRAFT_DIR):
        if str(f).get_extension().to_lower() == "json":
            n += 1
    return n


## "" when a draft was created, otherwise the reason why not. The new stem is in out_stem[0].
static func create_draft(level_name: String, world: int, out_stem: Array) -> String:
    if draft_count() >= MAX_DRAFTS:
        return Loc.t("Too many levels. Delete one first.")
    var stem := new_stem(level_name)
    var level := Model.new_level(level_name.strip_edges().left(Model.MAX_NAME), world)
    if not save_draft(stem, level, default_meta()):
        return Loc.t("The level cannot be saved on this phone.")
    out_stem.clear()
    out_stem.append(stem)
    return ""


## A draft made from any level (also a sample or a published one). Returns the new stem or "".
static func draft_from_data(data: Dictionary, name_suffix: String) -> String:
    if draft_count() >= MAX_DRAFTS:
        return ""
    var norm: Variant = Model.normalize(data.duplicate(true))
    var level: Dictionary = Model.ensure_shape(norm as Dictionary)
    level.erase("bounds")
    level["name"] = (str(level.get("name", "Level")) + name_suffix).left(Model.MAX_NAME)
    var stem := new_stem(str(level["name"]))
    if not save_draft(stem, level, default_meta()):
        return ""
    return stem


static func duplicate_draft(stem: String) -> String:
    if draft_count() >= MAX_DRAFTS:
        return ""
    var loaded := load_draft(stem)
    if not bool(loaded["ok"]):
        return ""
    var level: Dictionary = loaded["level"]
    level["name"] = (str(level.get("name", "Level")) + Loc.t(" (copy)")).left(Model.MAX_NAME)
    var new_name := new_stem(str(level["name"]))
    if not save_draft(new_name, level, default_meta()):
        return ""
    return new_name


static func rename_draft(stem: String, new_name: String) -> bool:
    var loaded := load_draft(stem)
    if not bool(loaded["ok"]):
        return false
    var level: Dictionary = loaded["level"]
    level["name"] = new_name.strip_edges().left(Model.MAX_NAME)
    return save_draft(stem, level, loaded["meta"])


static func delete_draft(stem: String, also_published: bool) -> bool:
    var ok := true
    if FileAccess.file_exists(draft_path(stem)):
        ok = DirAccess.remove_absolute(draft_path(stem)) == OK
    if also_published:
        CustomLevels.delete_user_level(stem)
    return ok


## Stems of the drafts that are published (the levels that "belong" to this player).
static func published_stems() -> Dictionary:
    var out: Dictionary = {}
    for e in list_drafts():
        var d: Dictionary = e
        if str(d["status"]) == "published" or str(d["status"]) == "changed":
            out[str(d["stem"])] = true
    return out


# ------------------------------------------------------------------ publishing
## "" when the level was published, otherwise the reason why not. On success meta["published_hash"] is set.
static func publish(stem: String, level: Dictionary, meta: Dictionary) -> String:
    var data := Model.export_data(level)
    var found := CustomLevels.problems(data)
    if not found.is_empty():
        return str(found[0])
    var current := Model.hash_of(data)
    if str(meta.get("verified_hash", "")) != current:
        return Loc.t("Finish your own level once before you publish it.")
    var err := CustomLevels.save_user_level(stem, data)
    if err != "":
        return err
    meta["published_hash"] = current
    meta["published_full"] = Model.full_hash_of(data)
    return ""


static func unpublish(stem: String, meta: Dictionary) -> bool:
    var ok := true
    if FileAccess.file_exists(published_path(stem)):
        ok = CustomLevels.delete_user_level(stem)
    meta["published_hash"] = ""
    meta["published_full"] = ""
    return ok
