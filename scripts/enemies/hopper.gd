extends "res://scripts/enemies/enemy_base.gd"
## Bouncy Boo. Hops along `range` px in a fixed rhythm. It squats for 0.3 s (the
## tell), then jumps. A shadow on the floor shows where it will land.

const SQUAT := 0.3

var _span: float = 220.0
var _hop_h: float = 110.0
var _cycle: float = 1.2
var _hop_len: float = 80.0
var _ph: float = 0.0
var _ox: float = 0.0
var _from: float = 0.0
var _to: float = 0.0
var _dir: float = 1.0
var _lift: float = 0.0


func _max_height() -> float:
    return 44.0


func _build_enemy() -> void:
    _span = maxf(p_float("range", 220.0), 40.0)
    _hop_h = p_float("hop_height", 110.0)
    _cycle = maxf(p_float("cycle", 1.2), 0.9)
    _hop_len = p_float("hop_len", 80.0)


func _init_motion() -> void:
    _begin_hop()


func _begin_hop() -> void:
    var half: float = _span * 0.5
    if _dir > 0.0 and _ox + _hop_len > half:
        _dir = -1.0
    elif _dir < 0.0 and _ox - _hop_len < -half:
        _dir = 1.0
    _from = _ox
    _to = clampf(_ox + _dir * _hop_len, -half, half)
    _facing = _dir


func _enemy_tick(delta: float) -> void:
    _ph += delta
    if _ph >= _cycle:
        _ph -= _cycle
        _ox = _to
        _begin_hop()
    _squint = false
    if _ph < SQUAT:
        _lift = 0.0
    else:
        var u: float = (_ph - SQUAT) / (_cycle - SQUAT)
        _ox = lerpf(_from, _to, u)
        _lift = 4.0 * _hop_h * u * (1.0 - u)
    position = Vector2(_origin.x + _ox, _origin.y - _lift)


func _enemy_reset() -> void:
    _ph = 0.0
    _ox = 0.0
    _dir = 1.0
    _lift = 0.0
    _begin_hop()


func _draw() -> void:
    var squat: float = 0.0
    if _ph < SQUAT:
        squat = sin(_ph / SQUAT * PI) * 8.0
    # landing shadow on the floor
    draw_set_transform(Vector2(_to - _ox, _lift), 0.0, Vector2(1.0, 0.25))
    draw_circle(Vector2.ZERO, _w * 0.7, Color(0.0, 0.0, 0.0, 0.35))
    draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
    var rx: float = _w * 0.5 + squat * 0.5
    var ry: float = _h * 0.5 - squat
    if not draw_body("e_hopper", Rect2(-rx, -_h * 0.5 + squat * 0.5 - ry, rx * 2.0, ry * 2.0), 0):
        draw_blob(Vector2(0.0, -_h * 0.5 + squat * 0.5), rx, ry, Color("8a63d2"))
    draw_eyes(Vector2(0.0, -_h * 0.55 + squat), _facing)
    draw_arc(Vector2(0.0, -_h * 0.3 + squat), 7.0, 0.2, PI - 0.2, 8, Color(0.15, 0.05, 0.2), 2.5)
