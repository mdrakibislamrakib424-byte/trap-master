extends "res://scripts/traps/trap_base.gd"
## Origin: bottom-left of the monster, on the floor. Hidden inside the floor until the player
## comes close, then it rises and walks along "walk". Jumping over it is always possible.

var _w := 44.0
var _h := 40.0
var _y_off := 0.0
var _shake := 0.0
var _dir := -1.0
var _hazard: Area2D = null


func _build() -> void:
    z_index = -1   # hidden behind the floor art while underground
    _w = p_float("w", 44.0)
    _h = p_float("h", 40.0)
    _y_off = _h + 4.0
    _dir = -1.0 if p_vec("walk", Vector2(-240.0, 0.0)).x < 0.0 else 1.0
    _hazard = add_hazard_rect(Rect2(4.0, -_h + 6.0, _w - 8.0, _h - 6.0), false)
    var m := p_float("trigger_margin", 170.0)
    add_trigger(Rect2(-m, -160.0, m * 2.0 + _w, 200.0))


func _telegraph() -> void:
    var tw := new_tween()
    for i in 4:
        tw.tween_method(_set_shake, 0.0, 3.0, 0.03)
        tw.tween_method(_set_shake, 3.0, -3.0, 0.06)
    tw.tween_method(_set_shake, -3.0, 0.0, 0.03)


func _set_shake(v: float) -> void:
    _shake = v
    queue_redraw()


func _activate() -> void:
    _shake = 0.0
    var walk := p_vec("walk", Vector2(-240.0, 0.0))
    var tw := new_tween()
    tw.tween_method(_set_y_off, _h + 4.0, 0.0, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
    tw.tween_callback(func() -> void: set_hazard_enabled(_hazard, true))
    tw.tween_property(self, "position", _origin + walk, maxf(0.1, walk.length() / p_float("speed", 140.0)))


func _set_y_off(v: float) -> void:
    _y_off = v
    queue_redraw()


func _on_reset() -> void:
    _y_off = _h + 4.0
    _shake = 0.0
    set_hazard_enabled(_hazard, false)


func _draw() -> void:
    var o := Vector2(_shake, _y_off)
    var c := o + Vector2(_w / 2.0, -_h / 2.0)
    draw_circle(c, _w * 0.5, Color("7a3fc9"))
    draw_rect(Rect2(o + Vector2(0.0, -_h / 2.0), Vector2(_w, _h / 2.0)), Color("7a3fc9"))
    draw_arc(c, _w * 0.5, PI, TAU, 16, Color(0, 0, 0, 0.5), 3.0)
    var ex := 5.0 * _dir
    draw_circle(c + Vector2(-8.0 + ex, -4.0), 5.0, Color.WHITE)
    draw_circle(c + Vector2(8.0 + ex, -4.0), 5.0, Color.WHITE)
    draw_circle(c + Vector2(-8.0 + ex * 1.4, -4.0), 2.5, Color("1a0a2e"))
    draw_circle(c + Vector2(8.0 + ex * 1.4, -4.0), 2.5, Color("1a0a2e"))
    for i in 3:
        draw_colored_polygon(PackedVector2Array([o + Vector2(8.0 + i * 11.0, -4.0), o + Vector2(13.0 + i * 11.0, -12.0), o + Vector2(18.0 + i * 11.0, -4.0)]), Color.WHITE)
