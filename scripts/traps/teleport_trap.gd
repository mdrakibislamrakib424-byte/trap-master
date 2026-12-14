extends "res://scripts/traps/trap_base.gd"
## Origin: bottom-centre of the portal. Sends the player to origin + "target".

var _spin := 0.0


func _build() -> void:
    add_glow(Color(0.65, 0.3, 1.0, 0.45), 70.0, Vector2(0.0, -43.0))
    var h := p_float("h", 86.0)
    add_trigger(Rect2(-30.0, -h, 60.0, h + 4.0))


func _activate() -> void:
    var pl := player_node()
    if pl != null:
        pl.teleport(to_global(p_vec("target", Vector2(-420.0, 0.0))))


func _tick(delta: float) -> void:
    _spin += 3.0 * delta
    queue_redraw()


func _draw() -> void:
    var tall := p_float("h", 86.0)
    draw_set_transform(Vector2(0.0, -tall / 2.0), 0.0, Vector2(0.55, tall / 86.0))
    for i in 4:
        var r := 40.0 - i * 9.0
        var col := Color(0.7, 0.35, 1.0, 0.25 + 0.15 * i)
        draw_arc(Vector2.ZERO, r, _spin * (1.0 + i * 0.3), _spin * (1.0 + i * 0.3) + TAU * 0.8, 24, col, 4.0)
    draw_circle(Vector2.ZERO, 6.0, Color(0.9, 0.7, 1.0, 0.6))
    draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
