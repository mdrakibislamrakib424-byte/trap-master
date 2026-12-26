extends Node2D
## Movement test room (Phase 2). Not a real level: it exists to tune and verify
## running, jumping, double jump, dash, wall jump, spikes, checkpoints and respawn.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const PlayerScript = preload("res://scripts/player/player.gd")
const TouchControls = preload("res://scripts/ui/touch_controls.gd")

const SPAWN := Vector2(0.0, 600.0)
const KILL_Y := 1500.0
const WORLD_RECT := Rect2(-448.0, -896.0, 5824.0, 2048.0)   # multiples of 64 for the grid

# Solid blocks: Rect2(x, y_top, width, height)
const BLOCKS := [
    Rect2(-400, 600, 1400, 500),    # start ground
    Rect2(1160, 600, 440, 500),     # ground after the first gap
    Rect2(1600, 504, 200, 596),     # step 1
    Rect2(1800, 408, 200, 692),     # step 2
    Rect2(2000, 312, 600, 788),     # plateau
    Rect2(2930, 312, 470, 788),     # platform after the double-jump gap
    Rect2(3400, 900, 200, 200),     # bottom of the wall-jump pit
    Rect2(3600, 312, 800, 788),     # plateau after the pit
    Rect2(4640, 312, 700, 788),     # end platform after the dash gap
]

var _player: PlayerScript
var _debug: Label
var _deaths := 0
var _checkpoints: Array = []


func _ready() -> void:
    _build_background()
    var world := Node2D.new()
    world.name = "World"
    add_child(world)
    _build_grid(world)
    for rect in BLOCKS:
        _add_block(world, rect)
    _build_hazards_and_signs(world)
    _build_player()
    _build_hud()
    SceneManager.back_requested.connect(_on_back)


# ------------------------------------------------------------ world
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
    var grid := Node2D.new()
    grid.draw.connect(func() -> void:
        var col := Color(1, 1, 1, 0.045)
        var x := WORLD_RECT.position.x
        while x <= WORLD_RECT.end.x:
            grid.draw_line(Vector2(x, WORLD_RECT.position.y), Vector2(x, WORLD_RECT.end.y), col, 1.0)
            x += 64.0
        var y := WORLD_RECT.position.y
        while y <= WORLD_RECT.end.y:
            grid.draw_line(Vector2(WORLD_RECT.position.x, y), Vector2(WORLD_RECT.end.x, y), col, 1.0)
            y += 64.0
    )
    parent.add_child(grid)


func _add_block(parent: Node, rect: Rect2) -> void:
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


func _build_hazards_and_signs(world: Node) -> void:
    _add_sign(world, Vector2(-300, 520), "RUN  <  >")
    _add_sign(world, Vector2(300, 520), "JUMP  (hold = higher, tap = low)")
    _add_sign(world, Vector2(880, 470), "GAP: single jump")
    _add_checkpoint(world, Vector2(1200, 600))
    _add_spikes(world, Vector2(1330, 600), 3)
    _add_sign(world, Vector2(1290, 470), "SPIKES")
    _add_sign(world, Vector2(1610, 400), "STEPS")
    _add_sign(world, Vector2(2300, 230), "GAP: DOUBLE JUMP or DASH")
    _add_sign(world, Vector2(3080, 230), "PIT: WALL JUMP out")
    _add_checkpoint(world, Vector2(3680, 312))
    _add_spikes(world, Vector2(3820, 312), 5)
    _add_sign(world, Vector2(3800, 190), "SPIKES")
    _add_sign(world, Vector2(4180, 230), "GAP: DASH")
    _add_sign(world, Vector2(4760, 230), "END of movement test")


func _add_sign(parent: Node, pos: Vector2, text: String) -> void:
    var l := UIKit.label(text, 22, Color(1, 1, 1, 0.55))
    l.position = pos
    parent.add_child(l)


func _add_spikes(parent: Node, pos: Vector2, count: int) -> void:
    var area := Area2D.new()
    area.position = pos
    var cs := CollisionShape2D.new()
    var shape := RectangleShape2D.new()
    shape.size = Vector2(count * 32.0 - 10.0, 20.0)
    cs.shape = shape
    cs.position = Vector2(count * 16.0, -12.0)
    area.add_child(cs)

    var vis := Node2D.new()
    area.add_child(vis)
    vis.draw.connect(func() -> void:
        for i in count:
            var x := i * 32.0
            vis.draw_colored_polygon(PackedVector2Array([Vector2(x, 0.0), Vector2(x + 16.0, -34.0), Vector2(x + 32.0, 0.0)]), GameData.danger_color(Color("ff4d5e")))
    )
    area.body_entered.connect(_on_hazard_body_entered)
    parent.add_child(area)


func _add_checkpoint(parent: Node, pos: Vector2) -> void:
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
        if body == _player:
            _activate_checkpoint(entry)
    )
    parent.add_child(area)


func _activate_checkpoint(entry: Dictionary) -> void:
    for e in _checkpoints:
        e["active"] = false
        (e["vis"] as Node2D).queue_redraw()
    entry["active"] = true
    (entry["vis"] as Node2D).queue_redraw()
    _player.spawn_position = entry["pos"]


func _on_hazard_body_entered(body: Node2D) -> void:
    if body == _player:
        _player.die()


# ------------------------------------------------------------ player + HUD
func _build_player() -> void:
    _player = PlayerScript.new()
    _player.wall_chain = true                    # practice room: chained wall jumps are allowed
    _player.position = SPAWN
    add_child(_player)
    _player.spawn_position = SPAWN
    _player.kill_y = KILL_Y
    _player.set_camera_limits(int(WORLD_RECT.position.x), int(WORLD_RECT.end.x), int(WORLD_RECT.position.y), int(WORLD_RECT.end.y))
    _player.died.connect(_on_player_died)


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
    if _player == null or _debug == null:
        return
    var dash_text := "READY" if _player.dash_ready() else "wait"
    _debug.text = "STATE  %s\nSPEED  %d, %d\nAIR JUMPS  %d    DASH  %s\nDEATHS  %d    FPS  %d" % [
        _player.state_name(), int(_player.velocity.x), int(_player.velocity.y),
        _player.air_jumps_left, dash_text, _deaths, int(Engine.get_frames_per_second()),
    ]


func _on_player_died() -> void:
    _deaths += 1


func _on_respawn_pressed() -> void:
    _player.respawn()


func _on_controls_pressed() -> void:
    GameData.controls_return_scene = SceneManager.TEST_ROOM
    SceneManager.change_scene(SceneManager.CONTROLS_EDITOR)


func _on_back() -> void:
    SceneManager.change_scene(SceneManager.GAME)
