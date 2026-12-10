extends "res://scripts/traps/trap_base.gd"
## Origin: top-left of the zone. Pushes the player horizontally with "force" while the wind
## blows. With "off_time" > 0 the wind comes in gusts, so there is always a calm window.

var _zone := Rect2(0.0, 0.0, 500.0, 300.0)
var _inside := false


func _build() -> void:
    _zone = p_rect("zone", _zone)
    add_zone(_zone, _enter, _exit)


func _enter(_body: Node2D) -> void:
    _inside = true


func _exit(body: Node2D) -> void:
    _inside = false
    body.set_wind(Vector2.ZERO)


func _is_blowing() -> bool:
    var off_t := p_float("off_time", 0.0)
    if off_t <= 0.0:
        return true
    var on_t := p_float("on_time", 2.0)
    return fmod(_time, on_t + off_t) < on_t


func _tick(_delta: float) -> void:
    if _inside:
        var pl := player_node()
        if pl != null:
            pl.set_wind(Vector2(p_float("force", -1000.0) if _is_blowing() else 0.0, 0.0))
    queue_redraw()


func _on_reset() -> void:
    _inside = false


func _draw() -> void:
    var blowing := _is_blowing()
    draw_rect(_zone, Color(0.7, 0.9, 1.0, 0.06 if blowing else 0.02))
    var dir := signf(p_float("force", -1000.0))
    var a := 0.45 if blowing else 0.07
    for i in 9:
        var y := _zone.position.y + 30.0 + i * (_zone.size.y - 60.0) / 8.0
        var x := fmod(_time * 520.0 * dir + i * 97.0, _zone.size.x)
        if x < 0.0:
            x += _zone.size.x
        var x0 := _zone.position.x + x
        draw_line(Vector2(x0, y), Vector2(minf(x0 + 70.0, _zone.end.x), y), Color(0.85, 0.95, 1.0, a), 3.0)
