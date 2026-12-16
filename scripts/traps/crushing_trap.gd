extends "res://scripts/traps/trap_base.gd"
## Origin: top-left of the press at its highest point. It slams down by "drop" pixels on a
## fixed rhythm: wait, shake (warning), slam, hold, rise. A red shadow marks the landing spot.

const UP_TIME := 1.4
const WARN_TIME := 0.4
const SLAM_TIME := 0.09
const HOLD_TIME := 0.3
const RISE_TIME := 0.7

var _w := 130.0
var _h := 70.0
var _slamming := false


func _build() -> void:
    _w = p_float("w", 130.0)
    _h = p_float("h", 70.0)
    add_hazard_rect(Rect2(0.0, 0.0, _w, _h), true)


func _tick(_delta: float) -> void:
    var drop := p_float("drop", 310.0)
    var period := UP_TIME + WARN_TIME + SLAM_TIME + HOLD_TIME + RISE_TIME
    var t := fmod(_time + p_float("phase", 0.0), period)
    var off := 0.0
    var sh := 0.0
    var slam_now := false
    if t < UP_TIME:
        off = 0.0
    elif t < UP_TIME + WARN_TIME:
        sh = sin(_time * 80.0) * 3.0
    elif t < UP_TIME + WARN_TIME + SLAM_TIME:
        var k := (t - UP_TIME - WARN_TIME) / SLAM_TIME
        off = drop * k * k
        slam_now = true
    elif t < UP_TIME + WARN_TIME + SLAM_TIME + HOLD_TIME:
        off = drop
        slam_now = true
    else:
        off = drop * (1.0 - (t - (period - RISE_TIME)) / RISE_TIME)
    if slam_now and not _slamming:
        play_near("thud")
    _slamming = slam_now
    position = _origin + Vector2(sh, off)
    queue_redraw()


func _on_reset() -> void:
    _slamming = false


func _draw() -> void:
    var drop := p_float("drop", 310.0)
    var off := position.y - _origin.y
    draw_line(Vector2(_w / 2.0, -600.0 if p_int("theme", 0) == 0 else -off), Vector2(_w / 2.0, 0.0), Color(1, 1, 1, 0.15), 4.0)   # chain
    draw_rect(Rect2(0.0, drop + _h - off - 5.0, _w, 5.0), Color(1.0, 0.3, 0.36, 0.45))   # tell: landing shadow
    draw_block(Rect2(0.0, 0.0, _w, _h), false)
    draw_rect(Rect2(0.0, 0.0, _w, _h), COL_METAL, false, 3.0)
    draw_set_transform(Vector2(0.0, _h), 0.0, Vector2(1.0, -1.0))
    for i in int(_w / 26.0):
        var x := 5.0 + i * 26.0
        if not Art.put(self, "spike", Rect2(x, -14.0, 16.0, 14.0)):
            draw_colored_polygon(PackedVector2Array([Vector2(x, 0.0), Vector2(x + 8.0, -12.0), Vector2(x + 16.0, 0.0)]), GameData.danger_color(COL_DANGER))
    draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
