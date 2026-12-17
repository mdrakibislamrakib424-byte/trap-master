extends Control
## Phase 16: the Level Editor screen. Tools on the left, the level in the middle, the settings of the
## selected thing on the right. The level itself lives in editor_session.gd / editor_model.gd; this file
## is only the screen: buttons, panels and windows.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const ModeManager = preload("res://scripts/modes/mode_manager.gd")
const ModeUI = preload("res://scripts/modes/mode_ui.gd")
const CustomLevels = preload("res://scripts/modes/custom_levels.gd")
const Catalog = preload("res://scripts/editor/editor_catalog.gd")
const Model = preload("res://scripts/editor/editor_model.gd")
const Canvas = preload("res://scripts/editor/editor_canvas.gd")
const Session = preload("res://scripts/editor/editor_session.gd")
const Store = preload("res://scripts/editor/editor_store.gd")
const Share = preload("res://scripts/editor/editor_share.gd")

const AUTOSAVE_SECONDS := 20.0
const CHECK_DELAY := 0.5
const PALETTE_WIDTH := 156.0
const INSPECTOR_WIDTH := 350.0
const GRID_STEPS := [10, 20, 40, 80]
const HOLD_FIRST := 0.45
const HOLD_REPEAT := 0.07

const TOOLS := [
    ["select", "SELECT"], ["pan", "MOVE VIEW"], ["erase", "ERASE"], ["block", "BLOCK"], ["spike", "SPIKES"],
    ["trap", "TRAP"], ["enemy", "ENEMY"], ["spawn", "START"], ["exit", "EXIT"], ["checkpoint", "FLAG"],
    ["secret", "STAR"], ["sign", "SIGN"],
]
const TOOL_HINTS := {
    "select": "Tap a thing to select it. Drag it to move it. Drag the yellow dots to resize it. Drag empty space to move the view.",
    "pan": "Drag to move the view. Two fingers move and zoom the view in every tool.",
    "erase": "Tap or drag over things to erase them.",
    "block": "Drag a box to make ground. A tap makes a small block.",
    "spike": "Tap on the floor to put spikes. Drag to the right to make the row longer.",
    "trap": "Tap to place the trap. Then change its settings on the right.",
    "enemy": "Tap on the floor to place the enemy. Then change its settings on the right.",
    "spawn": "Tap where the player starts.",
    "exit": "Tap where the exit door is.",
    "checkpoint": "Tap on the floor to put a checkpoint flag.",
    "secret": "Tap on the floor to hide a secret star.",
    "sign": "Tap to put a sign. Write its text on the right.",
}
const STATUS_TEXT := {"draft": "DRAFT", "verified": "FINISHED", "published": "PUBLISHED", "changed": "CHANGED"}
const KIND_TEXT := {
    "block": "BLOCK", "spike": "SPIKES", "trap": "TRAP", "enemy": "ENEMY", "checkpoint": "FLAG",
    "secret": "STAR", "sign": "SIGN", "spawn": "START", "exit": "EXIT",
}
const PARAM_NAMES := {
    "count": "COUNT", "trigger_margin": "TRIGGER DISTANCE", "rise_time": "RISE TIME", "w": "WIDTH", "h": "HEIGHT",
    "delay": "DELAY", "radius": "RADIUS", "speed": "SPEED", "fall": "FALL DISTANCE", "fall_time": "FALL TIME",
    "reveal_on_hit": "SHOW AFTER HIT", "length": "LENGTH", "dir": "DIRECTION", "on_time": "ON TIME",
    "off_time": "OFF TIME", "warn_time": "WARNING TIME", "phase": "START OFFSET", "trigger_radius": "TRIGGER RADIUS",
    "fuse": "FUSE TIME", "blast_radius": "BLAST RADIUS", "blast_time": "BLAST TIME", "lethal": "DEADLY",
    "mode": "MODE", "thickness": "THICKNESS", "start_angle": "START ANGLE", "force": "FORCE", "drown_time": "AIR TIME",
    "lag": "SHADOW DELAY", "duration": "DURATION", "range": "RANGE", "hop_height": "HOP HEIGHT", "cycle": "CYCLE TIME",
    "hop_len": "HOP LENGTH", "active_range": "WAKE DISTANCE", "amplitude": "WAVE SIZE", "altitude": "FLY HEIGHT",
    "interval": "SHOT EVERY", "shot_speed": "SHOT SPEED", "shot_radius": "SHOT SIZE", "max_shots": "MAX SHOTS",
    "trigger_range": "SEE DISTANCE", "give_up": "GIVE UP TIME", "lunge": "LUNGE", "height": "COLUMN HEIGHT",
    "span": "JUMP SPAN", "apex": "JUMP HEIGHT", "pause": "PAUSE", "sample": "SAMPLE TIME", "min_spawn_dist": "MIN DISTANCE",
    "drop": "DROP DISTANCE", "trigger": "WAKE RADIUS", "to": "MOVES TO", "walk": "WALKS TO", "target": "TELEPORTS TO",
    "zone": "ZONE", "trigger_rect": "TRIGGER AREA",
}

var _model: Model = null
var _canvas: Canvas = null
var _tool: String = "select"
var _trap_id: String = "hidden_spike"
var _enemy_id: String = "patroller"
var _tool_buttons: Dictionary = {}
var _trap_button: Button = null
var _enemy_button: Button = null
var _undo_button: Button = null
var _redo_button: Button = null
var _name_button: Button = null
var _check_button: Button = null
var _grid_button: Button = null
var _snap_button: Button = null
var _lines_button: Button = null
var _jump_button: Button = null
var _map_button: Button = null
var _zoom_label: Label = null
var _last_zoom: float = 0.0
var _status: Label = null
var _coords: Label = null
var _inspector: PanelContainer = null
var _insp_title: Label = null
var _insp_body: VBoxContainer = null
var _insp_buttons: HBoxContainer = null
var _insp_refresh: Array = []
var _insp_key: String = ""
var _modal: Control = null
var _modal_apply: Array = []
var _problems: Array = []
var _status_cache: String = "draft"
var _toast_time: float = 0.0
var _check_timer: Timer = null
var _autosave_timer: Timer = null
var _hold_timer: Timer = null
var _hold_action: Callable = Callable()
var _x_regex: RegEx = null
var _publish_box: VBoxContainer = null


