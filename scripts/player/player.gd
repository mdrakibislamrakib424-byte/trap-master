extends CharacterBody2D
## Player controller (Phase 2): run, variable jump, double jump, dash, wall slide,
## wall jump, coyote time, jump buffer, death and instant respawn.
## Everything is built in code so Phase 9 can swap the placeholder body for sprites.
## The node origin is at the player's feet.

const Characters = preload("res://scripts/characters/characters.gd")
const CharacterArt = preload("res://scripts/characters/character_art.gd")

signal died
signal respawned
signal landed(impact_speed: float)
signal jumped(kind: String)
signal dashed

enum State { IDLE, RUN, JUMP, FALL, WALL_SLIDE, DASH, DEAD }
enum DeathStyle { BURST, SPIN, PANCAKE, GHOST, POP }

# Funny death animations. Some traps always use the matching style, others pick at random.
const DEATH_STYLE_BY_CAUSE := {
    "crushing_trap": DeathStyle.PANCAKE,
    "falling_ceiling": DeathStyle.PANCAKE,
    "falling_rock": DeathStyle.PANCAKE,
    "falling_trap": DeathStyle.PANCAKE,
    "water_trap": DeathStyle.GHOST,
    "electric_trap": DeathStyle.POP,
    "laser_trap": DeathStyle.POP,
    "time_bomb": DeathStyle.SPIN,
    "fake_exit": DeathStyle.SPIN,
    "fall": DeathStyle.SPIN,
    "void": DeathStyle.SPIN,
}
const DEATH_SOUNDS := {
    DeathStyle.BURST: ["death_bonk", "death_pop"],
    DeathStyle.SPIN: ["death_fall", "death_boing"],
    DeathStyle.PANCAKE: ["death_squeak"],
    DeathStyle.GHOST: ["death_wah"],
    DeathStyle.POP: ["death_pop"],
}

# ------------------------------------------------------------ tuning (px, seconds)
const BODY_SIZE := Vector2(36.0, 56.0)
const CAMERA_ZOOM := 1.25

const RUN_SPEED := 340.0
const GROUND_ACCEL := 2800.0
const GROUND_FRICTION := 3400.0
const AIR_ACCEL := 2000.0
const AIR_FRICTION := 900.0

const GRAVITY := 2100.0
const FALL_GRAVITY_MULT := 1.3
const MAX_FALL_SPEED := 920.0

const JUMP_VELOCITY := -790.0
const JUMP_CUT := 0.45                 # velocity multiplier when jump is released early
const DOUBLE_JUMP_VELOCITY := -720.0
const FLOAT_TIME := 0.0                # no more hovering: a jump is a plain arc (it was 0.45 s of floating while holding jump)
const FLOAT_FALL_SPEED := 50.0         # how fast he still sinks while floating
const MAX_AIR_JUMPS := 1
const COYOTE_TIME := 0.10
const JUMP_BUFFER_TIME := 0.12

const DASH_SPEED := 820.0
const DASH_TIME := 0.15
const DASH_COOLDOWN := 0.5

const WALL_CHECK_DISTANCE := 3.0
const WALL_SLIDE_SPEED := 120.0
const WALL_JUMP_VELOCITY := Vector2(430.0, -720.0)
const WALL_COYOTE_TIME := 0.10
const WALL_JUMP_LOCK := 0.16           # time horizontal input is ignored after a wall jump

const WATER_GRAVITY_MULT := 0.3
const WATER_MAX_FALL := 220.0
const WATER_SPEED_MULT := 0.65
const WATER_STROKE := -430.0           # jump velocity of one swim stroke

const LAND_MIN_SPEED := 120.0
const RESPAWN_DELAY := 0.35

# ------------------------------------------------------------ public state
var spawn_position := Vector2.ZERO
var kill_y := 2000.0
var air_jumps_left := 0
var kill_top := -100000.0
var last_death_cause := ""
var respawn_delay := 0.35
var invulnerable := false    # set when the level is completed
var wall_chain := false      # practice rooms only: wall jumps give the air jump back (to climb the wall-jump pit)

# set by traps (see scripts/traps)
var gravity_scale := 1.0     # 1 = normal, -1 = reversed gravity
var wind := Vector2.ZERO     # extra horizontal acceleration while inside a wind zone
var surface_grip := 1.0      # < 1 on ice
var in_water := false

