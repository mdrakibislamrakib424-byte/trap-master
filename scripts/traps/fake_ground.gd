extends "res://scripts/traps/trap_base.gd"
## Origin: top-left of the tile. Looks like floor, crumbles shortly after being stepped on.

var _w := 120.0
var _h := 40.0
var _solid: PhysicsBody2D = null
var _shake := 0.0


func _build() -> void:
    _w = p_float("w", 120.0)
    _h = p_float("h", 40.0)
    _solid = add_solid_rect(Rect2(0.0, 0.0, _w, _h))
    add_trigger(Rect2(6.0, -14.0, _w - 12.0, 18.0))


func _telegraph() -> void:
    var tw := new_tween()
    tw.tween_method(_set_shake, 0.0, 3.0, 0.05)
    tw.tween_method(_set_shake, 3.0, -3.0, 0.1)
    tw.tween_method(_set_shake, -3.0, 0.0, 0.05)


func _set_shake(v: float) -> void:
    _shake = v
    queue_redraw()


func _activate() -> void:
    _shake = 0.0
    set_solid_enabled(_solid, false)
    var tw := new_tween()
    tw.set_parallel(true)
    tw.tween_property(self, "position:y", _origin.y + 360.0, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
    tw.tween_property(self, "modulate:a", 0.0, 0.6)


func _on_reset() -> void:
    _shake = 0.0
    set_solid_enabled(_solid, true)


func _draw() -> void:
    var o := Vector2(_shake, 0.0)
    draw_rect(Rect2(o, Vector2(_w, _h)), theme_fill())
    draw_rect(Rect2(o, Vector2(_w, 8.0)), theme_top())
    var crack := Color(0, 0, 0, 0.65)   # tell: hairline cracks
    draw_polyline(PackedVector2Array([o + Vector2(_w * 0.30, 0.0), o + Vector2(_w * 0.36, 14.0), o + Vector2(_w * 0.33, 26.0)]), crack, 2.0)
    draw_polyline(PackedVector2Array([o + Vector2(_w * 0.66, 0.0), o + Vector2(_w * 0.60, 12.0), o + Vector2(_w * 0.65, 24.0)]), crack, 2.0)