func _ready() -> void:
    theme = UIKit.get_theme()
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    if not Session.is_open():
        SceneManager.change_scene.call_deferred(Session.SCENE_HOME)
        return
    _model = Session.model
    _x_regex = RegEx.new()
    _x_regex.compile("x=(-?\\d+)")
    _build_ui()
    _model.changed.connect(_on_model_changed)
    SceneManager.back_requested.connect(_on_back)
    _check_timer = _make_timer(CHECK_DELAY, false, _run_checks)
    _autosave_timer = _make_timer(AUTOSAVE_SECONDS, true, _autosave_now)
    _autosave_timer.start()
    _hold_timer = _make_timer(HOLD_FIRST, false, _hold_tick)
    _set_tool("select")
    _run_checks()
    _initial_view.call_deferred()
    if not Store.help_seen():
        Store.mark_help_seen()
        _open_help.call_deferred()
    if Session.just_verified:
        Session.just_verified = false
        _say(Loc.t("You finished your level. It can be published now."), 5.0)


func _make_timer(seconds: float, repeat: bool, on_timeout: Callable) -> Timer:
    var t := Timer.new()
    t.wait_time = seconds
    t.one_shot = not repeat
    t.timeout.connect(on_timeout)
    add_child(t)
    return t


func _initial_view() -> void:
    await get_tree().process_frame
    await get_tree().process_frame
    if not is_inside_tree() or _canvas == null:
        return
    if not Session.view.is_empty():
        _canvas.set_view(Session.view)
    else:
        var spawn := _model.get_pos({"kind": "spawn", "index": 0})
        _canvas.center_on(spawn + Vector2(420.0, -120.0), 0.6)


func _process(delta: float) -> void:
    if _canvas != null and not is_equal_approx(_canvas.zoom, _last_zoom):
        _last_zoom = _canvas.zoom
        _zoom_label.text = "%d%%" % int(roundf(_last_zoom * 100.0))
    if _toast_time > 0.0:
        _toast_time -= delta
        if _toast_time <= 0.0:
            _show_hint()


func _unhandled_key_input(event: InputEvent) -> void:
    if _model == null or _modal != null or not (event is InputEventKey):
        return
    var key := event as InputEventKey
    if not key.pressed or key.echo:
        return
    if key.keycode == KEY_Z and (key.ctrl_pressed or key.meta_pressed):
        if key.shift_pressed:
            _on_redo()
        else:
            _on_undo()
    elif key.keycode == KEY_Y and (key.ctrl_pressed or key.meta_pressed):
        _on_redo()
    elif key.keycode == KEY_S and (key.ctrl_pressed or key.meta_pressed):
        _on_save()
    elif (key.keycode == KEY_DELETE or key.keycode == KEY_BACKSPACE) and _model.has_selection():
        _on_delete()
    elif key.keycode == KEY_ESCAPE:
        _model.clear_selection()


func _notification(what: int) -> void:
    if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
        _autosave_now()


# ------------------------------------------------------------------ building the screen
func _panel(bg: Color, margin_h: int, margin_v: int) -> PanelContainer:
    var p := PanelContainer.new()
    p.add_theme_stylebox_override("panel", UIKit.box(bg, UIKit.C_BORDER, 1, 0, margin_h, margin_v))
    return p


func _build_ui() -> void:
    var bg := ColorRect.new()
    bg.color = Color("080a14")
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(bg)
    var root := VBoxContainer.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.add_theme_constant_override("separation", 0)
    add_child(root)
    root.add_child(_build_top_bar())
    var middle := HBoxContainer.new()
    middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
    middle.add_theme_constant_override("separation", 0)
    root.add_child(middle)
    middle.add_child(_build_palette())
    _canvas = Canvas.new()
    _canvas.model = _model
    _canvas.grid = float(Session.grid)
    _canvas.snap = Session.snap
    _canvas.show_grid = Session.show_grid
    _canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
    _canvas.message.connect(_say)
    _canvas.object_added.connect(_on_object_added)
    _canvas.single_placed.connect(_on_single_placed)
    _canvas.cursor_moved.connect(_on_cursor_moved)
    middle.add_child(_canvas)
    middle.add_child(_build_inspector())
    root.add_child(_build_bottom_bar())


func _build_top_bar() -> Control:
    var bar := _panel(UIKit.C_PANEL, 10, 6)
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 8)
    bar.add_child(row)
    var menu := UIKit.button("MENU", "", Vector2(124, 56), 22)
    menu.pressed.connect(_open_menu)
    row.add_child(menu)
    _undo_button = UIKit.button("UNDO", "", Vector2(104, 56), 20)
    _undo_button.pressed.connect(_on_undo)
    row.add_child(_undo_button)
    _redo_button = UIKit.button("REDO", "", Vector2(104, 56), 20)
    _redo_button.pressed.connect(_on_redo)
    row.add_child(_redo_button)
    _name_button = UIKit.button("", "", Vector2(0, 56), 22)
    _name_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _name_button.clip_text = true
    _name_button.pressed.connect(_open_settings)
    row.add_child(_name_button)
    _check_button = UIKit.button("CHECK", "", Vector2(150, 56), 20)
    _check_button.pressed.connect(_open_check)
    row.add_child(_check_button)
    var test := UIKit.button("TEST", "PrimaryButton", Vector2(124, 56), 22)
    test.pressed.connect(_on_test)
    row.add_child(test)
    var save := UIKit.button("SAVE", "", Vector2(104, 56), 20)
    save.pressed.connect(_on_save)
    row.add_child(save)
    return bar


func _build_palette() -> Control:
    var panel := _panel(UIKit.C_PANEL, 6, 6)
    panel.custom_minimum_size = Vector2(PALETTE_WIDTH, 0)
    var scroll := ScrollContainer.new()
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    panel.add_child(scroll)
    var box := VBoxContainer.new()
    box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    box.add_theme_constant_override("separation", 6)
    scroll.add_child(box)
    for t in TOOLS:
        var id := str((t as Array)[0])
        var b: Button
        if id == "trap" or id == "enemy":
            b = UIKit.button("", "", Vector2(0, 74), 17)
            if id == "trap":
                b.pressed.connect(_open_trap_picker)
                _trap_button = b
            else:
                b.pressed.connect(_open_enemy_picker)
                _enemy_button = b
        else:
            b = UIKit.button(str((t as Array)[1]), "", Vector2(0, 54), 18)
            b.pressed.connect(_set_tool.bind(id))
        b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        _tool_buttons[id] = b
        box.add_child(b)
    _refresh_item_buttons()
    return panel


