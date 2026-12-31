extends Node2D
## Base class for playable rooms and levels (Phase 4 + 5).
##
## Builds the world, the player, the HUD and the touch controls, and provides everything a
## real level needs:
##   - test rooms: checkpoints and unlimited lives
##   - real levels: 100 lives, every death restarts the level, no checkpoints
##   - pause menu: resume, retry from checkpoint, restart level, controls, music/sound, quit
##   - optional hints (button appears after several deaths in the same section)
##   - funny death message, death counter and rage meter
## A level only describes itself by overriding the virtual methods below and calling
## place_trap() / add_checkpoint() / add_sign() from _populate().

const Art = preload("res://scripts/art/art.gd")
const ParallaxArt = preload("res://scripts/art/parallax.gd")

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const PlayerScript = preload("res://scripts/player/player.gd")
const TouchControls = preload("res://scripts/ui/touch_controls.gd")
const TrapFactory = preload("res://scripts/traps/trap_factory.gd")
const EnemyFactory = preload("res://scripts/enemies/enemy_factory.gd")
const BossFactory = preload("res://scripts/bosses/boss_factory.gd")
const CheckpointScript = preload("res://scripts/levels/checkpoint.gd")
const DeathMessages = preload("res://scripts/levels/death_messages.gd")
const RageMeter = preload("res://scripts/ui/rage_meter.gd")
const LifeMeter = preload("res://scripts/ui/life_meter.gd")
const ReplayDirector = preload("res://scripts/replay/replay_director.gd")

const HINT_AFTER_DEATHS := 5      # deaths in one section before the HINT button appears
const RAGE_MAX_DEATHS := 10       # deaths in one section that fill the rage meter
const ALMOST_DISTANCE := 260.0    # "Almost Made It!" when the next checkpoint is this close

var player: PlayerScript
var world: Node2D

var _deaths := 0                  # deaths in this play session of the level
var _section_deaths := 0          # deaths since the last checkpoint
var _current_cp := 0              # 0 = level start
var _checkpoint_nodes: Array = []
var _paused := false
var _reset_armed := false

var _touch: Control = null
var _death_label: Label = null
var _rage: Control = null
var _debug: Label = null
var _hint_btn: Button = null
var _banner_box: Control = null
var _banner: Label = null
var _banner_sub: Label = null
var _banner_tween: Tween = null
var _hint_panel: Control = null
var _hint_label: Label = null
var _hint_tween: Tween = null
var _pause_layer: CanvasLayer = null
var _elapsed := 0.0               # play time of this attempt in seconds
var _reward_used := false         # the rewarded ad (5 deaths) can be used once per level
var _finished := false            # true once the level is completed
var _time_label: Label = null
var _theme: Dictionary = {}
var _hud_left: VBoxContainer = null
var _life_meter: Control = null
var _hud_layer: CanvasLayer = null    # the whole HUD (the replay screen hides it)
var _director: Node = null              # Phase 15: records runs, draws ghosts and death marks


# ------------------------------------------------------------------ virtual methods
func _world_rect() -> Rect2:
    return Rect2(-448.0, -896.0, 5824.0, 2048.0)   # keep multiples of 64 for the grid


func _spawn_point() -> Vector2:
    return Vector2(0.0, 600.0)


func _kill_y() -> float:
    return 1500.0


## Solid blocks as Rect2(x, y_top, width, height).
func _blocks() -> Array:
    return []


## Add traps, signs, checkpoints. Called after the blocks exist and before the player.
func _populate(_parent: Node2D) -> void:
    pass


## Key used to save the last checkpoint of this level.
func level_key() -> String:
    return scene_file_path.get_file().get_basename()


## Real levels save their checkpoint progress.
func _uses_save() -> bool:
    return false


## Real levels add their deaths to the player's total statistics.
func _counts_stats() -> bool:
    return false


## Shows the developer info (state, speed, FPS) in the HUD.
func _show_debug() -> bool:
    return false


## Hint text for the section that starts at checkpoint `index` (0 = level start).
func _hint_for_checkpoint(_index: int) -> String:
    return "Watch the traps carefully and try a different timing."


## World whose theme (colours, ambient effect, music) is used. 0 = neutral test theme.
func _world_id() -> int:
    return 0


