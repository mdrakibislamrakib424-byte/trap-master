extends "res://scripts/bosses/boss_base.gd"
## Sand Pharaoh (World 2 boss). Sand winds, a scorpion tail and a burrow strike.
## After the burrow strike he is stunned in front of the arena switch: press it
## while he is stunned and the stone lid drops on him.


func _attack_sand_wind() -> void:
    atk_wind(650.0, 3.0, 1.0, _attack_finished)


func _attack_scorpion_tail() -> void:
    atk_tail(_attack_finished)


func _attack_burrow_strike() -> void:
    atk_burrow(_attack_finished)


func _draw() -> void:
    var gold := Color("d9a82b").lerp(Color.WHITE, _flash)
    var blue := Color("2f5fa8").lerp(Color.WHITE, _flash)
    # scorpion tail behind the body
    var tail_pts := PackedVector2Array([Vector2(_bw * 0.4, -30.0), Vector2(_bw * 0.8, -90.0), Vector2(_bw * 0.85, -190.0), Vector2(_bw * 0.5, -250.0), Vector2(_bw * 0.2, -215.0)])
    draw_polyline(tail_pts, Color("8a6a1c"), 14.0)
    draw_colored_polygon(PackedVector2Array([Vector2(_bw * 0.2, -215.0), Vector2(_bw * 0.12, -190.0), Vector2(_bw * 0.3, -200.0)]), Color("ff4d5e"))
    # body
    draw_colored_polygon(PackedVector2Array([Vector2(-_bw * 0.5, 0.0), Vector2(-_bw * 0.38, -190.0), Vector2(_bw * 0.38, -190.0), Vector2(_bw * 0.5, 0.0)]), gold)
    for i in 5:
        var y: float = -30.0 - i * 34.0
        draw_line(Vector2(-_bw * 0.42 + i * 4.0, y), Vector2(_bw * 0.42 - i * 4.0, y), blue, 8.0)
    # head with the striped headdress
    var hc := Vector2(0.0, -225.0)
    draw_rect(Rect2(hc.x - 50.0, hc.y - 40.0, 100.0, 80.0), gold)
    for i in 5:
        draw_rect(Rect2(hc.x - 50.0 + i * 20.0, hc.y - 40.0, 10.0, 80.0), blue)
    draw_rect(Rect2(hc.x - 34.0, hc.y - 14.0, 68.0, 46.0), Color("e0b58a"))
    draw_boss_eyes(hc + Vector2(0.0, 0.0), 15.0, 7.0, Color("2f5fa8"))
    draw_rect(Rect2(hc.x - 8.0, hc.y + 40.0, 16.0, 32.0), blue)
    if state == S.VULNERABLE:
        for i in 3:
            var ang: float = _time * 4.0 + i * TAU / 3.0
            draw_circle(hc + Vector2(cos(ang) * 52.0, -52.0 + sin(ang) * 10.0), 6.0, Color("ffd43b"))
    draw_switch(Color("8a6a1c"))
    draw_drop(Color("8a8070"))
    draw_weak_point()
    draw_wind_streaks()
