extends "res://scripts/levels/level_base.gd"
## Plays a real level described by data/levels/level_NN.json (Phase 6 - 8).
## The JSON holds the geometry, checkpoints, traps, signs, hints, secrets, enemies, boss and the exit.
## Reaching the exit completes the level, unlocks the next one and shows the result screen.
## The world of the level decides the colours, the ambient effect and the music.

const ExitDoorScript = preload("res://scripts/levels/exit_door.gd")
const SecretPickupScript = preload("res://scripts/levels/secret_pickup.gd")
const EXIT_DELAY := 1.3           # leaves time for the victory animation
const SPEED_BOOST := 1.15         # moving traps are faster than their data from level 4 on
const BOOSTED := ["moving_saw", "moving_wall", "moving_spikes"]

var _level := 1
var _data: Dictionary = {}
var _complete_layer: CanvasLayer = null
var _secret_label: Label = null
var _secret_total := 0
var _secret_got := 0
var _death_x := 0.0


func _ready() -> void:
    _level = clampi(GameData.selected_level, 1, GameData.TOTAL_LEVELS)
    if GameData.selected_level == GameData.SECRET_LEVEL and GameData.secret_level_open():
        _level = GameData.SECRET_LEVEL
    _data = _load_data(_level)
    if _level <= GameData.TOTAL_LEVELS:    # Continue never points at the secret level
        GameData.set_last_level(_level)
    add_to_group("lives_level")
    super._ready()
    _build_secret_label()
    if _current_cp == 0:
        var sub := str(_data.get("name", ""))
        var diff := GameData.difficulty_name(_level)
        if diff != "":
            sub += "   -   " + diff
        if bool(_data.get("special", false)):
            sub += "   -   SPECIAL LEVEL"
        _show_banner("SECRET LEVEL" if _level == GameData.SECRET_LEVEL else "LEVEL %d" % _level, sub)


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
func _world_id() -> int:
    return int(_data.get("world", 1))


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
    for sp in _list("spikes"):
        if sp is Array and (sp as Array).size() >= 3:
            var down := (sp as Array).size() > 3 and str(sp[3]) == "down"
            add_spikes(parent, Vector2(float(sp[0]), float(sp[1])), int(sp[2]), down)
    for t in _list("traps"):
        if t is Dictionary:
            var params: Dictionary = {}
            var pp: Variant = t.get("params", {})
            if pp is Dictionary:
                params = (pp as Dictionary).duplicate()
            # traps that draw blocks use the colours of the world
            if not params.has("fill"):
                params["fill"] = str(_theme.get("block_fill", "#1b1d3a"))
            if not params.has("top"):
                params["top"] = str(_theme.get("block_top", "#4a4f9c"))
            var type := str(t.get("type", ""))
            var trap := TrapFactory.definition(type)
            if _level >= 4 and BOOSTED.has(type) and str(params.get("mode", "patrol")) == "patrol":
                var base_speed: Variant = params.get("speed", (trap.get("defaults", {}) as Dictionary).get("speed", null))
                if base_speed != null:
                    params["speed"] = float(base_speed) * SPEED_BOOST
            place_trap(type, _v(t.get("pos")), params)
    _secret_total = _list("secrets").size()
    for sc in _list("secrets"):
        var star := SecretPickupScript.new()
        star.position = _v(sc)
        star.set_dim(GameData.has_secret(_level))
        star.collected.connect(_on_secret_collected)
        parent.add_child(star)
    for e in _list("enemies"):
        if e is Dictionary:
            var eparams: Dictionary = {}
            var ep: Variant = e.get("params", {})
            if ep is Dictionary:
                eparams = ep
            var enemy: Node2D = EnemyFactory.create(str(e.get("type", "")), _v(e.get("pos")), eparams)
            if enemy != null:
                parent.add_child(enemy)
    var boss: Node2D = null
    var bd: Variant = _data.get("boss", null)
    if bd is Dictionary:
        var bparams: Dictionary = {}
        var bp: Variant = bd.get("params", {})
        if bp is Dictionary:
            bparams = bp
        boss = BossFactory.create(str(bd.get("type", "")), _v(bd.get("pos")), bparams)
        if boss != null:
            parent.add_child(boss)
    var door := ExitDoorScript.new()
    door.position = _v(_data.get("exit"), Vector2(1000.0, 600.0))
    door.reached.connect(_on_exit_reached)
    parent.add_child(door)
    if boss != null and bool(_data.get("exit_locked_until_boss", false)):
        door.visible = false
        door.monitoring = false
        boss.connect("defeated", _unlock_exit.bind(door))


