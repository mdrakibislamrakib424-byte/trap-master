extends "res://scripts/traps/trap_base.gd"
## Origin: top-left. Solid for "on_time", then gone for "off_time". Blinks before vanishing.

var _w := 128.0
var _h := 20.0
var _solid: PhysicsBody2D = null
var _on := true
var _warn := false


func _build() -> void:
    _w = p_float("w", 128.0)
    _h = p_float("h", 20.0)
    _solid = add_solid_rect(Rect2(0.0, 0.0, _w, _h))


func _tick(_delta: float) -> void:
    var on_t := p_float("on_time", 1.6)
    var period := on_t + p_float("off_time", 1.4)
    var t := fmod(_time + p_float("phase", 0.0), period)
    var now_on := t < on_t
    _warn = now_on and t > on_t - p_float("warn_time", 0.5)
    if now_on != _on:
        _on = now_on
        set_solid_enabled(_solid, _on)
    queue_redraw()


func _on_reset() -> void:
    _on = true
    _warn = false
    set_solid_enabled(_solid, true)


func _draw() -> void:
    var a := 1.0 if _on else 0.12
    if _warn:
        a = 0.35 + 0.65 * absf(sin(_time * 18.0))
    draw_rect(Rect2(0.0, 0.0, _w, _h), Color(theme_fill(), a))
    draw_rect(Rect2(0.0, 0.0, _w, 6.0), Color(theme_top(), a))
