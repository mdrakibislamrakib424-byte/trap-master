extends Node
## Automatic check of the Phase 16 Level Editor, run by the GitHub build (not part of the APK):
##   godot --headless --fixed-fps 60 res://tools/smoke_editor.tscn
## Loads every editor script, puts every trap and enemy into a level, edits it (undo, redo, handles,
## settings), drives the canvas with fingers, saves / publishes / shares / imports / reports levels,
## builds both screens and the settings of every trap, and plays a test run to the exit.
## Every file it makes is removed again.

const ModeManager = preload("res://scripts/modes/mode_manager.gd")
const ModeRecords = preload("res://scripts/modes/mode_records.gd")
const CustomLevels = preload("res://scripts/modes/custom_levels.gd")
const Catalog = preload("res://scripts/editor/editor_catalog.gd")
const Model = preload("res://scripts/editor/editor_model.gd")
const Canvas = preload("res://scripts/editor/editor_canvas.gd")
const Session = preload("res://scripts/editor/editor_session.gd")
const Store = preload("res://scripts/editor/editor_store.gd")
const Share = preload("res://scripts/editor/editor_share.gd")
const Reports = preload("res://scripts/editor/editor_reports.gd")
const TrapFactory = preload("res://scripts/traps/trap_factory.gd")
const EnemyFactory = preload("res://scripts/enemies/enemy_factory.gd")

var _failed: int = 0
var _stems: Array = []
var _saved_records: Dictionary = {}


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    _run.call_deferred()


func _ok(condition: bool, message: String) -> void:
    if not condition:
        _failed += 1
        printerr("SCRIPT ERROR: editor smoke test: ", message)


func _frames(count: int) -> void:
    for i in count:
        await get_tree().physics_frame
    await get_tree().process_frame


func _run() -> void:
    _saved_records = ModeRecords.export_dict()
    print("SMOKE EDITOR scripts")
    _check_scripts("res://scripts/editor")
    print("SMOKE EDITOR catalog")
    _check_catalog()
    print("SMOKE EDITOR model")
    _check_model()
    print("SMOKE EDITOR canvas")
    await _check_canvas()
    print("SMOKE EDITOR store")
    _check_store()
    print("SMOKE EDITOR share")
    _check_share()
    print("SMOKE EDITOR reports")
    _check_reports()
    print("SMOKE EDITOR screens")
    await _check_screens()
    print("SMOKE EDITOR test run")
    await _check_test_run()
    _cleanup()
    print("SMOKE EDITOR DONE, problems: ", _failed)
    get_tree().quit(1 if _failed > 0 else 0)


func _cleanup() -> void:
    for stem in _stems:
        Store.delete_draft(str(stem), true)
    Session.close()
    ModeRecords.import_dict(_saved_records)
    Reports.clear("user:smoke_report")


func _check_scripts(path: String) -> void:
    for file in DirAccess.get_files_at(path):
        if file.ends_with(".gd"):
            var script = load(path + "/" + file)
            _ok(script != null and script.can_instantiate(), "cannot load " + path + "/" + file)
    for scene in ["res://scenes/level_editor.tscn", "res://scenes/editor_home.tscn"]:
        _ok(load(scene) != null, "cannot load " + scene)


# ------------------------------------------------------------------ catalog
func _check_catalog() -> void:
    for kind in ["trap", "enemy"]:
        var ids: Array = TrapFactory.ids() if kind == "trap" else EnemyFactory.ids()
        _ok(ids.size() > 0, "no " + kind + " ids")
        for id in ids:
            var tid := str(id)
            _ok(not Catalog.definition(kind, tid).is_empty(), "no definition: " + tid)
            var r := Catalog.body_rect(kind, tid, Vector2(100, 100), {})
            _ok(r.size.x > 0.0 and r.size.y > 0.0, "empty body: " + tid)
            var defaults: Dictionary = Catalog.defaults(kind, tid)
            for key in Catalog.param_keys(kind, tid):
                var k := str(key)
                var t := Catalog.param_type(k, defaults[k])
                _ok(t != "", "setting without type: %s.%s" % [tid, k])
                if t == "number":
                    var spec: Array = Catalog.number_spec(k, float(defaults[k]))
                    _ok(float(spec[0]) <= float(spec[1]) and float(spec[2]) > 0.0, "bad range: %s.%s" % [tid, k])
                    var v := Catalog.clamp_number(k, float(defaults[k]), float(defaults[k]))
                    _ok(is_equal_approx(v, float(defaults[k])) or float(defaults[k]) > float(spec[1]) or float(defaults[k]) < float(spec[0]),
                            "the default is changed by its own range: %s.%s" % [tid, k])
    _ok(Catalog.format_number(3.0) == "3" and Catalog.format_number(0.25) == "0.25", "format_number")