func _build_inspector() -> Control:
    _inspector = _panel(UIKit.C_PANEL, 10, 8)
    _inspector.custom_minimum_size = Vector2(INSPECTOR_WIDTH, 0)
    _inspector.visible = false
    var box := VBoxContainer.new()
    box.add_theme_constant_override("separation", 6)
    _inspector.add_child(box)
    _insp_title = UIKit.label("", 24, UIKit.C_GOLD)
    _insp_title.clip_text = true
    box.add_child(_insp_title)
    var scroll := ScrollContainer.new()
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    box.add_child(scroll)
    _insp_body = VBoxContainer.new()
    _insp_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _insp_body.add_theme_constant_override("separation", 6)
    scroll.add_child(_insp_body)
    _insp_buttons = HBoxContainer.new()
    _insp_buttons.add_theme_constant_override("separation", 6)
    box.add_child(_insp_buttons)
    return _inspector


func _build_bottom_bar() -> Control:
    var bar := _panel(UIKit.C_PANEL, 10, 4)
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 8)
    bar.add_child(row)
    var zoom_out := UIKit.button("-", "", Vector2(60, 48), 26)
    zoom_out.pressed.connect(func() -> void: _canvas.zoom_by(1.0 / 1.3))
    row.add_child(zoom_out)
    var zoom_in := UIKit.button("+", "", Vector2(60, 48), 26)
    zoom_in.pressed.connect(func() -> void: _canvas.zoom_by(1.3))
    row.add_child(zoom_in)
    var fit := UIKit.button("FIT", "", Vector2(84, 48), 18)
    fit.pressed.connect(func() -> void: _canvas.fit_content())
    row.add_child(fit)
    _grid_button = UIKit.button("", "", Vector2(112, 48), 17)
    _grid_button.pressed.connect(_on_grid)
    row.add_child(_grid_button)
    _snap_button = UIKit.button("", "", Vector2(124, 48), 17)
    _snap_button.pressed.connect(_on_snap)
    row.add_child(_snap_button)
    _lines_button = UIKit.button("LINES", "", Vector2(96, 48), 17)
    _lines_button.pressed.connect(_on_lines)
    row.add_child(_lines_button)
    _jump_button = UIKit.button("JUMP", "", Vector2(88, 48), 17)
    _jump_button.pressed.connect(_on_jump_guide)
    row.add_child(_jump_button)
    _map_button = UIKit.button("MAP", "", Vector2(84, 48), 17)
    _map_button.pressed.connect(_on_map)
    row.add_child(_map_button)
    _zoom_label = UIKit.label("", 17, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER)
    _zoom_label.custom_minimum_size = Vector2(64, 0)
    _zoom_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    row.add_child(_zoom_label)
    _status = UIKit.label("", 18, UIKit.C_MUTED)
    _status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _status.clip_text = true
    _status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    row.add_child(_status)
    _coords = UIKit.label("", 18, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
    _coords.custom_minimum_size = Vector2(190, 0)
    row.add_child(_coords)
    _refresh_bottom()
    return bar


# ------------------------------------------------------------------ tools
func _set_tool(id: String) -> void:
    _tool = id
    _canvas.active_tool = id
    _canvas.item_id = _trap_id if id == "trap" else (_enemy_id if id == "enemy" else "")
    if id != "select":
        _model.clear_selection()
    for key in _tool_buttons:
        (_tool_buttons[key] as Button).theme_type_variation = "PrimaryButton" if str(key) == id else ""
    _show_hint()
    _canvas.queue_redraw()


func _refresh_item_buttons() -> void:
    if _trap_button != null:
        _trap_button.text = Loc.t("TRAP") + "\n" + Catalog.display_name("trap", _trap_id)
    if _enemy_button != null:
        _enemy_button.text = Loc.t("ENEMY") + "\n" + Catalog.display_name("enemy", _enemy_id)


func _show_hint() -> void:
    if _status == null:
        return
    _status.text = Loc.t(str(TOOL_HINTS.get(_tool, "")))
    _status.add_theme_color_override("font_color", UIKit.C_MUTED)


func _say(text: String, seconds: float = 3.5) -> void:
    if _status == null:
        return
    _status.text = text
    _status.add_theme_color_override("font_color", UIKit.C_GOLD)
    _toast_time = seconds


func _refresh_bottom() -> void:
    _grid_button.text = Loc.t("GRID %d") % Session.grid
    _snap_button.text = Loc.t("SNAP ON") if Session.snap else Loc.t("SNAP OFF")
    _snap_button.theme_type_variation = "PrimaryButton" if Session.snap else ""
    _lines_button.theme_type_variation = "PrimaryButton" if Session.show_grid else ""
    _jump_button.theme_type_variation = "PrimaryButton" if _canvas.show_jump_guide else ""
    _map_button.theme_type_variation = "PrimaryButton" if _canvas.show_minimap else ""


func _on_grid() -> void:
    var i := GRID_STEPS.find(Session.grid)
    Session.grid = int(GRID_STEPS[(i + 1) % GRID_STEPS.size()])
    _canvas.grid = float(Session.grid)
    _refresh_bottom()
    _canvas.queue_redraw()


func _on_snap() -> void:
    Session.snap = not Session.snap
    _canvas.snap = Session.snap
    _refresh_bottom()


func _on_lines() -> void:
    Session.show_grid = not Session.show_grid
    _canvas.show_grid = Session.show_grid
    _refresh_bottom()
    _canvas.queue_redraw()


func _on_jump_guide() -> void:
    _canvas.show_jump_guide = not _canvas.show_jump_guide
    _refresh_bottom()
    _canvas.queue_redraw()
    if _canvas.show_jump_guide:
        _say(Loc.t("Jump guide: select a block, a flag or the start. Green = one jump. Blue = double jump (if the level allows it)."), 7.0)


func _on_map() -> void:
    _canvas.show_minimap = not _canvas.show_minimap
    _refresh_bottom()
    _canvas.queue_redraw()


func _on_cursor_moved(world: Vector2) -> void:
    _coords.text = "X %d   Y %d" % [int(world.x), int(world.y)]


func _on_object_added(kind: String, index: int) -> void:
    if kind == "trap" or kind == "enemy" or kind == "sign":
        _set_tool("select")
        _model.select(kind, index)


func _on_single_placed(_kind: String) -> void:
    _set_tool("select")


# ------------------------------------------------------------------ model changes
func _on_model_changed() -> void:
    if _canvas == null or _check_timer == null:
        return
    _canvas.queue_redraw()
    _undo_button.disabled = not _model.can_undo()
    _redo_button.disabled = not _model.can_redo()
    var key := ""
    if _model.has_selection():
        key = "%s:%d:%s" % [str(_model.selection["kind"]), int(_model.selection["index"]), _model.type_of(_model.selection)]
    if key != _insp_key:
        _insp_key = key
        _insp_refresh.clear()
        _hold_stop()
        _rebuild_inspector.call_deferred()
    else:
        for f in _insp_refresh:
            (f as Callable).call()
    _update_name_button()
    _check_timer.start()


func _on_undo() -> void:
    _model.undo()


func _on_redo() -> void:
    _model.redo()


func _update_name_button() -> void:
    var label := str(_model.level.get("name", ""))
    _name_button.text = "%s   [%s]" % [label, Loc.t(str(STATUS_TEXT.get(_status_cache, "DRAFT")))]


func _run_checks() -> void:
    if _model == null:
        return
    _problems = _model.problems()
    _status_cache = Session.status()
    if _problems.is_empty():
        _check_button.text = Loc.t("CHECK OK")
        _check_button.theme_type_variation = ""
    else:
        _check_button.text = Loc.t("CHECK (%d)") % _problems.size()
        _check_button.theme_type_variation = "DangerButton"
    var points: Array = []
    for p in _problems:
        var found := _problem_point(str(p))
        if not found.is_empty():
            points.append(found[0])
    _canvas.markers = points
    _canvas.queue_redraw()
    _update_name_button()
    _undo_button.disabled = not _model.can_undo()
    _redo_button.disabled = not _model.can_redo()
    if _publish_box != null and is_instance_valid(_publish_box):
        _fill_publish(_publish_box)


## [Vector2] where a problem of the level is, or [] when the message does not say.
func _problem_point(message: String) -> Array:
    var lower := message.to_lower()
    if lower.contains("spawn") and not lower.contains("x="):
        return [_model.get_pos({"kind": "spawn", "index": 0})]
    var m := _x_regex.search(message)
    if m != null:
        var x := int(m.get_string(1))
        for kind in ["trap", "enemy", "spike", "checkpoint", "secret", "sign", "block", "exit", "spawn"]:
            for i in _model.count_of(str(kind)):
                var sel := {"kind": str(kind), "index": i}
                if int(roundf(_model.get_pos(sel).x)) == x:
                    return [_model.get_pos(sel)]
        return [Vector2(float(x), _model.get_pos({"kind": "spawn", "index": 0}).y)]
    if lower.contains("exit"):
        return [_model.get_pos({"kind": "exit", "index": 0})]
    return []


func _autosave_now() -> void:
    if Session.is_open() and _model != null and _model.dirty:
        Session.save()


func _on_save() -> void:
    if Session.save():
        _say(Loc.t("Saved."))
    else:
        _say(Loc.t("The level cannot be saved on this phone."))


# ------------------------------------------------------------------ the inspector (settings of the selection)
func _hold_start(action: Callable) -> void:
    _hold_action = action
    action.call()
    _hold_timer.wait_time = HOLD_FIRST
    _hold_timer.start()


func _hold_tick() -> void:
    if _hold_action.is_valid():
        _hold_action.call()
        _hold_timer.wait_time = HOLD_REPEAT
        _hold_timer.start()


func _hold_stop() -> void:
    if _hold_timer != null:
        _hold_timer.stop()
    _hold_action = Callable()


func _hold_button(text: String, action: Callable) -> Button:
    var b := UIKit.button(text, "", Vector2(56, 50), 26)
    b.button_down.connect(_hold_start.bind(action))
    b.button_up.connect(_hold_stop)
    return b


func _row_label(text: String) -> Label:
    var l := UIKit.label(text, 17, UIKit.C_MUTED)
    l.custom_minimum_size = Vector2(112, 0)
    l.clip_text = true
    l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    return l


func _step_value(getter: Callable, setter: Callable, step: float) -> void:
    setter.call(float(getter.call()) + step)


## A row "NAME  [-] value [+]". getter returns a float, setter takes the new float.
func _number_row(label_text: String, getter: Callable, setter: Callable, step: float) -> void:
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 4)
    row.add_child(_row_label(label_text))
    var value := UIKit.label("", 20, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
    value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    row.add_child(_hold_button("-", _step_value.bind(getter, setter, -step)))
    row.add_child(value)
    row.add_child(_hold_button("+", _step_value.bind(getter, setter, step)))
    _insp_body.add_child(row)
    var refresh := func() -> void:
        if is_instance_valid(value):
            value.text = Catalog.format_number(float(getter.call()))
    _insp_refresh.append(refresh)
    refresh.call()


## A row with one button that shows a text and does something when pressed (switches, choices).
func _choice_row(label_text: String, text_getter: Callable, on_press: Callable) -> void:
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 4)
    row.add_child(_row_label(label_text))
    var b := UIKit.button("", "", Vector2(0, 50), 19)
    b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    b.pressed.connect(on_press)
    row.add_child(b)
    _insp_body.add_child(row)
    var refresh := func() -> void:
        if is_instance_valid(b):
            b.text = str(text_getter.call())
    _insp_refresh.append(refresh)
    refresh.call()


