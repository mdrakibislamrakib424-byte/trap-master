extends Area2D
## Level checkpoint flag (Phase 5). The level (LevelBase) decides what touching it means;
## this node only detects the player, shows its state and plays the activation effect.
## Origin: base of the pole.

const Art = preload("res://scripts/art/art.gd")

signal touched(checkpoint)

var index := 0          # 1-based order in the level
var active := false

var _vis: Node2D = null
var _burst: CPUParticles2D = null
var _wave := 0.0
var _light: Sprite2D = null


func _ready() -> void:
    monitorable = false
    var cs := CollisionShape2D.new()
    var shape := RectangleShape2D.new()
    shape.size = Vector2(60.0, 120.0)
    cs.shape = shape
    cs.position = Vector2(0.0, -60.0)
    add_child(cs)

    _vis = Node2D.new()
    _vis.draw.connect(_draw_flag)
    add_child(_vis)

    _burst = CPUParticles2D.new()
    _burst.position = Vector2(0.0, -60.0)
    _burst.amount = 16
    _burst.lifetime = 0.7
    _burst.one_shot = true
    _burst.emitting = false
    _burst.explosiveness = 1.0
    _burst.local_coords = false
    _burst.direction = Vector2.UP
    _burst.spread = 130.0
    _burst.initial_velocity_min = 120.0
    _burst.initial_velocity_max = 280.0
    _burst.gravity = Vector2(0.0, 520.0)
    _burst.scale_amount_min = 3.0
    _burst.scale_amount_max = 6.0
    _burst.color = Color("5ad1ff")
    var ramp := Gradient.new()
    ramp.set_color(0, Color(1, 1, 1, 1))
    ramp.set_color(1, Color(1, 1, 1, 0))
    _burst.color_ramp = ramp
    add_child(_burst)

    if GameData.high_quality and Art.tex("glow") != null:
        _light = Art.glow(Color(0.35, 0.82, 1.0, 0.45), 70.0)
        _light.position = Vector2(20.0, -74.0)
        _light.visible = false
        add_child(_light)

    body_entered.connect(_on_body_entered)
    set_process(false)


func _on_body_entered(body: Node2D) -> void:
    if body.is_in_group("player"):
        touched.emit(self)


func set_active(on: bool, animate: bool) -> void:
    active = on
    if _light != null:
        _light.visible = on
    set_process(on)
    if on and animate:
        _burst.restart()
        AudioManager.play_sfx("checkpoint")
    _vis.queue_redraw()


func _process(delta: float) -> void:
    _wave += delta * 5.0
    _vis.queue_redraw()


func _draw_flag() -> void:
    var col := Color("5ad1ff") if active else Color("6b6f99")
    if active:
        _vis.draw_circle(Vector2(18.0, -66.0), 34.0, Color(0.35, 0.82, 1.0, 0.12))
    _vis.draw_line(Vector2(0.0, 0.0), Vector2(0.0, -90.0), col, 5.0)
    var flutter := sin(_wave) * 4.0 if active else 0.0
    var frame := int(_wave) % 2 if active else 0
    if Art.put_frame(_vis, "flag", frame, 2, Rect2(1.0, -92.0, 48.0, 36.0), col):
        _vis.draw_circle(Vector2(0.0, -92.0), 4.0, col)
        _vis.draw_circle(Vector2(0.0, 0.0), 7.0, Color(col, 0.6))
        return
    _vis.draw_colored_polygon(PackedVector2Array([
        Vector2(0.0, -90.0),
        Vector2(46.0, -76.0 + flutter),
        Vector2(0.0, -58.0),
    ]), col)
    _vis.draw_circle(Vector2(0.0, 0.0), 7.0, Color(col, 0.6))
