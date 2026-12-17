extends Control
## Phase 16.5 / 16.7 / 16.8: the list of the levels of the player ("My Levels"): make a new level, open,
## copy, rename and delete levels, import a level from a code, and the level library (report or hide
## levels, make an editable copy of any level).

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const ModeManager = preload("res://scripts/modes/mode_manager.gd")
const ModeUI = preload("res://scripts/modes/mode_ui.gd")
const CustomLevels = preload("res://scripts/modes/custom_levels.gd")
const Model = preload("res://scripts/editor/editor_model.gd")
const Session = preload("res://scripts/editor/editor_session.gd")
const Store = preload("res://scripts/editor/editor_store.gd")
const Share = preload("res://scripts/editor/editor_share.gd")
const Reports = preload("res://scripts/editor/editor_reports.gd")
const Thumb = preload("res://scripts/editor/editor_thumb.gd")
const OnlineLevels = preload("res://scripts/online/online_levels_screen.gd")

const STATUS_TEXT := {"draft": "DRAFT", "verified": "FINISHED", "published": "PUBLISHED", "changed": "CHANGED", "broken": "DAMAGED"}
const STATUS_COLORS := {
    "draft": "9aa0b8", "verified": "4cc9f0", "published": "2e9e5b", "changed": "ffc857", "broken": "e63946",
}

var _list_box: VBoxContainer = null
var _info: Label = null
var _modal: Control = null
var _new_world: int = 1


func _ready() -> void:
    theme = UIKit.get_theme()
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    Session.close()
    _build_ui()
    _refresh()
    SceneManager.back_requested.connect(_on_back)


func _build_ui() -> void:
    var bg := ColorRect.new()
    bg.color = Color("080a14")
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(bg)
    var margin := MarginContainer.new()
    margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    for side in ["left", "right", "top", "bottom"]:
        margin.add_theme_constant_override("margin_" + str(side), 28)
    add_child(margin)
    var root := VBoxContainer.new()
    root.add_theme_constant_override("separation", 14)
    margin.add_child(root)
    var head := HBoxContainer.new()
    head.add_theme_constant_override("separation", 12)
    root.add_child(head)
    var back := UIKit.button("BACK", "", Vector2(150, 64), 24)
    back.pressed.connect(_on_back)
    head.add_child(back)
    var title := UIKit.label("LEVEL EDITOR", 40, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
    title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    head.add_child(title)
    var actions := HBoxContainer.new()
    actions.add_theme_constant_override("separation", 10)
    root.add_child(actions)
    var new_button := UIKit.button("NEW LEVEL", "PrimaryButton", Vector2(0, 64), 24)
    new_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    new_button.pressed.connect(_open_new)
    actions.add_child(new_button)
    var import_button := UIKit.button("IMPORT CODE", "", Vector2(0, 64), 24)
    import_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    import_button.pressed.connect(_open_import)
    actions.add_child(import_button)
    var library := UIKit.button("LEVEL LIBRARY", "", Vector2(0, 64), 24)
    library.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    library.pressed.connect(_open_library)
    actions.add_child(library)
    var online_button := UIKit.button("ONLINE LEVELS", "", Vector2(0, 64), 24)
    online_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    online_button.pressed.connect(_open_online)
    actions.add_child(online_button)
    var scroll := ScrollContainer.new()
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    root.add_child(scroll)
    _list_box = VBoxContainer.new()
    _list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _list_box.add_theme_constant_override("separation", 10)
    scroll.add_child(_list_box)
    _info = ModeUI.wrapped(Loc.t("Your levels are saved on this phone. Published levels appear in Game Modes > Custom Levels."), 17)
    root.add_child(_info)


func _on_back() -> void:
    if _modal != null:
        _close_modal()
    else:
        SceneManager.change_scene(ModeManager.SCENE_MODES)


# ------------------------------------------------------------------ the list
func _refresh() -> void:
    for c in _list_box.get_children():
        _list_box.remove_child(c)
        c.queue_free()
    var drafts := Store.list_drafts()
    if drafts.is_empty():
        _list_box.add_child(ModeUI.wrapped(Loc.t("You have no levels yet. Tap NEW LEVEL to make your first one."), 24, UIKit.C_TEXT))
        return
    for d in drafts:
        _list_box.add_child(_make_card(d as Dictionary))


func _world_short(world: int) -> String:
    if world >= 1 and world <= GameData.worlds.size():
        return str((GameData.worlds[world - 1] as Dictionary).get("short", ""))
    return ""


func _make_card(d: Dictionary) -> Control:
    var stem := str(d["stem"])
    var status := str(d["status"])
    var card := PanelContainer.new()
    card.add_theme_stylebox_override("panel", UIKit.box(UIKit.C_CARD, UIKit.C_BORDER, 1, 14, 18, 12))
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 14)
    card.add_child(row)
    if d.get("level", null) is Dictionary:
        var thumb := Thumb.new()
        thumb.setup(d["level"] as Dictionary, Vector2(190, 96))
        row.add_child(thumb)
    var left := VBoxContainer.new()
    left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    left.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    left.add_theme_constant_override("separation", 2)
    row.add_child(left)
    var name_label := UIKit.label(str(d["name"]), 28, UIKit.C_TEXT)
    name_label.clip_text = true
    left.add_child(name_label)
    var line := UIKit.label(Loc.t(str(STATUS_TEXT.get(status, "DRAFT"))), 19, Color(str(STATUS_COLORS.get(status, "9aa0b8"))))
    left.add_child(line)
    if status == "broken":
        left.add_child(ModeUI.wrapped(str(d.get("error", "")), 16))
    else:
        var details := "%s   -   %d %s" % [Loc.t(_world_short(int(d["world"]))), int(d["objects"]), Loc.t("things")]
        if int(d["problems"]) > 0:
            details += "   -   " + Loc.t("%d problems") % int(d["problems"])
        left.add_child(UIKit.label(details, 17, UIKit.C_MUTED))
    if status != "broken":
        var edit := UIKit.button("EDIT", "PrimaryButton", Vector2(120, 60), 22)
        edit.pressed.connect(_on_edit.bind(stem))
        row.add_child(edit)
        var copy := UIKit.button("COPY", "", Vector2(110, 60), 20)
        copy.pressed.connect(_on_copy.bind(stem))
        row.add_child(copy)
        if status == "published":
            var share_online := UIKit.button("SHARE ONLINE", "", Vector2(150, 60), 17)
            share_online.pressed.connect(_on_share_online.bind(stem))
            row.add_child(share_online)
        var rename := UIKit.button("RENAME", "", Vector2(140, 60), 18)
        rename.pressed.connect(_open_rename.bind(stem, str(d["name"])))
        row.add_child(rename)
    var del := UIKit.button("DELETE", "DangerButton", Vector2(130, 60), 18)
    del.pressed.connect(_open_delete.bind(stem, str(d["name"])))
    row.add_child(del)
    return card


