extends RefCounted
## Phase 16: the level that is open in the editor. A test run is a different scene, so the level
## (and its undo history) lives here and survives the change of scene.

const Model = preload("res://scripts/editor/editor_model.gd")
const Store = preload("res://scripts/editor/editor_store.gd")

const SCENE_HOME := "res://scenes/editor_home.tscn"
const SCENE_EDITOR := "res://scenes/level_editor.tscn"

static var model: Model = null
static var stem: String = ""
static var meta: Dictionary = {}
## The camera of the editor ({"x", "y", "zoom"}), kept to come back to the same view after a test run.
static var view: Dictionary = {}
## Editor settings of this run of the game.
static var grid: int = 20
static var snap: bool = true
static var show_grid: bool = true
## Set when a test run was finished; the editor tells the author once and clears it.
static var just_verified: bool = false


static func is_open() -> bool:
    return model != null and stem != ""


## "" when the draft is open, otherwise the reason why not.
static func open_draft(draft_stem: String) -> String:
    var loaded := Store.load_draft(draft_stem)
    if not bool(loaded["ok"]):
        return str(loaded["error"])
    close()
    model = Model.new()
    model.load_level(loaded["level"])
    stem = draft_stem
    meta = loaded["meta"]
    view = {}
    return ""


## Makes a new draft and opens it. "" when it worked, otherwise the reason why not.
static func create_and_open(level_name: String, world: int) -> String:
    var out: Array = []
    var err := Store.create_draft(level_name, world, out)
    if err != "":
        return err
    return open_draft(str(out[0]))


static func save() -> bool:
    if not is_open():
        return false
    var ok := Store.save_draft(stem, model.level, meta)
    if ok:
        model.dirty = false
    return ok


static func close() -> void:
    if is_open() and model.dirty:
        save()
    model = null
    stem = ""
    meta = {}
    view = {}


static func current_hash() -> String:
    if not is_open():
        return ""
    return model.gameplay_hash()


static func is_verified() -> bool:
    return is_open() and str(meta.get("verified_hash", "")) == current_hash()


## "draft", "verified", "published" or "changed" (see Store.status_of).
static func status() -> String:
    if not is_open():
        return "draft"
    return Store.status_of(meta, current_hash(), model.full_hash())


## Called by the test run when the author reaches the exit. `tested_hash` is the fingerprint of the level
## that was played; it only counts if the level in the editor is still the same.
static func on_test_cleared(tested_hash: String) -> void:
    if not is_open():
        return
    meta["verified_hash"] = tested_hash
    just_verified = tested_hash == current_hash()
    save()
