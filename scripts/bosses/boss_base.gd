extends "res://scripts/traps/trap_base.gd"
## Shared boss logic (Phase 8). A boss is a trap_base, so a respawn resets it.
## Flow: WAITING -> INTRO -> (IDLE -> attack -> [VULNERABLE]) loop -> PHASE_CHANGE -> DEFEATED.
## Subclasses implement `_attack_<id>()` methods (they call `_attack_finished()` when
## done), drawing in `_draw()`, and the hooks `_boss_tick`, `_boss_reset`,
## `_on_phase_start`, `_on_vulnerable_end`. Origin: bottom-centre on the arena floor.

signal defeated(reward: Dictionary)
signal hp_changed(hp: int, max_hp: int)

const BossHud = preload("res://scripts/bosses/boss_hud.gd")
const BossZone = preload("res://scripts/bosses/boss_attacks.gd")
const BossFactory = preload("res://scripts/bosses/boss_factory.gd")
const ProjectileScript = preload("res://scripts/enemies/projectile.gd")

const MIN_TELE := 0.7
const GAP_MIN := 0.9
const GRACE := 1.0
const INTRO_TIME := 1.6
const STATE_NAMES := ["WAITING", "INTRO", "IDLE", "TELEGRAPH", "ATTACK", "RECOVERY", "VULNERABLE", "PHASE CHANGE", "DEFEATED"]

enum S { WAITING, INTRO, IDLE, TELEGRAPH, ATTACK, RECOVERY, VULNERABLE, PHASE_CHANGE, DEFEATED }

var state: int = S.WAITING
var hp: int = 3
var hp_max: int = 3
var phase_idx: int = 0

var _bw: float = 220.0
var _bh: float = 260.0
var _phases: Array = []
var _phase_hp: int = 3
var _speed: float = 1.0
var _gap: float = 1.6
var _attack_i: int = 0
var _cur_attack: String = ""
var _seq: int = 0
var _rng := RandomNumberGenerator.new()

var _arena_l: float = -640.0
var _arena_r: float = 640.0
var _origin_g: Vector2 = Vector2.ZERO

var _weak: Dictionary = {}
var _weak_type: String = "stomp"
var _weak_rect: Rect2 = Rect2(-60.0, -270.0, 120.0, 50.0)
var _slump_max: float = 0.0
var _slump: float = 0.0
var _vuln_time: float = 2.5
var _vuln_left: float = 0.0
var _vuln_after: Array = []
var _final_tele: float = MIN_TELE

var _body_hazard: Area2D = null
var _body_shape: RectangleShape2D = null
var _shape_top: float = -9999.0
var _weak_area: Area2D = null
var _switch_area: Area2D = null
var _switch_pos: Vector2 = Vector2.ZERO
var _switch_down: bool = false
var _drop_pos: Vector2 = Vector2(0.0, -470.0)
var _drop_kind: String = "lid"
var _drop_y: float = 0.0
var _dropping: bool = false

var _hud: Node = null
var _player: CharacterBody2D = null
var _grace_until: float = 0.0
var _flash: float = 0.0
var _hidden: bool = false
var _intro_done: bool = false
var _defeat_done: bool = false
var _music_started: bool = false
var _prev_music: String = ""

var _anim_tw: Tween = null
var _slump_tw: Tween = null
var _drop_tw: Tween = null
var _shake_tw: Tween = null
var _def_tw: Tween = null

# visual flags set by the attack primitives, drawn by the subclasses
var _wind_dir: float = 0.0
var _ice_on: bool = false
var _flip_on: bool = false