func _on_edit(stem: String) -> void:
    var err := Session.open_draft(stem)
    if err != "":
        _flash(err)
        return
    SceneManager.change_scene(Session.SCENE_EDITOR)


## Phase 17: opens the list of levels made by other players.
func _open_online() -> void:
    OnlineLevels.return_scene = Session.SCENE_HOME
    SceneManager.change_scene(Online.SCENE_LEVELS)


## Phase 17: puts a published level on the server so that other players can find it.
func _on_share_online(stem: String) -> void:
    var loaded: Dictionary = CustomLevels.load_file(Store.published_path(stem))
    if str(loaded["error"]) != "":
        _flash(str(loaded["error"]))
        return
    OnlineLevels.share_level(self, loaded["data"] as Dictionary)


func _on_copy(stem: String) -> void:
    var made := Store.duplicate_draft(stem)
    if made == "":
        _flash(Loc.t("Too many levels. Delete one first."))
    _refresh()


func _flash(text: String) -> void:
    _info.text = text
    _info.add_theme_color_override("font_color", UIKit.C_GOLD)


# ------------------------------------------------------------------ windows
func _open_modal(title: String, width: float, close_text: String = "CLOSE", max_height: float = 0.0) -> VBoxContainer:
    _close_modal()
    var d := UIKit.make_modal(self, title, width, close_text, _close_modal, max_height)
    _modal = d["root"]
    return d["content"]


func _close_modal() -> void:
    if _modal != null and is_instance_valid(_modal):
        _modal.queue_free()
    _modal = null


func _modal_button(parent: Control, text: String, handler: Callable, variation: String = "") -> Button:
    var b := UIKit.button(text, variation, Vector2(0, 64), 24)
    b.pressed.connect(handler)
    parent.add_child(b)
    return b


