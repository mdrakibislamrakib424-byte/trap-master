extends Node
## Replay screen (Phase 15.3). The level opens as usual, but the recorded run plays instead of
## the player: the real player body is moved along the recording, so the traps, enemies and
## doors of the level react to it like they did in the run. Nothing in the save changes.
## Controls: pause / play, restart, speed 0.5x / 1x / 2x, a slider to jump to any second, EXIT.
## A run that ended in a death plays the normal death at the end.
##
## Created by level_runner.gd when the level was opened with ReplayStore.request_replay().
## Speed uses Engine.time_scale, so traps and enemies keep their timing; it is set back to 1
## when the replay is left.

const ReplayData = preload("res://scripts/replay/replay_data.gd")
const ReplayStore = preload("res://scripts/replay/replay_store.gd")
const UIKit = preload("res://scripts/ui/ui_kit.gd")

const LEAD_IN := 0.9                  # seconds the first picture stays before the run starts
const SPEEDS := [0.5, 1.0, 2.0]

enum Mode { PLAYING, PAUSED, ENDED }

var _level_node: Node = null
var _player = null
var _data = null
var _kind := ReplayStore.KIND_BEST
var _back := "res://scenes/level_select.tscn"
var _level := 1

var _t := -LEAD_IN
var _mode: int = Mode.PLAYING
var _speed_index := 1
var _dragging := false
var _resume_after_drag := false
var _end_visuals := false             # the player is dead or cheering and must be reset before a new start

var _layer: CanvasLayer = null
var _time_label: Label = null
var _slider: HSlider = null
var _play_btn: Button = null
var _speed_btn: Button = null
var _end_box: Control = null
var _end_title: Label = null
var _end_sub: Label = null


func configure(level_node: Node, player_node: Node, data, kind: String, back_scene: String, level_number: int) -> void:
    _level_node = level_node
    _player = player_node
    _data = data
    _kind = kind
    _back = back_scene
    _level = level_number


func _ready() -> void:
    _player.replay_begin()
    _build_ui()
    _apply(0.0, 0.0, false)
    _player.replay_snap_camera()
    _update_ui()
    _reset_traps.call_deferred()


func _exit_tree() -> void:
    Engine.time_scale = 1.0


## Traps and enemies go back to their start, like at the start of a real attempt.
func _reset_traps() -> void:
    get_tree().call_group("traps", "reset_trap")


# ------------------------------------------------------------------ playback
func _physics_process(delta: float) -> void:
    if _mode != Mode.PLAYING:
        return
    _t += delta
    var end := float(_data.end_time())
    if _t >= end:
        _t = end
        _apply(_t, delta, true)
        _finish()
        return
    _apply(maxf(_t, 0.0), delta, true)
    _update_ui()


func _apply(t: float, delta: float, shadow: bool) -> void:
    var p: Dictionary = _data.pose_at(t)
    _player.replay_pose(p["pos"], int(p["anim"]), int(p["facing"]), bool(p["flipped"]), delta, shadow)


## The recording is over: the run ends with the exit (cheer) or with the recorded death.
func _finish() -> void:
    _mode = Mode.ENDED
    _end_visuals = true
    _play_btn.text = "AGAIN"
    if _data.result == ReplayData.RESULT_FINISHED:
        _player.play_victory()
        if _level_node.has_method("celebrate"):
            _level_node.celebrate(_player.global_position + Vector2(0.0, -80.0))
        _show_end("RUN COMPLETE", Loc.t("Time") + "  " + GameData.format_time(float(_data.time)))
    else:
        _player.replay_die(str(_data.cause))
        var cause_text := ""
        if _level_node.has_method("_cause_text"):
            cause_text = str(_level_node.call("_cause_text", str(_data.cause)))
        _show_end("RUN ENDED", cause_text)
    _update_ui()


func _show_end(title: String, sub: String) -> void:
    _end_title.text = title
    _end_sub.text = sub
    _end_box.visible = true


## Starts again from the beginning (or from the second `from`).
func _restart(from: float = -LEAD_IN) -> void:
    if _end_visuals:
        _player.respawn()          # stands up again, resets the death / victory picture
        _player.replay_begin()
        _end_visuals = false
    _end_box.visible = false
    _reset_traps()
    _t = from
    _apply(maxf(_t, 0.0), 0.0, false)
    _player.replay_snap_camera()
    _set_mode(Mode.PLAYING)
    _update_ui()


func _set_mode(mode: int) -> void:
    _mode = mode
    get_tree().paused = mode == Mode.PAUSED
    _play_btn.text = "PAUSE" if mode == Mode.PLAYING else ("AGAIN" if mode == Mode.ENDED else "PLAY")


# ------------------------------------------------------------------ buttons
func _on_play_pressed() -> void:
    match _mode:
        Mode.PLAYING:
            _set_mode(Mode.PAUSED)
        Mode.PAUSED:
            _set_mode(Mode.PLAYING)
        Mode.ENDED:
            _restart()