func _build() -> void:
    add_to_group("bosses")
    _bw = p_float("w", 220.0)
    _bh = p_float("h", 260.0)
    hp_max = maxi(p_int("hp", 3), 1)
    hp = hp_max
    _phase_hp = hp
    var ph: Variant = data.get("phases", [])
    if ph is Array:
        _phases = ph
    var ar: Variant = data.get("arena", {})
    if ar is Dictionary:
        _arena_l = float((ar as Dictionary).get("left", -640.0))
        _arena_r = float((ar as Dictionary).get("right", 640.0))
    var wp: Variant = data.get("weak_point", {})
    if wp is Dictionary:
        _weak = wp
    _weak_type = str(_weak.get("type", "stomp"))
    _weak_rect = _rect_of(_weak.get("rect", null), _weak_rect)
    _slump_max = p_float("weak_slump", 0.0)
    _vuln_time = p_float("vulnerable_time", 2.5)
    var va: Variant = data.get("vulnerable_after", [])
    if va is Array:
        _vuln_after = va
    _final_tele = p_float("final_tele_min", MIN_TELE)
    _origin_g = get_parent().to_global(_origin)

    _body_hazard = add_hazard_rect(Rect2(-_bw * 0.5, -_bh, _bw, _bh))
    _body_shape = (_body_hazard.get_child(0) as CollisionShape2D).shape as RectangleShape2D
    _shape_top = -_bh

    if _weak_type == "stomp":
        _weak_area = Area2D.new()
        _weak_area.monitorable = false
        var wcs := CollisionShape2D.new()
        var wsh := RectangleShape2D.new()
        wsh.size = _weak_rect.size
        wcs.shape = wsh
        _weak_area.add_child(wcs)
        _weak_area.position = _weak_rect.get_center()
        add_child(_weak_area)
    else:
        _switch_pos = _vec_of(_weak.get("switch_pos", null), Vector2(-400.0, 0.0))
        _drop_pos = _vec_of(_weak.get("drop_pos", null), _drop_pos)
        _drop_kind = str(_weak.get("drop_kind", "lid"))
        _switch_area = Area2D.new()
        _switch_area.monitorable = false
        var scs := CollisionShape2D.new()
        var ssh := RectangleShape2D.new()
        ssh.size = Vector2(70.0, 24.0)
        scs.shape = ssh
        scs.position = Vector2(0.0, -12.0)
        _switch_area.add_child(scs)
        _switch_area.position = _switch_pos
        add_child(_switch_area)

    _hud = BossHud.new()
    add_child(_hud)
    _hud.call("setup", BossFactory.display_name(trap_id), hp_max, _phases.size())
    _boss_build()


# ------------------------------------------------------------------ small helpers
func _rect_of(v: Variant, fallback: Rect2) -> Rect2:
    if v is Rect2:
        return v
    if v is Array and (v as Array).size() >= 4:
        var a: Array = v
        return Rect2(float(a[0]), float(a[1]), float(a[2]), float(a[3]))
    return fallback


func _vec_of(v: Variant, fallback: Vector2) -> Vector2:
    if v is Vector2:
        return v
    if v is Array and (v as Array).size() >= 2:
        var a: Array = v
        return Vector2(float(a[0]), float(a[1]))
    return fallback


func _now() -> float:
    return float(Time.get_ticks_msec()) / 1000.0


func grace_ok() -> bool:
    return _now() >= _grace_until


func is_defeated() -> bool:
    return state == S.DEFEATED


func debug_text() -> String:
    return "%s   HP %d/%d   PHASE %d/%d   %s" % [BossFactory.display_name(trap_id), hp, hp_max, phase_idx + 1, maxi(_phases.size(), 1), STATE_NAMES[state]]


func px_local() -> float:
    if _player == null:
        return 0.0
    return _player.global_position.x - _origin_g.x


func side_to_player() -> float:
    return -1.0 if px_local() < 0.0 else 1.0


func clamp_x(x: float, margin: float) -> float:
    return clampf(x, _arena_l + margin, _arena_r - margin)


func _in_arena() -> bool:
    var p: Vector2 = _player.global_position - _origin_g
    return p.x > _arena_l and p.x < _arena_r and p.y > -700.0 and p.y < 200.0


func _min_tele() -> float:
    if _phases.size() > 1 and phase_idx == _phases.size() - 1:
        return minf(MIN_TELE, _final_tele)
    return MIN_TELE


## Starts a telegraph and returns its length (never below the fairness minimum).
func begin_tele(base: float) -> float:
    state = S.TELEGRAPH
    return maxf(base / _speed, _min_tele())


func begin_active() -> void:
    state = S.ATTACK


func begin_recovery() -> void:
    state = S.RECOVERY


## Like after(), but also cancelled when a hit, a phase change or a defeat cancels the sequence.
func bafter(seconds: float, fn: Callable) -> void:
    var s: int = _seq
    after(seconds, func() -> void:
        if s == _seq:
            fn.call()
    )


func anim() -> Tween:
    if _anim_tw != null and _anim_tw.is_valid():
        _anim_tw.kill()
    _anim_tw = create_tween()
    return _anim_tw


func _noop() -> void:
    pass


# ------------------------------------------------------------------ spawning
func zone(local_pos: Vector2, rect: Rect2, tele: float, active: float, col: Color, style: String = "block", vel: Vector2 = Vector2.ZERO, sound: String = "", lethal: bool = true) -> Node2D:
    var z: Node2D = BossZone.new()
    z.call("setup", rect, tele, active, col, trap_id, self, vel, style, sound, lethal)
    z.position = _origin + local_pos
    get_parent().add_child(z)
    return z


