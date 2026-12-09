extends Control
## Control layout editor (Phase 3). Drag a button to move it, change size and opacity,
## toggle vibration. Every change is saved immediately.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const ControlsLayout = preload("res://scripts/controls/controls_layout.gd")

const GRID_STEP := 80.0
const PICK_PADDING := 10.0

var _rects := {}
var _drag := {}          # touch index -> action
var _grab_offset := {}   # touch index -> Vector2 (button centre minus finger)
var _selected := ""
var _bar: PanelContainer = null
var _size_value: Label = null
var _opacity_value: Label = null
var _haptic_btn: Button = null


func _ready() -> void:
    theme = UIKit.get_theme()
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _build_ui()
    resized.connect(_refresh)
    _refresh()
    SceneManager.back_requested.connect(_on_done)


# ------------------------------------------------------------------ UI
func _build_ui() -> void:
    var center := CenterContainer.new()
    center.mouse_filter = Control.MOUSE_FILTER_IGNORE
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(center)
    var hint := UIKit.label("Drag the buttons to place them where your thumbs feel comfortable", 24, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER)
    hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
    center.add_child(hint)

    var top := MarginContainer.new()
    top.mouse_filter = Control.MOUSE_FILTER_IGNORE
    top.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    for side in ["left", "right", "top", "bottom"]:
        top.add_theme_constant_override("margin_" + side, 16)
    add_child(top)

    _bar = PanelContainer.new()
    _bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
    _bar.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
    top.add_child(_bar)

    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 16)
    _bar.add_child(row)

    _size_value = _add_stepper(row, "SIZE", _on_size_minus, _on_size_plus)
    _opacity_value = _add_stepper(row, "OPACITY", _on_opacity_minus, _on_opacity_plus)

    _haptic_btn = UIKit.button("", "ToggleButton", Vector2(190, 60), 20)
    _haptic_btn.toggle_mode = true
    _haptic_btn.button_pressed = GameData.vibration_on
    _haptic_btn.text = _haptic_text(GameData.vibration_on)
    _haptic_btn.toggled.connect(_on_haptic_toggled)
    row.add_child(_haptic_btn)

    var reset := UIKit.button("RESET", "DangerButton", Vector2(130, 60), 20)
    reset.pressed.connect(_on_reset)
    row.add_child(reset)

    var done := UIKit.button("DONE", "PrimaryButton", Vector2(130, 60), 20)
    done.pressed.connect(_on_done)
    row.add_child(done)


func _add_stepper(row: HBoxContainer, title: String, on_minus: Callable, on_plus: Callable) -> Label:
    var box := HBoxContainer.new()
    box.add_theme_constant_override("separation", 8)
    var t := UIKit.label(title, 20, UIKit.C_MUTED)
    t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    box.add_child(t)
    var minus := UIKit.button("-", "", Vector2(60, 60), 30)
    minus.pressed.connect(on_minus)
    box.add_child(minus)
    var value := UIKit.label("100%", 24, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
    value.custom_minimum_size = Vector2(76, 0)
    value.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    box.add_child(value)
    var plus := UIKit.button("+", "", Vector2(60, 60), 30)
    plus.pressed.connect(on_plus)
    box.add_child(plus)
    row.add_child(box)
    return value


func _haptic_text(on: bool) -> String:
    return "HAPTICS ON" if on else "HAPTICS OFF"


# ------------------------------------------------------------------ actions
func _on_size_minus() -> void:
    _change_size(-0.1)


func _on_size_plus() -> void:
    _change_size(0.1)


func _on_opacity_minus() -> void:
    _change_opacity(-0.1)


func _on_opacity_plus() -> void:
    _change_opacity(0.1)


func _change_size(delta: float) -> void:
    GameData.set_controls_scale(snappedf(GameData.controls_scale + delta, 0.05))
    GameData.save_data()
    _refresh()


func _change_opacity(delta: float) -> void:
    GameData.set_controls_opacity(snappedf(GameData.controls_opacity + delta, 0.05))
    GameData.save_data()
    _refresh()


func _on_haptic_toggled(on: bool) -> void:
    GameData.vibration_on = on
    GameData.save_data()
    _haptic_btn.text = _haptic_text(on)
    if on:
        Input.vibrate_handheld(40)


func _on_reset() -> void:
    GameData.reset_controls()
    _refresh()


func _on_done() -> void:
    SceneManager.change_scene(GameData.controls_return_scene)


func _refresh() -> void:
    _rects = ControlsLayout.get_rects(size)
    _size_value.text = "%d%%" % int(roundf(GameData.controls_scale * 100.0))
    _opacity_value.text = "%d%%" % int(roundf(GameData.controls_opacity * 100.0))
    queue_redraw()


# ------------------------------------------------------------------ dragging
func _input(event: InputEvent) -> void:
    if event is InputEventScreenTouch:
        var t := event as InputEventScreenTouch
        if t.pressed:
            if _bar.get_global_rect().has_point(t.position):
                return
            var action := _action_at(t.position)
            if action != "":
                var r: Rect2 = _rects[action]
                _drag[t.index] = action
                _grab_offset[t.index] = r.get_center() - t.position
                _selected = action
                queue_redraw()
        else:
            if _drag.has(t.index):
                _drag.erase(t.index)
                _grab_offset.erase(t.index)
                GameData.save_data()
    elif event is InputEventScreenDrag:
        var d := event as InputEventScreenDrag
        if _drag.has(d.index):
            var action: String = _drag[d.index]
            var offset: Vector2 = _grab_offset[d.index]
            _move_button(action, d.position + offset)


func _action_at(pos: Vector2) -> String:
    var best := ""
    var best_dist := INF
    for action in _rects:
        var r: Rect2 = _rects[action]
        var dist := pos.distance_to(r.get_center())
        if dist <= r.size.x / 2.0 + PICK_PADDING and dist < best_dist:
            best = str(action)
            best_dist = dist
    return best


func _move_button(action: String, center: Vector2) -> void:
    var vs := size
    var insets := ControlsLayout.safe_insets(vs)
    var half := ControlsLayout.diameter(action) / 2.0
    var cx := clampf(center.x, half + ControlsLayout.EDGE_PADDING, vs.x - half - ControlsLayout.EDGE_PADDING)
    var cy := clampf(center.y, half + ControlsLayout.EDGE_PADDING, vs.y - half - ControlsLayout.EDGE_PADDING)
    var from_bottom := vs.y - cy
    if cx <= vs.x / 2.0:
        GameData.set_control(action, "left", maxf(0.0, cx - insets.x), from_bottom)
    else:
        GameData.set_control(action, "right", maxf(0.0, vs.x - cx - insets.y), from_bottom)
    _refresh()


# ------------------------------------------------------------------ drawing
func _draw() -> void:
    var vs := size
    draw_rect(Rect2(Vector2.ZERO, vs), Color("0d0e1c"))
    var line := Color(1, 1, 1, 0.045)
    var x := 0.0
    while x <= vs.x:
        draw_line(Vector2(x, 0.0), Vector2(x, vs.y), line, 1.0)
        x += GRID_STEP
    var y := 0.0
    while y <= vs.y:
        draw_line(Vector2(0.0, y), Vector2(vs.x, y), line, 1.0)
        y += GRID_STEP
    ControlsLayout.draw_buttons(self, _rects, {}, _selected)
