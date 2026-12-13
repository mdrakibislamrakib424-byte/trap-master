extends "res://scripts/traps/trap_base.gd"
## Origin: centre of the rock (hanging at the top). Falls when the player walks below it,
## then stays as harmless rubble.

const SHAPE := [1.0, 0.9, 1.05, 0.95, 1.0, 0.88, 1.04, 0.97]

var _r := 30.0
var _hazard: Area2D = null
var _landed := false
var _shake := 0.0


func _build() -> void:
    _r = p_float("radius", 30.0)
    _hazard = add_hazard_circle(Vector2.ZERO, _r * 0.9, false)
    var half := _r + 40.0
    add_trigger(Rect2(-half, _r, half * 2.0, p_float("fall", 420.0)))


func _telegraph() -> void:
    var tw := new_tween()
    tw.tween_method(_set_shake, 0.0, 3.0, 0.05)
    tw.tween_method(_set_shake, 3.0, -3.0, 0.1)
    tw.tween_method(_set_shake, -3.0, 0.0, 0.05)


func _set_shake(v: float) -> void:
    _shake = v
    queue_redraw()


func _activate() -> void:
    _shake = 0.0
    set_hazard_enabled(_hazard, true)
    var tw := new_tween()
    tw.tween_property(self, "position:y", _origin.y + p_float("fall", 420.0), p_float("fall_time", 0.45)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
    tw.tween_callback(_land)


func _land() -> void:
    set_hazard_enabled(_hazard, false)
    _landed = true
    play_near("thud")
    queue_redraw()


func _on_reset() -> void:
    _landed = false
    _shake = 0.0
    set_hazard_enabled(_hazard, false)


func _draw() -> void:
    var shade := Color(0.62, 0.62, 0.7) if _landed else Color.WHITE
    if Art.put(self, "rock", Rect2(-_r + _shake, -_r, _r * 2.0, _r * 2.0), shade):
        return
    var pts := PackedVector2Array()
    for i in SHAPE.size():
        var a := i * TAU / SHAPE.size()
        pts.append(Vector2(cos(a), sin(a)) * _r * float(SHAPE[i]) + Vector2(_shake, 0.0))
    var body := Color("5a5d7a") if not _landed else Color("3c3e57")
    draw_colored_polygon(pts, body)
    pts.append(pts[0])
    draw_polyline(pts, Color(0, 0, 0, 0.5), 3.0)
    draw_line(Vector2(-_r * 0.3, -_r * 0.5), Vector2(0.0, -_r * 0.1), Color(0, 0, 0, 0.6), 2.0)   # tell: cracks
    draw_line(Vector2(0.0, -_r * 0.1), Vector2(_r * 0.25, _r * 0.35), Color(0, 0, 0, 0.6), 2.0)