func _param_label(key: String) -> String:
    return Loc.t(str(PARAM_NAMES.get(key, key.replace("_", " ").to_upper())))


func _grid_step() -> float:
    return float(maxi(Session.grid, 1))


func _sel_index() -> int:
    return int(_model.selection.get("index", -1))


func _rebuild_inspector() -> void:
    _hold_stop()
    for c in _insp_body.get_children():
        _insp_body.remove_child(c)
        c.queue_free()
    for c in _insp_buttons.get_children():
        _insp_buttons.remove_child(c)
        c.queue_free()
    _insp_refresh.clear()
    if not _model.has_selection():
        _inspector.visible = false
        return
    _inspector.visible = true
    var sel := _model.selection.duplicate()
    var kind := str(sel["kind"])
    var id := _model.type_of(sel)
    var title := Loc.t(str(KIND_TEXT.get(kind, kind.to_upper())))
    if id != "":
        title = Catalog.display_name(kind, id)
    _insp_title.text = title
    if id != "":
        var desc := Catalog.description(kind, id)
        var tell := Catalog.tell(kind, id)
        if desc != "":
            _insp_body.add_child(ModeUI.wrapped(desc, 16))
        if tell != "":
            _insp_body.add_child(ModeUI.wrapped(Loc.t("Tell: ") + tell, 16, UIKit.C_GOLD))
    if kind == "block":
        _number_row("X", _get_block_field.bind("x"), _set_block_field.bind("x"), _grid_step())
        _number_row("Y", _get_block_field.bind("y"), _set_block_field.bind("y"), _grid_step())
        _number_row(Loc.t("WIDTH"), _get_block_field.bind("w"), _set_block_field.bind("w"), _grid_step())
        _number_row(Loc.t("HEIGHT"), _get_block_field.bind("h"), _set_block_field.bind("h"), _grid_step())
    else:
        _number_row("X", _get_pos_axis.bind(0), _set_pos_axis.bind(0), _grid_step())
        _number_row("Y", _get_pos_axis.bind(1), _set_pos_axis.bind(1), _grid_step())
    if kind == "spike":
        _number_row(Loc.t("COUNT"), _get_spike_count, _set_spike_count, 1.0)
    elif kind == "sign":
        _build_sign_rows()
    elif kind == "trap" or kind == "enemy":
        _build_param_rows(kind, id)
    _build_inspector_buttons(kind)


