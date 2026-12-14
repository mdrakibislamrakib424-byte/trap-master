extends "res://scripts/traps/trap_base.gd"
## Hidden spikes of one cell: nothing shows until the player comes near, then they shoot up.
## The maps put them in the same row as visible spikes. Origin: top-left of the cell.

const RoomArt = preload("res://scripts/levels/room/room_art.gd")

var _rise := 0.0
var _hazard: Area2D = null


func _build() -> void:
    _hazard = add_hazard_rect(Rect2(8.0, 26.0, 32.0, 22.0), false)
    add_trigger(Rect2(-46.0, -100.0, 140.0, 150.0))


func _activate() -> void:
    play_near("spike")


func _tick(delta: float) -> void:
    if triggered and _rise < 1.0:
        _rise = minf(_rise + delta * 12.0, 1.0)
        if _rise >= 0.7:
            set_hazard_enabled(_hazard, true)
        queue_redraw()


func _on_reset() -> void:
    _rise = 0.0
    set_hazard_enabled(_hazard, false)


func _draw() -> void:
    draw_rect(Rect2(4.0, 46.0, 40.0, 2.0), Color(0.0, 0.0, 0.0, 0.35))   # tell: a thin seam
    RoomArt.draw_spike_cell(self, Vector2.ZERO, "^", Color.html(p_str("spike", "#5c160e")), _rise)
