extends "res://scripts/bosses/boss_base.gd"
## Root Golem (World 1 boss). Raises its fists, slams the floor (jumpable shockwaves),
## calls rocks and sweeps a low vine. After a slam its fists are stuck in the floor,
## the head sinks and can be stomped.

var _arm: float = 0.0     # 0 = hanging, 1 = raised, negative = fists in the floor


func _boss_reset() -> void:
    _arm = 0.0


func _on_vulnerable_end() -> void:
    anim().tween_property(self, "_arm", 0.0, 0.4)


func _attack_ground_slam() -> void:
    _slam(_attack_finished)


func _attack_slam_rain() -> void:
    _slam(_rain_after_slam)


func _rain_after_slam() -> void:
    anim().tween_property(self, "_arm", 0.0, 0.3)
    atk_rain("rock", 3, 0.9, _attack_finished)


func _attack_rock_rain() -> void:
    anim().tween_property(self, "_arm", 0.0, 0.3)
    atk_rain("rock", 3, 0.9, _attack_finished)


func _attack_vine_sweep() -> void:
    anim().tween_property(self, "_arm", 0.0, 0.3)
    atk_wave(wave_starts_wall(-side_to_player()), 0.8, 360.0, 30.0, Color("4f9d3a"), "wave", _attack_finished, true)


func _slam(done: Callable) -> void:
    var t: float = begin_tele(0.9)
    anim().tween_property(self, "_arm", 1.0, t)
    bafter(t, _slam_hit.bind(done))


func _slam_hit(done: Callable) -> void:
    anim().tween_property(self, "_arm", -0.25, 0.12)
    play_near("thud")
    _wave_fire(wave_starts_both(), 300.0, 40.0, Color("7d9a4a"), "wave", done, false)


func _draw() -> void:
    var wr := Rect2(_weak_rect.position + Vector2(0.0, _slump), _weak_rect.size)
    var top: float = wr.end.y
    var stone := Color("6b7a5a").lerp(Color.WHITE, _flash)
    draw_rect(Rect2(-_bw * 0.5, top, _bw, -top), stone)
    draw_rect(Rect2(-_bw * 0.5, top, _bw, 22.0), Color("4f7a35").lerp(Color.WHITE, _flash))
    for i in 4:
        draw_line(Vector2(-_bw * 0.5 + 30.0 + i * 50.0, top + 30.0), Vector2(-_bw * 0.5 + 18.0 + i * 50.0, top + 90.0), Color("4a5640"), 4.0)
    draw_rect(wr, stone.lightened(0.08))
    draw_rect(wr, Color("3e4a34"), false, 3.0)
    draw_colored_polygon(PackedVector2Array([wr.position + Vector2(10.0, 0.0), wr.position + Vector2(30.0, -22.0), wr.position + Vector2(52.0, 0.0)]), Color("4f7a35"))
    draw_colored_polygon(PackedVector2Array([wr.position + Vector2(wr.size.x - 52.0, 0.0), wr.position + Vector2(wr.size.x - 30.0, -26.0), wr.position + Vector2(wr.size.x - 10.0, 0.0)]), Color("4f7a35"))
    draw_boss_eyes(wr.get_center() + Vector2(0.0, 4.0), 26.0, 8.0, Color("ffb703"))
    var a: float = clampf(_arm, -0.25, 1.0)
    for sx in [-1.0, 1.0]:
        var sh := Vector2(sx * _bw * 0.5, top + 40.0)
        var hand := Vector2(sh.x + sx * 62.0, minf(lerpf(sh.y + 150.0, sh.y - 130.0, a), -16.0))
        draw_line(sh, hand, stone.darkened(0.15), 36.0)
        draw_circle(hand, 30.0, stone.darkened(0.05))
        draw_circle(hand, 30.0, Color("3e4a34"), false, 3.0)
    draw_weak_point()
