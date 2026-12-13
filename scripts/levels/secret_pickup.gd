extends Area2D
## Hidden star (Phase 7). Origin: bottom-centre. Collecting it marks the secret of the level
## as found. It is drawn dimmer when the secret was already found in an earlier run.

const Art = preload("res://scripts/art/art.gd")

signal collected

var _t := 0.0
var _taken := false
var _dim := false
var _light: Sprite2D = null


func _ready() -> void:
    monitorable = false
    var cs := CollisionShape2D.new()
    var shape := CircleShape2D.new()
    shape.radius = 28.0
    cs.shape = shape
    cs.position = Vector2(0.0, -34.0)
    add_child(cs)
    body_entered.connect(_on_body_entered)
    if GameData.high_quality and Art.tex("glow") != null:
        _light = Art.glow(Color(1.0, 0.85, 0.3, 0.55), 66.0)
        _light.position = Vector2(0.0, -34.0)
        add_child(_light)


func set_dim(on: bool) -> void:
    _dim = on


func _on_body_entered(body: Node2D) -> void:
    if _taken or not body.is_in_group("player"):
        return
    _taken = true
    collected.emit()
    queue_redraw()


func _process(delta: float) -> void:
    _t += delta
    queue_redraw()


func _draw() -> void:
    if _light != null:
        _light.visible = not _taken and not _dim
    if _taken:
        return
    var a := 0.45 if _dim else 1.0
    var c := Vector2(0.0, -34.0)
    for i in 3:
        draw_circle(c, 40.0 - i * 10.0, Color(1.0, 0.85, 0.3, (0.05 + 0.03 * i) * a))
    if Art.tex("star") != null:
        draw_set_transform(c, sin(_t * 2.0) * 0.12, Vector2.ONE)
        Art.put(self, "star", Rect2(-20.0, -20.0, 40.0, 40.0), Color(1.0, 1.0, 1.0, a))
        draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
        return
    var pts := PackedVector2Array()
    for i in 10:
        var ang := -PI / 2.0 + i * PI / 5.0 + sin(_t * 2.0) * 0.12
        var r := 17.0 if i % 2 == 0 else 7.5
        pts.append(c + Vector2(cos(ang), sin(ang)) * r)
    draw_colored_polygon(pts, Color(1.0, 0.85, 0.25, a))
    pts.append(pts[0])
    draw_polyline(pts, Color(1.0, 0.97, 0.7, a), 2.0)
