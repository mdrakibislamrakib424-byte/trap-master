extends "res://scripts/traps/trap_base.gd"
## Origin: centre of the saw at the start of its track.
## mode "patrol": moves back and forth forever. mode "trigger": hidden until triggered,
## then flies along the track once and retracts.

var _radius := 26.0
var _angle := 0.0
var _to := Vector2(260.0, 0.0)
var _mode := "patrol"
var _hazard: Area2D = null


func _build() -> void:
    _radius = p_float("radius", 26.0)
    _to = p_vec("to", Vector2(260.0, 0.0))
    _mode = p_str("mode", "patrol")
    _hazard = add_hazard_circle(Vector2.ZERO, _radius * 0.85, _mode == "patrol")
    if _mode == "patrol":
        _start_patrol()
    else:
        visible = false
        add_trigger(Rect2(-260.0, -120.0, 260.0, 160.0))


func _travel_time() -> float:
    return maxf(0.1, _to.length() / p_float("speed", 220.0))


func _start_patrol() -> void:
    var dur := _travel_time()
    var tw := new_tween()
    tw.set_loops()
    tw.tween_property(self, "position", _origin + _to, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    tw.tween_property(self, "position", _origin, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _activate() -> void:
    visible = true
    set_hazard_enabled(_hazard, true)
    var dur := _travel_time()
    var tw := new_tween()
    tw.tween_property(self, "position", _origin + _to, dur)
    tw.tween_interval(0.2)
    tw.tween_property(self, "position", _origin, dur)
    tw.tween_callback(func() -> void:
        visible = false
        set_hazard_enabled(_hazard, false)
    )


func _on_reset() -> void:
    if _mode == "patrol":
        _start_patrol()
    else:
        visible = false
        set_hazard_enabled(_hazard, false)


func _tick(delta: float) -> void:
    _angle += 9.0 * delta
    queue_redraw()


func _draw() -> void:
    if _mode == "patrol":
        var o := origin_local()
        draw_line(o, o + _to, Color(1, 1, 1, 0.12), 3.0)
    if Art.tex("saw") != null:
        draw_set_transform(Vector2.ZERO, _angle, Vector2.ONE)
        Art.put_frame(self, "saw", 0, 4, Rect2(-_radius, -_radius, _radius * 2.0, _radius * 2.0))
        draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
        draw_arc(Vector2.ZERO, _radius, 0.0, TAU, 32, Color(GameData.danger_color(COL_DANGER), 0.55), 2.0)
        return
    var pts := PackedVector2Array()
    for i in 32:
        var a := _angle + i * TAU / 32.0
        var r := _radius if i % 2 == 0 else _radius * 0.74
        pts.append(Vector2(cos(a), sin(a)) * r)
    draw_colored_polygon(pts, COL_METAL)
    pts.append(pts[0])
    draw_polyline(pts, GameData.danger_color(COL_DANGER), 2.0)
    draw_circle(Vector2.ZERO, _radius * 0.3, Color("2a2d52"))
