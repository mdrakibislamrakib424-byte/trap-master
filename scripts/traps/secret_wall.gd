extends "res://scripts/traps/trap_base.gd"
## Origin: top-left. Looks like a solid block of the level, but the player can walk through it.
## It hides a secret room. Once found it stays slightly transparent (it is not reset on respawn).

var _w := 64.0
var _h := 64.0
var _alpha := 1.0
var _revealed := false


func _build() -> void:
    _w = p_float("w", 64.0)
    _h = p_float("h", 64.0)
    add_zone(Rect2(0.0, 0.0, _w, _h), _enter, _exit)


func _enter(_body: Node2D) -> void:
    if _revealed:
        return
    _revealed = true
    play_near(p_str("sfx_trigger", "secret"))
    new_tween().tween_method(_set_alpha, 1.0, 0.3, 0.25)


func _exit(_body: Node2D) -> void:
    pass


func _set_alpha(v: float) -> void:
    _alpha = v
    queue_redraw()


func _on_reset() -> void:
    _alpha = 0.3 if _revealed else 1.0


func _draw() -> void:
    draw_rect(Rect2(0.0, 0.0, _w, _h), Color(theme_fill(), _alpha))
    # tell: a slightly different shade inside the block
    draw_rect(Rect2(3.0, 3.0, _w - 6.0, _h - 6.0), Color(1, 1, 1, 0.05 * _alpha))