func _result_label(parent: Control) -> Label:
    var l := ModeUI.wrapped("", 20, UIKit.C_GOLD)
    parent.add_child(l)
    return l


# --- new level
func _open_new() -> void:
    _new_world = 1
    var c := _open_modal("NEW LEVEL", 780.0, "CANCEL")
    c.add_child(UIKit.label("NAME", 18, UIKit.C_MUTED))
    var edit := LineEdit.new()
    edit.max_length = Model.MAX_NAME
    edit.text = Loc.t("My Level")
    edit.custom_minimum_size = Vector2(0, 60)
    edit.add_theme_font_size_override("font_size", 24)
    c.add_child(edit)
    c.add_child(UIKit.label("WORLD", 18, UIKit.C_MUTED))
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 6)
    c.add_child(row)
    var buttons: Array = []
    for i in GameData.worlds.size():
        var b := UIKit.button(Loc.t(_world_short(i + 1)), "PrimaryButton" if i == 0 else "", Vector2(0, 60), 16)
        b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        buttons.append(b)
        b.pressed.connect(_pick_world.bind(i + 1, buttons))
        row.add_child(b)
    var result := _result_label(c)
    var create := UIKit.button("CREATE", "PrimaryButton", Vector2(0, 68), 26)
    create.pressed.connect(_do_create.bind(edit, result))
    c.add_child(create)


func _pick_world(world: int, buttons: Array) -> void:
    _new_world = world
    for i in buttons.size():
        (buttons[i] as Button).theme_type_variation = "PrimaryButton" if i == world - 1 else ""


func _do_create(edit: LineEdit, result: Label) -> void:
    var level_name := edit.text.strip_edges()
    if level_name == "":
        result.text = Loc.t("The level needs a name.")
        return
    var err := Session.create_and_open(level_name, _new_world)
    if err != "":
        result.text = err
        return
    SceneManager.change_scene(Session.SCENE_EDITOR)


# --- rename
func _open_rename(stem: String, current: String) -> void:
    var c := _open_modal("RENAME", 700.0, "CANCEL")
    var edit := LineEdit.new()
    edit.max_length = Model.MAX_NAME
    edit.text = current
    edit.custom_minimum_size = Vector2(0, 60)
    edit.add_theme_font_size_override("font_size", 24)
    c.add_child(edit)
    var ok := UIKit.button("SAVE", "PrimaryButton", Vector2(0, 64), 24)
    ok.pressed.connect(_do_rename.bind(stem, edit))
    c.add_child(ok)


func _do_rename(stem: String, edit: LineEdit) -> void:
    if edit.text.strip_edges() == "":
        return
    Store.rename_draft(stem, edit.text)
    _close_modal()
    _refresh()


# --- delete
func _open_delete(stem: String, level_name: String) -> void:
    var c := _open_modal("DELETE LEVEL", 700.0, "CANCEL")
    c.add_child(UIKit.label(level_name, 28, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER))
    c.add_child(ModeUI.wrapped(Loc.t("The level is deleted for good. If it is published, the published level is removed too."), 20))
    var del := UIKit.button("DELETE", "DangerButton", Vector2(0, 68), 26)
    del.pressed.connect(_do_delete.bind(stem))
    c.add_child(del)


func _do_delete(stem: String) -> void:
    Store.delete_draft(stem, true)
    _close_modal()
    _refresh()


# --- import a code
func _open_import() -> void:
    var c := _open_modal("IMPORT CODE", 880.0, "CLOSE")
    c.add_child(ModeUI.wrapped(Loc.t("Paste the level code that a friend sent you."), 20, UIKit.C_TEXT))
    var edit := TextEdit.new()
    edit.custom_minimum_size = Vector2(0, 150)
    edit.placeholder_text = "TMLVL1:..."
    edit.add_theme_font_size_override("font_size", 18)
    edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
    c.add_child(edit)
    var result := _result_label(c)
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 10)
    c.add_child(row)
    var paste := UIKit.button("PASTE", "", Vector2(0, 64), 24)
    paste.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    paste.pressed.connect(_do_paste.bind(edit))
    row.add_child(paste)
    var go := UIKit.button("IMPORT", "PrimaryButton", Vector2(0, 64), 24)
    go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    go.pressed.connect(_do_import.bind(edit, result))
    row.add_child(go)


func _do_paste(edit: TextEdit) -> void:
    edit.text = DisplayServer.clipboard_get()


