extends "res://scripts/enemies/enemy_base.gd"
## Ice Puck. Slides fast back and forth across `range` px (total span, at least
## 480) and pauses 1.0 s at each end, shivering. A frost trail is drawn behind it.

var _span: float = 480.0
var _speed: float = 420.0
var _pause: float = 1.0
var _ox: float = 0.0
var _dir: float = 1.0
var _wait: float = 1.0


func _max_height() -> float:
    return 44.0


func _build_enemy() -> void:
    _span = maxf(p_float("range", 480.0), 480.0)
    _speed = p_float("speed", 420.0)
    _pause = p_float("pause", 1.0)
    _wait = _pause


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
    _wait = _pause


func _draw() -> void:
    draw_ground_shadow(_w * 0.55)
    var moving: bool = _wait <= 0.0
    if moving:
        for i in 4:
            var a: float = 0.35 - i * 0.08
            draw_blob(Vector2(-_dir * (_w * 0.5 + i * 26.0), -_h * 0.3), 14.0 - i * 2.0, 8.0 - i, Color(0.7, 0.9, 1.0, a))
    var shiver: float = 0.0 if moving else sin(_t * 60.0) * 2.0
    if not draw_body("e_ice", Rect2(-_w * 0.5 + shiver, -_h, _w, _h), 0 if not moving else -1):
        draw_blob(Vector2(shiver, -_h * 0.5), _w * 0.5, _h * 0.5, Color("74c0fc"))
    draw_eyes(Vector2(shiver, -_h * 0.5), _facing)
