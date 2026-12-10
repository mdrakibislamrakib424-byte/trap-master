extends "res://scripts/traps/trap_base.gd"
## Origin: bottom-centre of the gate. Looks like the level exit and explodes when touched.
## It glitches now and then, and jumping over it is always possible.

var _blast_left := 0.0
var _gone := false
var _hazard: Area2D = null


func _build() -> void:
    _hazard = add_hazard_circle(Vector2(0.0, -50.0), p_float("blast_radius", 90.0), false)
    add_trigger(Rect2(-34.0, -110.0, 68.0, 120.0))


func _activate() -> void:
    _blast_left = 0.25
    _gone = true
    set_hazard_enabled(_hazard, true)
    play_near("boom")


func _tick(delta: float) -> void:
    if _blast_left > 0.0:
        _blast_left -= delta
        if _blast_left <= 0.0:
            set_hazard_enabled(_hazard, false)
    queue_redraw()


func _on_reset() -> void:
    _blast_left = 0.0
    _gone = false
    set_hazard_enabled(_hazard, false)


func _draw() -> void:
    if _gone:
        if _blast_left > 0.0:
            var k := 1.0 - _blast_left / 0.25
            var r := p_float("blast_radius", 90.0)
            draw_circle(Vector2(0.0, -50.0), r * (0.4 + 0.6 * k), Color(0.5, 1.0, 0.6, 0.55 * (1.0 - k)))
        return
    var glitch := fmod(_time, 2.4) < 0.12
    var jitter := Vector2(randf_range(-4.0, 4.0), 0.0) if glitch else Vector2.ZERO
    draw_rect(Rect2(jitter + Vector2(-32.0, -100.0), Vector2(64.0, 100.0)), Color(0.1, 0.45, 0.25, 0.85))
    draw_rect(Rect2(jitter + Vector2(-32.0, -100.0), Vector2(64.0, 100.0)), Color(0.5, 1.0, 0.6), false, 3.0)
    draw_string(ThemeDB.fallback_font, jitter + Vector2(-32.0, -50.0), "EXIT", HORIZONTAL_ALIGNMENT_CENTER, 64.0, 20, Color(0.8, 1.0, 0.85))
