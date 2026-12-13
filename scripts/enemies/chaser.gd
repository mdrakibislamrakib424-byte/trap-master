extends "res://scripts/enemies/enemy_base.gd"
## Chomper. Sleeps until the player comes within `trigger_range`, barks for 0.5 s
## (the tell), chases on the ground at `speed` (slower than the player), gives up
## after `give_up` seconds and walks back home. It never goes farther than `leash`.

enum { SLEEP, WAKE, CHASE, RETURN }

var _trigger: float = 360.0
var _speed: float = 220.0
var _give_up: float = 4.0
var _leash: float = 420.0
var _state: int = SLEEP
var _timer: float = 0.0


func _max_height() -> float:
    return 50.0


func _build_enemy() -> void:
    _trigger = p_float("trigger_range", 360.0)
    _speed = minf(p_float("speed", 220.0), 300.0)
    _give_up = p_float("give_up", 4.0)
    _leash = p_float("leash", 420.0)


func _enemy_tick(delta: float) -> void:
    match _state:
        SLEEP:
            _squint = true
            if dist_to_player() < _trigger:
                _state = WAKE
                _timer = 0.5
                _squint = false
                play_near("monster")
        WAKE:
            _squint = false
            face_player()
            _timer -= delta
            if _timer <= 0.0:
                _state = CHASE
                _timer = _give_up
        CHASE:
            face_player()
            var target: float = _player.global_position.x if _player != null else global_position.x
            var step: float = _speed * delta
            var dx: float = target - global_position.x
            if absf(dx) > step:
                position.x += signf(dx) * step
            position.x = clampf(position.x, _origin.x - _leash, _origin.x + _leash)
            _timer -= delta
            if _timer <= 0.0:
                _state = RETURN
        RETURN:
            var home: float = _origin.x - position.x
            var rstep: float = _speed * 0.6 * delta
            _facing = signf(home) if absf(home) > 1.0 else _facing
            if absf(home) <= rstep:
                position.x = _origin.x
                _state = SLEEP
            else:
                position.x += signf(home) * rstep


func _enemy_reset() -> void:
    _state = SLEEP
    _timer = 0.0


func _draw() -> void:
    draw_ground_shadow(_w * 0.55)
    var hop: float = 0.0
    if _state == WAKE:
        hop = absf(sin(_t * 20.0)) * 14.0
    elif _state == CHASE:
        hop = absf(sin(_t * 12.0)) * 6.0
    if draw_body("e_chaser", Rect2(-_w * 0.5, -_h - hop, _w, _h), 0 if _state == SLEEP else 1):
        draw_eyes(Vector2(0.0, -_h * 0.62 - hop), _facing)
        return
    draw_blob(Vector2(0.0, -_h * 0.5 - hop), _w * 0.5, _h * 0.5, Color("2e8b57"))
    draw_eyes(Vector2(0.0, -_h * 0.62 - hop), _facing)
    var open: float = 8.0 if _state != SLEEP else 2.0
    var m := Vector2(_facing * 4.0, -_h * 0.25 - hop)
    draw_rect(Rect2(m.x - 14.0, m.y, 28.0, open), Color(0.25, 0.02, 0.05))
    for i in 4:
        draw_colored_polygon(PackedVector2Array([Vector2(m.x - 14.0 + i * 7.0, m.y), Vector2(m.x - 10.5 + i * 7.0, m.y + 6.0), Vector2(m.x - 7.0 + i * 7.0, m.y)]), Color.WHITE)