## Lives of the current level (only used when _uses_lives() is true).
func _lives_left() -> int:
    return 0


func _lose_life() -> bool:
    return false


## True for real levels: the player has limited lives.
func _uses_lives() -> bool:
    return false


## Which hint fits the place where the player is stuck.
func _hint_index() -> int:
    return _current_cp


## Shows the play time in the HUD.
func _show_timer() -> bool:
    return false


## Scene opened by "Quit to menu".
func _quit_scene() -> String:
    return SceneManager.GAME


## Phase 15: the level number that records runs and shows ghosts and death marks. 0 = none.
func _replay_level() -> int:
    return 0


# ------------------------------------------------------------------ setup
func _ready() -> void:
    _theme = GameData.get_world_theme(_world_id())
    _build_background()
    if GameData.fx_scenery() and not _plain_look():
        _build_scenery()
        _build_ambient()
        if GameData.fx_lights():
            _build_vignette()
    world = Node2D.new()
    world.name = "World"
    add_child(world)
    if _world_id() == 0:
        _build_grid(world)
    for rect in _blocks():
        add_block(world, rect)
    _populate(world)
    _build_player()
    _build_hud()
    _build_replay()
    _restore_progress()
    _play_world_music()
    SceneManager.back_requested.connect(_on_back)


func _exit_tree() -> void:
    GameData.flush()
    if get_tree() != null:
        get_tree().paused = false


func _theme_color(key: String) -> Color:
    return Color.html(str(_theme.get(key, "#ffffff")))


func _build_background() -> void:
    var layer := CanvasLayer.new()
    layer.layer = -10
    var grad := Gradient.new()
    grad.set_color(0, _theme_color("bg_top"))
    grad.set_color(1, _theme_color("bg_bottom"))
    var tex := GradientTexture2D.new()
    tex.gradient = grad
    tex.fill_from = Vector2(0.0, 0.0)
    tex.fill_to = Vector2(0.0, 1.0)
    tex.width = 8
    tex.height = 256
    var bg := TextureRect.new()
    bg.texture = tex
    bg.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
    bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    bg.stretch_mode = TextureRect.STRETCH_SCALE
    bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    layer.add_child(bg)
    add_child(layer)


## Maze levels draw their own flat background.
func _plain_look() -> bool:
    return false


## Phase 10: scrolling scenery of the world.
func _build_scenery() -> void:
    if _world_id() <= 0:
        return
    var layer := CanvasLayer.new()
    layer.layer = -9
    var scenery := ParallaxArt.new()
    scenery.world = _world_id()
    layer.add_child(scenery)
    add_child(layer)


## Soft dark corners, under the HUD.
func _build_vignette() -> void:
    var grad := Gradient.new()
    grad.set_color(0, Color(0, 0, 0, 0.0))
    grad.set_color(1, Color(0, 0, 0, 0.42))
    grad.add_point(0.55, Color(0, 0, 0, 0.0))
    var tex := GradientTexture2D.new()
    tex.gradient = grad
    tex.fill = GradientTexture2D.FILL_RADIAL
    tex.fill_from = Vector2(0.5, 0.5)
    tex.fill_to = Vector2(1.05, 0.95)
    tex.width = 256
    tex.height = 144
    var rect := TextureRect.new()
    rect.texture = tex
    rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
    rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    rect.stretch_mode = TextureRect.STRETCH_SCALE
    rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
    rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    var layer := CanvasLayer.new()
    layer.layer = 5
    layer.add_child(rect)
    add_child(layer)


## Short colour flash over the whole screen.
func flash_screen(color: Color, duration: float = 0.25) -> void:
    if not GameData.fx_flash():
        return
    var layer := CanvasLayer.new()
    layer.layer = 8
    var rect := ColorRect.new()
    rect.color = color
    rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
    rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    layer.add_child(rect)
    add_child(layer)
    var tw := layer.create_tween()
    tw.tween_property(rect, "color:a", 0.0, duration)
    tw.tween_callback(layer.queue_free)


## Level finished: confetti and a golden flash.
func celebrate(at: Vector2) -> void:
    if not GameData.fx_scenery():
        return
    var p := Art.confetti()
    p.position = at
    p.z_index = 20
    world.add_child(p)
    p.restart()
    flash_screen(Color(1.0, 0.9, 0.5, 0.35), 0.5)


