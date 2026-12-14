extends "res://scripts/traps/trap_base.gd"
## Origin: top-left of the water ("zone" = [x, y, w, h]). Slows the player and lets them swim by
## pressing jump repeatedly. With "drown_time" > 0 the player runs out of air; the bar shows it.

var _zone := Rect2(0.0, 0.0, 380.0, 200.0)
var _inside := false
var _inside_time := 0.0


func _build() -> void:
    _zone = p_rect("zone", _zone)
    add_zone(_zone, _enter, _exit)


func _enter(body: Node2D) -> void:
    _inside = true
    body.set_in_water(true)
    play_near(p_str("sfx_trigger", ""))


func _exit(body: Node2D) -> void:
    _inside = false
    _inside_time = 0.0
    body.set_in_water(false)


func _tick(delta: float) -> void:
    var drown := p_float("drown_time", 0.0)
    if _inside:
        _inside_time += delta
        if drown > 0.0 and _inside_time >= drown:
            var pl := player_node()
            if pl != null:
                pl.hurt(trap_id)
    queue_redraw()


func _on_reset() -> void:
    _inside = false
    _inside_time = 0.0


func _draw() -> void:
    draw_rect(_zone, Color(0.2, 0.5, 0.95, 0.30))
    var pts := PackedVector2Array()
    for i in 25:
        var x := _zone.position.x + i * _zone.size.x / 24.0
        pts.append(Vector2(x, _zone.position.y + sin(_time * 2.5 + i * 0.7) * 3.0))
    draw_polyline(pts, Color(0.7, 0.9, 1.0, 0.9), 3.0)
    for i in 7:
        var bx := _zone.position.x + fmod(i * 61.0 + 30.0, _zone.size.x)
        var by := _zone.end.y - fmod(_time * 40.0 + i * 37.0, _zone.size.y)
        draw_arc(Vector2(bx, by), 4.0, 0.0, TAU, 10, Color(0.85, 0.95, 1.0, 0.6), 1.5)
    var drown := p_float("drown_time", 0.0)
    if drown > 0.0:
        var frac := clampf(1.0 - _inside_time / drown, 0.0, 1.0)
        var bar := Rect2(_zone.position.x, _zone.position.y - 22.0, _zone.size.x, 10.0)
        draw_rect(bar, Color(0, 0, 0, 0.5))
        draw_rect(Rect2(bar.position, Vector2(bar.size.x * frac, bar.size.y)), Color(0.5, 0.9, 1.0) if frac > 0.3 else GameData.danger_color(COL_DANGER))
