extends Control
## Hearts in the HUD: one per life, or one heart and a number when there are many.

const MAX_HEARTS := 10

var _lives := 0
var _max := 0


func set_lives(lives: int, max_lives: int) -> void:
    _lives = lives
    _max = max_lives
    queue_redraw()


func _draw() -> void:
    if _max > MAX_HEARTS:
        _heart(Vector2(14.0, 12.0), Color("ff3b4f"))
        var font := ThemeDB.fallback_font
        var at := Vector2(34.0, 22.0)
        var text := "x %d" % _lives
        draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, 7, Color(0, 0, 0, 0.85))
        draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color.WHITE)
        return
    for i in _max:
        var col := Color("ff3b4f") if i < _lives else Color(0.3, 0.3, 0.38, 0.8)
        _heart(Vector2(14.0 + i * 34.0, 12.0), col)


func _heart(c: Vector2, col: Color) -> void:
    draw_circle(c + Vector2(-6.0, 0.0), 7.5, col)
    draw_circle(c + Vector2(6.0, 0.0), 7.5, col)
    draw_colored_polygon(PackedVector2Array([c + Vector2(-13.0, 2.5), c + Vector2(13.0, 2.5), c + Vector2(0.0, 17.0)]), col)