func _do_import(edit: TextEdit, result: Label) -> void:
    var done := Share.import_code(edit.text)
    if str(done["error"]) != "":
        result.text = str(done["error"])
        result.add_theme_color_override("font_color", UIKit.C_ACCENT)
        return
    result.text = Loc.t("Imported: %s. Find it in Game Modes > Custom Levels.") % str(done["name"])
    result.add_theme_color_override("font_color", UIKit.C_GREEN)
    edit.text = ""


# --- the library
func _open_library() -> void:
    var c := _open_modal("LEVEL LIBRARY", 1100.0, "CLOSE", 440.0)
    c.add_child(ModeUI.wrapped(Loc.t("All custom levels on this phone. Make an editable copy of a level, or report a level that is broken or unfair."), 18))
    var mine := Store.published_stems()
    for e in CustomLevels.list_levels():
        var entry: Dictionary = e
        c.add_child(_library_row(entry, mine))


func _library_row(entry: Dictionary, mine: Dictionary) -> Control:
    var key := str(entry["key"])
    var source := str(entry["source"])
    var stem := str(entry["file"]).get_basename()
    var is_mine := source == "user" and mine.has(stem)
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 8)
    if bool(entry["ok"]):
        var loaded := CustomLevels.load_file(str(entry["path"]))
        var thumb := Thumb.new()
        thumb.setup(loaded["data"] as Dictionary, Vector2(130, 66))
        row.add_child(thumb)
    var left := VBoxContainer.new()
    left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    left.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    row.add_child(left)
    var name_label := UIKit.label(str(entry["name"]), 22, UIKit.C_TEXT)
    name_label.clip_text = true
    left.add_child(name_label)
    var tag := "SAMPLE" if source == "sample" else ("YOURS" if is_mine else "FROM OTHERS")
    var detail := Loc.t(tag)
    if Reports.is_reported(key):
        detail += "   -   " + Loc.t("REPORTED") + ": " + Loc.t(Reports.reason_name(Reports.reason_of(key)))
    if not bool(entry["ok"]):
        detail += "   -   " + Loc.t("BROKEN")
    left.add_child(UIKit.label(detail, 16, UIKit.C_MUTED))
    if bool(entry["ok"]):
        var copy := UIKit.button("EDIT A COPY", "", Vector2(180, 56), 16)
        copy.pressed.connect(_do_edit_copy.bind(str(entry["path"])))
        row.add_child(copy)
    if source != "sample" and not is_mine:
        if Reports.is_reported(key):
            var undo := UIKit.button("SHOW AGAIN", "", Vector2(160, 56), 16)
            undo.pressed.connect(_do_unreport.bind(key))
            row.add_child(undo)
        else:
            var report := UIKit.button("REPORT", "DangerButton", Vector2(130, 56), 16)
            report.pressed.connect(_open_report.bind(key))
            row.add_child(report)
        var del := UIKit.button("DELETE", "", Vector2(120, 56), 16)
        del.pressed.connect(_do_delete_other.bind(stem))
        row.add_child(del)
    return row


func _do_edit_copy(path: String) -> void:
    var loaded := CustomLevels.load_file(path)
    if str(loaded["error"]) != "":
        _flash(str(loaded["error"]))
        return
    var stem := Store.draft_from_data(loaded["data"], Loc.t(" (copy)"))
    if stem == "":
        _flash(Loc.t("Too many levels. Delete one first."))
        _close_modal()
        return
    _on_edit(stem)


func _do_unreport(key: String) -> void:
    Reports.clear(key)
    _open_library.call_deferred()


func _do_delete_other(stem: String) -> void:
    CustomLevels.delete_user_level(stem)
    Reports.clear("user:" + stem)
    _open_library.call_deferred()


func _open_report(key: String) -> void:
    var c := _open_modal("REPORT LEVEL", 760.0, "CANCEL")
    c.add_child(ModeUI.wrapped(Loc.t("Why do you report this level? It will be hidden from your list of custom levels."), 20, UIKit.C_TEXT))
    for r in Reports.REASONS:
        var rd: Dictionary = r
        _modal_button(c, str(rd["name"]), _do_report.bind(key, str(rd["id"])))


func _do_report(key: String, reason: String) -> void:
    Reports.report(key, reason)
    _flash(Loc.t("Reported. The level is hidden. You can show it again in the level library."))
    _open_library.call_deferred()
