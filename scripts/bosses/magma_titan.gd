extends "res://scripts/bosses/boss_base.gd"
## Magma Titan (World 3 boss). Fire breath along the floor (platforms are safe),
## lava geysers and meteors. After the fire breath it kneels: stomp the head.

var _mouth: float = 0.0


func _boss_reset() -> void:
    _mouth = 0.0


func _boss_tick(delta: float) -> void:
    if state == S.TELEGRAPH and _cur_attack == "fire_breath":
        _mouth = move_toward(_mouth, 1.0, delta * 1.3)
    elif state != S.ATTACK:
        _mouth = move_toward(_mouth, 0.0, delta * 2.0)


func _attack_fire_breath() -> void:
    atk_beam(1.0, 0.55, _attack_finished)


func _attack_lava_geyser() -> void:
    atk_geyser(3 + (1 if phase_idx >= 2 else 0), 0.9, _attack_finished)


func _attack_meteor_drop() -> void:
    atk_rain("meteor", 3, 0.9, _attack_finished)


func _draw() -> void:
    var wr := Rect2(_weak_rect.position + Vector2(0.0, _slump), _weak_rect.size)
    var top: float = wr.end.y
    var rock := Color("4a2c2a").lerp(Color.WHITE, _flash)
    draw_rect(Rect2(-_bw * 0.5, top, _bw, -top), rock)
    for i in 5:
        var y: float = top + 40.0 + i * 52.0
        var glow: float = 0.6 + 0.4 * sin(_time * 3.0 + i)
        draw_line(Vector2(-_bw * 0.4, y), Vector2(-_bw * 0.1 + i * 12.0, y + 24.0), Color(1.0, 0.5, 0.1, glow), 5.0)
        draw_line(Vector2(_bw * 0.4, y + 14.0), Vector2(_bw * 0.1 - i * 12.0, y + 36.0), Color(1.0, 0.5, 0.1, glow), 5.0)
    for sx in [-1.0, 1.0]:
        draw_circle(Vector2(sx * (_bw * 0.5 + 6.0), top + 36.0), 40.0, rock.lightened(0.08))
        draw_rect(Rect2(sx * (_bw * 0.5 + 6.0) - 22.0, top + 36.0, 44.0, 110.0), rock)
    draw_rect(wr, rock.lightened(0.1))
    draw_rect(wr, Color("2a1614"), false, 3.0)
    for i in 3:
        draw_colored_polygon(PackedVector2Array([wr.position + Vector2(20.0 + i * 70.0, 0.0), wr.position + Vector2(40.0 + i * 70.0, -26.0), wr.position + Vector2(60.0 + i * 70.0, 0.0)]), Color("ff6a1a"))
    draw_boss_eyes(wr.get_center() + Vector2(0.0, -4.0), 34.0, 9.0, Color("ff3b1f"))
    var mouth := Rect2(wr.get_center().x - 34.0, wr.end.y - 18.0, 68.0, 12.0 + 22.0 * _mouth)
    draw_rect(mouth, Color(1.0, 0.45 + 0.45 * _mouth, 0.1))
    draw_weak_point()