# ------------------------------------------------------------------ model
func _new_model(world: int = 1) -> Model:
    var m := Model.new()
    m.load_level(Model.new_level("Smoke Model", world))
    return m


func _check_model() -> void:
    var m := _new_model()
    _ok(m.problems().is_empty(), "the empty template must be playable: " + str(m.problems()))
    # every trap and enemy can be added and exported with only known settings
    var x := 200
    for id in TrapFactory.ids():
        _ok(m.add_trap(str(id), Vector2(x, 600)) >= 0, "cannot add trap " + str(id))
        x += 20
    for id in EnemyFactory.ids():
        _ok(m.add_enemy(str(id), Vector2(x, 600)) >= 0, "cannot add enemy " + str(id))
        x += 20
    var exported := m.export_level()
    var structure := CustomLevels._structure_problems(exported)
    _ok(structure.is_empty(), "structure problem: " + str(structure))
    # settings: change every number of every object, the file must keep only changes, all of them known
    for kind in ["trap", "enemy"]:
        for i in m.count_of(kind):
            var sel := {"kind": kind, "index": i}
            var id := m.type_of(sel)
            var defaults: Dictionary = Catalog.defaults(kind, id)
            for key in Catalog.param_keys(kind, id):
                var k := str(key)
                if Catalog.param_type(k, defaults[k]) == "number":
                    var spec: Array = Catalog.number_spec(k, float(defaults[k]))
                    m.set_param(sel, k, Catalog.clamp_number(k, float(defaults[k]), float(defaults[k]) + float(spec[2])))
                    m.set_param(sel, k, float(defaults[k]))
            _ok(not m.has_overrides(sel), "settings back at default must leave no override: " + id)
            for h in m.handles(sel):
                var hd: Dictionary = h
                m.drag_handle(sel, str(hd["id"]), (hd["pos"] as Vector2) + Vector2(40, 20), 20.0)
            m.reset_params(sel)
    var again := Model.export_data(m.level)
    for item in (again["traps"] as Array) + (again["enemies"] as Array):
        _ok(not (item as Dictionary).has("params") or not ((item as Dictionary)["params"] as Dictionary).is_empty(), "empty params in the file")
    # undo / redo
    var n := m.count_of("block")
    var idx := m.add_block(Rect2(0, 700, 200, 100))
    _ok(idx >= 0 and m.count_of("block") == n + 1, "add_block")
    _ok(m.undo() and m.count_of("block") == n, "undo")
    _ok(m.redo() and m.count_of("block") == n + 1, "redo")
    # one gesture = one undo step
    m.begin_gesture()
    m.set_block(idx, Rect2(10, 700, 200, 100))
    m.set_block(idx, Rect2(20, 700, 200, 100))
    m.set_block(idx, Rect2(30, 700, 200, 100))
    m.end_gesture()
    _ok(m.undo() and m.get_block(idx).position.x == 0.0, "a gesture must be a single undo step")
    # hit test, delete, duplicate
    var hit := m.hit_test(Vector2(100, 750), 10.0)
    _ok(str(hit.get("kind", "")) == "block", "hit_test must find the block")
    var copy := m.duplicate_object({"kind": "block", "index": idx})
    _ok(not copy.is_empty(), "duplicate")
    _ok(m.delete_object({"kind": "block", "index": idx}), "delete")
    _ok(not m.can_delete({"kind": "spawn", "index": 0}), "the start cannot be deleted")
    # checkpoints stay sorted
    var m2 := _new_model()
    m2.add_checkpoint(Vector2(800, 600))
    m2.add_checkpoint(Vector2(300, 600))
    m2.add_checkpoint(Vector2(500, 600))
    var cps: Array = m2.level["checkpoints"]
    _ok(int((cps[0] as Array)[0]) == 300 and int((cps[2] as Array)[0]) == 800, "checkpoints must be sorted")
    # limits
    var m3 := _new_model()
    var added := 0
    for i in 30:
        if m3.add_secret(Vector2(100 + i * 40, 600)) >= 0:
            added += 1
    _ok(added == int(CustomLevels.LIMITS["secrets"]), "the secret limit must hold, got %d" % added)
    # surface snapping
    var snapped := m3.snap_position("checkpoint", "", Vector2(133, 560), 20.0)
    _ok(is_equal_approx(snapped.y, 600.0), "a flag must snap onto the floor")
    # hash survives a save and load
    var h1 := Model.hash_of(m.export_level())
    var parsed: Variant = JSON.parse_string(JSON.stringify(m.export_level()))
    _ok(Model.hash_of(parsed as Dictionary) == h1, "the hash must not change after saving and loading")
    var m4 := _new_model()
    var h_before := m4.gameplay_hash()
    m4.set_level_name("Another name")
    _ok(m4.gameplay_hash() == h_before, "a new name must not change the hash")
    m4.add_block(Rect2(0, 900, 100, 100))
    _ok(m4.gameplay_hash() != h_before, "a new block must change the hash")


