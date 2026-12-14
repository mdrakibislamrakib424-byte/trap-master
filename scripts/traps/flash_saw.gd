extends "res://scripts/traps/trap_base.gd"
## Origin: bottom-left of a hidden floor plate. Stepping on it launches a saw from ahead of the
## player. It is very fast but it can be seen: jump at once, or (next time) jump over the plate.
## Tell: a thin reddish slot with scratches, which glows after it has struck once.
## "speed" (px/s), "reach" (how far ahead it starts), "from" (1 = right, -1 = left, used only
## when the player has no facing).

const RADIUS := 26.0
const PAST := 260.0          # how far it flies beyond the plate before it is gone

var _w := 72.0
var _dir := 1.0
var _saw_x := 0.0
var _flying := false
var _known := false
var _spin := 0.0
var _hazard: Area2D = null


func _build() -> void:
    _w = p_float("w", 72.0)
    _hazard = add_hazard_circle(Vector2(0.0, -RADIUS), RADIUS * 0.85, false)
    add_trigger(Rect2(0.0, -14.0, _w, 14.0))


func _activate() -> void:
    _dir = 1.0 if p_float("from", 1.0) >= 0.0 else -1.0
    var pl := player_node()
    if pl != null:
        var facing: Variant = pl.get("_facing")
        if facing != null and float(facing) != 0.0:
            _dir = signf(float(facing))      # always comes from where the player is heading
    _saw_x = _w * 0.5 + p_float("reach", 440.0) * _dir
    _flying = true
    _known = true
    _move_hazard()
    set_hazard_enabled(_hazard, true)
    play_near("saw")
    play_near("whoosh")


func _move_hazard() -> void:
    if _hazard != null and is_instance_valid(_hazard):
        _hazard.position = Vector2(_saw_x, -RADIUS)


func _tick(delta: float) -> void:
    if _flying:
        _spin += delta * 30.0 * -_dir
        _saw_x -= p_float("speed", 1000.0) * delta * _dir
        _move_hazard()
        if (_saw_x - _w * 0.5) * _dir < -PAST:
            _flying = false
            set_hazard_enabled(_hazard, false)
    queue_redraw()


func _on_reset() -> void:
    _flying = false
    set_hazard_enabled(_hazard, false)
    queue_redraw()


func _draw() -> void:
    var slot := Color(0.95, 0.2, 0.25, 0.9) if _known else Color(0.6, 0.15, 0.18, 0.55)
    draw_rect(Rect2(0.0, -3.0, _w, 3.0), slot)
    for i in 3:   # tell: scratches left by the blade
        var x := 8.0 + i * (_w - 16.0) / 2.0
        draw_line(Vector2(x - 6.0, 4.0), Vector2(x + 4.0, 14.0), slot, 2.0)
    if not _flying:
        return
    var c := Vector2(_saw_x, -RADIUS)
    for i in 3:   # speed lines behind the blade
        var y := c.y - 14.0 + i * 14.0
        draw_line(Vector2(c.x + RADIUS * _dir, y), Vector2(c.x + (RADIUS + 46.0 - i * 8.0) * _dir, y), Color(1.0, 1.0, 1.0, 0.55), 3.0)
    if Art.tex("saw") != null:
        draw_set_transform(c, _spin, Vector2.ONE)
        Art.put_frame(self, "saw", 0, 4, Rect2(-RADIUS, -RADIUS, RADIUS * 2.0, RADIUS * 2.0))
        draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
        draw_arc(c, RADIUS, 0.0, TAU, 32, GameData.danger_color(COL_DANGER), 2.0)
        return
    var pts := PackedVector2Array()
    for i in 24:
        var ang := i * TAU / 24.0 + _spin
        var r := RADIUS if i % 2 == 0 else RADIUS * 0.72
        pts.append(c + Vector2(cos(ang), sin(ang)) * r)
    draw_colored_polygon(pts, COL_METAL)
    draw_arc(c, RADIUS, 0.0, TAU, 32, GameData.danger_color(COL_DANGER), 2.0)
    draw_circle(c, 8.0, Color(0.16, 0.18, 0.32))
