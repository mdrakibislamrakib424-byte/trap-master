extends "res://scripts/enemies/enemy_base.gd"
## Buzz Bat. Flies a sine wave along `range` px (total span). Its lowest point is
## always at least 70 px above the floor, so walking underneath is safe.

var _span: float = 300.0
var _amp: float = 80.0
var _speed: float = 120.0
var _alt: float = 150.0
var _ox: float = 0.0
var _dir: float = 1.0


func _build_enemy() -> void:
    _span = maxf(p_float("range", 300.0), 60.0)
    _speed = p_float("speed", 120.0)
    _alt = maxf(p_float("altitude", 150.0), 70.0)
    _amp = clampf(p_float("amplitude", 80.0), 0.0, _alt - 70.0)


func _enemy_tick(delta: float) -> void:
    _ox += _dir * _speed * delta
    var half: float = _span * 0.5
    if _ox >= half:
        _ox = half
        _dir = -1.0
    elif _ox <= -half:
        _ox = -half
        _dir = 1.0
    _facing = _dir
    position = Vector2(_origin.x + _ox, _origin.y - _alt - sin(_t * 2.4) * _amp)


func _enemy_reset() -> void:
    _ox = 0.0
    _dir = 1.0
    position.y = _origin.y - _alt


func _draw() -> void:
    var flap: float = sin(_t * 16.0)
    var c := Vector2(0.0, -_h * 0.5)
    var wing := Color("4a3a78")
    draw_colored_polygon(PackedVector2Array([c + Vector2(-8.0, -2.0), c + Vector2(-34.0, -16.0 - flap * 12.0), c + Vector2(-26.0, 8.0), c + Vector2(-8.0, 6.0)]), wing)
    draw_colored_polygon(PackedVector2Array([c + Vector2(8.0, -2.0), c + Vector2(34.0, -16.0 - flap * 12.0), c + Vector2(26.0, 8.0), c + Vector2(8.0, 6.0)]), wing)
    draw_blob(c, _w * 0.28, _h * 0.42, Color("2c2150"))
    draw_colored_polygon(PackedVector2Array([c + Vector2(-9.0, -12.0), c + Vector2(-5.0, -24.0), c + Vector2(-1.0, -12.0)]), Color("2c2150"))
    draw_colored_polygon(PackedVector2Array([c + Vector2(9.0, -12.0), c + Vector2(5.0, -24.0), c + Vector2(1.0, -12.0)]), Color("2c2150"))
    draw_eyes(c + Vector2(0.0, -2.0), _facing, 0.9)