# ------------------------------------------------------------ private state
var _state := State.IDLE
var _facing := 1
var _coyote := 0.0
var _jump_buffer := 0.0
var _float_left := 0.0
var _wall_coyote := 0.0
var _last_wall_side := 0
var _wall_jump_lock := 0.0
var _dash_time := 0.0
var _dash_cooldown := 0.0
var _dash_dir := 1
var _can_dash := true
var _wall_sliding := false
var _step_timer := 0.0

var _shape: CollisionShape2D
var _visual: Node2D
var _camera: Camera2D
var _respawn_timer: Timer
var _squash_tween: Tween
var _dust: CPUParticles2D
var _trail: CPUParticles2D
var _death_fx: CPUParticles2D
var _death_tween: Tween = null
var _pending_cause := ""
var _skin: Dictionary = {}
var _anim_time := 0.0        # running time of the current animation
var _land_time := 0.0        # > 0 while the landing pose is shown
var _death_time := 0.0
var _victory_time := -1.0    # >= 0 while dancing
var _shadow: Node2D = null
var _camera_locked := false
var _shake_tween: Tween = null


func _ready() -> void:
    add_to_group("player")
    _skin = Characters.get_skin(GameData.selected_character, GameData.selected_skin(GameData.selected_character))
    motion_mode = CharacterBody2D.MOTION_MODE_GROUNDED
    floor_snap_length = 10.0
    _build_body()
    spawn_position = global_position
    air_jumps_left = MAX_AIR_JUMPS
    jumped.connect(_on_jumped_sound)
    landed.connect(_on_landed_sound)
    dashed.connect(_on_dashed_sound)


func _build_body() -> void:
    _shape = CollisionShape2D.new()
    var rect := RectangleShape2D.new()
    rect.size = BODY_SIZE
    _shape.shape = rect
    _shape.position = Vector2(0.0, -BODY_SIZE.y / 2.0)
    add_child(_shape)

    # particles first so they are drawn behind the body
    _trail = _make_particles(14, 0.25, false, Color("5ad1ff"), 14.0, 20.0)
    _trail.position = Vector2(0.0, -BODY_SIZE.y / 2.0)
    add_child(_trail)

    _shadow = Node2D.new()
    _shadow.draw.connect(func() -> void:
        _shadow.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.25))
        _shadow.draw_circle(Vector2.ZERO, 20.0, Color(0.0, 0.0, 0.0, 0.35))
    )
    add_child(_shadow)

    _visual = Node2D.new()
    _visual.draw.connect(_draw_visual)
    add_child(_visual)

    _dust = _make_particles(10, 0.4, true, Color(0.85, 0.85, 0.95, 0.8), 3.0, 6.0)
    _dust.direction = Vector2.UP
    _dust.spread = 80.0
    _dust.initial_velocity_min = 40.0
    _dust.initial_velocity_max = 120.0
    _dust.gravity = Vector2(0.0, 300.0)
    add_child(_dust)

    _death_fx = _make_particles(28, 0.8, true, Color("ff4d5e"), 5.0, 9.0)
    _death_fx.position = Vector2(0.0, -BODY_SIZE.y / 2.0)
    _death_fx.direction = Vector2.UP
    _death_fx.spread = 180.0
    _death_fx.initial_velocity_min = 160.0
    _death_fx.initial_velocity_max = 420.0
    _death_fx.gravity = Vector2(0.0, 1100.0)
    add_child(_death_fx)

    _camera = Camera2D.new()
    _camera.position = Vector2(0.0, -70.0)
    _camera.zoom = Vector2(CAMERA_ZOOM, CAMERA_ZOOM)
    _camera.position_smoothing_enabled = true
    _camera.position_smoothing_speed = 9.0
    add_child(_camera)
    _camera.make_current()

    _respawn_timer = Timer.new()
    _respawn_timer.one_shot = true
    _respawn_timer.wait_time = RESPAWN_DELAY
    _respawn_timer.timeout.connect(respawn)
    add_child(_respawn_timer)


