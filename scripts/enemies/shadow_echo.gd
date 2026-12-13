extends "res://scripts/enemies/enemy_base.gd"
## Shadow Echo. Starts when the player enters `trigger_rect` (local to the spawn
## point). It then replays the player's own movement with a `delay` seconds lag as
## a deadly shadow. It fades in for 0.8 s (harmless meanwhile) and never appears
## closer than `min_spawn_dist` px to the player.

const FADE := 0.8

var _delay: float = 1.5
var _sample: float = 0.1
var _min_dist: float = 120.0
var _trig_world: Rect2 = Rect2()
var _active: bool = false
var _shown: bool = false
var _alpha: float = 0.0
var _buf: PackedVector2Array = PackedVector2Array()
var _acc: float = 0.0
var _n: int = 15
var _hot: bool = false


func _make_body_hazard() -> Area2D:
    return add_hazard_rect(Rect2(-_w * 0.5, -_h, _w, _h), false)


func _build_enemy() -> void:
    _delay = p_float("delay", 1.5)
    _sample = maxf(p_float("sample", 0.1), 0.05)
    _min_dist = p_float("min_spawn_dist", 120.0)
    _n = maxi(int(round(_delay / _sample)), 1)


func _init_motion() -> void:
    var r: Rect2 = p_rect("trigger_rect", Rect2(-320.0, -300.0, 640.0, 360.0))
    var o: Vector2 = get_parent().to_global(_origin)
    _trig_world = Rect2(o + r.position, r.size)


func _on_wake() -> void:
    _buf.clear()
    _shown = false
    _alpha = 0.0
    _set_hot(false)


func _set_hot(on: bool) -> void:
    if on != _hot:
        _hot = on
        set_hazard_enabled(_body_hazard, on)


func _enemy_tick(delta: float) -> void:
    if _player == null:
        return
    var feet: Vector2 = _player.global_position
    if not _active:
        if _trig_world.has_point(feet - Vector2(0.0, 28.0)):
            _active = true
            _acc = 0.0
        return
    _acc += delta
    if _acc >= _sample:
        _acc -= _sample
        _buf.append(feet)
        while _buf.size() > _n + 2:
            _buf.remove_at(0)
    if _buf.size() <= _n:
        return
    var i: int = _buf.size() - 1 - _n
    var a: Vector2 = _buf[i]
    var b: Vector2 = _buf[i + 1]
    var pos: Vector2 = a.lerp(b, clampf(_acc / _sample, 0.0, 1.0))
    if not _shown:
        if pos.distance_to(feet) < _min_dist:
            return
        _shown = true
        _alpha = 0.0
    if absf(b.x - a.x) > 1.0:
        _facing = signf(b.x - a.x)
    global_position = pos
    _alpha = minf(_alpha + delta / FADE, 1.0)
    _set_hot(_alpha >= 1.0)


func _enemy_reset() -> void:
    _active = false
    _shown = false
    _alpha = 0.0
    _buf.clear()
    _acc = 0.0
    _set_hot(false)


func _draw() -> void:
    if not _shown:
        return
    var a: float = _alpha * 0.85
    if not draw_body("e_shadow", Rect2(-_w * 0.5, -_h, _w, _h), -1, Color(1.0, 1.0, 1.0, a)):
        draw_rect(Rect2(-_w * 0.5, -_h, _w, _h), Color(0.12, 0.05, 0.22, a))
    var ey := Vector2(_facing * 5.0, -_h * 0.72)
    draw_circle(ey + Vector2(-7.0, 0.0), 4.0, Color(1.0, 0.3, 0.9, _alpha))
    draw_circle(ey + Vector2(7.0, 0.0), 4.0, Color(1.0, 0.3, 0.9, _alpha))
