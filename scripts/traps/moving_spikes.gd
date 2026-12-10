extends "res://scripts/traps/trap_base.gd"
## Origin: bottom-left of the spike strip. Slides back and forth along "to".

var _count := 4
var _to := Vector2(300.0, 0.0)


func _build() -> void:
    _count = p_int("count", 4)
    _to = p_vec("to", Vector2(300.0, 0.0))
    add_hazard_rect(Rect2(6.0, -26.0, _count * 32.0 - 12.0, 24.0), true)
    _start_patrol()


func _start_patrol() -> void:
    var dur := maxf(0.1, _to.length() / p_float("speed", 150.0))
    var tw := new_tween()
    tw.set_loops()
    tw.tween_property(self, "position", _origin + _to, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    tw.tween_property(self, "position", _origin, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _on_reset() -> void:
    _start_patrol()


func _draw() -> void:
    var o := origin_local()
    draw_rect(Rect2(o.x, o.y + 2.0, _to.x + _count * 32.0, 3.0), Color(1, 1, 1, 0.10))   # track
    draw_rect(Rect2(0.0, -6.0, _count * 32.0, 6.0), COL_FLOOR_TOP)
    draw_spikes(_count, 34.0)
