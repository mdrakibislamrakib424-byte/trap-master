extends "res://scripts/traps/trap_base.gd"
## Origin: bottom-left of a hidden floor plate. Stepping on it makes a saw cross the screen
## at 70000 px/s, far too fast to react to. The way past is to know the spot and jump over
## the plate. Tell: a thin reddish slot with scratches, which glows after it has struck once.

const SAW_SPEED := 70000.0
const REACH := 900.0
const STREAK_TIME := 0.35

var _w := 72.0
var _streak := 0.0
var _saw_x := REACH
var _known := false


func _build() -> void:
    _w = p_float("w", 72.0)
    add_trigger(Rect2(0.0, -14.0, _w, 14.0))


func _activate() -> void:
    _streak = STREAK_TIME
    _saw_x = REACH
    _known = true
    AudioManager.play_sfx("saw")
    AudioManager.play_sfx("whoosh")
    # The hit is applied directly: at this speed a moving hitbox would skip over the player.
    var pl := player_node()
    if pl != null:
        pl.hurt(trap_id)
    queue_redraw()


func _tick(delta: float) -> void:
    if _streak > 0.0:
        _streak -= delta
        _saw_x = maxf(_saw_x - SAW_SPEED * delta, -REACH)
    queue_redraw()


func _on_reset() -> void:
    _streak = 0.0
    _saw_x = REACH


func _draw() -> void:
    var slot := Color(0.95, 0.2, 0.25, 0.9) if _known else Color(0.6, 0.15, 0.18, 0.55)
    draw_rect(Rect2(0.0, -3.0, _w, 3.0), slot)
    for i in 4:   # tell: scratches left by the blade
        var x := 8.0 + i * (_w - 16.0) / 3.0
        draw_line(Vector2(x - 6.0, 4.0), Vector2(x + 4.0, 14.0), slot, 2.0)
    if _streak <= 0.0:
        return
    var a := clampf(_streak / STREAK_TIME, 0.0, 1.0)
    var cy := -28.0
    draw_rect(Rect2(-REACH, cy - 14.0, REACH * 2.0, 28.0), Color(1.0, 0.25, 0.3, 0.35 * a))
    draw_rect(Rect2(-REACH, cy - 3.0, REACH * 2.0, 6.0), Color(1.0, 1.0, 1.0, 0.9 * a))
    # the blade stays visible for a moment where it cut, so the player can see what hit them
    var bx := clampf(_saw_x, _w * 0.5, REACH)
    if Art.tex("saw") != null:
        draw_set_transform(Vector2(bx, cy), _streak * 40.0, Vector2.ONE)
        Art.put_frame(self, "saw", 0, 4, Rect2(-54.0, -54.0, 108.0, 108.0), Color(1.0, 1.0, 1.0, a))
        draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
        return
    var pts := PackedVector2Array()
    for i in 32:
        var ang := i * TAU / 32.0 + _streak * 40.0
        var r := 54.0 if i % 2 == 0 else 38.0
        pts.append(Vector2(bx, cy) + Vector2(cos(ang), sin(ang)) * r)
    draw_colored_polygon(pts, Color(COL_METAL, a))
    draw_circle(Vector2(bx, cy), 14.0, Color(0.16, 0.18, 0.32, a))
