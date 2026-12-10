extends "res://scripts/traps/laser_trap.gd"
## Same timing as the laser, drawn as a crackling electric arc.


func _draw_beam() -> void:
    draw_rect(_rect, Color(0.4, 0.85, 1.0, 0.05))   # tell: faint guide line
    if not (_on or _warn):
        return
    var horizontal := _rect.size.x > _rect.size.y
    var a := Vector2(_rect.position.x, 0.0) if horizontal else Vector2(0.0, _rect.position.y)
    var b := Vector2(_rect.end.x, 0.0) if horizontal else Vector2(0.0, _rect.end.y)
    var amp := 9.0 if _on else 3.0
    var alpha := 1.0 if _on else 0.5 + 0.5 * sin(_time * 40.0)
    var steps := int(a.distance_to(b) / 18.0)
    var pts := PackedVector2Array([a])
    for i in range(1, steps):
        var p := a.lerp(b, float(i) / steps)
        var off := randf_range(-amp, amp)
        pts.append(p + (Vector2(0.0, off) if horizontal else Vector2(off, 0.0)))
    pts.append(b)
    draw_polyline(pts, Color(0.3, 0.7, 1.0, 0.35 * alpha), 9.0)
    draw_polyline(pts, Color(0.85, 0.97, 1.0, alpha), 3.0)


func _draw_emitter() -> void:
    var tip := Vector2(_rect.end.x, 0.0)
    if _rect.size.x <= _rect.size.y:
        tip = Vector2(0.0, _rect.end.y)
    if _rect.position.x < 0.0 and _rect.size.x > _rect.size.y:
        tip = Vector2(_rect.position.x, 0.0)
    if _rect.position.y < 0.0 and _rect.size.y > _rect.size.x:
        tip = Vector2(0.0, _rect.position.y)
    for point in [Vector2.ZERO, tip]:
        draw_circle(point, 12.0, Color("2a2d52"))
        draw_arc(point, 12.0, 0.0, TAU, 24, Color(0.4, 0.85, 1.0), 3.0)
