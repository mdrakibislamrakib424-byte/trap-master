extends "res://scripts/enemies/enemy_base.gd"
## Fake Stump. Looks like a harmless tree stump. When the player stands within
## `trigger` px it opens one eye for 0.4 s (the tell), lunges `lunge` px towards
## the player, holds, then retreats. Only deadly after the blink.

enum { SLEEP, BLINK, LUNGE, HOLD, RETREAT, COOL }

var _trigger: float = 90.0
var _lunge: float = 200.0
var _state: int = SLEEP
var _timer: float = 0.0
var _dir: float = 1.0
var _from_x: float = 0.0


func _max_height() -> float:
    return 52.0


func _build_enemy() -> void:
    _trigger = p_float("trigger", 90.0)
    _lunge = p_float("lunge", 200.0)


func _can_hurt() -> bool:
    return _state == LUNGE or _state == HOLD or _state == RETREAT


func _enemy_tick(delta: float) -> void:
    if _player == null:
        return
    _timer -= delta
    match _state:
        SLEEP:
            if absf(_player.global_position.x - global_position.x) < _trigger and absf(_player.global_position.y - global_position.y) < 120.0:
                _state = BLINK
                _timer = 0.4
                face_player()
                _dir = _facing
        BLINK:
            if _timer <= 0.0:
                _state = LUNGE
                _timer = 0.3
                _from_x = position.x
                play_near("monster")
        LUNGE:
            position.x = lerpf(_from_x, _origin.x + _dir * _lunge, 1.0 - clampf(_timer / 0.3, 0.0, 1.0))
            if _timer <= 0.0:
                _state = HOLD
                _timer = 0.3
        HOLD:
            if _timer <= 0.0:
                _state = RETREAT
                _timer = 0.6
                _from_x = position.x
        RETREAT:
            position.x = lerpf(_from_x, _origin.x, 1.0 - clampf(_timer / 0.6, 0.0, 1.0))
            if _timer <= 0.0:
                position.x = _origin.x
                _state = COOL
                _timer = 1.0
        COOL:
            if _timer <= 0.0:
                _state = SLEEP


func _enemy_reset() -> void:
    _state = SLEEP
    _timer = 0.0


func _draw() -> void:
    var awake: bool = _state != SLEEP and _state != BLINK and _state != COOL
    var wood := Color("7a5230")
    draw_rect(Rect2(-_w * 0.5, -_h, _w, _h), wood)
    draw_rect(Rect2(-_w * 0.5, -_h, 8.0, _h), Color("5e3d22"))
    draw_set_transform(Vector2(0.0, -_h), 0.0, Vector2(1.0, 0.35))
    draw_circle(Vector2.ZERO, _w * 0.5, Color("c9985f"))
    draw_arc(Vector2.ZERO, _w * 0.3, 0.0, TAU, 20, Color("8d6636"), 1.5)
    draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
    if _state == SLEEP or _state == COOL:
        return
    var ey := Vector2(0.0, -_h * 0.55)
    _draw_eye(ey + Vector2(-9.0, 0.0), 6.0, _dir, false)
    if awake or _state == RETREAT:
        _draw_eye(ey + Vector2(9.0, 0.0), 6.0, _dir, false)
        draw_rect(Rect2(-12.0, -_h * 0.3, 24.0, 8.0), Color(0.2, 0.02, 0.05))