func _make_particles(amount: int, lifetime: float, one_shot: bool, color: Color, size_min: float, size_max: float) -> CPUParticles2D:
    var p := CPUParticles2D.new()
    p.amount = amount
    p.lifetime = lifetime
    p.one_shot = one_shot
    p.emitting = false
    p.explosiveness = 1.0 if one_shot else 0.0
    p.local_coords = false
    p.scale_amount_min = size_min
    p.scale_amount_max = size_max
    p.color = color
    var ramp := Gradient.new()
    ramp.set_color(0, Color(1, 1, 1, 1))
    ramp.set_color(1, Color(1, 1, 1, 0))
    p.color_ramp = ramp
    p.gravity = Vector2.ZERO
    p.initial_velocity_min = 0.0
    p.initial_velocity_max = 0.0
    p.spread = 0.0
    return p


# ------------------------------------------------------------ main loop
func _physics_process(delta: float) -> void:
    if _state == State.DEAD:
        return
    if global_position.y > kill_y:
        hurt("fall")
        return
    if global_position.y < kill_top:
        hurt("void")
        return

    var on_floor := is_on_floor()
    var wall_side := 0
    if not on_floor:
        wall_side = _get_wall_side()
    _update_timers(delta, on_floor, wall_side)

    var input_x := Input.get_axis("move_left", "move_right")
    if absf(input_x) > 0.2:
        _facing = 1 if input_x > 0.0 else -1

    if Input.is_action_just_pressed("dash"):
        _try_dash(input_x)

    var dashing := _dash_time > 0.0
    var vy_before := velocity.y * gravity_scale

    if dashing:
        velocity = Vector2(_dash_dir * DASH_SPEED, 0.0)
        _wall_sliding = false
    else:
        _apply_horizontal(input_x, delta, on_floor)
        velocity.x += wind.x * delta
        _apply_gravity(delta, on_floor, wall_side, input_x)
        _handle_jump()

    move_and_slide()

    if dashing:
        _dash_time -= delta
        if _dash_time <= 0.0 or is_on_wall():
            _end_dash()

    if is_on_floor() and not on_floor and vy_before > LAND_MIN_SPEED:
        _on_landed(vy_before)

    _update_state()
    _update_steps(delta)
    _trail.emitting = _dash_time > 0.0
    _land_time = maxf(_land_time - delta, 0.0)
    _update_shadow()
    if not _camera_locked:
        _camera.offset.x = lerpf(_camera.offset.x, float(_facing) * 60.0, clampf(3.0 * delta, 0.0, 1.0))
    _visual.queue_redraw()


func _update_timers(delta: float, on_floor: bool, wall_side: int) -> void:
    if on_floor:
        _coyote = COYOTE_TIME
        air_jumps_left = MAX_AIR_JUMPS
        _float_left = FLOAT_TIME
        _can_dash = true
    else:
        _coyote = maxf(_coyote - delta, 0.0)

    if Input.is_action_just_pressed("jump"):
        _jump_buffer = JUMP_BUFFER_TIME
    else:
        _jump_buffer = maxf(_jump_buffer - delta, 0.0)

    if wall_side != 0:
        _wall_coyote = WALL_COYOTE_TIME
        _last_wall_side = wall_side
    else:
        _wall_coyote = maxf(_wall_coyote - delta, 0.0)

    _wall_jump_lock = maxf(_wall_jump_lock - delta, 0.0)
    _dash_cooldown = maxf(_dash_cooldown - delta, 0.0)


func _apply_horizontal(input_x: float, delta: float, on_floor: bool) -> void:
    if _wall_jump_lock > 0.0:
        return
    var accel := GROUND_ACCEL * surface_grip if on_floor else AIR_ACCEL
    var friction := GROUND_FRICTION * surface_grip if on_floor else AIR_FRICTION
    var speed_mult := WATER_SPEED_MULT if in_water else 1.0
    if absf(input_x) > 0.2:
        velocity.x = move_toward(velocity.x, input_x * RUN_SPEED * speed_mult, accel * delta)
    else:
        velocity.x = move_toward(velocity.x, 0.0, friction * delta)


