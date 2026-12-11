extends "res://scripts/levels/level_base.gd"
## Plays a real level described by data/levels/level_NN.json (Phase 6).
## The JSON holds the geometry, checkpoints, traps, signs, hints and the exit.
## Reaching the exit completes the level, unlocks the next one and shows the result screen.

const ExitDoorScript = preload("res://scripts/levels/exit_door.gd")
const EXIT_DELAY := 0.7

var _level := 1
var _data: Dictionary = {}
var _complete_layer: CanvasLayer = null


func _ready() -> void:
    _level = clampi(GameData.selected_level, 1, GameData.TOTAL_LEVELS)
    _data = _load_data(_level)
    GameData.set_last_level(_level)
    super._ready()
    if _current_cp == 0:
        _show_banner("LEVEL %d" % _level, str(_data.get("name", "")))


func _load_data(number: int) -> Dictionary:
    var f := FileAccess.open(SceneManager.level_data_path(number), FileAccess.READ)
    if f == null:
        push_error("Level data not found for level %d" % number)
        return {}
    var parsed: Variant = JSON.parse_string(f.get_as_text())
    f.close()
    if typeof(parsed) == TYPE_DICTIONARY:
        return parsed
    push_error("Level data is invalid for level %d" % number)
    return {}


func _v(value: Variant, fallback: Vector2 = Vector2.ZERO) -> Vector2:
    if value is Vector2:
        return value
    if value is Array and (value as Array).size() >= 2:
        return Vector2(float((value as Array)[0]), float((value as Array)[1]))
    return fallback


func _list(key: String) -> Array:
    var v: Variant = _data.get(key, [])
    if v is Array:
        return v
    return []


# ------------------------------------------------------------------ level description
func _world_rect() -> Rect2:
    var b := _list("bounds")
    if b.size() >= 4:
        return Rect2(float(b[0]), float(b[1]), float(b[2]), float(b[3]))
    return super._world_rect()


func _spawn_point() -> Vector2:
    return _v(_data.get("spawn"), Vector2(60.0, 600.0))


func _kill_y() -> float:
    return float(_data.get("kill_y", 1000.0))


func _blocks() -> Array:
    var out: Array = []
    for b in _list("blocks"):
        if b is Array and (b as Array).size() >= 4:
            out.append(Rect2(float(b[0]), float(b[1]), float(b[2]), float(b[3])))
    return out


func _populate(parent: Node2D) -> void:
    for s in _list("signs"):
        if s is Dictionary:
            add_sign(parent, _v(s.get("pos")), str(s.get("text", "")), int(s.get("size", 22)))
    for c in _list("checkpoints"):
        add_checkpoint(parent, _v(c))
    for sp in _list("spikes"):
        if sp is Array and (sp as Array).size() >= 3:
            var down := (sp as Array).size() > 3 and str(sp[3]) == "down"
            add_spikes(parent, Vector2(float(sp[0]), float(sp[1])), int(sp[2]), down)
    for t in _list("traps"):
        if t is Dictionary:
            var params: Dictionary = {}
            var pp: Variant = t.get("params", {})
            if pp is Dictionary:
                params = pp
            place_trap(str(t.get("type", "")), _v(t.get("pos")), params)
    var door := ExitDoorScript.new()
    door.position = _v(_data.get("exit"), Vector2(1000.0, 600.0))
    door.reached.connect(_on_exit_reached)
    parent.add_child(door)


func level_key() -> String:
    return "level_%02d" % _level


func _uses_save() -> bool:
    return true


func _counts_stats() -> bool:
    return true


func _show_timer() -> bool:
    return true


func _hint_for_checkpoint(index: int) -> String:
    var hints := _list("hints")
    if index >= 0 and index < hints.size():
        return str(hints[index])
    return super._hint_for_checkpoint(index)


func _quit_scene() -> String:
    return SceneManager.LEVEL_SELECT


# ------------------------------------------------------------------ level complete
func _on_exit_reached() -> void:
    if _finished:
        return
    _finished = true
    _touch.release_all()
    player.invulnerable = true
    player.set_physics_process(false)
    AudioManager.play_sfx("level_complete")
    GameData.complete_level(_level)
    GameData.set_checkpoint(level_key(), 0)
    var old_best := GameData.get_best_time(_level)
    var stored := GameData.record_time(_level, _elapsed)
    var record := stored and old_best > 0.0
    get_tree().create_timer(EXIT_DELAY).timeout.connect(_show_complete.bind(old_best, record))


func _show_complete(old_best: float, record: bool) -> void:
    _paused = true
    get_tree().paused = true
    _complete_layer = CanvasLayer.new()
    _complete_layer.layer = 60
    _complete_layer.process_mode = Node.PROCESS_MODE_WHEN_PAUSED
    add_child(_complete_layer)
    var host := Control.new()
    host.theme = UIKit.get_theme()
    host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    host.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _complete_layer.add_child(host)

    var d: Dictionary = UIKit.make_modal(host, "LEVEL %d COMPLETE!" % _level, 760.0, "LEVEL SELECT", _go_select)
    var c: VBoxContainer = d["content"]
    c.add_theme_constant_override("separation", 14)

    var line := "Flawless! You never died."
    if _deaths == 1:
        line = "You died 1 time."
    elif _deaths > 1:
        line = "You died %d times." % _deaths
    c.add_child(UIKit.label(line, 30, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER))

    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 12)
    row.add_child(UIKit.stat_tile("Time", _format_time(_elapsed)))
    row.add_child(UIKit.stat_tile("Best Time", _format_time(GameData.get_best_time(_level))))
    row.add_child(UIKit.stat_tile("Deaths", str(_deaths)))
    c.add_child(row)

    if record:
        c.add_child(UIKit.label("NEW RECORD!  (before: %s)" % _format_time(old_best), 24, UIKit.C_GREEN, HORIZONTAL_ALIGNMENT_CENTER))

    var buttons := HBoxContainer.new()
    buttons.add_theme_constant_override("separation", 12)
    c.add_child(buttons)
    var replay := UIKit.button("REPLAY", "", Vector2(0, 64), 22)
    replay.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    replay.pressed.connect(_replay)
    buttons.add_child(replay)
    if SceneManager.level_exists(_level + 1):
        var next := UIKit.button("NEXT LEVEL", "PrimaryButton", Vector2(0, 64), 22)
        next.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        next.pressed.connect(_next_level)
        buttons.add_child(next)
    else:
        c.add_child(UIKit.label("More levels are coming soon.", 20, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER))


func _go_select() -> void:
    get_tree().paused = false
    SceneManager.change_scene(SceneManager.LEVEL_SELECT)


func _replay() -> void:
    get_tree().paused = false
    SceneManager.play_level(_level)


func _next_level() -> void:
    get_tree().paused = false
    SceneManager.play_level(_level + 1)
