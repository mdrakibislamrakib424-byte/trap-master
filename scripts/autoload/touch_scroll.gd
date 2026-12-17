extends Node
## Finger scrolling for every ScrollContainer in the game (level cards, replays, settings,
## shop, achievements, the editor lists ...).
##
## Why: a Button or a panel inside a scroll box takes the touch for itself, so the box never
## sees the finger and does not scroll. This node watches every touch. A touch that starts
## inside a scroll box and moves up or down (or sideways, when the box can scroll sideways)
## scrolls that box, with a little coasting when the finger is lifted. A short tap is left
## alone, so buttons and cards still work. A button that was under the finger when the
## scrolling started is released without being pressed, so scrolling never opens a level.
##
## Mouse wheel and scroll bars are handled by the engine as before.

const DEADZONE := 14.0         # pixels the finger must move before it counts as scrolling
const FRICTION := 4.5          # coasting slows down by this much per second
const MIN_SPEED := 40.0        # pixels per second at which coasting stops
const FLING_SPEED := 260.0     # lifting the finger faster than this starts coasting

const AXIS_NONE := 0
const AXIS_VERTICAL := 1
const AXIS_HORIZONTAL := 2

var _scrolls: Array = []
var _target: ScrollContainer = null
var _touch := -1
var _start := Vector2.ZERO
var _start_scroll := Vector2.ZERO
var _axis := AXIS_NONE
var _dragging := false
var _swallow_mouse := false
var _injecting := false
var _last_velocity := Vector2.ZERO     # speed of the finger, pixels per second

var _coast_box: ScrollContainer = null
var _coast_axis := AXIS_NONE
var _coast_pos := 0.0
var _coast_speed := 0.0


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS     # scrolling must also work while the game is paused
    get_tree().node_added.connect(_on_node_added)
    set_process(false)


func _on_node_added(node: Node) -> void:
    if node is ScrollContainer:
        _scrolls.append(node)


# ------------------------------------------------------------------ helpers
static func can_scroll(box: ScrollContainer, axis: int) -> bool:
    if axis == AXIS_VERTICAL:
        if box.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED:
            return false
        var v := box.get_v_scroll_bar()
        return v.max_value - v.page > 1.0
    if axis == AXIS_HORIZONTAL:
        if box.horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED:
            return false
        var h := box.get_h_scroll_bar()
        return h.max_value - h.page > 1.0
    return can_scroll(box, AXIS_VERTICAL) or can_scroll(box, AXIS_HORIZONTAL)


## The scroll box under a finger: the one added last (the one on top) that can scroll.
func _box_at(pos: Vector2) -> ScrollContainer:
    var i := _scrolls.size() - 1
    while i >= 0:
        var entry: Variant = _scrolls[i]
        if not is_instance_valid(entry):
            _scrolls.remove_at(i)
            i -= 1
            continue
        var box := entry as ScrollContainer
        if box.is_visible_in_tree() and box.get_global_rect().has_point(pos) and can_scroll(box, AXIS_NONE):
            return box
        i -= 1
    return null


## Lets go of a button that is still held (the finger turned into a scroll): the button gets a
## release far outside of itself, so it does not count as a press.
func _release_held_button() -> void:
    _injecting = true
    var ev := InputEventMouseButton.new()
    ev.button_index = MOUSE_BUTTON_LEFT
    ev.pressed = false
    ev.button_mask = 0
    ev.position = Vector2(-9000.0, -9000.0)
    ev.global_position = ev.position
    Input.parse_input_event(ev)
    _injecting = false


func _clear_swallow() -> void:
    _swallow_mouse = false


func _reset() -> void:
    _target = null
    _touch = -1
    _axis = AXIS_NONE
    _dragging = false


# ------------------------------------------------------------------ touch
func _input(event: InputEvent) -> void:
    if _injecting:
        return
    if event is InputEventScreenTouch:
        var t := event as InputEventScreenTouch
        if t.pressed:
            if _touch == -1:
                _begin(t)
        elif t.index == _touch:
            _finish()
    elif event is InputEventScreenDrag:
        var d := event as InputEventScreenDrag
        if d.index == _touch:
            _move(d)
    elif _swallow_mouse and (event is InputEventMouseButton or event is InputEventMouseMotion):
        # the mouse events made from the scrolling finger: the buttons must not see them
        _handled()


func _handled() -> void:
    var vp := get_viewport()
    if vp != null:
        vp.set_input_as_handled()


func _begin(t: InputEventScreenTouch) -> void:
    _stop_coast()
    var box := _box_at(t.position)
    if box == null:
        return
    _target = box
    _touch = t.index
    _start = t.position
    _start_scroll = Vector2(float(box.scroll_horizontal), float(box.scroll_vertical))
    _axis = AXIS_NONE
    _dragging = false
    _handled()          # the engine's own scrolling stays out, so the two never fight


func _move(d: InputEventScreenDrag) -> void:
    if _target == null or not is_instance_valid(_target):
        _reset()
        return
    var delta := d.position - _start
    if not _dragging:
        if absf(delta.x) < DEADZONE and absf(delta.y) < DEADZONE:
            _handled()
            return
        var axis := AXIS_VERTICAL if absf(delta.y) >= absf(delta.x) else AXIS_HORIZONTAL
        if not can_scroll(_target, axis):
            _reset()            # e.g. a slider dragged sideways inside a box that only scrolls up and down
            return
        _axis = axis
        _dragging = true
        _swallow_mouse = true
        _release_held_button()
    _last_velocity = d.velocity
    if _axis == AXIS_VERTICAL:
        _target.scroll_vertical = int(_start_scroll.y - delta.y)
    else:
        _target.scroll_horizontal = int(_start_scroll.x - delta.x)
    _handled()


func _finish() -> void:
    var box := _target
    var axis := _axis
    var was_dragging := _dragging
    _handled()
    _clear_swallow.call_deferred()      # after the mouse release that belongs to this touch
    _reset()
    if not was_dragging or box == null or not is_instance_valid(box):
        return
    var speed := -(_last_velocity.y if axis == AXIS_VERTICAL else _last_velocity.x)
    if absf(speed) >= FLING_SPEED:
        _coast_box = box
        _coast_axis = axis
        _coast_speed = speed
        _coast_pos = float(box.scroll_vertical if axis == AXIS_VERTICAL else box.scroll_horizontal)
        set_process(true)


# ------------------------------------------------------------------ coasting
func _stop_coast() -> void:
    _coast_box = null
    set_process(false)


func _process(delta: float) -> void:
    if _coast_box == null or not is_instance_valid(_coast_box):
        _stop_coast()
        return
    _coast_pos += _coast_speed * delta
    var want := int(_coast_pos)
    var got := want
    if _coast_axis == AXIS_VERTICAL:
        _coast_box.scroll_vertical = want
        got = _coast_box.scroll_vertical
    else:
        _coast_box.scroll_horizontal = want
        got = _coast_box.scroll_horizontal
    _coast_speed *= exp(-FRICTION * delta)
    if got != want or absf(_coast_speed) < MIN_SPEED:
        _stop_coast()