## Slow drifting particles in front of the background (leaves, sand, embers, snow, ash).
func _build_ambient() -> void:
    var kind := str(_theme.get("ambient", ""))
    if kind == "":
        return
    var vs := get_viewport().get_visible_rect().size
    var layer := CanvasLayer.new()
    layer.layer = -5
    add_child(layer)
    var p := CPUParticles2D.new()
    p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
    p.color = _theme_color("ambient_color")
    var ramp := Gradient.new()
    ramp.set_color(0, Color(1, 1, 1, 0.85))
    ramp.set_color(1, Color(1, 1, 1, 0.0))
    p.color_ramp = ramp
    p.gravity = Vector2.ZERO
    match kind:
        "leaves":
            p.position = Vector2(vs.x * 0.5, -20.0)
            p.emission_rect_extents = Vector2(vs.x * 0.55, 2.0)
            p.direction = Vector2(0.35, 1.0)
            p.spread = 25.0
            p.initial_velocity_min = 40.0
            p.initial_velocity_max = 90.0
            p.angular_velocity_min = -90.0
            p.angular_velocity_max = 90.0
            p.scale_amount_min = 4.0
            p.scale_amount_max = 7.0
            p.amount = 36
            p.lifetime = 11.0
        "sand":
            p.position = Vector2(-30.0, vs.y * 0.5)
            p.emission_rect_extents = Vector2(2.0, vs.y * 0.55)
            p.direction = Vector2(1.0, 0.08)
            p.spread = 8.0
            p.initial_velocity_min = 300.0
            p.initial_velocity_max = 480.0
            p.scale_amount_min = 2.0
            p.scale_amount_max = 3.0
            p.amount = 40
            p.lifetime = 4.5
        "embers":
            p.position = Vector2(vs.x * 0.5, vs.y + 20.0)
            p.emission_rect_extents = Vector2(vs.x * 0.55, 2.0)
            p.direction = Vector2(0.15, -1.0)
            p.spread = 15.0
            p.initial_velocity_min = 70.0
            p.initial_velocity_max = 150.0
            p.gravity = Vector2(0.0, -25.0)
            p.scale_amount_min = 2.0
            p.scale_amount_max = 4.0
            p.amount = 36
            p.lifetime = 7.0
        "snow":
            p.position = Vector2(vs.x * 0.5, -20.0)
            p.emission_rect_extents = Vector2(vs.x * 0.55, 2.0)
            p.direction = Vector2(0.2, 1.0)
            p.spread = 35.0
            p.initial_velocity_min = 30.0
            p.initial_velocity_max = 70.0
            p.scale_amount_min = 2.0
            p.scale_amount_max = 4.0
            p.amount = 60
            p.lifetime = 12.0
        _:
            p.position = Vector2(vs.x * 0.5, -20.0)
            p.emission_rect_extents = Vector2(vs.x * 0.55, 2.0)
            p.direction = Vector2(0.3, 1.0)
            p.spread = 30.0
            p.initial_velocity_min = 20.0
            p.initial_velocity_max = 45.0
            p.scale_amount_min = 2.0
            p.scale_amount_max = 4.0
            p.amount = 40
            p.lifetime = 16.0
    p.preprocess = p.lifetime
    layer.add_child(p)


func _play_world_music() -> void:
    var path := str(_theme.get("music", ""))
    if path != "":
        AudioManager.play_music(path)


func _build_grid(parent: Node) -> void:
    var wr := _world_rect()
    var grid := Node2D.new()
    grid.draw.connect(func() -> void:
        var col := Color(1, 1, 1, 0.045)
        var x := wr.position.x
        while x <= wr.end.x:
            grid.draw_line(Vector2(x, wr.position.y), Vector2(x, wr.end.y), col, 1.0)
            x += 64.0
        var y := wr.position.y
        while y <= wr.end.y:
            grid.draw_line(Vector2(wr.position.x, y), Vector2(wr.end.x, y), col, 1.0)
            y += 64.0
    )
    parent.add_child(grid)