func _apply_gravity(delta: float, on_floor: bool, wall_side: int, input_x: float) -> void:
    _wall_sliding = false
    if on_floor:
        velocity.y = 0.0
        return
    var rel := velocity.y * gravity_scale     # > 0 means moving toward the floor
    var g := GRAVITY
    var max_fall := MAX_FALL_SPEED
    if in_water:
        g *= WATER_GRAVITY_MULT
        max_fall = WATER_MAX_FALL
    elif rel > 0.0:
        g *= FALL_GRAVITY_MULT
    rel = minf(rel + g * delta, max_fall)
    if not in_water and rel > FLOAT_FALL_SPEED and _float_left > 0.0 and Input.is_action_pressed("jump"):
        rel = FLOAT_FALL_SPEED
        _float_left -= delta
    if wall_side != 0 and rel > 0.0 and _is_pressing_toward(wall_side, input_x):
        rel = minf(rel, WALL_SLIDE_SPEED)
        _wall_sliding = true
    velocity.y = rel * gravity_scale


func _is_pressing_toward(side: int, input_x: float) -> bool:
    return (input_x > 0.2 and side > 0) or (input_x < -0.2 and side < 0)


func _get_wall_side() -> int:
    if test_move(global_transform, Vector2(WALL_CHECK_DISTANCE, 0.0)):
        return 1
    if test_move(global_transform, Vector2(-WALL_CHECK_DISTANCE, 0.0)):
        return -1
    return 0


# ------------------------------------------------------------ jump
func _handle_jump() -> void:
    if in_water:
        if _jump_buffer > 0.0:
            velocity.y = WATER_STROKE * gravity_scale
            _jump_buffer = 0.0
            jumped.emit("swim")
        return
    if _jump_buffer > 0.0:
        if _coyote > 0.0:
            _start_jump(JUMP_VELOCITY, "ground")
        elif _wall_coyote > 0.0 and (air_jumps_left > 0 or wall_chain):
            air_jumps_left = MAX_AIR_JUMPS if wall_chain else air_jumps_left - 1    # real levels: a wall jump is the air jump
            _start_wall_jump()
        elif air_jumps_left > 0:
            air_jumps_left -= 1
            _start_jump(DOUBLE_JUMP_VELOCITY, "double")
        else:
            # both jumps are used: extra presses in the air do nothing (no buffering to landing)
            _jump_buffer = 0.0
    if Input.is_action_just_released("jump") and velocity.y * gravity_scale < 0.0:
        velocity.y *= JUMP_CUT


func _start_jump(speed: float, kind: String) -> void:
    velocity.y = speed * gravity_scale
    _coyote = 0.0
    _jump_buffer = 0.0
    _squash(Vector2(0.78, 1.28), 0.22)
    if kind == "double":
        _dust.restart()
    jumped.emit(kind)


func _start_wall_jump() -> void:
    velocity = Vector2(-_last_wall_side * WALL_JUMP_VELOCITY.x, WALL_JUMP_VELOCITY.y * gravity_scale)
    _facing = -_last_wall_side
    _wall_jump_lock = WALL_JUMP_LOCK
    _jump_buffer = 0.0
    _wall_coyote = 0.0
    _squash(Vector2(0.8, 1.25), 0.2)
    jumped.emit("wall")


# ------------------------------------------------------------ dash
func _try_dash(input_x: float) -> void:
    if _dash_cooldown > 0.0 or not _can_dash:
        return
    if absf(input_x) > 0.2:
        _dash_dir = 1 if input_x > 0.0 else -1
    else:
        _dash_dir = _facing
    _facing = _dash_dir
    _dash_time = DASH_TIME
    _dash_cooldown = DASH_COOLDOWN
    _can_dash = false
    _squash(Vector2(1.3, 0.8), 0.15)
    dashed.emit()


func _end_dash() -> void:
    _dash_time = 0.0
    velocity.x = float(_dash_dir) * RUN_SPEED * 0.6


# ------------------------------------------------------------ landing / state
func _on_landed(impact: float) -> void:
    _land_time = 0.09
    var t := clampf(impact / MAX_FALL_SPEED, 0.2, 1.0)
    _squash(Vector2(1.0 + 0.35 * t, 1.0 - 0.3 * t), 0.18)
    if impact > 300.0:
        _dust.restart()
    landed.emit(impact)


