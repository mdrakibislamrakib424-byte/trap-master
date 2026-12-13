extends "res://scripts/enemies/enemy_base.gd"
## Magma Jumper. Lives in a lava pit (origin = pit centre, at floor height). Bubbles
## for 0.5 s, then leaps in a parabola from one side of the pit to the other and
## dives back into the lava. Only dangerous while above the lava.

const TELL := 0.5
const FLIGHT := 1.1

var _interval: float = 2.2
var _span: float = 260.0
var _apex: float = 200.0
var _ph: float = 0.0
var _side: float = 1.0
var _lift: float = 0.0
var _ox: float = 0.0
var _flying: bool = false


var _light: Sprite2D = null


func _build_enemy() -> void:
    _light = add_glow(Color(1.0, 0.42, 0.08, 0.55), 190.0, Vector2.ZERO)
    _interval = maxf(p_float("interval", 2.2), TELL + FLIGHT + 0.5)
    _span = p_float("span", 260.0)
    _apex = p_float("apex", 200.0)
    _ph = 0.0
    _ox = -_side * _span * 0.5


func _make_body_hazard() -> Area2D:
    return add_hazard_rect(Rect2(-_w * 0.5, -_h * 0.5, _w, _h), false)


func _enemy_tick(delta: float) -> void:
    _ph += delta
    if _ph >= _interval:
        _ph -= _interval
        _side = -_side
    var fl: bool = false
    _lift = 0.0
    _ox = -_side * _span * 0.5
    if _ph >= TELL and _ph < TELL + FLIGHT:
        var u: float = (_ph - TELL) / FLIGHT
        _ox = lerpf(-_side * _span * 0.5, _side * _span * 0.5, u)
        _lift = 4.0 * _apex * u * (1.0 - u)
        fl = _lift > 24.0
    elif _ph >= TELL + FLIGHT:
        _ox = _side * _span * 0.5
    if fl != _flying:
        _flying = fl
        set_hazard_enabled(_body_hazard, fl)
        if fl:
            play_near("boom")
    facing_update()
    position = Vector2(_origin.x + _ox, _origin.y + 14.0 - _lift)


func facing_update() -> void:
    _facing = _side


func _enemy_reset() -> void:
    _ph = 0.0
    _side = 1.0
    _lift = 0.0
    _flying = false
    set_hazard_enabled(_body_hazard, false)


func _draw() -> void:
    # lava pool (drawn in world space relative to the pit centre)
    var pit := Vector2(_origin.x - position.x, _origin.y - position.y)
    if _light != null:
        _light.position = pit + Vector2(0.0, 20.0)
    draw_rect(Rect2(pit.x - _span * 0.5 - 20.0, pit.y + 14.0, _span + 40.0, 160.0), Color("d9480f"))
    draw_rect(Rect2(pit.x - _span * 0.5 - 20.0, pit.y + 14.0, _span + 40.0, 10.0), Color("ffa94d"))
    var lava := Art.tex("lava")
    if lava != null:   # moving surface
        draw_texture_rect_region(lava, Rect2(pit.x - _span * 0.5 - 20.0, pit.y + 8.0, _span + 40.0, 32.0),
                Rect2(fposmod(_t * 24.0, 128.0), 0.0, _span + 40.0, 32.0))
    if _ph < TELL:
        var k: float = _ph / TELL
        for i in 5:
            var bx: float = -_side * _span * 0.5 + sin(_t * 9.0 + i * 1.7) * 14.0
            draw_circle(Vector2(bx, pit.y + 8.0 - fposmod(_t * 40.0 + i * 11.0, 26.0) * k), 3.0 + i % 3, Color("ffd43b"))
        return
    if _lift < 4.0 and _ph >= TELL + FLIGHT:
        return
    if not draw_body("e_leaper", Rect2(-_w * 0.5, -_h, _w, _h)):
        draw_blob(Vector2(0.0, -_h * 0.5), _w * 0.5, _h * 0.5, Color("ff6b1a"))
        draw_blob(Vector2(0.0, -_h * 0.45), _w * 0.3, _h * 0.3, Color("ffd43b"))
    draw_eyes(Vector2(0.0, -_h * 0.6), _facing)
