extends "res://scripts/traps/trap_base.gd"
## Origin: top-left of the zone ("zone" = [x, y, w, h] relative to origin).
## Gravity is flipped while the player is inside.

var _zone := Rect2(0.0, 0.0, 440.0, 240.0)


func _build() -> void:
    _zone = p_rect("zone", _zone)
    add_zone(_zone, _enter, _exit)


func _enter(body: Node2D) -> void:
    body.set_gravity_scale(-1.0)
    play_near(p_str("sfx_trigger", ""))


func _exit(body: Node2D) -> void:
    body.set_gravity_scale(1.0)


func _tick(_delta: float) -> void:
    queue_redraw()


func _draw() -> void:
    draw_rect(_zone, Color(0.6, 0.3, 1.0, 0.10))
    draw_rect(_zone, Color(0.7, 0.4, 1.0, 0.45), false, 2.0)
    var shift := fmod(_time * 60.0, 60.0)
    var cols := int(_zone.size.x / 70.0)
    for c in cols:
        var x := _zone.position.x + 35.0 + c * 70.0
        var y := _zone.end.y - shift
        while y > _zone.position.y:
            draw_polyline(PackedVector2Array([Vector2(x - 8.0, y + 6.0), Vector2(x, y - 4.0), Vector2(x + 8.0, y + 6.0)]), Color(0.8, 0.6, 1.0, 0.45), 2.0)
            y -= 60.0
