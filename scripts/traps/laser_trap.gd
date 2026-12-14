extends "res://scripts/traps/trap_base.gd"
## Origin: centre of the emitter. "dir" (right/left/up/down), "length", cycle times in seconds.
## The beam flickers during the last "warn_time" seconds of the off phase.

var _rect := Rect2()
var _hazard: Area2D = null
var _on := false
var _warn := false


func _build() -> void:
    var length := p_float("length", 300.0)
    var wd := p_float("width", 10.0)
    match p_str("dir", "right"):
        "left":
            _rect = Rect2(-length, -wd / 2.0, length, wd)
        "up":
            _rect = Rect2(-wd / 2.0, -length, wd, length)
        "down":
            _rect = Rect2(-wd / 2.0, 0.0, wd, length)
        _:
            _rect = Rect2(0.0, -wd / 2.0, length, wd)
    _hazard = add_hazard_rect(_rect, false)


func _tick(_delta: float) -> void:
    var on_t := p_float("on_time", 1.2)
    var period := on_t + p_float("off_time", 1.6)
    var t := fmod(_time + p_float("phase", 0.0), period)
    var now_on := t < on_t
    _warn = (not now_on) and t >= period - p_float("warn_time", 0.4)
    if now_on != _on:
        _on = now_on
        set_hazard_enabled(_hazard, _on)
        if _on:
            play_near("laser")
    queue_redraw()


func _on_reset() -> void:
    _on = false
    _warn = false
    set_hazard_enabled(_hazard, false)


func _draw() -> void:
    _draw_beam()
    _draw_emitter()


func _draw_beam() -> void:
    draw_rect(_rect, Color(1.0, 0.3, 0.36, 0.06))   # tell: faint guide line
    if _warn:
        draw_rect(_rect, Color(1.0, 0.3, 0.36, 0.25 + 0.25 * sin(_time * 40.0)))
    elif _on:
        draw_rect(_rect.grow(5.0), Color(1.0, 0.3, 0.36, 0.25))
        draw_rect(_rect, Color("ffb3ba"))


func _draw_emitter() -> void:
    draw_rect(Rect2(-14.0, -14.0, 28.0, 28.0), Color("2a2d52"))
    draw_rect(Rect2(-14.0, -14.0, 28.0, 28.0), COL_METAL, false, 2.0)
    draw_circle(Vector2.ZERO, 5.0, GameData.danger_color(COL_DANGER) if (_on or _warn) else Color("6b6f99"))