func _get_block_field(field: String) -> float:
    var r := _model.get_block(_sel_index())
    match field:
        "x":
            return r.position.x
        "y":
            return r.position.y
        "w":
            return r.size.x
    return r.size.y


func _set_block_field(value: float, field: String) -> void:
    var r := _model.get_block(_sel_index())
    match field:
        "x":
            r.position.x = value
        "y":
            r.position.y = value
        "w":
            r.size.x = maxf(value, 10.0)
        "h":
            r.size.y = maxf(value, 10.0)
    _model.set_block(_sel_index(), r)


func _get_pos_axis(axis: int) -> float:
    var p := _model.get_pos(_model.selection)
    return p.x if axis == 0 else p.y


func _set_pos_axis(value: float, axis: int) -> void:
    var p := _model.get_pos(_model.selection)
    if axis == 0:
        p.x = value
    else:
        p.y = value
    _model.set_pos(_model.selection, p)


func _get_spike_count() -> float:
    return float(_model.get_spike_count(_sel_index()))


func _set_spike_count(value: float) -> void:
    _model.set_spike_count(_sel_index(), int(value))


func _build_sign_rows() -> void:
    var signs: Array = _model.level["signs"]
    var index := _sel_index()
    if index < 0 or index >= signs.size():
        return
    var edit := LineEdit.new()
    edit.max_length = 80
    edit.custom_minimum_size = Vector2(0, 56)
    edit.add_theme_font_size_override("font_size", 22)
    edit.text = str((signs[index] as Dictionary).get("text", ""))
    edit.placeholder_text = Loc.t("Text of the sign")
    edit.text_submitted.connect(_on_sign_text.bind(edit))
    edit.focus_exited.connect(_on_sign_focus_lost.bind(edit))
    _insp_body.add_child(edit)
    _number_row(Loc.t("TEXT SIZE"), _get_sign_size, _set_sign_size, 2.0)


func _on_sign_text(text: String, _edit: LineEdit) -> void:
    _model.set_sign_text(_sel_index(), text)


func _on_sign_focus_lost(edit: LineEdit) -> void:
    if is_instance_valid(edit) and _model.has_selection() and str(_model.selection["kind"]) == "sign":
        _model.set_sign_text(_sel_index(), edit.text)


func _get_sign_size() -> float:
    var signs: Array = _model.level["signs"]
    var index := _sel_index()
    if index < 0 or index >= signs.size():
        return 24.0
    return float((signs[index] as Dictionary).get("size", 24))


func _set_sign_size(value: float) -> void:
    _model.set_sign_size(_sel_index(), int(value))


func _build_param_rows(kind: String, id: String) -> void:
    var defaults: Dictionary = Catalog.defaults(kind, id)
    for key in Catalog.param_keys(kind, id):
        var k := str(key)
        var label := _param_label(k)
        match Catalog.param_type(k, defaults[k]):
            "number":
                var spec: Array = Catalog.number_spec(k, float(defaults[k]))
                _number_row(label, _get_param_number.bind(k), _set_param_number.bind(k), float(spec[2]))
            "bool":
                _choice_row(label, _bool_text.bind(k), _toggle_param.bind(k))
            "enum":
                _choice_row(label, _enum_text.bind(k), _enum_next.bind(k))
            "dirvec":
                _choice_row(label, _dir_text.bind(k), _dir_next.bind(k))
            "vector":
                for axis in 2:
                    _number_row("%s %s" % [label, "X" if axis == 0 else "Y"],
                            _get_array_part.bind(k, axis), _set_array_part.bind(k, axis, false), 10.0)
            "rect":
                var names := ["X", "Y", "W", "H"]
                for part in 4:
                    _number_row("%s %s" % [label, names[part]],
                            _get_array_part.bind(k, part), _set_array_part.bind(k, part, part >= 2), 10.0)


func _get_param_number(key: String) -> float:
    return float(_model.get_param(_model.selection, key))


func _set_param_number(value: float, key: String) -> void:
    var dv := float(_model.default_param(_model.selection, key))
    _model.set_param(_model.selection, key, Catalog.clamp_number(key, dv, value))


func _bool_text(key: String) -> String:
    return Loc.t("ON") if bool(_model.get_param(_model.selection, key)) else Loc.t("OFF")


func _toggle_param(key: String) -> void:
    _model.set_param(_model.selection, key, not bool(_model.get_param(_model.selection, key)))


func _enum_text(key: String) -> String:
    var value := str(_model.get_param(_model.selection, key))
    return Loc.t(str(Catalog.ENUM_NAMES.get(value, value.to_upper())))


func _enum_next(key: String) -> void:
    var options: Array = Catalog.ENUMS[key]
    var cur := options.find(str(_model.get_param(_model.selection, key)))
    _model.set_param(_model.selection, key, options[(cur + 1) % options.size()])


