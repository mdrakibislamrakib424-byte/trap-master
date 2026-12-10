extends "res://scripts/traps/trap_base.gd"
## Origin: bottom-left of the pad. Looks safe. After "delay" spikes burst across the pad.
## Crossing it quickly, or jumping over it, avoids the burst.

var _w := 200.0
var _state := 0   # 0 idle, 1 warning, 2 burst, 3 retracted
var _hazard: Area2D = null


func _build() -> void:
    _w = p_float("w", 200.0)
    _hazard = add_hazard_rect(Rect2(0.0, -30.0, _w, 28.0), false)
    add_trigger(Rect2(0.0, -60.0, _w, 70.0))


func _telegraph() -> void:
    _state = 1


func _activate() -> void:
    _state = 2
    set_hazard_enabled(_hazard, true)
    play_near("spike")
    after(0.55, func() -> void:
        _state = 3
        set_hazard_enabled(_hazard, false)
    )


func _tick(_delta: float) -> void:
    queue_redraw()


func _on_reset() -> void:
    _state = 0
    set_hazard_enabled(_hazard, false)


func _draw() -> void:
    var col := Color(0.25, 0.8, 0.45, 0.85)
    if _state == 1:
        col = Color(1.0, 0.85, 0.2, 0.5 + 0.5 * absf(sin(_time * 24.0)))   # tell: flashes yellow
    elif _state == 3:
        col = Color(0.3, 0.3, 0.4, 0.8)
    draw_rect(Rect2(0.0, -8.0, _w, 8.0), col)
    draw_string(ThemeDB.fallback_font, Vector2(0.0, -16.0), "SAFE", HORIZONTAL_ALIGNMENT_CENTER, _w, 20, Color(0.7, 1.0, 0.8, 0.85))
    if _state == 2:
        draw_spikes(int(_w / 32.0), 34.0)
