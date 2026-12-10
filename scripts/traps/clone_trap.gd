extends "res://scripts/traps/trap_base.gd"
## Origin: bottom-centre of the marker. After the player steps on it, a deadly shadow copies the
## player's movement "lag" seconds later for "duration" seconds. Keep moving and it never catches up.

var _history: Array = []
var _active := false
var _show := false
var _t_active := 0.0
var _hazard: Area2D = null


func _build() -> void:
    _hazard = add_hazard_rect(Rect2(-14.0, -25.0, 28.0, 50.0), false)   # centred on its own origin
    add_trigger(Rect2(-40.0, -130.0, 80.0, 140.0))


func _activate() -> void:
    _active = true
    _history.clear()
    _t_active = 0.0


func _tick(delta: float) -> void:
    if _active:
        var pl := player_node()
        if pl != null:
            _t_active += delta
            _history.append((pl as Node2D).global_position)
            var lag_frames := int(p_float("lag", 1.1) * Engine.physics_ticks_per_second)
            if _history.size() > lag_frames:
                var g: Vector2 = _history.pop_front()
                _hazard.position = to_local(g) + Vector2(0.0, -28.0)
                if not _show:
                    _show = true
                    set_hazard_enabled(_hazard, true)
            if _t_active >= p_float("duration", 8.0):
                _stop()
    queue_redraw()


func _stop() -> void:
    _active = false
    _show = false
    set_hazard_enabled(_hazard, false)


func _on_reset() -> void:
    _history.clear()
    _active = false
    _show = false
    set_hazard_enabled(_hazard, false)


func _draw() -> void:
    draw_arc(Vector2(0.0, -6.0), 16.0, 0.0, TAU, 20, Color(0.6, 0.3, 0.9, 0.6), 3.0)   # the marker
    draw_circle(Vector2(0.0, -6.0), 4.0, Color(0.8, 0.5, 1.0, 0.7))
    if _show:
        var c := _hazard.position
        draw_rect(Rect2(c - Vector2(18.0, 28.0), Vector2(36.0, 56.0)), Color(0.12, 0.08, 0.2, 0.85))
        draw_rect(Rect2(c - Vector2(18.0, 28.0), Vector2(36.0, 56.0)), Color(0.7, 0.3, 1.0, 0.7), false, 3.0)
        draw_rect(Rect2(c + Vector2(-9.0, -16.0), Vector2(7.0, 8.0)), Color(1.0, 0.3, 0.36))
        draw_rect(Rect2(c + Vector2(3.0, -16.0), Vector2(7.0, 8.0)), Color(1.0, 0.3, 0.36))
