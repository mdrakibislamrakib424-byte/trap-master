extends Control
## Hearts in the HUD: one per life.

var _lives := 0
var _max := 0


func set_lives(lives: int, max_lives: int) -> void:
    _lives = lives
    _max = max_lives
    queue_redraw()


func _draw() -> void:
    for i in _max:
        var c := Vector2(14.0 + i * 34.0, 12.0)
        var col := Color("ff3b4f") if i < _lives else Color(0.3, 0.3, 0.38, 0.8)
        draw_circle(c + Vector2(-6.0, 0.0), 7.5, col)
        draw_circle(c + Vector2(6.0, 0.0), 7.5, col)
        draw_colored_polygon(PackedVector2Array([c + Vector2(-13.0, 2.5), c + Vector2(13.0, 2.5), c + Vector2(0.0, 17.0)]), col)
