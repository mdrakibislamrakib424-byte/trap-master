extends "res://scripts/traps/trap_base.gd"
## Origin: top-left of the wall. mode "patrol": slides back and forth (lethal by default).
## mode "trigger": moves once by "to" when triggered (used for the rising Sudden Wall).

var _w := 40.0
var _h := 96.0
var _mode := "patrol"
var _lethal := true
var _to := Vector2(320.0, 0.0)


func _build() -> void:
    _w = p_float("w", 40.0)
    _h = p_float("h", 96.0)
    _mode = p_str("mode", "patrol")
    _lethal = p_bool("lethal", true)
    _to = p_vec("to", Vector2(320.0, 0.0))
    add_solid_rect(Rect2(0.0, 0.0, _w, _h), true)
    if _lethal:
        add_hazard_rect(Rect2(-3.0, -3.0, _w + 6.0, _h + 6.0), true)
    if _mode == "patrol":
        _start_patrol()
    else:
        add_trigger(Rect2(-160.0, -140.0, 140.0, 160.0))


func _start_patrol() -> void:
    var dur := maxf(0.1, _to.length() / p_float("speed", 120.0))
    var tw := new_tween()
    tw.set_loops()
    tw.tween_property(self, "position", _origin + _to, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
    tw.tween_property(self, "position", _origin, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _activate() -> void:
    new_tween().tween_property(self, "position", _origin + _to, p_float("rise_time", 0.1))


func _on_reset() -> void:
    if _mode == "patrol":
        _start_patrol()


func _draw() -> void:
    if _mode == "patrol":
        var o := origin_local()
        draw_rect(Rect2(o.x, o.y + _h, _to.x + _w, 3.0), Color(1, 1, 1, 0.10))   # track
    draw_block(Rect2(0.0, 0.0, _w, _h), false)
    draw_rect(Rect2(0.0, 0.0, _w, _h), GameData.danger_color(COL_DANGER) if _lethal else theme_top(), false, 3.0)
    if _lethal:   # tell: warning stripes
        for i in int(_h / 24.0):
            var y := 6.0 + i * 24.0
            draw_line(Vector2(4.0, y + 12.0), Vector2(_w - 4.0, y), Color(1.0, 0.8, 0.3, 0.7), 4.0)