func _dir_index(v: Variant) -> int:
    var a: Array = v if v is Array else [1, 0]
    for i in Catalog.DIR_VECTORS.size():
        var d: Array = Catalog.DIR_VECTORS[i]
        if int(a[0]) == int(d[0]) and int(a[1]) == int(d[1]):
            return i
    return 0


func _dir_text(key: String) -> String:
    return Loc.t(str(Catalog.DIR_NAMES[_dir_index(_model.get_param(_model.selection, key))]))


func _dir_next(key: String) -> void:
    var cur := _dir_index(_model.get_param(_model.selection, key))
    _model.set_param(_model.selection, key, Catalog.DIR_VECTORS[(cur + 1) % Catalog.DIR_VECTORS.size()])


func _get_array_part(key: String, part: int) -> float:
    var a: Variant = _model.get_param(_model.selection, key)
    if a is Array and part < (a as Array).size():
        return float((a as Array)[part])
    return 0.0


func _set_array_part(value: float, key: String, part: int, positive: bool) -> void:
    var cur: Array = (_model.get_param(_model.selection, key) as Array).duplicate()
    cur[part] = int(maxf(value, 10.0)) if positive else int(value)
    _model.set_param(_model.selection, key, cur)


func _build_inspector_buttons(kind: String) -> void:
    var done := UIKit.button("DONE", "", Vector2(0, 52), 17)
    done.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    done.pressed.connect(_on_done_selecting)
    _insp_buttons.add_child(done)
    if kind == "spawn" or kind == "exit":
        return
    var dup := UIKit.button("COPY", "", Vector2(0, 52), 17)
    dup.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    dup.pressed.connect(_on_duplicate)
    _insp_buttons.add_child(dup)
    var del := UIKit.button("DELETE", "DangerButton", Vector2(0, 52), 17)
    del.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    del.pressed.connect(_on_delete)
    _insp_buttons.add_child(del)
    if kind == "checkpoint":
        var here := UIKit.button("TEST FROM HERE", "PrimaryButton", Vector2(0, 52), 17)
        here.pressed.connect(_on_test_from_here)
        _insp_body.add_child(here)
    if kind == "trap" or kind == "enemy":
        var reset := UIKit.button("RESET SETTINGS", "", Vector2(0, 46), 16)
        reset.pressed.connect(_on_reset_settings)
        _insp_body.add_child(reset)


func _on_done_selecting() -> void:
    _model.clear_selection()


func _on_reset_settings() -> void:
    _model.reset_params(_model.selection)
    _insp_refresh.clear()
    _rebuild_inspector.call_deferred()


func _on_duplicate() -> void:
    var copy := _model.duplicate_object(_model.selection)
    if copy.is_empty():
        var reason := _model.can_add(str(_model.selection.get("kind", "")))
        _say(reason if reason != "" else Loc.t("This cannot be copied."))
        return
    _model.select(str(copy["kind"]), int(copy["index"]))


func _on_delete() -> void:
    _model.delete_object(_model.selection)


# ------------------------------------------------------------------ windows
func _open_modal(title: String, width: float, close_text: String = "CLOSE", max_height: float = 0.0) -> VBoxContainer:
    _close_modal()
    _hold_stop()
    var d := UIKit.make_modal(self, title, width, close_text, _close_modal, max_height)
    _modal = d["root"]
    _modal_apply.clear()
    _canvas.input_enabled = false
    return d["content"]


func _run_modal_apply() -> void:
    for f in _modal_apply:
        (f as Callable).call()
    _modal_apply.clear()


func _close_modal() -> void:
    _run_modal_apply()
    if _modal != null and is_instance_valid(_modal):
        _modal.queue_free()
    _modal = null
    _publish_box = null
    if _canvas != null:
        _canvas.input_enabled = true


func _modal_button(parent: Control, text: String, handler: Callable, variation: String = "") -> Button:
    var b := UIKit.button(text, variation, Vector2(0, 64), 24)
    b.pressed.connect(handler)
    parent.add_child(b)
    return b


func _line_edit(text: String, max_length: int, placeholder: String) -> LineEdit:
    var e := LineEdit.new()
    e.max_length = max_length
    e.text = text
    e.placeholder_text = placeholder
    e.custom_minimum_size = Vector2(0, 60)
    e.add_theme_font_size_override("font_size", 24)
    return e


func _on_back() -> void:
    if _modal != null:
        _close_modal()
    elif _model != null and _model.has_selection():
        _model.clear_selection()
    else:
        _go_home()


func _go_home() -> void:
    _autosave_now()
    Session.close()
    SceneManager.change_scene(Session.SCENE_HOME)


# ------------------------------------------------------------------ pickers for traps and enemies
func _open_trap_picker() -> void:
    var c := _open_modal("CHOOSE A TRAP", 1120.0, "CANCEL", 440.0)
    for cat in Catalog.CATEGORIES:
        var cd: Dictionary = cat
        var list := Catalog.traps_in(str(cd["id"]))
        if list.is_empty():
            continue
        var head := UIKit.label(str(cd["name"]), 22, Color(str(Catalog.CATEGORY_COLORS.get(str(cd["id"]), "ffffff"))))
        c.add_child(head)
        var grid := GridContainer.new()
        grid.columns = 3
        grid.add_theme_constant_override("h_separation", 8)
        grid.add_theme_constant_override("v_separation", 8)
        c.add_child(grid)
        for t in list:
            var td: Dictionary = t
            var b := UIKit.button(str(td["name"]), "PrimaryButton" if str(td["id"]) == _trap_id else "", Vector2(0, 60), 19)
            b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
            b.pressed.connect(_on_pick_item.bind("trap", str(td["id"])))
            grid.add_child(b)


func _open_enemy_picker() -> void:
    var c := _open_modal("CHOOSE AN ENEMY", 1120.0, "CANCEL", 440.0)
    for group in [["generic", "COMMON ENEMIES"], ["world", "WORLD ENEMIES"]]:
        var list := Catalog.enemies_in(str((group as Array)[0]))
        if list.is_empty():
            continue
        c.add_child(UIKit.label(str((group as Array)[1]), 22, Color("ff4d9a")))
        var grid := GridContainer.new()
        grid.columns = 3
        grid.add_theme_constant_override("h_separation", 8)
        grid.add_theme_constant_override("v_separation", 8)
        c.add_child(grid)
        for e in list:
            var ed: Dictionary = e
            var b := UIKit.button(str(ed["name"]), "PrimaryButton" if str(ed["id"]) == _enemy_id else "", Vector2(0, 60), 19)
            b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
            b.pressed.connect(_on_pick_item.bind("enemy", str(ed["id"])))
            grid.add_child(b)


