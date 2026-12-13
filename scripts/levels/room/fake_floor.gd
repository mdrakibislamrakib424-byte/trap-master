extends "res://scripts/traps/trap_base.gd"
## One cell of floor that drops away just after it is stepped on. Origin: top-left of the cell.

var _solid: PhysicsBody2D = null
var _gone := false


func _build() -> void:
    _solid = add_solid_rect(Rect2(0.0, 0.0, 48.0, 48.0))
    add_trigger(Rect2(2.0, -8.0, 44.0, 8.0))


func _activate() -> void:
    after(0.14, func() -> void:
        _gone = true
        set_solid_enabled(_solid, false)
        play_near("thud")
        queue_redraw()
    )


func _on_reset() -> void:
    _gone = false
    set_solid_enabled(_solid, true)


func _draw() -> void:
    if _gone:
        return
    var wall := Color.html(p_str("fill", "#8f2a1c"))
    draw_rect(Rect2(0.0, 0.0, 48.0, 48.0), wall)
    draw_rect(Rect2(0.0, 0.0, 48.0, 6.0), Color.html(p_str("top", "#c4512f")))
    draw_polyline(PackedVector2Array([Vector2(16.0, 6.0), Vector2(22.0, 18.0), Vector2(18.0, 30.0)]), wall.darkened(0.5), 2.0)   # tell