# ------------------------------------------------------------------ level building helpers
func add_block(parent: Node, rect: Rect2) -> void:
    var body := StaticBody2D.new()
    body.position = rect.position
    var cs := CollisionShape2D.new()
    var shape := RectangleShape2D.new()
    shape.size = rect.size
    cs.shape = shape
    cs.position = rect.size / 2.0
    body.add_child(cs)

    var look := Node2D.new()
    look.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
    var tiles := _world_id()
    var fill_color := _theme_color("block_fill")
    var top_color := _theme_color("block_top")
    var size := rect.size
    look.draw.connect(func() -> void:
        if not Art.block(look, tiles, Rect2(Vector2.ZERO, size)):
            look.draw_rect(Rect2(Vector2.ZERO, size), fill_color)
            look.draw_rect(Rect2(0.0, 0.0, size.x, 8.0), top_color)
    )
    body.add_child(look)
    parent.add_child(body)


func place_trap(id: String, pos: Vector2, params: Dictionary = {}) -> Node2D:
    var trap := TrapFactory.create(id, pos, params)
    if trap != null:
        world.add_child(trap)
    return trap


func add_sign(parent: Node, pos: Vector2, text: String, size: int = 22) -> void:
    var l := UIKit.label(text, size, Color(1, 1, 1, 0.55))
    l.position = pos
    parent.add_child(l)


## Checkpoints are numbered 1, 2, 3... in the order they are added.
func add_checkpoint(parent: Node, pos: Vector2) -> void:
    var cp := CheckpointScript.new()
    cp.index = _checkpoint_nodes.size() + 1
    cp.position = pos
    cp.touched.connect(_on_checkpoint_touched)
    parent.add_child(cp)
    _checkpoint_nodes.append(cp)


## Static spikes. Origin: bottom-left (pointing up) or top-left (pointing down).
func add_spikes(parent: Node, pos: Vector2, count: int, down: bool = false) -> void:
    var area := Area2D.new()
    area.position = pos
    var cs := CollisionShape2D.new()
    var shape := RectangleShape2D.new()
    shape.size = Vector2(count * 32.0 - 10.0, 20.0)
    cs.shape = shape
    cs.position = Vector2(count * 16.0, 12.0 if down else -12.0)
    area.add_child(cs)
    var vis := Node2D.new()
    area.add_child(vis)
    var dir := 1.0 if down else -1.0
    vis.draw.connect(func() -> void:
        for i in count:
            var x := i * 32.0
            if Art.tex("spike") == null or GameData.color_friendly:
                var tip := PackedVector2Array([Vector2(x, 0.0), Vector2(x + 16.0, 34.0 * dir), Vector2(x + 32.0, 0.0)])
                vis.draw_colored_polygon(tip, GameData.danger_color(Color("ff4d5e")))
                if GameData.color_friendly:
                    vis.draw_polyline(PackedVector2Array([tip[0], tip[1], tip[2], tip[0]]), Color.WHITE, 2.0)
                continue
            vis.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, -dir))
            Art.put(vis, "spike", Rect2(x, -34.0, 32.0, 34.0))
            vis.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
    )
    area.body_entered.connect(func(body: Node2D) -> void:
        if body == player:
            player.hurt("spikes")
    )
    parent.add_child(area)


# ------------------------------------------------------------------ checkpoints + progress
func _on_checkpoint_touched(cp: Area2D) -> void:
    if cp.index > _current_cp:
        _set_checkpoint(cp.index, true)


## index 0 = level start. `announce` plays the effect and saves the progress.
func _set_checkpoint(index: int, announce: bool) -> void:
    _current_cp = index
    for c in _checkpoint_nodes:
        c.set_active(c.index == index, announce and c.index == index)
    if index > 0 and index <= _checkpoint_nodes.size():
        player.spawn_position = (_checkpoint_nodes[index - 1] as Node2D).position
    else:
        player.spawn_position = _spawn_point()
    _section_deaths = 0
    if announce:
        _show_banner("CHECKPOINT!", "")
        if _uses_save():
            GameData.set_checkpoint(level_key(), index)
    _update_hud()


func _restore_progress() -> void:
    if not _uses_save():
        return
    var saved := GameData.get_checkpoint(level_key())
    if saved <= 0 or saved > _checkpoint_nodes.size():
        return
    _set_checkpoint(saved, false)
    player.global_position = player.spawn_position
    player.respawn()
    _show_banner(DeathMessages.welcome_back(), Loc.t("Continuing from checkpoint %d") % saved)


