extends "res://scripts/bosses/boss_base.gd"
## Frost Queen (World 4 boss). Ice floor, icicles, a freezing wave and a short
## gravity flip. After the freeze wave she is stunned: press the switch and the ice
## chandelier crashes onto her.


func _attack_ice_floor() -> void:
    atk_ice(5.0, 1.0, true, _attack_finished)


func _attack_icicle_rain() -> void:
    atk_rain("icicle", 3, 0.9, _attack_finished)


func _attack_freeze_wave() -> void:
    atk_wave(wave_starts_wall(-side_to_player()), 0.9, 330.0, 40.0, Color("a5d8ff"), "wave", _attack_finished, true)


func _attack_gravity_flip() -> void:
    atk_flip(1.5, 1.0, _attack_finished)


func _draw() -> void:
    var ice := Color("9fd8ff").lerp(Color.WHITE, _flash)
    var deep := Color("3a7bd5").lerp(Color.WHITE, _flash)
    # dress
    draw_colored_polygon(PackedVector2Array([Vector2(-_bw * 0.5, 0.0), Vector2(-_bw * 0.2, -200.0), Vector2(_bw * 0.2, -200.0), Vector2(_bw * 0.5, 0.0)]), deep)
    draw_colored_polygon(PackedVector2Array([Vector2(-_bw * 0.38, 0.0), Vector2(0.0, -190.0), Vector2(_bw * 0.38, 0.0)]), ice)
    # arms
    draw_line(Vector2(-_bw * 0.2, -180.0), Vector2(-_bw * 0.55, -120.0), ice, 16.0)
    draw_line(Vector2(_bw * 0.2, -180.0), Vector2(_bw * 0.55, -120.0), ice, 16.0)
    # head and crown
    var hc := Vector2(0.0, -235.0)
    draw_circle(hc, 44.0, Color("e7f5ff"))
    draw_boss_eyes(hc + Vector2(0.0, 2.0), 16.0, 7.0, Color("1c7ed6"))
    for i in 5:
        var cx: float = hc.x - 40.0 + i * 20.0
        draw_colored_polygon(PackedVector2Array([Vector2(cx - 10.0, hc.y - 34.0), Vector2(cx, hc.y - 70.0 - (i % 2) * 14.0), Vector2(cx + 10.0, hc.y - 34.0)]), Color("74c0fc"))
    if state == S.VULNERABLE:
        for i in 3:
            var ang: float = _time * 4.0 + i * TAU / 3.0
            draw_circle(hc + Vector2(cos(ang) * 56.0, -62.0 + sin(ang) * 10.0), 6.0, Color.WHITE)
    draw_switch(Color("5aa9e6"))
    draw_drop(Color("a5d8ff"))
    draw_weak_point()
    draw_ice_floor()
    draw_flip_hint()
