extends Control
## In-game multi-touch controls (Left, Right, Jump, Dash).
## Every finger is tracked by its index, so you can run and jump at the same time and
## slide a thumb from one button to another. Layout, size and opacity come from the
## player's saved settings (see controls_editor).

const ControlsLayout = preload("res://scripts/controls/controls_layout.gd")

const HIT_PADDING := 16.0
const HAPTIC_MS := 18

var _rects := {}            # action -> Rect2
var _touch_actions := {}    # touch index -> action
var _counts := {}           # action -> number of fingers holding it


func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    resized.connect(_layout)
    _layout()


func _layout() -> void:
    _rects = ControlsLayout.get_rects(size)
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
    var best := ""
    var best_dist := INF
    for action in _rects:
        var r: Rect2 = _rects[action]
        var dist := pos.distance_to(r.get_center())
        if dist <= r.size.x / 2.0 + HIT_PADDING and dist < best_dist:
            best = str(action)
            best_dist = dist
    return best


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
    var n := int(_counts.get(action, 0)) + 1
    _counts[action] = n
    if n == 1:
        Input.action_press(action)
        if GameData.vibration_on and (action == "jump" or action == "dash"):
            Input.vibrate_handheld(HAPTIC_MS)
        queue_redraw()


func _unhold(action: String) -> void:
    var n := maxi(0, int(_counts.get(action, 0)) - 1)
    _counts[action] = n
    if n == 0:
        Input.action_release(action)
        queue_redraw()


## Releases every held button (used when the game is paused).
func release_all() -> void:
    _release_all()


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
    var held := {}
    for action in _counts:
        held[action] = int(_counts[action]) > 0
    ControlsLayout.draw_buttons(self, _rects, held)
