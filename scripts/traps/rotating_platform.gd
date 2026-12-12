extends "res://scripts/traps/trap_base.gd"
## Origin: pivot (centre of the bar). A steadily rotating platform. Land on it when it is flat.

var _body: AnimatableBody2D = null
var _angle := 0.0
var _length := 220.0
var _thickness := 20.0


func _build() -> void:
    _length = p_float("length", 220.0)
    _thickness = p_float("thickness", 20.0)
    _angle = p_float("start_angle", 0.0)
    _body = AnimatableBody2D.new()
    _body.sync_to_physics = true
    var cs := CollisionShape2D.new()
    var shape := RectangleShape2D.new()
    shape.size = Vector2(_length, _thickness)
    cs.shape = shape
    _body.add_child(cs)
    _body.rotation = _angle
    add_child(_body)


func _tick(delta: float) -> void:
    _angle += p_float("speed", 0.9) * delta
    _body.rotation = _angle
    queue_redraw()


func _on_reset() -> void:
    _angle = p_float("start_angle", 0.0)
    if _body != null:
        _body.rotation = _angle


func _draw() -> void:
    draw_set_transform(Vector2.ZERO, _angle, Vector2.ONE)
    draw_rect(Rect2(-_length / 2.0, -_thickness / 2.0, _length, _thickness), theme_fill())
    draw_rect(Rect2(-_length / 2.0, -_thickness / 2.0, _length, 6.0), theme_top())
    draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
    draw_circle(Vector2.ZERO, 9.0, COL_METAL)