## A falling object. It flies from local_pos to height to_y in `time` seconds.
func drop(local_pos: Vector2, to_y: float, time: float, style: String, radius: float, col: Color, dx: float = 0.0) -> void:
    var p: Node2D = ProjectileScript.new()
    var vel := Vector2(dx / time, (to_y - local_pos.y) / time)
    p.call("setup", vel, radius, time + 0.15, 0.0, trap_id, self, style, col)
    p.position = _origin + local_pos
    get_parent().add_child(p)


func _clear_spawned() -> void:
    get_tree().call_group("boss_spawn", "queue_free")
    for p in get_tree().get_nodes_in_group("projectiles"):
        if p.get("source") == self:
            p.queue_free()


func shake(strength: float, duration: float) -> void:
    var cam: Camera2D = get_viewport().get_camera_2d()
    if cam == null:
        return
    if not GameData.fx_shake():
        return
    if p_bool("reduce_shake", false):
        strength *= 0.5
    if _shake_tw != null and _shake_tw.is_valid():
        _shake_tw.kill()
    _shake_tw = create_tween()
    var steps: int = maxi(2, int(duration / 0.04))
    for i in steps:
        var k: float = 1.0 - float(i) / float(steps)
        _shake_tw.tween_property(cam, "offset:y", (-strength if i % 2 == 0 else strength) * k, 0.04)
    _shake_tw.tween_property(cam, "offset:y", 0.0, 0.04)


func _restore_cam() -> void:
    if _shake_tw != null and _shake_tw.is_valid():
        _shake_tw.kill()
    var cam: Camera2D = get_viewport().get_camera_2d()
    if cam != null:
        cam.offset.y = 0.0


func _restore_player() -> void:
    _wind_dir = 0.0
    _ice_on = false
    _flip_on = false
    if _player != null and is_instance_valid(_player):
        _player.call("set_wind", Vector2.ZERO)
        _player.call("set_grip", 1.0)
        _player.call("set_gravity_scale", 1.0)


# ------------------------------------------------------------------ main loop
func _can_hurt() -> bool:
    return state >= S.IDLE and state <= S.VULNERABLE and not _hidden and grace_ok()


func _tick(delta: float) -> void:
    if _player == null or not is_instance_valid(_player):
        _player = player_node() as CharacterBody2D
    _flash = maxf(_flash - delta * 3.0, 0.0)
    if state == S.VULNERABLE:
        _vuln_left = maxf(_vuln_left - delta, 0.0)
    _update_hazard_shape()
    if state == S.WAITING:
        if _player != null and _in_arena():
            _start_intro()
    elif state != S.DEFEATED:
        _check_weak()
        _check_switch()
    _boss_tick(delta)
    queue_redraw()


func _update_hazard_shape() -> void:
    var top: float = -_bh
    if state == S.VULNERABLE and _weak_type == "stomp":
        top = minf(maxf(_weak_rect.end.y + _slump, -_bh), -30.0)
    if absf(top - _shape_top) > 0.5:
        _shape_top = top
        _body_shape.size = Vector2(_bw, -top)
        _body_hazard.position = Vector2(0.0, top * 0.5)
    if _weak_area != null:
        _weak_area.position = _weak_rect.get_center() + Vector2(0.0, _slump)


func _check_weak() -> void:
    if _weak_area == null or _player == null or _hidden:
        return
    if not _weak_area.overlaps_body(_player) or not grace_ok():
        return
    if state == S.VULNERABLE:
        var top_y: float = to_global(Vector2(0.0, _weak_rect.position.y + _slump)).y
        if _player.velocity.y > 0.0 and _player.global_position.y <= top_y + 28.0:
            _player.velocity.y = -620.0
            _player.set("air_jumps_left", 1)
            take_hit()
        else:
            _player.call("hurt", trap_id)
    elif state >= S.IDLE and state <= S.RECOVERY:
        _player.call("hurt", trap_id)


func _check_switch() -> void:
    if _switch_area == null or _player == null:
        return
    var on: bool = _switch_area.overlaps_body(_player)
    if on and not _switch_down:
        _switch_down = true
        if state == S.VULNERABLE and not _dropping:
            _drop_object()
        else:
            play_near("thud")
    elif not on:
        _switch_down = false


func _drop_object() -> void:
    _dropping = true
    _drop_y = _drop_pos.y
    play_near("whoosh")
    _drop_tw = create_tween()
    _drop_tw.tween_property(self, "_drop_y", _weak_rect.position.y + 20.0, 0.45).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
    _drop_tw.tween_callback(_drop_landed)


func _drop_landed() -> void:
    _dropping = false
    if state == S.VULNERABLE:
        take_hit()


