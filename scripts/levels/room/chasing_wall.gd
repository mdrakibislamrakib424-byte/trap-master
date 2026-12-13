extends "res://scripts/traps/trap_base.gd"
## A deadly wall that creeps in from the left. Origin: top-left of the room.
## Same formula as tools/solve_rooms.py.

var _front := 48.0


func _build() -> void:
    z_index = 5


func _tick(_delta: float) -> void:
    _front = 48.0 + maxf(0.0, _time - p_float("start", 3.0)) * p_float("speed", 80.0)
    var pl := player_node()
    if pl != null and (pl as Node2D).global_position.x - 18.0 < _front:
        pl.hurt("chasing_wall")
    queue_redraw()


func _on_reset() -> void:
    _front = 48.0


func _draw() -> void:
    var pts := PackedVector2Array([Vector2(-1200.0, -48.0)])
    var y := -48.0
    var i := 0
    while y <= 768.0:
        pts.append(Vector2(_front + (10.0 if i % 2 == 0 else -10.0) + sin(_time * 7.0 + y) * 3.0, y))
        y += 24.0
        i += 1
    pts.append(Vector2(-1200.0, y))
    draw_colored_polygon(pts, Color(0.86, 0.08, 0.2, 0.88))
