extends "res://scripts/enemies/enemy_base.gd"
## Angry Cannon. Stationary. Every `interval` seconds its barrel glows for 0.5 s
## and then it fires one slow ball. At most `max_shots` of its balls live at once.

const ProjectileScript = preload("res://scripts/enemies/projectile.gd")
const GLOW := 0.5

var _interval: float = 2.4
var _shot_speed: float = 260.0
var _dir: Vector2 = Vector2.RIGHT
var _radius: float = 14.0
var _max_shots: int = 4
var _cd: float = 2.4
var _shots: Array = []


func _build_enemy() -> void:
    _interval = maxf(p_float("interval", 2.4), 1.0)
    _shot_speed = p_float("shot_speed", 260.0)
    _radius = p_float("shot_radius", 14.0)
    _max_shots = p_int("max_shots", 4)
    _dir = p_vec("dir", Vector2.RIGHT)
    if _dir.length() < 0.1:
        _dir = Vector2.RIGHT
    _dir = _dir.normalized()
    _facing = 1.0 if _dir.x >= 0.0 else -1.0
    _cd = _interval


func _enemy_tick(delta: float) -> void:
    _cd -= delta
    if _cd <= 0.0:
        _cd = _interval
        _fire()


func _fire() -> void:
    var live: Array = []
    for s in _shots:
        if is_instance_valid(s):
            live.append(s)
    _shots = live
    if _shots.size() >= _max_shots:
        return
    var p: Node2D = ProjectileScript.new()
    var life: float = 900.0 / maxf(_shot_speed, 50.0)
    p.call("setup", _dir * _shot_speed, _radius, life, 0.0, trap_id, self, "ball", Color("ff7a2f"))
    p.position = position + Vector2(_dir.x * 34.0, -_h * 0.55 + _dir.y * 20.0)
    get_parent().add_child(p)
    _shots.append(p)
    play_near("enemy_shot")


func _enemy_reset() -> void:
    _facing = 1.0 if _dir.x >= 0.0 else -1.0
    _cd = _interval
    _shots.clear()


func _draw() -> void:
    draw_ground_shadow(_w * 0.6)
    var glow: float = 0.0
    if _cd < GLOW:
        glow = 1.0 - _cd / GLOW
    var base_c := Vector2(0.0, -_h * 0.5)
    if not draw_body("e_shooter", Rect2(-_w * 0.5, -_h, _w, _h), 0):
        draw_rect(Rect2(-_w * 0.5, -_h * 0.4, _w, _h * 0.4), Color("3b3b4a"))
        draw_blob(base_c, _w * 0.42, _h * 0.38, Color("55556a"))
    var tip: Vector2 = base_c + Vector2(0.0, -4.0) + _dir * 30.0
    draw_line(base_c + Vector2(0.0, -4.0), tip, Color("2a2a36"), 16.0)
    draw_circle(tip, 9.0, Color(1.0, 0.45 + 0.4 * glow, 0.1, 0.35 + 0.65 * glow))
    draw_eyes(base_c + Vector2(0.0, -6.0), _facing, 0.9)
    draw_line(base_c + Vector2(-12.0, -18.0), base_c + Vector2(-2.0, -12.0), Color(0.9, 0.2, 0.1), 3.0)
    draw_line(base_c + Vector2(12.0, -18.0), base_c + Vector2(2.0, -12.0), Color(0.9, 0.2, 0.1), 3.0)
