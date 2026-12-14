extends "res://scripts/traps/trap_base.gd"
## Origin: top-left of the slab. Falls when the player walks under it and stays as a solid block.

var _w := 200.0
var _h := 40.0
var _solid: PhysicsBody2D = null
var _hazard: Area2D = null
var _shake := 0.0


func _build() -> void:
    _w = p_float("w", 200.0)
    _h = p_float("h", 40.0)
    _solid = add_solid_rect(Rect2(0.0, 0.0, _w, _h))
    _hazard = add_hazard_rect(Rect2(2.0, 2.0, _w - 4.0, _h - 2.0), false)
    add_trigger(Rect2(-20.0, _h, _w + 40.0, p_float("fall", 260.0)))


func _telegraph() -> void:
    var tw := new_tween()
    tw.tween_method(_set_shake, 0.0, 2.5, 0.04)
    tw.tween_method(_set_shake, 2.5, -2.5, 0.08)
    tw.tween_method(_set_shake, -2.5, 0.0, 0.04)


func _set_shake(v: float) -> void:
    _shake = v
    queue_redraw()


func _activate() -> void:
    _shake = 0.0
    set_solid_enabled(_solid, false)
    set_hazard_enabled(_hazard, true)
    var tw := new_tween()
    tw.tween_property(self, "position:y", _origin.y + p_float("fall", 260.0), p_float("fall_time", 0.32)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
    tw.tween_callback(_landed)


func _landed() -> void:
    set_hazard_enabled(_hazard, false)
    set_solid_enabled(_solid, true)
    play_near("thud")


func _on_reset() -> void:
    _shake = 0.0
    set_solid_enabled(_solid, true)
    set_hazard_enabled(_hazard, false)


func _draw() -> void:
    var o := Vector2(_shake, 0.0)
    draw_block(Rect2(o, Vector2(_w, _h)), false)
    draw_rect(Rect2(o + Vector2(0.0, _h - 6.0), Vector2(_w, 6.0)), theme_top())
    var teeth := int(_w / 24.0)
    draw_set_transform(Vector2(0.0, _h), 0.0, Vector2(1.0, -1.0))
    for i in teeth:   # tell: teeth on the underside
        var x := 6.0 + i * 24.0
        if not Art.put(self, "spike", Rect2(o.x + x, -14.0, 16.0, 14.0)):
            draw_colored_polygon(PackedVector2Array([Vector2(o.x + x, 0.0), Vector2(o.x + x + 8.0, -12.0), Vector2(o.x + x + 16.0, 0.0)]), GameData.danger_color(COL_DANGER))
    draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