# ------------------------------------------------------------------ canvas (fingers)
func _check_canvas() -> void:
    var host := Control.new()
    host.size = Vector2(1000, 600)
    add_child(host)
    var canvas := Canvas.new()
    var m := _new_model()
    canvas.model = m
    canvas.size = Vector2(900, 500)
    host.add_child(canvas)
    await _frames(3)
    canvas.center_on(Vector2(400, 500), 1.0)
    var blocks := m.count_of("block")
    canvas.active_tool = "block"
    canvas.pointer_down(0, Vector2(100, 300))
    canvas.pointer_move(0, Vector2(300, 420))
    canvas.pointer_up(0, Vector2(300, 420))
    _ok(m.count_of("block") == blocks + 1, "dragging with the block tool must add a block")
    canvas.active_tool = "spike"
    canvas.pointer_down(0, canvas.to_screen(Vector2(300, 600)))
    canvas.pointer_up(0, canvas.to_screen(Vector2(300, 600)))
    _ok(m.count_of("spike") == 1, "a tap with the spike tool must add spikes")
    canvas.active_tool = "trap"
    canvas.item_id = "moving_saw"
    var tp := canvas.to_screen(Vector2(500, 560))
    canvas.pointer_down(0, tp)
    canvas.pointer_move(0, tp + Vector2(5, 2))
    canvas.pointer_up(0, tp + Vector2(5, 2))
    _ok(m.count_of("trap") == 1, "a tap with the trap tool must add the trap")
    canvas.active_tool = "select"
    var sp := canvas.to_screen(m.get_pos({"kind": "trap", "index": 0}))
    canvas.pointer_down(0, sp)
    _ok(m.has_selection(), "select must select")
    canvas.pointer_move(0, sp + Vector2(60, 0))
    canvas.pointer_up(0, sp + Vector2(60, 0))
    _ok(m.get_pos({"kind": "trap", "index": 0}).x > 500.0, "dragging must move the trap")
    canvas.active_tool = "erase"
    var ep := canvas.to_screen(m.get_pos({"kind": "trap", "index": 0}))
    canvas.pointer_down(0, ep)
    canvas.pointer_up(0, ep)
    _ok(m.count_of("trap") == 0, "erase must remove the trap")
    # two fingers zoom
    var z := canvas.zoom
    canvas.pointer_down(1, Vector2(300, 250))
    canvas.pointer_down(2, Vector2(400, 250))
    canvas.pointer_move(2, Vector2(600, 250))
    canvas.pointer_up(2, Vector2(600, 250))
    canvas.pointer_up(1, Vector2(300, 250))
    _ok(canvas.zoom > z, "two fingers must zoom")
    canvas.fit_content()
    canvas.flash_at(Vector2(100, 100))
    await _frames(3)
    host.queue_free()
    await _frames(2)