# ------------------------------------------------------------------ intro and phases
func _start_intro() -> void:
    state = S.INTRO
    _hud.call("show_boss")
    play_near("boss_intro")
    shake(5.0, 0.5)
    var m: String = p_str("music", "")
    if m != "" and ResourceLoader.exists(m):
        _prev_music = AudioManager.current_music()
        AudioManager.play_music(m)
        _music_started = true
    bafter(INTRO_TIME, _start_phase.bind(true))


func _phase_for_hp(h: int) -> int:
    var idx: int = 0
    for i in _phases.size():
        if h <= int((_phases[i] as Dictionary).get("hp_at", hp_max)):
            idx = i
    return idx


func _phase() -> Dictionary:
    if phase_idx < _phases.size():
        return _phases[phase_idx]
    return {}


func _start_phase(first: bool) -> void:
    _intro_done = true
    var idx: int = _phase_for_hp(hp)
    if first or idx != phase_idx:
        phase_idx = idx
        _phase_hp = hp
        _set_checkpoint()
        _hud.call("set_phase", phase_idx + 1)
    var ph: Dictionary = _phase()
    _speed = maxf(float(ph.get("speed", 1.0)), 0.5)
    _gap = float(ph.get("gap", 1.6))
    _attack_i = 0
    _rng.seed = 7919 * (phase_idx + 1)
    state = S.IDLE
    _on_phase_start()
    var wait: float = maxf(GAP_MIN, _gap / _speed) + (0.0 if first else 0.8)
    bafter(wait, _next_attack)


func _set_checkpoint() -> void:
    var cp: Vector2 = _vec_of(_phase().get("checkpoint", null), Vector2(-560.0, 0.0))
    # real levels restart from the beginning, so the boss sets no respawn point there
    if _player != null and get_tree().get_first_node_in_group("lives_level") == null:
        _player.set("spawn_position", get_parent().to_global(_origin + cp))


func _next_attack() -> void:
    if state != S.IDLE:
        return
    var attacks: Array = _phase().get("attacks", [])
    if attacks.is_empty():
        return
    var id: String = str(attacks[_attack_i % attacks.size()])
    _attack_i += 1
    _cur_attack = id
    state = S.ATTACK
    var m: String = "_attack_" + id
    if has_method(m):
        call(m)
    else:
        push_warning("Boss %s has no attack '%s'" % [trap_id, id])
        _attack_finished()


func _attack_finished() -> void:
    if state == S.DEFEATED or state == S.PHASE_CHANGE or state == S.WAITING:
        return
    if _vuln_after.has(_cur_attack):
        _begin_vulnerable()
    else:
        state = S.IDLE
        bafter(maxf(GAP_MIN, _gap / _speed), _next_attack)


func _begin_vulnerable() -> void:
    state = S.VULNERABLE
    _vuln_left = _vuln_time
    _tween_slump(_slump_max, 0.35)
    bafter(_vuln_time, _end_vulnerable)


func _end_vulnerable() -> void:
    if state != S.VULNERABLE:
        return
    state = S.IDLE
    _tween_slump(0.0, 0.3)
    _on_vulnerable_end()
    bafter(maxf(GAP_MIN, _gap / _speed), _next_attack)


func _tween_slump(target: float, time: float) -> void:
    if _slump_tw != null and _slump_tw.is_valid():
        _slump_tw.kill()
    if _slump_max <= 0.0:
        return
    _slump_tw = create_tween()
    _slump_tw.tween_property(self, "_slump", target, time)


func _cancel_sequence() -> void:
    _seq += 1
    _clear_spawned()
    if _anim_tw != null and _anim_tw.is_valid():
        _anim_tw.kill()
    if _drop_tw != null and _drop_tw.is_valid():
        _drop_tw.kill()
    _dropping = false
    _hidden = false
    modulate = Color.WHITE
    _restore_player()


## A hit lands (stomp or switch drop). Only counts while VULNERABLE.
func take_hit() -> void:
    if state != S.VULNERABLE:
        return
    hp -= 1
    hp_changed.emit(hp, hp_max)
    _hud.call("hit", maxi(hp, 0))
    _flash = 1.0
    shake(14.0, 0.4)
    play_near("boss_hit")
    _cancel_sequence()
    _tween_slump(0.0, 0.3)
    if hp <= 0:
        _defeat()
        return
    state = S.PHASE_CHANGE
    var wait: float = 1.2
    if _phase_for_hp(hp) != phase_idx:
        wait = 2.0
        play_near("boss_roar")
        shake(10.0, 0.6)
    bafter(wait, _start_phase.bind(false))