func _update_state() -> void:
    if _dash_time > 0.0:
        _state = State.DASH
    elif is_on_floor():
        _state = State.RUN if absf(velocity.x) > 25.0 else State.IDLE
    elif _wall_sliding:
        _state = State.WALL_SLIDE
    elif velocity.y * gravity_scale < 0.0:
        _state = State.JUMP
    else:
        _state = State.FALL


# ------------------------------------------------------------ sounds (Phase 11)
func _on_jumped_sound(kind: String) -> void:
    match kind:
        "double":
            AudioManager.play_sfx("double_jump")
        "wall":
            AudioManager.play_sfx("wall_jump")
        "swim":
            AudioManager.play_sfx("splash", -6.0)
        _:
            AudioManager.play_sfx("jump")


func _on_landed_sound(impact: float) -> void:
    if impact > MAX_FALL_SPEED * 0.6:
        AudioManager.play_sfx("land_hard")
    else:
        AudioManager.play_sfx("land")


func _on_dashed_sound() -> void:
    AudioManager.play_sfx("dash")


## A footstep while running on the ground. Faster running means faster steps.
func _update_steps(delta: float) -> void:
    if _state != State.RUN or not is_on_floor() or in_water:
        _step_timer = 0.1
        return
    _step_timer -= delta
    if _step_timer <= 0.0:
        var speed := clampf(absf(velocity.x) / RUN_SPEED, 0.4, 1.4)
        _step_timer = 0.3 / speed
        AudioManager.play_sfx("step")


# ------------------------------------------------------------ death / respawn
func die() -> void:
    if _state == State.DEAD:
        return
    _state = State.DEAD
    _death_time = 0.0
    _shadow.visible = false
    _death_fx.color = Color.html(str(_skin.get("body", "#ff4d5e")))
    _visual.queue_redraw()
    last_death_cause = _pending_cause
    _pending_cause = ""
    velocity = Vector2.ZERO
    _trail.emitting = false
    if _squash_tween != null and _squash_tween.is_valid():
        _squash_tween.kill()
    _shape.set_deferred("disabled", true)
    _play_death(_pick_death_style(last_death_cause))
    died.emit()
    _respawn_timer.wait_time = respawn_delay
    _respawn_timer.start()


func _pick_death_style(cause: String) -> int:
    if DEATH_STYLE_BY_CAUSE.has(cause):
        return int(DEATH_STYLE_BY_CAUSE[cause])
    return randi() % 5