# ------------------------------------------------------------------ store, share, reports
func _check_store() -> void:
    var out: Array = []
    var err := Store.create_draft("Smoke Draft", 2, out)
    _ok(err == "" and out.size() == 1, "create_draft: " + err)
    var stem := str(out[0])
    _stems.append(stem)
    var loaded := Store.load_draft(stem)
    _ok(bool(loaded["ok"]), "load_draft")
    var level: Dictionary = loaded["level"]
    var meta: Dictionary = loaded["meta"]
    _ok(Store.status_of(meta, Model.hash_of(Model.export_data(level))) == "draft", "a new level is a draft")
    var refused := Store.publish(stem, level, meta)
    _ok(refused != "", "a level that was not finished must not be published")
    _ok(not FileAccess.file_exists(Store.published_path(stem)), "nothing may be written when publishing is refused")
    meta["verified_hash"] = Model.hash_of(Model.export_data(level))
    _ok(Store.publish(stem, level, meta) == "", "publish after verifying")
    _ok(Store.save_draft(stem, level, meta), "save_draft")
    var entry := CustomLevels.find("user:" + stem)
    _ok(not entry.is_empty() and bool(entry["ok"]), "the published level must be in the custom list")
    _ok(Store.status_of(meta, Model.hash_of(Model.export_data(level)), Model.full_hash_of(level)) == "published", "published status")
    var renamed: Dictionary = level.duplicate(true)
    renamed["name"] = "Another Name"
    _ok(Store.status_of(meta, Model.hash_of(Model.export_data(renamed)), Model.full_hash_of(renamed)) == "changed",
            "a new name after publishing must show the level as changed")
    level["blocks"].append([0, 900, 100, 100])
    _ok(Store.status_of(meta, Model.hash_of(Model.export_data(level))) == "changed", "changed status")
    var copy := Store.duplicate_draft(stem)
    _ok(copy != "", "duplicate_draft")
    _stems.append(copy)
    _ok(Store.rename_draft(copy, "Renamed Smoke"), "rename_draft")
    var found := false
    for d in Store.list_drafts():
        if str((d as Dictionary)["stem"]) == copy:
            found = str((d as Dictionary)["name"]) == "Renamed Smoke"
    _ok(found, "list_drafts must show the new name")
    _ok(Store.unpublish(stem, meta), "unpublish")
    _ok(CustomLevels.find("user:" + stem).is_empty(), "an unpublished level must leave the list")
    # a damaged file is reported and can be deleted
    Store.ensure_dirs()
    var f := FileAccess.open(Store.draft_path("smoke_broken"), FileAccess.WRITE)
    f.store_string("{ not json")
    f.close()
    _stems.append("smoke_broken")
    var broken := false
    for d in Store.list_drafts():
        if str((d as Dictionary)["stem"]) == "smoke_broken":
            broken = str((d as Dictionary)["status"]) == "broken"
    _ok(broken, "a damaged draft must be listed as damaged")
    _ok(Store.new_stem("Smoke Draft") != stem, "new_stem must be free")
    var listed := false
    for d in Store.list_drafts():
        if str((d as Dictionary)["stem"]) == stem:
            listed = (d as Dictionary).get("level", null) is Dictionary
    _ok(listed, "the list of drafts must carry the level (for the picture)")


func _check_share() -> void:
    var level := Model.new_level("Smoke Share", 1)
    var code := Share.make_code(level)
    _ok(code.begins_with(Share.PREFIX), "code prefix")
    var parsed := Share.parse_code(code)
    _ok(str(parsed["error"]) == "", "parse_code: " + str(parsed["error"]))
    _ok(Share.parse_code("hello")["error"] != "", "text is not a code")
    _ok(Share.parse_code(code.left(code.length() - 8))["error"] != "", "a cut code must be refused")
    _ok(Share.parse_code(code.replace("TMLVL1:", "TMLVL1:9999999:"))["error"] != "", "a wrong size must be refused")
    var bad := Model.new_level("Smoke Bad", 1)
    bad["spawn"] = [5000, 100]
    _ok(Share.parse_code(Share.make_code(bad))["error"] != "", "a level that cannot be played must be refused")
    var done := Share.import_code(code)
    _ok(str(done["error"]) == "", "import_code: " + str(done["error"]))
    if str(done["error"]) == "":
        var key := str(done["key"])
        _ok(not CustomLevels.find(key).is_empty(), "the imported level must be in the list")
        _stems.append(key.trim_prefix("user:"))


func _check_reports() -> void:
    var key := "user:smoke_report"
    _ok(not Reports.is_hidden(key), "not hidden at first")
    Reports.report(key, "impossible")
    _ok(Reports.is_hidden(key) and Reports.is_reported(key), "a report hides the level")
    Reports.reload()
    _ok(Reports.is_hidden(key), "a report must be saved")
    Reports.set_hidden(key, false)
    _ok(not Reports.is_hidden(key), "show again")
    Reports.clear(key)
    _ok(not Reports.is_reported(key), "clear")


# ------------------------------------------------------------------ screens
func _open(path: String) -> Node:
    var packed = load(path)
    var node: Node = packed.instantiate()
    add_child(node)
    await _frames(5)
    return node


