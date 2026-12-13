extends "res://scripts/enemies/enemy_base.gd"
## Dune Worm. A dark ring appears on the sand for 0.6 s (the tell, exactly the
## danger area), then a column rises, stays 0.7 s and sinks. Origin: sand surface.

const RING := 0.6
const RISE := 0.25
const STAY := 0.7
const SINK := 0.3

var _interval: float = 3.0
var _col_h: float = 220.0
var _delay: float = 0.0
var _ph: float = 0.0
var _hh: float = 0.0
var _ring: float = 0.0
var _up: bool = false
var _shape: RectangleShape2D = null


func _build_enemy() -> void:
    _interval = maxf(p_float("interval", 3.0), 2.0)
    _col_h = p_float("height", 220.0)
    _delay = p_float("delay", 0.0)
    _ph = -_delay


func _make_body_hazard() -> Area2D:
    var a: Area2D = add_hazard_rect(Rect2(-_w * 0.5, -10.0, _w, 10.0), false)
    var cs := a.get_child(0) as CollisionShape2D
    _shape = cs.shape as RectangleShape2D
    return a


func _enemy_tick(delta: float) -> void:
    _ph += delta
    if _ph >= _interval:
        _ph -= _interval
    _hh = 0.0
    _ring = 0.0
    if _ph >= 0.0:
        if _ph < RING:
            _ring = _ph / RING
        elif _ph < RING + RISE:
            _hh = _col_h * (_ph - RING) / RISE
        elif _ph < RING + RISE + STAY:
            _hh = _col_h
        elif _ph < RING + RISE + STAY + SINK:
            _hh = _col_h * (1.0 - (_ph - RING - RISE - STAY) / SINK)
    var up_now: bool = _hh > 8.0
    if up_now != _up:
        _up = up_now
        set_hazard_enabled(_body_hazard, up_now)
        if up_now:
            play_near("monster")
    if up_now and _shape != null:
        _shape.size = Vector2(_w, _hh)
        _body_hazard.position = Vector2(0.0, -_hh * 0.5)


func _enemy_reset() -> void:
    _ph = -_delay
    _hh = 0.0
    _ring = 0.0
    _up = false
    set_hazard_enabled(_body_hazard, false)


func _draw() -> void:
    draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.22))
    draw_circle(Vector2.ZERO, _w * 0.5 + 10.0, Color(0.35, 0.22, 0.1, 0.25))
    if _ring > 0.0:
        draw_arc(Vector2.ZERO, _w * 0.5, 0.0, TAU, 28, Color(0.25, 0.1, 0.05, 0.5 + 0.5 * _ring), 5.0)
        draw_circle(Vector2.ZERO, _w * 0.5 * _ring, Color(0.25, 0.1, 0.05, 0.45))
    draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
    if _hh > 4.0:
        var body := Art.tex("e_worm_body")
        if body != null:
            draw_texture_rect(body, Rect2(-_w * 0.5, -_hh, _w, _hh), true)
            draw_body("e_worm_head", Rect2(-_w * 0.5, -_hh - 28.0, _w, 56.0))
            draw_eyes(Vector2(0.0, -_hh - 2.0), 0.0, 1.3)
            return
        draw_rect(Rect2(-_w * 0.5, -_hh, _w, _hh), Color("c2813f"))
        for i in int(_hh / 36.0):
            draw_line(Vector2(-_w * 0.5, -18.0 - i * 36.0), Vector2(_w * 0.5, -18.0 - i * 36.0), Color("8e5a24"), 3.0)
        draw_blob(Vector2(0.0, -_hh), _w * 0.5, 22.0, Color("d9944d"))
        draw_eyes(Vector2(0.0, -_hh - 2.0), 0.0, 1.3)
        draw_rect(Rect2(-14.0, -_hh + 8.0, 28.0, 12.0), Color(0.3, 0.03, 0.05))