func _play_death(style: int) -> void:
    if _death_tween != null and _death_tween.is_valid():
        _death_tween.kill()
    var sounds: Array = DEATH_SOUNDS.get(style, ["death_bonk"])
    AudioManager.play_sfx(str(sounds[randi() % sounds.size()]))
    var dir := float(gravity_scale)
    var tw := create_tween()
    _death_tween = tw
    match style:
        DeathStyle.SPIN:
            tw.set_parallel(true)
            tw.tween_property(_visual, "rotation", 6.5 * float(_facing), 0.6)
            tw.tween_property(_visual, "position:y", 520.0 * dir, 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
            tw.tween_property(_visual, "modulate:a", 0.0, 0.6)
        DeathStyle.PANCAKE:
            tw.tween_property(_visual, "scale", Vector2(1.8, 0.1), 0.08)
            tw.tween_interval(0.22)
            tw.tween_property(_visual, "modulate:a", 0.0, 0.1)
        DeathStyle.GHOST:
            tw.set_parallel(true)
            tw.tween_property(_visual, "position:y", -110.0 * dir, 0.45)
            tw.tween_property(_visual, "scale", Vector2(0.8, 1.25), 0.45)
            tw.tween_property(_visual, "modulate:a", 0.0, 0.45)
        DeathStyle.POP:
            tw.tween_property(_visual, "scale", Vector2(1.8, 1.8), 0.1)
            tw.tween_callback(func() -> void:
                _visual.visible = false
                _death_fx.restart()
            )
        _:
            _visual.visible = false
            _death_fx.restart()


func respawn() -> void:
    _respawn_timer.stop()
    global_position = spawn_position
    velocity = Vector2.ZERO
    _coyote = 0.0
    _jump_buffer = 0.0
    _wall_coyote = 0.0
    _wall_jump_lock = 0.0
    _dash_time = 0.0
    _dash_cooldown = 0.0
    _can_dash = true
    _wall_sliding = false
    air_jumps_left = MAX_AIR_JUMPS
    set_gravity_scale(1.0)
    wind = Vector2.ZERO
    surface_grip = 1.0
    in_water = false
    _shape.disabled = false
    if _death_tween != null and _death_tween.is_valid():
        _death_tween.kill()
    _visual.visible = true
    _visual.scale = Vector2.ONE
    _visual.rotation = 0.0
    _visual.position = Vector2.ZERO
    _visual.modulate = Color.WHITE
    _camera.offset.x = 0.0
    _camera.reset_smoothing()
    _state = State.IDLE
    _victory_time = -1.0
    _land_time = 0.0
    _shadow.visible = true
    _visual.queue_redraw()
    _squash(Vector2(0.6, 1.4), 0.25)
    AudioManager.play_sfx("respawn")
    respawned.emit()


# ------------------------------------------------------------ API used by traps
func hurt(cause: String = "") -> void:
    if _state == State.DEAD or invulnerable:
        return
    _pending_cause = cause
    die()


func teleport(pos: Vector2) -> void:
    global_position = pos
    velocity = Vector2.ZERO
    _camera.reset_smoothing()


func set_gravity_scale(value: float) -> void:
    gravity_scale = value
    up_direction = Vector2(0.0, -value)


func set_wind(value: Vector2) -> void:
    wind = value


func set_grip(value: float) -> void:
    surface_grip = value


func set_in_water(value: bool) -> void:
    in_water = value


# ------------------------------------------------------------ replay (Phase 15)
## Animation code of this moment (the numbers of replay_data.gd). The run recorder stores it.
## The order is the same as in _draw_visual(), so a ghost shows the same picture as the player.
func replay_anim() -> int:
    if _state == State.DEAD:
        return 7
    if _state == State.DASH:
        return 5
    if _state == State.WALL_SLIDE:
        return 4
    if _state == State.JUMP:
        return 2
    if _state == State.FALL:
        return 3
    if _land_time > 0.0:
        return 6
    if _state == State.RUN:
        return 1
    return 0


func facing_dir() -> int:
    return _facing


## Replay mode: the recorded run moves the player. Input and physics are off, the body still
## touches the traps (so they go off like in the real run) and nothing can kill it, until
## replay_die() is called at the recorded death.
func replay_begin() -> void:
    set_physics_process(false)
    _respawn_timer.stop()
    invulnerable = true
    velocity = Vector2.ZERO
    _trail.emitting = false


## Puts the player in the recorded pose. `delta` moves the camera look-ahead like the real game;
## the shadow needs the physics space, so it is only updated from a physics frame.
func replay_pose(pos: Vector2, anim: int, facing: int, flipped: bool, delta: float, with_shadow: bool = true) -> void:
    if _state == State.DEAD:
        return
    global_position = pos
    _facing = facing
    var want := -1.0 if flipped else 1.0
    if gravity_scale != want:
        set_gravity_scale(want)
    _land_time = 0.0
    _wall_sliding = anim == 4
    match anim:
        1:
            _state = State.RUN
        2:
            _state = State.JUMP
        3:
            _state = State.FALL
        4:
            _state = State.WALL_SLIDE
        5:
            _state = State.DASH
        6:
            _state = State.IDLE
            _land_time = 0.09
        _:
            _state = State.IDLE
    _trail.emitting = anim == 5
    if with_shadow:
        _update_shadow()
    if not _camera_locked:
        _camera.offset.x = lerpf(_camera.offset.x, float(_facing) * 60.0, clampf(3.0 * delta, 0.0, 1.0))
    _visual.queue_redraw()


## The recorded run ended with a death: play the normal death (animation, sound, message).
func replay_die(cause: String) -> void:
    invulnerable = false
    hurt(cause)
    _respawn_timer.stop()
    invulnerable = true


func replay_snap_camera() -> void:
    _camera.reset_smoothing()


# ------------------------------------------------------------ helpers for rooms / HUD
func set_camera_limits(left: int, right: int, top: int, bottom: int) -> void:
    _camera.limit_left = left
    _camera.limit_right = right
    _camera.limit_top = top
    _camera.limit_bottom = bottom


## Maze levels: the camera stands still and shows the whole room.
func lock_camera(centre: Vector2, zoom: float) -> void:
    _camera_locked = true
    _camera.top_level = true
    _camera.position_smoothing_enabled = false
    _camera.limit_left = -100000
    _camera.limit_right = 100000
    _camera.limit_top = -100000
    _camera.limit_bottom = 100000
    _camera.global_position = centre
    _camera.zoom = Vector2(zoom, zoom)
    _camera.offset = Vector2.ZERO


func state_name() -> String:
    return str(State.keys()[_state])


func dash_ready() -> bool:
    return _can_dash and _dash_cooldown <= 0.0


# ------------------------------------------------------------ visuals
func _squash(from_scale: Vector2, duration: float) -> void:
    if _squash_tween != null and _squash_tween.is_valid():
        _squash_tween.kill()
    _visual.scale = from_scale
    _squash_tween = create_tween()
    _squash_tween.tween_property(_visual, "scale", Vector2.ONE, duration).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _draw_visual() -> void:
    var tint := Color.TRANSPARENT
    if _state == State.DASH:
        tint = Color(Color("5ad1ff"), 0.8)
    elif _state == State.WALL_SLIDE:
        tint = Color(Color("ffd0a8"), 0.5)
    var anim := "idle"
    var frame := int(_anim_time * 2.0)
    if _victory_time >= 0.0:
        anim = "victory"
        frame = int(_victory_time * 7.0)
    elif _state == State.DEAD:
        anim = "death"
        frame = mini(int(_death_time * 14.0), 3)
    elif _state == State.DASH:
        anim = "dash"
    elif _state == State.WALL_SLIDE:
        anim = "wall"
    elif _state == State.JUMP:
        anim = "jump"
    elif _state == State.FALL:
        anim = "fall"
    elif _land_time > 0.0:
        anim = "land"
    elif _state == State.RUN:
        anim = "run"
        frame = int(_anim_time * 14.0)
    CharacterArt.draw(_visual, _skin, _facing, gravity_scale < 0.0, tint, anim, frame)


func _process(delta: float) -> void:
    _anim_time += delta
    if _victory_time >= 0.0:
        _victory_time += delta
        _visual.queue_redraw()
    elif _state == State.DEAD:
        _death_time += delta
        _visual.queue_redraw()


## Small shadow on the floor below the player; it shrinks with height.
func _update_shadow() -> void:
    var down := 1.0 if gravity_scale > 0.0 else -1.0
    var from := global_position + Vector2(0.0, -BODY_SIZE.y / 2.0)
    var query := PhysicsRayQueryParameters2D.create(from, from + Vector2(0.0, down * 260.0))
    query.exclude = [get_rid()]
    var hit := get_world_2d().direct_space_state.intersect_ray(query)
    _shadow.visible = not hit.is_empty()
    if hit.is_empty():
        return
    var where: Vector2 = hit["position"]
    _shadow.global_position = where
    var k := clampf(1.0 - absf(where.y - from.y - down * 28.0) / 260.0, 0.3, 1.0)
    _shadow.scale = Vector2(k, k)


## Screen shake (death, big hits).
func shake(strength: float, duration: float) -> void:
    if not GameData.fx_shake():
        return
    if _shake_tween != null and _shake_tween.is_valid():
        _shake_tween.kill()
    _shake_tween = create_tween()
    var steps := maxi(2, int(duration / 0.04))
    for i in steps:
        var k := 1.0 - float(i) / float(steps)
        _shake_tween.tween_property(_camera, "offset:y", (-strength if i % 2 == 0 else strength) * k, 0.04)
    _shake_tween.tween_property(_camera, "offset:y", 0.0, 0.04)


## Used when the game is over: the player stays dead.
func cancel_respawn() -> void:
    _respawn_timer.stop()


## Level finished: the chosen character does its own victory animation.
func play_victory() -> void:
    var character := Characters.get_character(GameData.selected_character)
    _victory_time = 0.0
    _shadow.visible = false
    _visual.queue_redraw()
    CharacterArt.play_victory(_visual, str(character.get("victory", "jump")))
