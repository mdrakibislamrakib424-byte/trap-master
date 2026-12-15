extends "res://scripts/traps/trap_base.gd"
## One cell of floor that drops away just after it is stepped on. Origin: top-left of the cell.

const RoomArt = preload("res://scripts/levels/room/room_art.gd")
const MazeTheme = preload("res://scripts/levels/room/maze_theme.gd")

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
    var world := int(p_str("theme", "0"))
    var art := MazeTheme.tex(world, "wall")
    if art != null:
        texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
        var c := int(floorf(position.x / 48.0))
        var r := int(floorf(position.y / 48.0))
        var tile := art.get_width() / 4.0
        draw_texture_rect_region(art, Rect2(0.0, 0.0, 48.0, 48.0),
                Rect2(posmod(c, 4) * tile, posmod(r, 4) * tile, tile, tile))
        RoomArt.draw_trim(self, world, Vector2.ZERO, c, p_str("open_above", "1") == "1", p_str("open_below", "0") == "1")
        wall = Color(0.0, 0.0, 0.0, 0.9)
    else:
        draw_rect(Rect2(0.0, 0.0, 48.0, 48.0), wall)
        draw_rect(Rect2(0.0, 0.0, 48.0, 6.0), Color.html(p_str("top", "#c4512f")))
    draw_polyline(PackedVector2Array([Vector2(16.0, 6.0), Vector2(22.0, 18.0), Vector2(18.0, 30.0)]), wall.darkened(0.5), 2.0)   # tell
