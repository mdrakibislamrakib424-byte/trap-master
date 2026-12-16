extends "res://scripts/traps/trap_base.gd"
## Origin: bottom-left of the spike row, on the floor.

var _count := 3
var _rise := 0.0
var _hazard: Area2D = null


func _build() -> void:
    _count = p_int("count", 3)
    var w := _count * 32.0
    _hazard = add_hazard_rect(Rect2(6.0, -26.0, w - 12.0, 24.0), false)
    var m := p_float("trigger_margin", 110.0)
    add_trigger(Rect2(-m, -130.0, w + m * 2.0, 140.0))


func _activate() -> void:
    after(0.03, func() -> void: set_hazard_enabled(_hazard, true))
    new_tween().tween_method(_set_rise, 0.0, 1.0, p_float("rise_time", 0.08))


func _set_rise(v: float) -> void:
    _rise = v
    queue_redraw()


func _on_reset() -> void:
    _rise = 0.0
    set_hazard_enabled(_hazard, false)


func _draw() -> void:
    var w := _count * 32.0
    if p_int("theme", 0) == 0:    # maze levels hide them completely
        draw_rect(Rect2(0.0, -2.0, w, 2.0), Color(0, 0, 0, 0.45))   # tell: thin seam in the floor
    if _rise > 0.0:
        draw_spikes(_count, 34.0 * _rise)