func _defeat() -> void:
    state = S.DEFEATED
    _cancel_sequence()
    _hud.call("hide_boss")
    _restore_music()
    play_near("boss_defeat")
    AudioManager.duck_music(2.4)
    bafter(0.9, AudioManager.play_sfx.bind("victory"))
    shake(18.0, 0.9)
    var burst := CPUParticles2D.new()
    burst.position = Vector2(0.0, -_bh * 0.5)
    burst.amount = 40
    burst.lifetime = 1.0
    burst.one_shot = true
    burst.explosiveness = 1.0
    burst.direction = Vector2.UP
    burst.spread = 180.0
    burst.initial_velocity_min = 180.0
    burst.initial_velocity_max = 480.0
    burst.gravity = Vector2(0.0, 900.0)
    burst.scale_amount_min = 4.0
    burst.scale_amount_max = 8.0
    burst.color = Color("ffd43b")
    burst.emitting = true
    add_child(burst)
    _def_tw = create_tween().set_parallel(true)
    _def_tw.tween_property(self, "scale", Vector2(0.05, 0.05), 1.4).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BACK)
    _def_tw.tween_property(self, "rotation", TAU * 2.0, 1.4)
    _def_tw.tween_property(self, "position:y", _origin.y - 240.0, 1.4)
    _def_tw.chain().tween_callback(_finish_defeat)


func _finish_defeat() -> void:
    visible = false
    if _defeat_done:
        return
    _defeat_done = true
    var rw: Variant = data.get("reward", {})
    defeated.emit(rw if rw is Dictionary else {})


func _restore_music() -> void:
    if not _music_started:
        return
    _music_started = false
    if _prev_music != "":
        AudioManager.play_music(_prev_music)
    else:
        AudioManager.stop_music()


func _exit_tree() -> void:
    _restore_music()


func _on_reset() -> void:
    _seq += 1
    _clear_spawned()
    for t in [_anim_tw, _slump_tw, _drop_tw]:
        if t != null and (t as Tween).is_valid():
            (t as Tween).kill()
    _restore_cam()
    _restore_player()
    _slump = 0.0
    _dropping = false
    _switch_down = false
    _flash = 0.0
    _hidden = false
    _vuln_left = 0.0
    _boss_reset()
    if state == S.DEFEATED:
        if _def_tw != null and _def_tw.is_valid():
            _def_tw.kill()
        scale = Vector2.ONE
        rotation = 0.0
        _finish_defeat()
        return
    # "Restart Level" puts the player outside the arena: the whole fight starts again.
    if _player != null and is_instance_valid(_player) and not _in_arena():
        hp = hp_max
        _phase_hp = hp_max
        phase_idx = 0
        _intro_done = false
        _restore_music()
        _hud.call("set_hp", hp)
    if state == S.WAITING or state == S.INTRO or not _intro_done:
        state = S.WAITING
        _hud.call("hide_boss")
        return
    hp = _phase_hp
    _hud.call("set_hp", hp)
    hp_changed.emit(hp, hp_max)
    _grace_until = _now() + GRACE
    _start_phase(false)


# ------------------------------------------------------------------ hooks for subclasses
func _boss_build() -> void:
    pass


func _boss_tick(_delta: float) -> void:
    pass


func _boss_reset() -> void:
    pass


func _on_phase_start() -> void:
    pass


func _on_vulnerable_end() -> void:
    pass


# ------------------------------------------------------------------ attack primitives
## Floor waves. starts = [[x, dir], ...] in boss-local x. Warning markers show the
## start spots, then the waves travel at `spd` px/s.
func atk_wave(starts: Array, tele: float, spd: float, h: float, col: Color, style: String, done: Callable, wait_travel: bool = true) -> void:
    var t: float = begin_tele(tele)
    for s in starts:
        zone(Vector2(float(s[0]), 0.0), Rect2(-28.0, -h, 56.0, h), t, 0.05, col, "marker", Vector2.ZERO, "", false)
    bafter(t, _wave_fire.bind(starts, spd, h, col, style, done, wait_travel))


func _wave_fire(starts: Array, spd: float, h: float, col: Color, style: String, done: Callable, wait_travel: bool) -> void:
    begin_active()
    var life: float = 0.0
    for s in starts:
        var x: float = float(s[0])
        var d: float = float(s[1])
        var dist: float = (_arena_r - x) if d > 0.0 else (x - _arena_l)
        life = maxf(life, dist / spd + 0.15)
        zone(Vector2(x, 0.0), Rect2(-28.0, -h, 56.0, h), 0.0, dist / spd + 0.1, col, style, Vector2(d * spd, 0.0), "whoosh")
    shake(6.0, 0.25)
    bafter(life if wait_travel else 0.6, done)


func wave_starts_both() -> Array:
    return [[-_bw * 0.5 - 10.0, -1.0], [_bw * 0.5 + 10.0, 1.0]]


