extends Control
## Small bar that fills with the number of deaths since the last checkpoint.

var _value := 0.0


func set_value(v: float) -> void:
    _value = clampf(v, 0.0, 1.0)
    queue_redraw()


func _word() -> String:
    if _value < 0.3:
        return "CALM"
    if _value < 0.6:
        return "ANNOYED"
    if _value < 0.9:
        return "ANGRY"
    return "RAGE!"


func _draw() -> void:
    var r := Rect2(Vector2.ZERO, size)
    draw_rect(r, Color(0, 0, 0, 0.55))
    if _value > 0.0:
        var col := Color(0.3, 0.85, 0.45).lerp(Color(1.0, 0.3, 0.3), _value)
        draw_rect(Rect2(3.0, 3.0, (size.x - 6.0) * _value, size.y - 6.0), col)
    draw_rect(r, Color(1, 1, 1, 0.4), false, 2.0)
    draw_string(ThemeDB.fallback_font, Vector2(0.0, size.y * 0.5 + 6.0), "RAGE  " + _word(), HORIZONTAL_ALIGNMENT_CENTER, size.x, 16, Color.WHITE)
