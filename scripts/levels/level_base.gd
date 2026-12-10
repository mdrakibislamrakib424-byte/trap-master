extends Node2D
## Base class for playable rooms and levels (Phase 4).
## Builds the world, the player, the HUD and the touch controls. A subclass only describes
## the level by overriding the virtual methods below and calling place_trap() / add_sign() etc.
## Whenever the player respawns, every trap is reset automatically.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const PlayerScript = preload("res://scripts/player/player.gd")
const TouchControls = preload("res://scripts/ui/touch_controls.gd")
const TrapFactory = preload("res://scripts/traps/trap_factory.gd")

var player: PlayerScript
var world: Node2D

var _debug: Label = null
var _deaths := 0
var _checkpoints: Array = []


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


# ------------------------------------------------------------------ setup
func _ready() -> void:
    _build_background()
    world = Node2D.new()
    world.name = "World"
    add_child(world)
    _build_grid(world)
    for rect in _blocks():
        add_block(world, rect)
    _populate(world)
    _build_player()
    _build_hud()
    SceneManager.back_requested.connect(_on_back)


func _build_background() -> void:
    var layer := CanvasLayer.new()
    layer.layer = -10
    var bg := ColorRect.new()
    bg.color = Color("0d0e1c")
    bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    layer.add_child(bg)
    add_child(layer)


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

    var fill := ColorRect.new()
    fill.color = Color("1b1d3a")
    fill.size = rect.size
    fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
    body.add_child(fill)

    var top := ColorRect.new()
    top.color = Color("4a4f9c")
    top.size = Vector2(rect.size.x, 8.0)
    top.mouse_filter = Control.MOUSE_FILTER_IGNORE
    body.add_child(top)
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


func add_checkpoint(parent: Node, pos: Vector2) -> void:
    var area := Area2D.new()
    area.position = pos
    var cs := CollisionShape2D.new()
    var shape := RectangleShape2D.new()
    shape.size = Vector2(60.0, 120.0)
    cs.shape = shape
    cs.position = Vector2(0.0, -60.0)
    area.add_child(cs)

    var vis := Node2D.new()
    area.add_child(vis)
    var entry := {"pos": pos, "vis": vis, "active": false}
    _checkpoints.append(entry)
    vis.draw.connect(func() -> void:
        var c := Color("5ad1ff") if entry["active"] else Color("6b6f99")
        vis.draw_line(Vector2(0.0, 0.0), Vector2(0.0, -90.0), c, 5.0)
        vis.draw_colored_polygon(PackedVector2Array([Vector2(0.0, -90.0), Vector2(46.0, -74.0), Vector2(0.0, -58.0)]), c)
    )
    area.body_entered.connect(func(body: Node2D) -> void:
        if body == player:
            _activate_checkpoint(entry)
    )
    parent.add_child(area)


func _activate_checkpoint(entry: Dictionary) -> void:
    for e in _checkpoints:
        e["active"] = false
        (e["vis"] as Node2D).queue_redraw()
    entry["active"] = true
    (entry["vis"] as Node2D).queue_redraw()
    player.spawn_position = entry["pos"]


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


func _build_hud() -> void:
    var hud := CanvasLayer.new()
    hud.layer = 10
    add_child(hud)

    var root := Control.new()
    root.theme = UIKit.get_theme()
    root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    hud.add_child(root)
    root.add_child(TouchControls.new())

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

    _debug = UIKit.outlined(UIKit.label("", 19, Color(1, 1, 1, 0.9)), 5)
    _debug.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _debug.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
    bar.add_child(_debug)

    var respawn := UIKit.button("RESPAWN", "", Vector2(170, 56), 20)
    respawn.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
    respawn.pressed.connect(_on_respawn_pressed)
    bar.add_child(respawn)

    var controls := UIKit.button("CONTROLS", "", Vector2(170, 56), 20)
    controls.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
    controls.pressed.connect(_on_controls_pressed)
    bar.add_child(controls)

    var back := UIKit.button("BACK", "", Vector2(130, 56), 20)
    back.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
    back.pressed.connect(_on_back)
    bar.add_child(back)


func _process(_delta: float) -> void:
    if player == null or _debug == null:
        return
    var cause := player.last_death_cause if player.last_death_cause != "" else "-"
    var dash_text := "READY" if player.dash_ready() else "wait"
    _debug.text = "STATE  %s\nSPEED  %d, %d\nAIR JUMPS  %d    DASH  %s\nDEATHS  %d    FPS  %d\nKILLED BY  %s" % [
        player.state_name(), int(player.velocity.x), int(player.velocity.y),
        player.air_jumps_left, dash_text, _deaths, int(Engine.get_frames_per_second()), cause,
    ]


func _on_player_died() -> void:
    _deaths += 1


func _on_player_respawned() -> void:
    get_tree().call_group("traps", "reset_trap")


func _on_respawn_pressed() -> void:
    player.respawn()


func _on_controls_pressed() -> void:
    GameData.controls_return_scene = scene_file_path
    SceneManager.change_scene(SceneManager.CONTROLS_EDITOR)


func _on_back() -> void:
    SceneManager.change_scene(SceneManager.GAME)