## Boss levels keep the exit door locked and hidden until the boss is defeated.
## The reward is paid only the first time.
func _unlock_exit(reward: Dictionary, door: Area2D) -> void:
    door.visible = true
    door.set_deferred("monitoring", true)
    var sub := "The exit is open."
    if GameData.claim_boss_reward(reward):
        sub = "+%d coins   +%d XP   The exit is open." % [int(reward.get("coins", 0)), int(reward.get("xp", 0))]
    _show_banner("BOSS DEFEATED!", sub)


func level_key() -> String:
    return "level_%02d" % _level


func _uses_save() -> bool:
    return true


func _counts_stats() -> bool:
    return true


func _show_timer() -> bool:
    return true


func _uses_lives() -> bool:
    return true


## The data still lists the sections of a level ("checkpoints"); they pick the hint
## and nothing else.
func _hint_index() -> int:
    var index := 0
    for c in _list("checkpoints"):
        if _v(c).x <= _death_x:
            index += 1
    return index


func _is_almost() -> bool:
    var dx: float = _v(_data.get("exit")).x - player.global_position.x
    return dx > 0.0 and dx < ALMOST_DISTANCE


func _on_player_died() -> void:
    _death_x = player.global_position.x
    super._on_player_died()


func _on_player_respawned() -> void:
    super._on_player_respawned()
    _elapsed = 0.0       # a best time is one clean run from the start


func _hint_for_checkpoint(index: int) -> String:
    var hints := _list("hints")
    if index >= 0 and index < hints.size():
        return str(hints[index])
    return super._hint_for_checkpoint(index)


func _quit_scene() -> String:
    return SceneManager.LEVEL_SELECT


# ------------------------------------------------------------------ secrets
func _build_secret_label() -> void:
    if _secret_total <= 0 or _hud_left == null:
        return
    _secret_label = UIKit.outlined(UIKit.label("", 20, UIKit.C_GOLD), 5)
    _hud_left.add_child(_secret_label)
    _update_secret_label()


func _update_secret_label() -> void:
    if _secret_label != null:
        _secret_label.text = "SECRET  %d / %d" % [_secret_got, _secret_total]


func _on_secret_collected() -> void:
    _secret_got += 1
    _update_secret_label()
    AudioManager.play_sfx("secret")
    var first_time := GameData.mark_secret(_level)
    var message := "Well done!" if first_time else "You already knew this one."
    if first_time and GameData.secret_level_open():
        message = "A secret level opened in Level Select!"
    _show_banner("SECRET FOUND!", message)


# ------------------------------------------------------------------ level complete
func _on_exit_reached() -> void:
    if _finished:
        return
    _finished = true
    _touch.release_all()
    player.invulnerable = true
    player.set_physics_process(false)
    player.play_victory()
    AudioManager.play_sfx("level_complete")
    GameData.complete_level(_level)
    if _level == GameData.SECRET_LEVEL:
        GameData.claim_boss_reward({"badge": "hidden_grove", "coins": 150, "xp": 250})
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

    var world_done := _level % GameData.LEVELS_PER_WORLD == 0
    var world_id := GameData.get_world_of_level(_level)
    var title := "LEVEL %d COMPLETE!" % _level
    if world_done:
        title = "WORLD %d COMPLETE!" % world_id
    if _level == GameData.SECRET_LEVEL:
        title = "SECRET LEVEL COMPLETE!"
    var d: Dictionary = UIKit.make_modal(host, title, 780.0, "LEVEL SELECT", _go_select)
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
    if _secret_total > 0:
        row.add_child(UIKit.stat_tile("Secret", "Found" if GameData.has_secret(_level) else "Missed"))
    c.add_child(row)

    if record:
        c.add_child(UIKit.label("NEW RECORD!  (before: %s)" % _format_time(old_best), 24, UIKit.C_GREEN, HORIZONTAL_ALIGNMENT_CENTER))
    if world_done:
        var next_world := GameData.get_world(world_id + 1)
        if not next_world.is_empty():
            var msg := "World %d (%s) is unlocked!" % [world_id + 1, str(next_world.get("name", ""))]
            c.add_child(UIKit.label(msg, 24, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER))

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
    elif _level != GameData.SECRET_LEVEL:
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