func _check_screens() -> void:
    var home := await _open("res://scenes/editor_home.tscn")
    for call_name in ["_open_new", "_open_import", "_open_library", "_open_report"]:
        if call_name == "_open_report":
            home.call(call_name, "user:smoke_report")
        else:
            home.call(call_name)
        await _frames(3)
        home.call("_close_modal")
    home.queue_free()
    await _frames(3)
    var err := Session.create_and_open("Smoke Screen", 1)
    _ok(err == "", "create_and_open: " + err)
    if err != "":
        return
    _stems.append(Session.stem)
    var editor := await _open("res://scenes/level_editor.tscn")
    for call_name in ["_open_menu", "_open_settings", "_open_hints", "_open_check", "_open_publish", "_open_help",
            "_open_trap_picker", "_open_enemy_picker"]:
        editor.call(call_name)
        await _frames(3)
        editor.call("_close_modal")
    editor.call("_on_pick_item", "trap", "moving_saw")
    await _frames(2)
    # the settings panel of every trap, enemy and plain object must build
    var model: Model = Session.model
    var x := 200
    var jobs: Array = []
    for id in TrapFactory.ids():
        jobs.append(["trap", model.add_trap(str(id), Vector2(x, 600))])
        x += 30
    for id in EnemyFactory.ids():
        jobs.append(["enemy", model.add_enemy(str(id), Vector2(x, 600))])
        x += 30
    jobs.append(["block", 0])
    jobs.append(["spike", model.add_spike(Vector2(900, 600), 3)])
    jobs.append(["checkpoint", model.add_checkpoint(Vector2(700, 600))])
    jobs.append(["secret", model.add_secret(Vector2(750, 600))])
    jobs.append(["sign", model.add_sign(Vector2(100, 500), "Hi")])
    jobs.append(["spawn", 0])
    jobs.append(["exit", 0])
    var body: VBoxContainer = editor.get("_insp_body")
    for job in jobs:
        var j: Array = job
        model.select(str(j[0]), int(j[1]))
        await _frames(2)
        _ok(body.get_child_count() >= 2, "no settings were built for " + str(j[0]) + " " + model.type_of(model.selection))
        model.set_pos(model.selection, model.get_pos(model.selection) + Vector2(20, 0))
        await _frames(1)
    editor.call("_on_jump_guide")
    editor.call("_on_map")
    editor.call("_on_map")
    for pick in [["spawn", 0], ["exit", 0], ["checkpoint", 0], ["block", 0]]:
        model.select(str(pick[0]), int(pick[1]))
        await _frames(2)
    editor.get("_canvas").queue_redraw()
    await _frames(2)
    editor.call("_set_tool", "erase")
    editor.call("_on_undo")
    editor.call("_on_redo")
    editor.call("_on_grid")
    editor.call("_on_snap")
    editor.call("_on_lines")
    editor.call("_run_checks")
    editor.call("_on_save")
    await _frames(2)
    editor.queue_free()
    await _frames(3)
    Session.close()


# ------------------------------------------------------------------ test run
func _check_test_run() -> void:
    var err := Session.create_and_open("Smoke Run", 1)
    _ok(err == "", "create_and_open: " + err)
    if err != "":
        return
    var stem := Session.stem
    _stems.append(stem)
    _ok(not Session.is_verified(), "a new level is not finished yet")
    var data: Dictionary = Session.model.export_level()
    _ok(ModeManager.prepare_editor_test(data, stem), "prepare_editor_test")
    _ok(ModeManager.is_editor_test(), "is_editor_test")
    var packed = load(ModeManager.SCENE_CUSTOM)
    var level: Node = packed.instantiate()
    add_child(level)
    await _frames(20)
    var player := get_tree().get_first_node_in_group("player")
    _ok(player != null, "the test run has no player")
    level.call("_on_exit_reached")
    await _frames(100)
    _ok(Session.is_verified(), "finishing the test run must verify the level")
    _ok(ModeRecords.custom_level("editor:" + stem).is_empty(), "a test run must not record a time")
    level.queue_free()
    await _frames(3)
    get_tree().paused = false
    ModeManager.clear_run()
    # changing the level after the test takes the verification away
    Session.model.add_block(Rect2(0, 900, 100, 100))
    _ok(not Session.is_verified(), "a changed level must be tested again")
    # a test from a flag does not verify the level
    ModeManager.clear_run()
    _ok(ModeManager.prepare_editor_test(data, stem, true) and ModeManager.is_editor_partial(), "partial test")
    var partial: Node = (load(ModeManager.SCENE_CUSTOM) as PackedScene).instantiate()
    add_child(partial)
    await _frames(10)
    Session.meta["verified_hash"] = ""
    partial.call("_on_exit_reached")
    await _frames(60)
    _ok(not Session.is_verified(), "a test from a flag must not verify the level")
    partial.queue_free()
    await _frames(3)
    get_tree().paused = false
    ModeManager.clear_run()
    var refused := ModeManager.prepare_editor_test({"name": "x"}, "x")
    _ok(not refused, "a level with problems must not start a test")
    ModeManager.clear_run()
    Session.close()
