extends "res://scripts/traps/trap_base.gd"
## Origin: base of the flag pole. Looks like a checkpoint; spikes burst out after "delay".
## Moving away right after touching it is always enough to survive.

var _active := false
var _burst := false
var _hazard: Area2D = null
var _light: Sprite2D = null
var _wave := 0.0


func _build() -> void:
    _light = add_glow(Color(0.35, 0.82, 1.0, 0.45), 70.0, Vector2(20.0, -74.0))
    add_trigger(Rect2(-30.0, -120.0, 60.0, 130.0))
    _hazard = add_hazard_rect(Rect2(-72.0, -30.0, 144.0, 28.0), false)


func _tick(delta: float) -> void:
    if _light != null:
        _light.visible = _active
    if _active:   # flutters like a real checkpoint
        _wave += delta * 5.0
        queue_redraw()


func _telegraph() -> void:
    _active = true
    queue_redraw()


func _activate() -> void:
    _burst = true
    set_hazard_enabled(_hazard, true)
    play_near("spike")
    queue_redraw()
    after(0.4, func() -> void:
        _burst = false
        set_hazard_enabled(_hazard, false)
        queue_redraw()
    )


func _on_reset() -> void:
    _active = false
    _burst = false
    set_hazard_enabled(_hazard, false)


func _draw() -> void:
    var c := Color("5ad1ff") if _active else Color("6b6f99")
    draw_line(Vector2(0.0, 0.0), Vector2(0.0, -90.0), c, 5.0)
    if not Art.put_frame(self, "flag", int(_wave) % 2 if _active else 0, 2, Rect2(1.0, -92.0, 48.0, 36.0), c):
        draw_colored_polygon(PackedVector2Array([Vector2(0.0, -90.0), Vector2(46.0, -74.0), Vector2(0.0, -58.0)]), c)
    draw_circle(Vector2(0.0, -92.0), 3.0, Color(1.0, 0.3, 0.36, 0.55))   # tell: tiny red dot
    if _burst:
        draw_spikes(5, 34.0, GameData.danger_color(COL_DANGER), Vector2(-80.0, 0.0))