## One wave that starts at the wall on the side `from_side` (-1 left, +1 right).
func wave_starts_wall(from_side: float) -> Array:
    var x0: float = (_arena_l + 30.0) if from_side < 0.0 else (_arena_r - 30.0)
    return [[x0, -from_side]]


## Falling objects aimed at the player. kind: rock, icicle or meteor.
func atk_rain(kind: String, count: int, tele: float, done: Callable) -> void:
    var t: float = begin_tele(tele)
    var half: float = float(count - 1) * 100.0
    var cx: float = clampf(px_local(), _arena_l + 70.0 + half, _arena_r - 70.0 - half)
    var radius: float = 24.0
    var col := Color("8c7a6b")
    var dx: float = 0.0
    if kind == "icicle":
        radius = 14.0
        col = Color("a5d8ff")
    elif kind == "meteor":
        radius = 22.0
        col = Color("ff6a1a")
        dx = 160.0
    for i in count:
        var x: float = cx + (float(i) - float(count - 1) * 0.5) * 200.0
        zone(Vector2(x, 0.0), Rect2(-radius - 10.0, -8.0, radius * 2.0 + 20.0, 8.0), t, 0.1, col, "marker", Vector2.ZERO, "", false)
        drop(Vector2(x - dx, -470.0), 0.0, t, kind, radius, col, dx)
    bafter(t + 0.5, done)


## Floor columns that erupt one after another, starting under the player.
func atk_geyser(count: int, tele: float, done: Callable) -> void:
    var t: float = begin_tele(tele)
    var half: float = float(count - 1) * 115.0
    var cx: float = clampf(px_local(), _arena_l + 80.0 + half, _arena_r - 80.0 - half)
    for i in count:
        var x: float = cx + (float(i) - float(count - 1) * 0.5) * 230.0
        zone(Vector2(x, 0.0), Rect2(-45.0, -380.0, 90.0, 380.0), t + i * 0.35, 0.7, Color("ff6a1a"), "column", Vector2.ZERO, "boom")
    bafter(t + float(count) * 0.35 + 0.9, done)


## A low flame beam from the boss towards the player. Platforms are safe.
func atk_beam(tele: float, dur: float, done: Callable) -> void:
    var t: float = begin_tele(tele)
    var side: float = side_to_player()
    var x0: float = side * _bw * 0.45
    var x1: float = _arena_r if side > 0.0 else _arena_l
    var r := Rect2(minf(x0, x1), -64.0, absf(x1 - x0), 64.0)
    zone(Vector2.ZERO, r, t, 0.05, Color("ff9a3c"), "marker", Vector2.ZERO, "", false)
    bafter(t, _beam_fire.bind(r, dur, done))


func _beam_fire(r: Rect2, dur: float, done: Callable) -> void:
    begin_active()
    zone(Vector2.ZERO, r, 0.0, dur, Color("ff6a1a"), "beam", Vector2.ZERO, "laser")
    shake(5.0, dur)
    bafter(dur + 0.3, done)


## Wind that pushes the player sideways, flipping direction halfway.
func atk_wind(power: float, dur: float, tele: float, done: Callable) -> void:
    var t: float = begin_tele(tele)
    var d: float = side_to_player()
    _wind_dir = d * 0.3
    bafter(t, _wind_start.bind(d, power, dur, done))


func _wind_start(d: float, power: float, dur: float, done: Callable) -> void:
    begin_active()
    _wind_dir = d
    _player.call("set_wind", Vector2(d * power, 0.0))
    bafter(dur * 0.5, _wind_flip.bind(-d, power))
    bafter(dur, _wind_end.bind(done))


func _wind_flip(d: float, power: float) -> void:
    _wind_dir = d
    _player.call("set_wind", Vector2(d * power, 0.0))


func _wind_end(done: Callable) -> void:
    _wind_dir = 0.0
    _player.call("set_wind", Vector2.ZERO)
    bafter(0.4, done)


## Slippery floor for `dur` seconds, with one slow wave in the middle.
func atk_ice(dur: float, tele: float, with_wave: bool, done: Callable) -> void:
    var t: float = begin_tele(tele)
    _ice_on = true
    bafter(t, _ice_start.bind(dur, with_wave, done))


func _ice_start(dur: float, with_wave: bool, done: Callable) -> void:
    begin_active()
    _player.call("set_grip", 0.25)
    if with_wave:
        bafter(dur * 0.3, _ice_wave)
    bafter(dur, _ice_end.bind(done))


func _ice_wave() -> void:
    var far: float = -side_to_player()
    atk_wave(wave_starts_wall(far), 0.9, 300.0, 36.0, Color("a5d8ff"), "wave", _noop, false)