func _restart_level() -> void:
    _resume()
    _set_checkpoint(0, false)
    if _uses_save():
        GameData.set_checkpoint(level_key(), 0)
    _elapsed = 0.0
    _deaths = 0
    _update_hud()
    player.respawn()


# ------------------------------------------------------------------ player + HUD
func _build_player() -> void:
    var wr := _world_rect()
    player = PlayerScript.new()
    player.position = _spawn_point()
    add_child(player)
    player.spawn_position = _spawn_point()
    player.kill_y = _kill_y()
    player.kill_top = wr.position.y - 400.0
    player.set_camera_limits(int(wr.position.x), int(wr.end.x), int(wr.position.y), int(wr.end.y))
    player.died.connect(_on_player_died)
    player.respawned.connect(_on_player_respawned)
    player.jumped.connect(_on_player_jumped)
    player.dashed.connect(_on_player_dashed)


func _build_replay() -> void:
    var number := _replay_level()
    if number <= 0:
        return
    _director = ReplayDirector.new()
    _director.configure(player, world, number, _hud_left, _time_label)
    add_child(_director)


func _build_hud() -> void:
    var hud := CanvasLayer.new()
    hud.layer = 10
    add_child(hud)
    _hud_layer = hud

    var root := Control.new()
    root.theme = UIKit.get_theme()
    root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    hud.add_child(root)

    _touch = TouchControls.new()
    root.add_child(_touch)

    # top bar: deaths + rage on the left, hint + pause on the right
    var margin := MarginContainer.new()
    margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
    margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    margin.add_theme_constant_override("margin_left", 28)
    margin.add_theme_constant_override("margin_right", 28)
    margin.add_theme_constant_override("margin_top", 16)
    margin.add_theme_constant_override("margin_bottom", 16)
    root.add_child(margin)

    var bar := HBoxContainer.new()
    bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
    bar.add_theme_constant_override("separation", 12)
    margin.add_child(bar)

    var left := VBoxContainer.new()
    left.mouse_filter = Control.MOUSE_FILTER_IGNORE
    left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    left.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
    left.add_theme_constant_override("separation", 6)
    bar.add_child(left)
    _hud_left = left

    if _uses_lives():
        _life_meter = LifeMeter.new()
        _life_meter.custom_minimum_size = Vector2(176, 30)
        left.add_child(_life_meter)

    _death_label = UIKit.outlined(UIKit.label("DEATHS  0", 24, Color.WHITE), 6)
    left.add_child(_death_label)
    _rage = RageMeter.new()
    _rage.custom_minimum_size = Vector2(260, 26)
    left.add_child(_rage)
    if _show_timer():
        _time_label = UIKit.outlined(UIKit.label("TIME  00:00.0", 20, Color(1, 1, 1, 0.85)), 5)
        left.add_child(_time_label)
    if _show_debug():
        _debug = UIKit.outlined(UIKit.label("", 18, Color(1, 1, 1, 0.85)), 5)
        left.add_child(_debug)

    _hint_btn = UIKit.button("HINT", "PrimaryButton", Vector2(130, 56), 20)
    _hint_btn.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
    _hint_btn.visible = false
    _hint_btn.pressed.connect(_show_hint)
    bar.add_child(_hint_btn)

    var pause_btn := UIKit.button("PAUSE", "", Vector2(130, 56), 20)
    pause_btn.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
    pause_btn.pressed.connect(_pause)
    bar.add_child(pause_btn)

    # funny death message
    _banner_box = VBoxContainer.new()
    _banner_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _banner_box.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
    _banner_box.offset_top = 96.0
    _banner_box.modulate.a = 0.0
    root.add_child(_banner_box)
    _banner = UIKit.outlined(UIKit.label("", 60, Color("ffc857"), HORIZONTAL_ALIGNMENT_CENTER), 10)
    _banner_box.add_child(_banner)
    _banner_sub = UIKit.outlined(UIKit.label("", 24, Color(1, 1, 1, 0.85), HORIZONTAL_ALIGNMENT_CENTER), 6)
    _banner_box.add_child(_banner_sub)

    # hint text
    var hint_center := CenterContainer.new()
    hint_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
    hint_center.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
    hint_center.offset_top = 250.0
    root.add_child(hint_center)
    var panel := PanelContainer.new()
    panel.custom_minimum_size = Vector2(760, 0)
    panel.visible = false
    hint_center.add_child(panel)
    _hint_panel = panel
    _hint_label = UIKit.label("", 24, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
    _hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    panel.add_child(_hint_label)

    _update_hud()


func _update_hud() -> void:
    if _death_label == null:
        return
    _death_label.text = Loc.t("DEATHS") + "  %d" % _deaths
    _rage.set_value(_rage_value())
    _hint_btn.visible = _section_deaths >= (2 if _uses_lives() else HINT_AFTER_DEATHS)
    if _life_meter != null:
        _life_meter.set_lives(_lives_left(), GameData.MAX_LIVES)


func _rage_value() -> float:
    return clampf(float(_section_deaths) / float(RAGE_MAX_DEATHS), 0.0, 1.0)


func _format_time(seconds: float) -> String:
    return "%02d:%04.1f" % [int(seconds / 60.0), fmod(seconds, 60.0)]


func _process(delta: float) -> void:
    if player == null:
        return
    if not _finished:
        _elapsed += delta
        if _counts_stats():
            GameData.add_play_time(delta)
    if _time_label != null:
        _time_label.text = Loc.t("TIME") + "  " + _format_time(_elapsed)
    if _debug == null:
        return
    var cause := player.last_death_cause if player.last_death_cause != "" else "-"
    var dash_text := "READY" if player.dash_ready() else "wait"
    _debug.text = "STATE  %s    SPEED  %d, %d\nAIR JUMPS  %d    DASH  %s    FPS  %d\nCHECKPOINT  %d    KILLED BY  %s" % [
        player.state_name(), int(player.velocity.x), int(player.velocity.y),
        player.air_jumps_left, dash_text, int(Engine.get_frames_per_second()), _current_cp, cause,
    ]


# ------------------------------------------------------------------ death + messages
## Statistics (Phase 12): jumps and dashes of real levels. Swimming strokes are not jumps.
func _on_player_jumped(kind: String) -> void:
    if _counts_stats() and kind != "swim":
        GameData.note_jump()


func _on_player_dashed() -> void:
    if _counts_stats():
        GameData.note_dash()


func _on_player_died() -> void:
    _deaths += 1
    _section_deaths += 1
    if _counts_stats():
        GameData.add_death()
    var cause := player.last_death_cause
    player.shake(9.0, 0.3)
    flash_screen(GameData.danger_color(Color(0.9, 0.1, 0.15, 0.35)))
    var sub := _cause_text(cause)
    var game_over := false
    if _uses_lives():
        # taken right away, so leaving the level cannot save the life
        game_over = _lose_life()
        if not game_over:
            sub += "   -   " + Loc.t("Lives left: %d") % _lives_left()
    _show_banner(DeathMessages.pick(cause, _is_almost(), _rage_value()), sub)
    _update_hud()
    if game_over:
        _finished = true
        _touch.release_all()
        player.cancel_respawn.call_deferred()    # die() starts the timer after this signal
        _life_meter.set_lives(0, GameData.MAX_LIVES)
        get_tree().create_timer(1.2, false).timeout.connect(_show_game_over)
    elif _uses_lives():
        _ad_gate()


## Ads: every 5th death needs a rewarded ad, and every 5 minutes an ad is shown on a death.
func _ad_gate() -> void:
    var reward := AdManager.enabled and not GameData.premium and not _reward_used and _deaths == AdManager.deaths_for_rewarded
    if not reward and not AdManager.interstitial_due():
        return
    _touch.release_all()
    player.cancel_respawn.call_deferred()
    get_tree().create_timer(0.9, false).timeout.connect(_run_ad_gate.bind(reward))


func _run_ad_gate(reward: bool) -> void:
    if not is_inside_tree() or _finished:
        return
    if reward:
        AdManager.ask_rewarded(Loc.t("5 DEATHS"), Loc.t("Watch a short ad to keep playing this level."), _after_reward_ad)
    else:
        AdManager.show_interstitial(player.respawn)


func _after_reward_ad(ok: bool) -> void:
    if ok:
        _reward_used = true
        player.respawn()
    else:
        GameData.set_ad_lock(GameData.selected_level)
        SceneManager.change_scene(SceneManager.LEVEL_SELECT)


func _show_game_over() -> void:
    var layer := CanvasLayer.new()
    layer.layer = 60
    add_child(layer)
    var host := Control.new()
    host.theme = UIKit.get_theme()
    host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    host.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(host)
    var d: Dictionary = UIKit.make_modal(host, "GAME OVER", 720.0, "MAIN MENU", SceneManager.change_scene.bind(SceneManager.MAIN_MENU))
    var c: VBoxContainer = d["content"]
    c.add_child(UIKit.label(Loc.t("You failed this level %d times. Back to level 1!") % GameData.MAX_LIVES, 28, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER))
    c.add_child(UIKit.label("Your characters, coins and records are safe.", 22, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER))
    var again := UIKit.button("START FROM LEVEL 1", "PrimaryButton", Vector2(0, 72), 28)
    again.pressed.connect(SceneManager.play_level.bind(1))
    c.add_child(again)


func _on_player_respawned() -> void:
    get_tree().call_group("traps", "reset_trap")


## True when the player died shortly before the next checkpoint.
func _is_almost() -> bool:
    for c in _checkpoint_nodes:
        if c.index > _current_cp:
            var dx: float = (c as Node2D).position.x - player.global_position.x
            return dx > 0.0 and dx < ALMOST_DISTANCE
    return false


func _cause_text(cause: String) -> String:
    if cause == "":
        return ""
    var def := TrapFactory.definition(cause)
    if not def.is_empty():
        return "Killed by: " + str(def.get("name", cause))
    var enemy_name := EnemyFactory.display_name(cause)
    if enemy_name != "":
        return "Killed by: " + enemy_name
    var boss_name := BossFactory.display_name(cause)
    if boss_name != "":
        return "Killed by: " + boss_name
    match cause:
        "swing_ball":
            return "Killed by: Swinging Ball"
        "chasing_wall":
            return "Killed by: The Red Wall"
        "fall":
            return "Killed by: Gravity"
        "void":
            return "Killed by: The Void"
        "spikes":
            return "Killed by: Spikes"
    return "Killed by: " + cause


func _show_banner(text: String, sub: String) -> void:
    _banner.text = text
    _banner_sub.text = sub
    if _banner_tween != null and _banner_tween.is_valid():
        _banner_tween.kill()
    _banner_box.modulate.a = 0.0
    _banner_tween = create_tween()
    _banner_tween.tween_property(_banner_box, "modulate:a", 1.0, 0.08)
    _banner_tween.tween_interval(1.3)
    _banner_tween.tween_property(_banner_box, "modulate:a", 0.0, 0.4)


# ------------------------------------------------------------------ hints
func _show_hint() -> void:
    _hint_label.text = "HINT:  " + _hint_for_checkpoint(_hint_index())
    _hint_panel.visible = true
    if _hint_tween != null and _hint_tween.is_valid():
        _hint_tween.kill()
    _hint_tween = create_tween()
    _hint_tween.tween_interval(8.0)
    _hint_tween.tween_callback(func() -> void: _hint_panel.visible = false)


# ------------------------------------------------------------------ pause menu
func _pause() -> void:
    if _paused or _finished or player == null:
        return
    _paused = true
    _reset_armed = false
    _touch.release_all()
    get_tree().paused = true
    AudioManager.set_muffled(true)
    GameData.flush()

    _pause_layer = CanvasLayer.new()
    _pause_layer.layer = 50
    _pause_layer.process_mode = Node.PROCESS_MODE_WHEN_PAUSED
    add_child(_pause_layer)
    var host := Control.new()
    host.theme = UIKit.get_theme()
    host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    host.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _pause_layer.add_child(host)

    var d: Dictionary = UIKit.make_modal(host, "PAUSED", 680.0, "RESUME", _resume)
    var c: VBoxContainer = d["content"]
    c.add_theme_constant_override("separation", 10)

    var hint := UIKit.button("HINT", "", Vector2(0, 58), 22)
    hint.pressed.connect(_on_pause_hint)
    c.add_child(hint)

    if not _uses_lives():
        var retry := UIKit.button("RETRY FROM CHECKPOINT", "", Vector2(0, 58), 22)
        retry.pressed.connect(_on_pause_retry)
        c.add_child(retry)

    var restart := UIKit.button("RESTART LEVEL", "DangerButton", Vector2(0, 58), 22)
    restart.pressed.connect(_on_pause_restart.bind(restart))
    c.add_child(restart)

    var controls := UIKit.button("CUSTOMIZE CONTROLS", "", Vector2(0, 58), 22)
    controls.pressed.connect(_on_controls_pressed)
    c.add_child(controls)

    if _director != null:      # Phase 15: ghosts and skulls can be switched here, without leaving the level
        var row := HBoxContainer.new()
        row.add_theme_constant_override("separation", 10)
        var ghost_btn := UIKit.button(_ghost_text(), "", Vector2(0, 58), 22)
        ghost_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        ghost_btn.pressed.connect(_on_pause_ghost.bind(ghost_btn))
        row.add_child(ghost_btn)
        var marks_btn := UIKit.button(_marks_text(), "", Vector2(0, 58), 22)
        marks_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        marks_btn.pressed.connect(_on_pause_marks.bind(marks_btn))
        row.add_child(marks_btn)
        c.add_child(row)

    c.add_child(UIKit.volume_row("Music", GameData.music_volume, GameData.music_on,
            AudioManager.set_music_volume, _commit_volume, _set_music, 52.0, 22))
    c.add_child(UIKit.volume_row("Sound", GameData.sfx_volume, GameData.sound_on,
            AudioManager.set_sfx_volume, _commit_sfx_volume, _set_sound, 52.0, 22))

    var quit := UIKit.button("QUIT TO MENU", "", Vector2(0, 58), 22)
    quit.pressed.connect(_on_pause_quit)
    c.add_child(quit)


func _resume() -> void:
    if not _paused:
        return
    _paused = false
    if _pause_layer != null:
        _pause_layer.queue_free()
        _pause_layer = null
    get_tree().paused = false
    AudioManager.set_muffled(false)


func _set_music(on: bool) -> void:
    GameData.music_on = on
    GameData.save_data()
    AudioManager.apply_settings()


func _set_sound(on: bool) -> void:
    GameData.sound_on = on
    GameData.save_data()
    AudioManager.apply_settings()


func _commit_volume() -> void:
    GameData.save_data()


func _commit_sfx_volume() -> void:
    GameData.save_data()
    AudioManager.preview_sfx()


func _on_pause_hint() -> void:
    _resume()
    _show_hint()


func _on_pause_retry() -> void:
    _resume()
    player.respawn()


func _on_pause_restart(btn: Button) -> void:
    if not _reset_armed:
        _reset_armed = true
        btn.text = "TAP AGAIN TO CONFIRM"
        get_tree().create_timer(3.0, true).timeout.connect(func() -> void:
            _reset_armed = false
            if is_instance_valid(btn):
                btn.text = "RESTART LEVEL"
        )
    else:
        _reset_armed = false
        _restart_level()


func _ghost_text() -> String:
    return Loc.t("GHOSTS") + ": " + Loc.t(str(GameData.GHOST_NAMES[GameData.ghost_mode]))


func _marks_text() -> String:
    return Loc.t("SKULLS") + ": " + Loc.t("ON" if GameData.death_marks else "OFF")


func _on_pause_ghost(btn: Button) -> void:
    if _director != null:
        _director.cycle_ghost_mode()
        btn.text = _ghost_text()


func _on_pause_marks(btn: Button) -> void:
    if _director != null:
        _director.toggle_marks()
        btn.text = _marks_text()


func _on_controls_pressed() -> void:
    GameData.controls_return_scene = scene_file_path
    get_tree().paused = false
    SceneManager.change_scene(SceneManager.CONTROLS_EDITOR)


func _on_pause_quit() -> void:
    get_tree().paused = false
    SceneManager.change_scene(_quit_scene())


func _on_back() -> void:
    if _finished:
        return
    if _paused:
        _resume()
    else:
        _pause()


## Pause automatically when the app goes to the background.
func _notification(what: int) -> void:
    if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
        if is_inside_tree() and player != null:
            _pause()
