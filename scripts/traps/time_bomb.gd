extends "res://scripts/traps/trap_base.gd"
## Origin: bottom-centre of the bomb. Starts a fuse when the player comes close, then explodes.
## The trigger radius is bigger than the blast radius, so backing away is always possible.

var _fuse_left := -1.0
var _blast_left := 0.0
var _exploded := false
var _hazard: Area2D = null


var _light: Sprite2D = null


func _build() -> void:
    _light = add_glow(Color(1.0, 0.45, 0.2, 0.6), 70.0, Vector2(0.0, -18.0))
    _hazard = add_hazard_circle(Vector2(0.0, -22.0), p_float("blast_radius", 120.0), false)
    var r := p_float("trigger_radius", 170.0)
    add_trigger(Rect2(-r, -r, r * 2.0, r + 20.0))


func _activate() -> void:
    _fuse_left = p_float("fuse", 1.6)


func _tick(delta: float) -> void:
    if _fuse_left > 0.0:
        _fuse_left -= delta
        if _fuse_left <= 0.0:
            _explode()
    if _blast_left > 0.0:
        _blast_left -= delta
        if _blast_left <= 0.0:
            set_hazard_enabled(_hazard, false)
    queue_redraw()


func _explode() -> void:
    _exploded = true
    _blast_left = p_float("blast_time", 0.25)
    set_hazard_enabled(_hazard, true)
    play_near("boom")


func _on_reset() -> void:
    _fuse_left = -1.0
    _blast_left = 0.0
    _exploded = false
    set_hazard_enabled(_hazard, false)


func _draw() -> void:
    if _light != null:
        _light.visible = _fuse_left > 0.0 and not _exploded
    var radius := p_float("blast_radius", 120.0)
    var center := Vector2(0.0, -22.0)
    if _exploded:
        if _blast_left > 0.0:
            var k := 1.0 - _blast_left / p_float("blast_time", 0.25)
            draw_circle(center, radius * (0.4 + 0.6 * k), Color(1.0, 0.6, 0.2, 0.6 * (1.0 - k)))
            draw_circle(center, radius * 0.5 * (1.0 - k), Color(1.0, 0.95, 0.7, 0.8))
        return
    var armed := _fuse_left > 0.0
    if armed:   # tell: the blast radius is outlined
        draw_arc(center, radius, 0.0, TAU, 48, Color(1.0, 0.3, 0.3, 0.45), 2.0)
    var flash := armed and sin(_time * (10.0 + (p_float("fuse", 1.6) - _fuse_left) * 18.0)) > 0.0
    if Art.put_frame(self, "bomb", 1 if flash else 0, 2, Rect2(-20.0, -44.0, 40.0, 48.0)):
        return
    draw_circle(Vector2(0.0, -16.0), 16.0, Color("c63a46") if flash else Color("23243d"))
    draw_arc(Vector2(0.0, -16.0), 16.0, 0.0, TAU, 20, COL_METAL, 2.0)
    draw_line(Vector2(0.0, -32.0), Vector2(6.0, -40.0), Color("c9a86a"), 3.0)
    draw_circle(Vector2(6.0, -40.0), 3.0, Color("ffcf6b") if armed else Color("6b6f99"))
