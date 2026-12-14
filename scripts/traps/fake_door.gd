extends "res://scripts/traps/trap_base.gd"
## Origin: bottom-left of the door. The door vanishes when the player gets close.

var _w := 64.0
var _h := 96.0
var _door_alpha := 1.0
var _hazard: Area2D = null


func _build() -> void:
    _w = p_float("w", 64.0)
    _h = p_float("h", 96.0)
    _hazard = add_hazard_rect(Rect2(6.0, -26.0, _w - 12.0, 24.0), false)
    var m := p_float("trigger_margin", 110.0)
    add_trigger(Rect2(-m, -_h - 20.0, _w + m * 2.0, _h + 40.0))


func _activate() -> void:
    set_hazard_enabled(_hazard, true)
    new_tween().tween_method(_set_alpha, 1.0, 0.0, 0.1)


func _set_alpha(v: float) -> void:
    _door_alpha = v
    queue_redraw()


func _on_reset() -> void:
    _door_alpha = 1.0
    set_hazard_enabled(_hazard, false)


func _draw() -> void:
    if _door_alpha > 0.0:
        if not Art.put(self, "door_wood", Rect2(0.0, -_h, _w, _h), Color(1.0, 1.0, 1.0, _door_alpha)):
            draw_rect(Rect2(0.0, -_h, _w, _h), Color(0.36, 0.21, 0.13, _door_alpha))
        draw_rect(Rect2(0.0, -_h, _w, _h), Color(0.9, 0.3, 0.3, 0.55 * _door_alpha), false, 3.0)   # tell: red frame
        draw_circle(Vector2(_w - 14.0, -_h * 0.45), 4.0, Color(1, 0.85, 0.4, _door_alpha))
        draw_string(ThemeDB.fallback_font, Vector2(0.0, -_h - 8.0), "EXIT", HORIZONTAL_ALIGNMENT_CENTER, _w, 18, Color(0.4, 1, 0.5, _door_alpha))
    if _door_alpha < 1.0:
        draw_spikes(int(_w / 32.0), 34.0, Color(GameData.danger_color(COL_DANGER), 1.0 - _door_alpha))