func _on_speed_pressed() -> void:
    _speed_index = (_speed_index + 1) % SPEEDS.size()
    Engine.time_scale = float(SPEEDS[_speed_index])
    _speed_btn.text = _speed_text()


func _speed_text() -> String:
    return Loc.t("SPEED") + "  " + str(SPEEDS[_speed_index]) + "x"


func _on_slider_started() -> void:
    _dragging = true
    _resume_after_drag = _mode == Mode.PLAYING
    if _mode == Mode.PLAYING:
        _set_mode(Mode.PAUSED)


func _on_slider_changed(value: float) -> void:
    if _dragging:       # preview while the finger moves
        _apply(value, 0.0, false)
        _time_label.text = _time_text(value)


func _on_slider_ended(_changed: bool) -> void:
    _dragging = false
    var target := _slider.value
    _restart(target)
    if not _resume_after_drag:
        _set_mode(Mode.PAUSED)


func exit_replay() -> void:
    Engine.time_scale = 1.0
    get_tree().paused = false
    SceneManager.change_scene(_back)


# ------------------------------------------------------------------ screen
func _time_text(t: float) -> String:
    return "%s / %s" % [GameData.format_time(maxf(t, 0.0)), GameData.format_time(float(_data.end_time()))]


func _update_ui() -> void:
    if not _dragging:
        _slider.set_value_no_signal(clampf(_t, 0.0, float(_data.end_time())))
        _time_label.text = _time_text(_t)


func _build_ui() -> void:
    _layer = CanvasLayer.new()
    _layer.layer = 20
    _layer.process_mode = Node.PROCESS_MODE_ALWAYS      # the buttons work while the world is paused
    add_child(_layer)

    var root := Control.new()
    root.theme = UIKit.get_theme()
    root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _layer.add_child(root)

    # top bar: EXIT, title, time
    var top := MarginContainer.new()
    top.mouse_filter = Control.MOUSE_FILTER_IGNORE
    top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
    top.add_theme_constant_override("margin_left", 24)
    top.add_theme_constant_override("margin_right", 24)
    top.add_theme_constant_override("margin_top", 16)
    root.add_child(top)
    var top_row := HBoxContainer.new()
    top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
    top_row.add_theme_constant_override("separation", 14)
    top.add_child(top_row)

    var exit_btn := UIKit.button("EXIT", "DangerButton", Vector2(140, 56), 22)
    exit_btn.pressed.connect(exit_replay)
    top_row.add_child(exit_btn)

    var kind_text := "BEST RUN" if _kind == ReplayStore.KIND_BEST else "LAST ATTEMPT"
    var title := UIKit.outlined(UIKit.label(Loc.t("REPLAY MODE") + "  -  " + Loc.t(kind_text) + "  -  " + Loc.t("Level %d") % _level, 24, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER), 6)
    title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    top_row.add_child(title)

    _time_label = UIKit.outlined(UIKit.label("", 22, Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT), 6)
    _time_label.custom_minimum_size = Vector2(250, 0)
    _time_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    top_row.add_child(_time_label)

    # bottom bar: pause / play, speed, slider
    var bottom := MarginContainer.new()
    bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
    bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
    bottom.add_theme_constant_override("margin_left", 24)
    bottom.add_theme_constant_override("margin_right", 24)
    bottom.add_theme_constant_override("margin_bottom", 18)
    root.add_child(bottom)
    var bottom_row := HBoxContainer.new()
    bottom_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
    bottom_row.add_theme_constant_override("separation", 14)
    bottom.add_child(bottom_row)

    _play_btn = UIKit.button("PAUSE", "PrimaryButton", Vector2(150, 60), 22)
    _play_btn.pressed.connect(_on_play_pressed)
    bottom_row.add_child(_play_btn)

    var restart_btn := UIKit.button("RESTART", "", Vector2(150, 60), 22)
    restart_btn.pressed.connect(_restart)
    bottom_row.add_child(restart_btn)

    _speed_btn = UIKit.button(_speed_text(), "", Vector2(190, 60), 22)
    _speed_btn.pressed.connect(_on_speed_pressed)
    bottom_row.add_child(_speed_btn)

    _slider = HSlider.new()
    _slider.min_value = 0.0
    _slider.max_value = maxf(float(_data.end_time()), 0.1)
    _slider.step = 0.01
    _slider.custom_minimum_size = Vector2(200, 60)
    _slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    _slider.drag_started.connect(_on_slider_started)
    _slider.value_changed.connect(_on_slider_changed)
    _slider.drag_ended.connect(_on_slider_ended)
    bottom_row.add_child(_slider)

    # message in the middle when the run is over
    _end_box = VBoxContainer.new()
    _end_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _end_box.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
    _end_box.offset_top = 110.0
    _end_box.visible = false
    root.add_child(_end_box)
    _end_title = UIKit.outlined(UIKit.label("", 56, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER), 10)
    _end_box.add_child(_end_title)
    _end_sub = UIKit.outlined(UIKit.label("", 26, Color(1, 1, 1, 0.9), HORIZONTAL_ALIGNMENT_CENTER), 6)
    _end_box.add_child(_end_sub)
