extends "res://scripts/traps/trap_base.gd"
## Origin: bottom-left. Invisible spikes. Once they have killed the player they stay visible.

var _count := 4
var _revealed := false


func _build() -> void:
    _count = p_int("count", 4)
    add_hazard_rect(Rect2(6.0, -26.0, _count * 32.0 - 12.0, 24.0), true)


func _on_hit(_body: Node) -> void:
    if p_bool("reveal_on_hit", true) and not _revealed:
        _revealed = true
        queue_redraw()


func _tick(_delta: float) -> void:
    if not _revealed:
        queue_redraw()


func _draw() -> void:
    if _revealed:
        draw_spikes(_count, 34.0)
    else:   # tell: a faint shimmer
        var a := 0.03 + 0.03 * sin(_time * 3.0)
        draw_rect(Rect2(0.0, -34.0, _count * 32.0, 34.0), Color(1, 1, 1, a))
