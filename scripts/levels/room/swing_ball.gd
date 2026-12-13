extends "res://scripts/traps/trap_base.gd"
## Spiked ball on a chain. Origin: the anchor. Same formula as tools/solve_rooms.py.

var _length := 96.0
var _amp := 55.0
var _period := 2.4
var _phase := 0.0
var _ball: Area2D = null


func _build() -> void:
    _length = p_float("length", 96.0)
    _amp = deg_to_rad(p_float("amp", 55.0))
    _period = p_float("period", 2.4)
    _phase = p_float("phase", 0.0)
    _ball = add_hazard_circle(_at(0.0), 20.0)


func _at(t: float) -> Vector2:
    var a := _amp * sin(TAU * (t / _period + _phase))
    return Vector2(sin(a), cos(a)) * _length


func _tick(_delta: float) -> void:
    _ball.position = _at(_time)
    queue_redraw()


func _on_reset() -> void:
    _ball.position = _at(0.0)


func _draw() -> void:
    var p := _ball.position
    var iron := Color.html(p_str("spike", "#20141c"))
    draw_line(Vector2.ZERO, p, iron, 4.0)
    draw_circle(Vector2.ZERO, 7.0, iron)
    var spin := p.angle()
    for i in 10:
        var a := spin + float(i) * TAU / 10.0
        draw_colored_polygon(PackedVector2Array([p + Vector2.from_angle(a - 0.22) * 17.0, p + Vector2.from_angle(a) * 28.0, p + Vector2.from_angle(a + 0.22) * 17.0]), iron)
    draw_circle(p, 19.0, iron)
    draw_circle(p + Vector2(-6.0, -6.0), 5.0, Color(1.0, 1.0, 1.0, 0.45))