func _on_pick_item(kind: String, id: String) -> void:
    if kind == "trap":
        _trap_id = id
    else:
        _enemy_id = id
    _close_modal()
    _refresh_item_buttons()
    _set_tool(kind)
    _say(Catalog.display_name(kind, id) + ": " + Catalog.description(kind, id), 6.0)


# ------------------------------------------------------------------ menu, settings, hints, help
func _open_menu() -> void:
    var c := _open_modal("MENU", 640.0)
    _modal_button(c, "SAVE DRAFT", _menu_save)
    _modal_button(c, "LEVEL SETTINGS", _open_settings)
    _modal_button(c, "HINTS", _open_hints)
    _modal_button(c, "PUBLISH AND SHARE", _open_publish)
    _modal_button(c, "HOW TO USE", _open_help)
    _modal_button(c, "MY LEVELS", _go_home)


func _menu_save() -> void:
    _close_modal()
    _on_save()


func _open_settings() -> void:
    var c := _open_modal("LEVEL SETTINGS", 780.0, "DONE", 400.0)
    c.add_child(UIKit.label("NAME", 18, UIKit.C_MUTED))
    var name_edit := _line_edit(str(_model.level.get("name", "")), Model.MAX_NAME, Loc.t("Name of the level"))
    c.add_child(name_edit)
    _modal_apply.append(_apply_name.bind(name_edit))
    c.add_child(UIKit.label("AUTHOR", 18, UIKit.C_MUTED))
    var author_edit := _line_edit(str(_model.level.get("author", "")), Model.MAX_AUTHOR, Loc.t("Your name"))
    c.add_child(author_edit)
    _modal_apply.append(_apply_author.bind(author_edit))
    _modal_stepper(c, "WORLD", _world_text, _world_step)
    _modal_stepper(c, "FALL LIMIT", _kill_text, _kill_step)
    c.add_child(ModeUI.wrapped(Loc.t("The player dies when falling below this height."), 17))
    var tier := UIKit.button("", "", Vector2(0, 60), 22)
    tier.text = _tier_text()
    tier.pressed.connect(_toggle_tier.bind(tier))
    c.add_child(tier)
    c.add_child(ModeUI.wrapped(Loc.t("Turn the double jump on only if your level needs it to be finished."), 17))
    c.add_child(UIKit.label(_model.summary(), 17, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER))


func _apply_name(edit: LineEdit) -> void:
    if is_instance_valid(edit) and edit.text.strip_edges() != "":
        _model.set_level_name(edit.text)


func _apply_author(edit: LineEdit) -> void:
    if is_instance_valid(edit):
        _model.set_author(edit.text)


