extends Control
## TEMPORARY multi-touch controls for Phase 2 (Left, Right, Jump, Dash).
## Each touch is tracked by its index, so running and jumping work at the same time.
## Phase 3 replaces this with the final, configurable control layout.

const LABELS := {
    "move_left": "<",
    "move_right": ">",
    "jump": "JUMP",
    "dash": "DASH",
}

var _rects := {}            # action -> Rect2
var _touch_actions := {}    # touch index -> action
var _counts := {}           # action -> number of fingers holding it


func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    resized.connect(_layout)
    _layout()


func _layout() -> void:
    var s := size
    var margin := 36.0
    var big := 150.0
    var jump_size := big * 1.15
    _rects["move_left"] = Rect2(margin, s.y - margin - big, big, big)
    _rects["move_right"] = Rect2(margin + big + 24.0, s.y - margin - big, big, big)
    _rects["jump"] = Rect2(s.x - margin - jump_size, s.y - margin - jump_size, jump_size, jump_size)
    _rects["dash"] = Rect2(s.x - margin - jump_size - 24.0 - big, s.y - margin - big, big, big)
    queue_redraw()


func _input(event: InputEvent) -> void:
    if event is InputEventScreenTouch:
        var t := event as InputEventScreenTouch
        if t.pressed:
            _assign(t.index, _action_at(t.position))
        else:
            _assign(t.index, "")
    elif event is InputEventScreenDrag:
        var d := event as InputEventScreenDrag
        _assign(d.index, _action_at(d.position))


func _action_at(pos: Vector2) -> String:
    for action in _rects:
        var r: Rect2 = _rects[action]
        if r.grow(14.0).has_point(pos):
            return str(action)
    return ""


func _assign(index: int, action: String) -> void:
    var old: String = _touch_actions.get(index, "")
    if old == action:
        return
    if old != "":
        _unhold(old)
    if action != "":
        _touch_actions[index] = action
        _hold(action)
    else:
        _touch_actions.erase(index)


func _hold(action: String) -> void:
    var n: int = _counts.get(action, 0) + 1
    _counts[action] = n
    if n == 1:
        Input.action_press(action)
        queue_redraw()


func _unhold(action: String) -> void:
    var n: int = maxi(0, int(_counts.get(action, 0)) - 1)
    _counts[action] = n
    if n == 0:
        Input.action_release(action)
        queue_redraw()


func _release_all() -> void:
    for action in _counts:
        if int(_counts[action]) > 0:
            Input.action_release(str(action))
    _counts.clear()
    _touch_actions.clear()
    queue_redraw()


func _notification(what: int) -> void:
    if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
        _release_all()


func _exit_tree() -> void:
    _release_all()


func _draw() -> void:
    var font := ThemeDB.fallback_font
    for action in _rects:
        var r: Rect2 = _rects[action]
        var center := r.get_center()
        var radius := r.size.x / 2.0
        var held := int(_counts.get(action, 0)) > 0
        var fill := Color(1, 1, 1, 0.30 if held else 0.12)
        var ring := Color(1, 1, 1, 0.75 if held else 0.38)
        draw_circle(center, radius, fill)
        draw_arc(center, radius, 0.0, TAU, 48, ring, 3.0)
        var font_size := 54 if (action == "move_left" or action == "move_right") else 30
        draw_string(font, Vector2(r.position.x, center.y + font_size * 0.35), str(LABELS[action]), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, font_size, Color(1, 1, 1, 0.95))
