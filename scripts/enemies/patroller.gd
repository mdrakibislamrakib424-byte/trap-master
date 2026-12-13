extends "res://scripts/enemies/enemy_base.gd"
## Grumpy Blob. Walks back and forth over `range` px (total span, centred on the
## spawn point) and blinks while it pauses at each end. Jump over it.

var _span: float = 160.0
var _speed: float = 90.0
var _pause: float = 0.4
var _ox: float = 0.0
var _dir: float = 1.0
var _wait: float = 0.0


func _max_height() -> float:
    return 44.0


func _build_enemy() -> void:
    _span = maxf(p_float("range", 160.0), 40.0)
    _speed = p_float("speed", 90.0)
    _pause = p_float("pause", 0.4)


func _enemy_tick(delta: float) -> void:
    _squint = _wait > 0.0
    if _wait > 0.0:
        _wait -= delta
        return
    _ox += _dir * _speed * delta
    var half: float = _span * 0.5
    if _ox >= half:
        _ox = half
        _dir = -1.0
        _wait = _pause
    elif _ox <= -half:
        _ox = -half
        _dir = 1.0
        _wait = _pause
    _facing = _dir
    position.x = _origin.x + _ox


func _enemy_reset() -> void:
    _ox = 0.0
    _dir = 1.0
    _wait = 0.0


func _draw() -> void:
    draw_ground_shadow(_w * 0.55)
    var wob: float = sin(_t * 9.0) * 2.0 if _wait <= 0.0 else 0.0
    if not draw_body("e_patroller", Rect2(-_w * 0.5 - 2.0, -_h - wob, _w + 4.0, _h + wob), -1 if _wait <= 0.0 else 0):
        draw_blob(Vector2(0.0, -_h * 0.5 + wob * 0.3), _w * 0.5, _h * 0.5 + wob, Color("e0573a"))
    draw_eyes(Vector2(0.0, -_h * 0.6), _facing)
    draw_line(Vector2(-14.0, -_h * 0.78), Vector2(-3.0, -_h * 0.7), Color(0.2, 0.05, 0.05), 3.0)
    draw_line(Vector2(14.0, -_h * 0.78), Vector2(3.0, -_h * 0.7), Color(0.2, 0.05, 0.05), 3.0)