func _ice_end(done: Callable) -> void:
    _ice_on = false
    _player.call("set_grip", 1.0)
    bafter(0.4, done)


## Gravity flips for `dur` seconds (the arena ceiling is safe to stand on).
func atk_flip(dur: float, tele: float, done: Callable) -> void:
    var t: float = begin_tele(maxf(tele, 1.0))
    _flip_on = true
    bafter(t, _flip_start.bind(dur, done))


func _flip_start(dur: float, done: Callable) -> void:
    begin_active()
    _player.call("set_gravity_scale", -1.0)
    bafter(dur, _flip_end.bind(done))


func _flip_end(done: Callable) -> void:
    _flip_on = false
    _player.call("set_gravity_scale", 1.0)
    bafter(0.8, done)


## The boss fades out, a mound marks where spikes will erupt under the player,
## then it comes back at its spot.
func atk_burrow(done: Callable) -> void:
    var t: float = begin_tele(0.9)
    var tx: float = clamp_x(px_local(), 80.0)
    _hidden = true
    anim().tween_property(self, "modulate:a", 0.0, 0.35)
    zone(Vector2(tx, 0.0), Rect2(-60.0, -12.0, 120.0, 12.0), t, 0.1, Color("c9a23a"), "marker", Vector2.ZERO, "", false)
    bafter(t, _burrow_erupt.bind(tx, done))


func _burrow_erupt(tx: float, done: Callable) -> void:
    begin_active()
    zone(Vector2(tx, 0.0), Rect2(-60.0, -100.0, 120.0, 100.0), 0.0, 0.55, Color("c9a23a"), "spike", Vector2.ZERO, "spike")
    shake(6.0, 0.3)
    bafter(0.8, _burrow_rise.bind(done))


func _burrow_rise(done: Callable) -> void:
    _hidden = false
    anim().tween_property(self, "modulate:a", 1.0, 0.4)
    begin_recovery()
    bafter(0.5, done)


## A tail slam on the player's spot, then a low sweep from the boss.
func atk_tail(done: Callable) -> void:
    var t: float = begin_tele(0.9)
    var tx: float = clamp_x(px_local(), 70.0)
    zone(Vector2(tx, 0.0), Rect2(-50.0, -10.0, 100.0, 10.0), t, 0.1, Color("a37a1b"), "marker", Vector2.ZERO, "", false)
    bafter(t, _tail_strike.bind(tx, done))


func _tail_strike(tx: float, done: Callable) -> void:
    begin_active()
    zone(Vector2(tx, 0.0), Rect2(-50.0, -270.0, 100.0, 270.0), 0.0, 0.35, Color("a37a1b"), "block", Vector2.ZERO, "thud")
    shake(8.0, 0.3)
    bafter(0.7, _tail_sweep.bind(done))


func _tail_sweep(done: Callable) -> void:
    var side: float = side_to_player()
    atk_wave([[side * (_bw * 0.5 + 10.0), side]], 0.8, 320.0, 36.0, Color("a37a1b"), "wave", done, true)


# ------------------------------------------------------------------ shared drawing helpers
## Boss sprite stretched into `rect`, with a white flash when hit; false if missing.
func draw_part(sprite: String, rect: Rect2) -> bool:
    if not Art.put(self, sprite, rect):
        return false
    if _flash > 0.01:
        Art.put(self, sprite + "_flash", rect, Color(1.0, 1.0, 1.0, clampf(_flash, 0.0, 1.0)))
    return true


func draw_boss_eyes(center: Vector2, gap: float, size: float, col: Color = Color(1.0, 0.9, 0.3)) -> void:
    var blink: bool = fposmod(_time, 3.1) < 0.1 and state != S.VULNERABLE
    for sx in [-1.0, 1.0]:
        var c: Vector2 = center + Vector2(sx * gap, 0.0)
        if blink:
            draw_line(c + Vector2(-size, 0.0), c + Vector2(size, 0.0), Color(0.1, 0.05, 0.05), 3.0)
        else:
            draw_circle(c, size, Color(1.0, 1.0, 0.95))
            draw_circle(c + Vector2(0.0, size * 0.1), size * 0.55, col)
            draw_circle(c + Vector2(0.0, size * 0.1), size * 0.25, Color(0.05, 0.02, 0.02))


