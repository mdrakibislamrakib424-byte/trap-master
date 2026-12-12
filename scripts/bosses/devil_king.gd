extends "res://scripts/bosses/boss_base.gd"
## Devil King (World 5, final boss). Uses the moves of all other bosses and adds
## clone_swap: three identical Devil Kings appear, only the real one (faint red
## glow around its eyes) can be stomped, and only while it is vulnerable.

const SLOTS := [-520.0, 0.0, 520.0]

var _slot_x: float = 0.0


func _boss_reset() -> void:
    _slot_x = 0.0


func _on_vulnerable_end() -> void:
    _slot_x = 0.0
    position.x = _origin.x
    modulate.a = 0.0
    anim().tween_property(self, "modulate:a", 1.0, 0.3)


func _attack_dk_rain() -> void:
    atk_rain("rock", 3, 0.9, _attack_finished)


func _attack_dk_wave() -> void:
    atk_wave(wave_starts_wall(-side_to_player()), 0.8, 340.0, 40.0, Color("c2255c"), "wave", _attack_finished, true)


func _attack_dk_tail() -> void:
    atk_tail(_attack_finished)


func _attack_dk_geyser() -> void:
    atk_geyser(4, 0.9, _attack_finished)


func _attack_dk_fire() -> void:
    atk_beam(0.9, 0.55, _attack_finished)


func _attack_dk_meteor() -> void:
    atk_rain("meteor", 3, 0.9, _attack_finished)


func _attack_dk_wind() -> void:
    atk_wind(700.0, 3.0, 0.9, _attack_finished)


func _attack_dk_flip() -> void:
    atk_flip(1.5, 1.0, _attack_finished)


func _attack_dk_ice() -> void:
    atk_rain("icicle", 3, 0.9, _noop)
    atk_ice(4.0, 1.0, false, _attack_finished)


func _attack_clone_swap() -> void:
    var t: float = begin_tele(0.9)
    var real: int = _rng.randi() % 3
    _slot_x = float(SLOTS[real])
    _hidden = true
    anim().tween_property(self, "modulate:a", 0.0, 0.25)
    for i in 3:
        var is_real: bool = i == real
        var active: float = 0.01 if is_real else _vuln_time + 0.3
        zone(Vector2(float(SLOTS[i]), 0.0), Rect2(-_bw * 0.5, -_bh, _bw, _bh), t, active, Color("b34bff"), "clone", Vector2.ZERO, "teleport", not is_real)
    bafter(t, _clone_appear)


func _clone_appear() -> void:
    position.x = _origin.x + _slot_x
    _hidden = false
    modulate.a = 0.0
    anim().tween_property(self, "modulate:a", 1.0, 0.15)
    begin_active()
    _attack_finished()


func _draw() -> void:
    var wr := Rect2(_weak_rect.position + Vector2(0.0, _slump), _weak_rect.size)
    var top: float = wr.end.y
    var body := Color("2a0d40").lerp(Color.WHITE, _flash)
    draw_rect(Rect2(-_bw * 0.5, top, _bw, -top), body)
    draw_rect(Rect2(-_bw * 0.5, top, _bw, -top), Color(0.75, 0.3, 1.0, 0.9), false, 3.0)
    draw_rect(wr, body)
    draw_rect(wr, Color(0.75, 0.3, 1.0, 0.9), false, 3.0)
    var ec: Vector2 = wr.get_center() + Vector2(0.0, wr.size.y * 0.1)
    var glow: float = 0.18 + 0.1 * sin(_time * 5.0)
    draw_circle(ec + Vector2(-16.0, 0.0), 14.0, Color(1.0, 0.1, 0.1, glow))
    draw_circle(ec + Vector2(16.0, 0.0), 14.0, Color(1.0, 0.1, 0.1, glow))
    draw_circle(ec + Vector2(-16.0, 0.0), 7.0, Color(1.0, 0.85, 0.2))
    draw_circle(ec + Vector2(16.0, 0.0), 7.0, Color(1.0, 0.85, 0.2))
    for i in 3:
        var cx: float = wr.get_center().x - 40.0 + i * 40.0
        draw_colored_polygon(PackedVector2Array([Vector2(cx - 14.0, wr.position.y), Vector2(cx, wr.position.y - 26.0), Vector2(cx + 14.0, wr.position.y)]), Color(0.95, 0.75, 0.15))
    draw_weak_point()
    draw_wind_streaks()
    draw_ice_floor()
    draw_flip_hint()