## A row "NAME  [-] value [+]" inside a window. on_step(direction) changes the value, text_getter gives the text.
func _modal_stepper(parent: Control, label_text: String, text_getter: Callable, on_step: Callable) -> void:
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 6)
    var name_label := UIKit.label(label_text, 20, UIKit.C_MUTED)
    name_label.custom_minimum_size = Vector2(190, 0)
    name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    row.add_child(name_label)
    var value := UIKit.label(str(text_getter.call()), 22, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
    value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    row.add_child(_hold_button("-", _modal_step.bind(on_step, -1, value, text_getter)))
    row.add_child(value)
    row.add_child(_hold_button("+", _modal_step.bind(on_step, 1, value, text_getter)))
    parent.add_child(row)


func _modal_step(on_step: Callable, direction: int, value: Label, text_getter: Callable) -> void:
    on_step.call(direction)
    if is_instance_valid(value):
        value.text = str(text_getter.call())


func _world_text() -> String:
    var w := int(_model.level.get("world", 1))
    var short := ""
    if w >= 1 and w <= GameData.worlds.size():
        short = str((GameData.worlds[w - 1] as Dictionary).get("short", ""))
    return "%d  %s" % [w, Loc.t(short)]


func _world_step(direction: int) -> void:
    _model.set_world(int(_model.level.get("world", 1)) + direction, GameData.worlds.size())


func _kill_text() -> String:
    return str(int(_model.level.get("kill_y", 1000)))


func _kill_step(direction: int) -> void:
    _model.set_kill_y(int(_model.level.get("kill_y", 1000)) + direction * 100)


func _tier_text() -> String:
    return Loc.t("DOUBLE JUMP: ON") if int(_model.level.get("max_tier", 1)) >= 2 else Loc.t("DOUBLE JUMP: OFF")


func _toggle_tier(button: Button) -> void:
    _model.set_tier(1 if int(_model.level.get("max_tier", 1)) >= 2 else 2)
    button.text = _tier_text()


func _open_hints() -> void:
    var c := _open_modal("HINTS", 860.0, "DONE", 400.0)
    c.add_child(ModeUI.wrapped(Loc.t("A hint is shown after the player dies. Hint 1 is for the part before the first flag, hint 2 for the part after it, and so on."), 18))
    var hints: Array = _model.hints()
    for i in hints.size():
        var row := HBoxContainer.new()
        row.add_theme_constant_override("separation", 8)
        var edit := _line_edit(str(hints[i]), 120, Loc.t("Hint %d") % (i + 1))
        edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        row.add_child(edit)
        _modal_apply.append(_apply_hint.bind(i, edit))
        var del := UIKit.button("X", "DangerButton", Vector2(64, 60), 22)
        del.pressed.connect(_remove_hint.bind(i))
        row.add_child(del)
        c.add_child(row)
    _modal_button(c, "ADD HINT", _add_hint)


func _apply_hint(index: int, edit: LineEdit) -> void:
    if is_instance_valid(edit):
        _model.set_hint(index, edit.text)


func _remove_hint(index: int) -> void:
    _run_modal_apply()
    _model.remove_hint(index)
    _open_hints.call_deferred()


func _add_hint() -> void:
    _run_modal_apply()
    if not _model.add_hint():
        _say(Loc.t("Limit reached: at most %d of this kind.") % int(CustomLevels.LIMITS["hints"]))
    _open_hints.call_deferred()


func _open_help() -> void:
    var c := _open_modal("HOW TO USE", 900.0, "CLOSE", 420.0)
    for line in ["Tools are on the left. Choose one, then touch the level.",
            "SELECT: tap a thing to change it. Drag it to move it. Drag the yellow dots to make it bigger or longer.",
            "Two fingers always move and zoom the view. The - + and FIT buttons do the same.",
            "Traps, enemies and signs have settings on the right: timing, speed, size and more.",
            "CHECK shows what stops the level from being played. Tap a problem to go to it.",
            "TEST plays your level. To publish it you must finish it once yourself.",
            "PUBLISH puts the level in Game Modes > Custom Levels. SHARE makes a code you can send to a friend.",
            "The level is saved by itself. UNDO and REDO bring changes back."]:
        c.add_child(ModeUI.wrapped(Loc.t(str(line)), 20, UIKit.C_TEXT))


# ------------------------------------------------------------------ check, test, publish
func _open_check() -> void:
    _run_checks()
    var c := _open_modal("CHECK LEVEL", 900.0, "CLOSE", 400.0)
    if _problems.is_empty():
        c.add_child(ModeUI.wrapped(Loc.t("No problems found. Your level can be played."), 24, UIKit.C_GREEN))
        _modal_button(c, "TEST", _on_test, "PrimaryButton")
        return
    c.add_child(ModeUI.wrapped(Loc.t("The level cannot be played yet. Fix these problems. Tap one to go to it."), 20, UIKit.C_TEXT))
    for i in _problems.size():
        var b := UIKit.button(str(_problems[i]), "DangerButton", Vector2(0, 66), 19)
        b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        b.pressed.connect(_go_to_problem.bind(i))
        c.add_child(b)


func _go_to_problem(index: int) -> void:
    if index < 0 or index >= _problems.size():
        return
    var found := _problem_point(str(_problems[index]))
    _close_modal()
    if found.is_empty():
        _say(str(_problems[index]), 6.0)
        return
    _canvas.flash_at(found[0] as Vector2)
    _say(str(_problems[index]), 8.0)


func _on_test() -> void:
    _close_modal()
    _autosave_now()
    var data := _model.export_level()
    if not CustomLevels.problems(data).is_empty():
        _open_check()
        _say(Loc.t("Fix the problems first. Then you can test the level."), 5.0)
        return
    Session.view = _canvas.get_view()
    if not ModeManager.start_editor_test(data, Session.stem):
        _say(Loc.t("The test cannot start."))


## Plays the level from the selected flag (to test the end of a long level). It does not count as finishing the level.
func _on_test_from_here() -> void:
    var sel := _model.selection.duplicate()
    if str(sel.get("kind", "")) != "checkpoint" or not _model.has_selection():
        return
    var p := _model.get_pos(sel)
    _autosave_now()
    var data := _model.export_level()
    data["spawn"] = [int(p.x), int(p.y)]
    var later: Array = []
    for c in data["checkpoints"]:
        if int((c as Array)[0]) > int(p.x):
            later.append(c)
    data["checkpoints"] = later
    var found := CustomLevels.problems(data)
    if not found.is_empty():
        _say(Loc.t("From this flag the level cannot be played: %s") % str(found[0]), 7.0)
        return
    Session.view = _canvas.get_view()
    if not ModeManager.start_editor_test(data, Session.stem, true):
        _say(Loc.t("The test cannot start."))


func _open_publish() -> void:
    _run_checks()
    var c := _open_modal("PUBLISH AND SHARE", 860.0, "CLOSE", 400.0)
    _publish_box = c
    _fill_publish(c)


func _fill_publish(c: VBoxContainer) -> void:
    for child in c.get_children():
        c.remove_child(child)
        child.queue_free()
    var status := Session.status()
    c.add_child(UIKit.label(Loc.t("STATUS") + ": " + Loc.t(str(STATUS_TEXT.get(status, "DRAFT"))), 26, UIKit.C_GOLD))
    if not _problems.is_empty():
        c.add_child(ModeUI.wrapped(Loc.t("The level has problems. Fix them before you publish it."), 22, UIKit.C_TEXT))
        _modal_button(c, "CHECK LEVEL", _open_check)
        return
    if status == "published":
        c.add_child(ModeUI.wrapped(Loc.t("The level is published. Players find it in Game Modes > Custom Levels."), 22, UIKit.C_TEXT))
        _modal_button(c, "COPY SHARE CODE", _do_share, "PrimaryButton")
        _modal_button(c, "UNPUBLISH", _do_unpublish)
        return
    if not Session.is_verified():
        c.add_child(ModeUI.wrapped(Loc.t("Before you publish, finish your own level once. This proves that it can be won."), 22, UIKit.C_TEXT))
        _modal_button(c, "TEST", _on_test, "PrimaryButton")
        return
    if status == "changed":
        c.add_child(ModeUI.wrapped(Loc.t("The level was changed after it was published. Publish it again to update it."), 22, UIKit.C_TEXT))
    else:
        c.add_child(ModeUI.wrapped(Loc.t("You finished your level. It is ready to publish."), 22, UIKit.C_GREEN))
    _modal_button(c, "PUBLISH", _do_publish, "PrimaryButton")
    if status == "changed":
        _modal_button(c, "UNPUBLISH", _do_unpublish)


func _do_publish() -> void:
    var err := Store.publish(Session.stem, _model.level, Session.meta)
    if err != "":
        _say(err, 6.0)
    else:
        Session.save()
        _say(Loc.t("Published! Find it in Game Modes > Custom Levels."), 6.0)
    _run_checks()
    if _publish_box != null and is_instance_valid(_publish_box):
        _fill_publish(_publish_box)


func _do_unpublish() -> void:
    Store.unpublish(Session.stem, Session.meta)
    Session.save()
    _say(Loc.t("The level is not published any more."))
    _run_checks()
    if _publish_box != null and is_instance_valid(_publish_box):
        _fill_publish(_publish_box)


func _do_share() -> void:
    if Session.status() != "published":
        _say(Loc.t("Publish the level first."))
        return
    DisplayServer.clipboard_set(Share.make_code(_model.level))
    _say(Loc.t("Code copied. Paste it into a chat to send your level."), 6.0)