func draw_weak_point() -> void:
    if state != S.VULNERABLE:
        return
    var pulse: float = 0.5 + 0.5 * sin(_time * 10.0)
    var blink: bool = _vuln_left < 0.7 and int(_vuln_left * 10.0) % 2 == 0
    var r := Rect2(_weak_rect.position + Vector2(0.0, _slump), _weak_rect.size)
    var gold := Color(1.0, 0.85, 0.2, 0.55 + 0.4 * pulse)
    if blink:
        gold = Color(1.0, 0.3, 0.2, 0.9)
    if _weak_type == "stomp":
        draw_rect(r, gold)
        draw_rect(r, Color(1.0, 0.95, 0.55), false, 3.0)
        var c := Vector2(r.get_center().x, r.position.y - 26.0 - pulse * 8.0)
        draw_colored_polygon(PackedVector2Array([c + Vector2(-14.0, -12.0), c + Vector2(14.0, -12.0), c + Vector2(0.0, 10.0)]), gold)
    else:
        draw_rect(r, gold)
        draw_rect(r, Color(1.0, 0.95, 0.55), false, 3.0)
        var t := Vector2(_drop_pos.x, _weak_rect.position.y - 6.0)
        draw_arc(t, 24.0 + pulse * 4.0, 0.0, TAU, 24, Color(1.0, 0.85, 0.2, 0.9), 3.0)
        draw_line(t + Vector2(-30.0, 0.0), t + Vector2(30.0, 0.0), Color(1.0, 0.85, 0.2, 0.9), 2.0)


func draw_switch(col: Color) -> void:
    if _switch_area == null:
        return
    var pulse: float = 0.5 + 0.5 * sin(_time * 10.0)
    var armed: bool = state == S.VULNERABLE and not _dropping
    var depth: float = 5.0 if _switch_down else 0.0
    var c: Color = col
    if armed:
        c = Color(0.3, 1.0, 0.4, 0.7 + 0.3 * pulse)
    draw_rect(Rect2(_switch_pos.x - 36.0, _switch_pos.y - 6.0, 72.0, 6.0), Color(0.15, 0.12, 0.12))
    draw_rect(Rect2(_switch_pos.x - 30.0, _switch_pos.y - 12.0 + depth, 60.0, 8.0), c)
    if armed:
        var a := Vector2(_switch_pos.x, _switch_pos.y - 46.0 - pulse * 8.0)
        draw_colored_polygon(PackedVector2Array([a + Vector2(-12.0, -10.0), a + Vector2(12.0, -10.0), a + Vector2(0.0, 10.0)]), c)


func draw_drop(col: Color) -> void:
    if not _dropping:
        return
    var c := Vector2(_drop_pos.x, _drop_y)
    if _drop_kind == "chandelier":
        draw_colored_polygon(PackedVector2Array([c + Vector2(-60.0, -20.0), c + Vector2(60.0, -20.0), c + Vector2(30.0, 40.0), c + Vector2(0.0, 70.0), c + Vector2(-30.0, 40.0)]), col)
        draw_line(c + Vector2(0.0, -20.0), c + Vector2(0.0, -600.0), col.darkened(0.4), 4.0)
    else:
        draw_rect(Rect2(c.x - 80.0, c.y - 24.0, 160.0, 48.0), col)
        draw_rect(Rect2(c.x - 80.0, c.y - 24.0, 160.0, 48.0), col.darkened(0.5), false, 4.0)


func draw_wind_streaks() -> void:
    if _wind_dir == 0.0:
        return
    for i in 14:
        var y: float = -30.0 - float(i % 7) * 52.0
        var x: float = _arena_l + fposmod(_time * 520.0 * _wind_dir + float(i) * 173.0, _arena_r - _arena_l)
        draw_line(Vector2(x, y), Vector2(x + 70.0 * signf(_wind_dir), y), Color(1.0, 1.0, 1.0, 0.35), 3.0)


func draw_ice_floor() -> void:
    if not _ice_on:
        return
    draw_rect(Rect2(_arena_l, -7.0, _arena_r - _arena_l, 7.0), Color(0.65, 0.88, 1.0, 0.75))
    for i in 10:
        var x: float = _arena_l + fposmod(float(i) * 151.0 + _time * 20.0, _arena_r - _arena_l)
        draw_circle(Vector2(x, -10.0 - sin(_time * 4.0 + i) * 3.0), 3.0, Color(1.0, 1.0, 1.0, 0.8))


func draw_flip_hint() -> void:
    if not _flip_on:
        return
    var pulse: float = 0.5 + 0.5 * sin(_time * 12.0)
    for i in 7:
        var x: float = _arena_l + 120.0 + float(i) * 170.0
        var a := Vector2(x, -300.0 - pulse * 14.0)
        draw_colored_polygon(PackedVector2Array([a + Vector2(-14.0, 14.0), a + Vector2(14.0, 14.0), a + Vector2(0.0, -12.0)]), Color(0.75, 0.4, 1.0, 0.7))
