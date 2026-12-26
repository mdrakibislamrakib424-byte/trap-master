extends Node2D
## Base class for every trap (Phase 4).
##
## A trap is built from a few building blocks: hazards (kill on touch), solids (platforms
## and walls), a trigger zone, timers and tweens. Subclasses override the virtual methods:
##   _build()      create visuals/hazards/solids/trigger once
##   _telegraph()  runs the moment the trap is triggered (shake, flash, warning)
##   _activate()   runs after the optional "delay" and performs the trap action
##   _tick(delta)  per physics frame (timed traps)
##   _on_reset()   restore the initial state (called whenever the player respawns)
## Data comes from data/traps.json (defaults) merged with the overrides of each placement.

const Art = preload("res://scripts/art/art.gd")
const MazeTheme = preload("res://scripts/levels/room/maze_theme.gd")

signal activated

const COL_DANGER := Color("ff4d5e")
const COL_METAL := Color("9aa0b8")
const COL_FLOOR := Color("1b1d3a")
const COL_FLOOR_TOP := Color("4a4f9c")

var trap_id := ""
var data: Dictionary = {}
var triggered := false

var _gen := 0                  # bumped on reset so pending timers are ignored
var _tween: Tween = null
var _origin := Vector2.ZERO
var _time := 0.0
var _hazards: Array = []
var _trigger_zone: Area2D = null
var _player_inside := false
# Surprise dangers come back every visit: once the player has been away from the zone for a moment,
# the trap hides / rises again and is armed for the next pass (no death needed).
const REARM_SCRIPTS := ["hidden_spike.gd", "pop_spike.gd", "falling_rock.gd", "falling_ceiling.gd", "invisible_trap.gd",
        "moving_spikes.gd", "fake_floor.gd", "fake_ground.gd"]
const REARM_DELAY := 1.2
var rearm := false
var _away := 0.0
var _visits := 0               # how many times the player entered the trigger zone (never reset)


func configure(id: String, params: Dictionary) -> void:
    trap_id = id
    data = params


func _ready() -> void:
    add_to_group("traps")
    texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
    _origin = position
    rearm = p_bool("rearm", (get_script() as Script).resource_path.get_file() in REARM_SCRIPTS)
    _build()


# ------------------------------------------------------------------ virtual methods
func _build() -> void:
    pass


func _telegraph() -> void:
    pass


func _activate() -> void:
    pass


func _tick(_delta: float) -> void:
    pass


func _on_reset() -> void:
    pass


func _on_hit(_body: Node) -> void:
    pass


func _can_hurt() -> bool:
    return true


# ------------------------------------------------------------------ parameters
func p_float(key: String, fallback: float) -> float:
    return float(data.get(key, fallback))


func p_int(key: String, fallback: int) -> int:
    return int(data.get(key, fallback))


func p_bool(key: String, fallback: bool) -> bool:
    return bool(data.get(key, fallback))


func p_str(key: String, fallback: String) -> String:
    return str(data.get(key, fallback))


func p_vec(key: String, fallback: Vector2) -> Vector2:
    var v: Variant = data.get(key, fallback)
    if v is Vector2:
        return v
    if v is Array and (v as Array).size() >= 2:
        var a: Array = v
        return Vector2(float(a[0]), float(a[1]))
    return fallback


func p_rect(key: String, fallback: Rect2) -> Rect2:
    var v: Variant = data.get(key, fallback)
    if v is Rect2:
        return v
    if v is Array and (v as Array).size() >= 4:
        var a: Array = v
        return Rect2(float(a[0]), float(a[1]), float(a[2]), float(a[3]))
    return fallback


# ------------------------------------------------------------------ helpers
func player_node() -> Node:
    return get_tree().get_first_node_in_group("player")


## Block colours of the current world (the level passes them as "fill" and "top").
func theme_fill() -> Color:
    return Color.html(p_str("fill", "#1b1d3a"))


func theme_top() -> Color:
    return Color.html(p_str("top", "#4a4f9c"))


## World number (tile set). 0 in the test rooms.
func theme_world() -> int:
    return p_int("world", 0)


## Solid piece drawn with the tiles of the world, or flat colours if the art is missing.
func draw_block(rect: Rect2, surface: bool = true, alpha: float = 1.0) -> void:
    if MazeTheme.draw_block(self, p_int("theme", 0), rect, position + rect.position, surface, alpha):
        return
    if Art.block(self, theme_world(), rect, surface, alpha):
        return
    draw_rect(rect, Color(theme_fill(), alpha))
    if surface:
        draw_rect(Rect2(rect.position, Vector2(rect.size.x, minf(8.0, rect.size.y))), Color(theme_top(), alpha))


## Soft light behind this object; null on low graphics.
func add_glow(color: Color, radius: float, at: Vector2) -> Sprite2D:
    if not GameData.fx_lights() or Art.tex("glow") == null:
        return null
    var light := Art.glow(color, radius)
    light.position = at
    add_child(light)
    return light


## Soft shadow on the floor under a creature whose origin is at its feet.
func draw_ground_shadow(half_width: float) -> void:
    if not GameData.fx_lights():
        return
    draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.22))
    draw_circle(Vector2.ZERO, half_width, Color(0.0, 0.0, 0.0, 0.33))
    draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func origin_local() -> Vector2:
    return to_local(get_parent().to_global(_origin))


## Plays a sound only when the player is close. The farther away, the quieter it gets.
func play_near(sfx_name: String) -> void:
    var pl := player_node()
    if pl == null:
        AudioManager.play_sfx(sfx_name)
        return
    var dist := (pl as Node2D).global_position.distance_to(global_position)
    if dist < 800.0:
        AudioManager.play_sfx(sfx_name, -9.0 * clampf(dist / 800.0, 0.0, 1.0))


func new_tween() -> Tween:
    if _tween != null and _tween.is_valid():
        _tween.kill()
    _tween = create_tween()
    _tween.set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
    return _tween


## Runs `fn` after `seconds`, unless the trap was reset in the meantime.
func after(seconds: float, fn: Callable) -> void:
    var gen := _gen
    get_tree().create_timer(seconds, false).timeout.connect(func() -> void:
        if gen == _gen and is_inside_tree():
            fn.call()
    )


func draw_spikes(count: int, height: float = 34.0, color: Color = COL_DANGER, offset: Vector2 = Vector2.ZERO) -> void:
    if height < 1.0:
        return
    var friendly := GameData.color_friendly      # colour-blind mode: bright orange spikes with a white rim
    var col := GameData.danger_color(color)
    var world_art := MazeTheme.tex(p_int("theme", 0), "spike_u")   # maze levels: the spikes of that world
    if world_art != null and not friendly:
        texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
        var wide := count * 32.0
        var teeth := maxi(1, roundi(wide / 48.0))
        for i in teeth:
            draw_texture_rect(world_art, Rect2(offset + Vector2(i * wide / teeth, -height * 1.45), Vector2(wide / teeth, height * 1.45)),
                    false, Color(1.0, 1.0, 1.0, color.a))
        return
    for i in count:
        var x := i * 32.0
        var mod := Color(1.0, 1.0, 1.0, color.a)
        if not friendly and Art.put(self, "spike", Rect2(offset + Vector2(x, -height), Vector2(32.0, height)), mod):
            continue
        var tip := PackedVector2Array([
            offset + Vector2(x, 0.0),
            offset + Vector2(x + 16.0, -height),
            offset + Vector2(x + 32.0, 0.0),
        ])
        draw_colored_polygon(tip, col)
        if friendly:
            draw_polyline(PackedVector2Array([tip[0], tip[1], tip[2], tip[0]]), Color(1.0, 1.0, 1.0, col.a), 2.0)


# ------------------------------------------------------------------ building blocks
func add_hazard_rect(rect: Rect2, enabled: bool = true) -> Area2D:
    var area := Area2D.new()
    area.position = rect.position + rect.size / 2.0
    area.monitorable = false
    var cs := CollisionShape2D.new()
    var shape := RectangleShape2D.new()
    shape.size = rect.size
    cs.shape = shape
    area.add_child(cs)
    add_child(area)
    area.monitoring = enabled
    _hazards.append(area)
    return area


func add_hazard_circle(center: Vector2, radius: float, enabled: bool = true) -> Area2D:
    var area := Area2D.new()
    area.position = center
    area.monitorable = false
    var cs := CollisionShape2D.new()
    var shape := CircleShape2D.new()
    shape.radius = radius
    cs.shape = shape
    area.add_child(cs)
    add_child(area)
    area.monitoring = enabled
    _hazards.append(area)
    return area


func set_hazard_enabled(area: Area2D, enabled: bool) -> void:
    if area != null and is_instance_valid(area):
        area.set_deferred("monitoring", enabled)


func add_solid_rect(rect: Rect2, animatable: bool = false) -> PhysicsBody2D:
    var body: PhysicsBody2D
    if animatable:
        var ab := AnimatableBody2D.new()
        ab.sync_to_physics = true
        body = ab
    else:
        body = StaticBody2D.new()
    body.position = rect.position + rect.size / 2.0
    var cs := CollisionShape2D.new()
    var shape := RectangleShape2D.new()
    shape.size = rect.size
    cs.shape = shape
    body.add_child(cs)
    add_child(body)
    return body


func set_solid_enabled(body: PhysicsBody2D, enabled: bool) -> void:
    if body == null or not is_instance_valid(body):
        return
    for c in body.get_children():
        if c is CollisionShape2D:
            c.set_deferred("disabled", not enabled)


## Creates the trigger zone. Placement data may override it with "trigger_rect".
func add_trigger(default_rect: Rect2) -> Area2D:
    var r := p_rect("trigger_rect", default_rect)
    var area := Area2D.new()
    area.position = r.position + r.size / 2.0
    area.monitorable = false
    var cs := CollisionShape2D.new()
    var shape := RectangleShape2D.new()
    shape.size = r.size
    cs.shape = shape
    area.add_child(cs)
    area.body_entered.connect(_on_trigger_enter)
    area.body_exited.connect(_on_trigger_exit)
    add_child(area)
    _trigger_zone = area
    return area


## Generic zone (wind, ice, water, gravity). Calls on_enter / on_exit for the player.
func add_zone(rect: Rect2, on_enter: Callable, on_exit: Callable) -> Area2D:
    var area := Area2D.new()
    area.position = rect.position + rect.size / 2.0
    area.monitorable = false
    var cs := CollisionShape2D.new()
    var shape := RectangleShape2D.new()
    shape.size = rect.size
    cs.shape = shape
    area.add_child(cs)
    area.body_entered.connect(func(body: Node2D) -> void:
        if body.is_in_group("player"):
            on_enter.call(body)
    )
    area.body_exited.connect(func(body: Node2D) -> void:
        if body.is_in_group("player"):
            on_exit.call(body)
    )
    add_child(area)
    return area


# ------------------------------------------------------------------ trigger logic
func _on_trigger_enter(body: Node2D) -> void:
    if not body.is_in_group("player"):
        return
    _player_inside = true
    _visits += 1
    _try_trigger()


func _on_trigger_exit(body: Node2D) -> void:
    if body.is_in_group("player"):
        _player_inside = false


func _condition_met() -> bool:
    var pl := player_node()
    if pl == null:
        return false
    match p_str("trigger_when", "enter"):
        "airborne":
            return not pl.is_on_floor()
        "grounded":
            return pl.is_on_floor()
    return true


func _try_trigger() -> void:
    if triggered or not _player_inside:
        return
    if _condition_met():
        trigger()


func trigger() -> void:
    if triggered:
        return
    triggered = true
    _telegraph()
    var d := p_float("delay", 0.0)
    if d > 0.0:
        after(d, _fire)
    else:
        _fire()


func _fire() -> void:
    activated.emit()
    play_near(p_str("sfx_trigger", ""))
    _activate()


func reset_trap() -> void:
    _gen += 1
    if _tween != null and _tween.is_valid():
        _tween.kill()
    _tween = null
    triggered = false
    _player_inside = false
    _time = 0.0
    position = _origin
    modulate = Color.WHITE
    visible = true
    _on_reset()
    queue_redraw()


# ------------------------------------------------------------------ per-frame
func _physics_process(delta: float) -> void:
    _time += delta
    if rearm and triggered and not _player_inside:
        _away += delta
        if _away >= REARM_DELAY:
            _away = 0.0
            reset_trap()
    else:
        _away = 0.0
    if not _player_inside and not triggered and _trigger_zone != null:
        # After a respawn the player may already stand inside the zone: no "entered" signal
        # comes then, so the zone is checked directly. Every visit arms the trap again.
        for b in _trigger_zone.get_overlapping_bodies():
            if b.is_in_group("player"):
                _player_inside = true
                _visits += 1
                break
    if _player_inside and not triggered:
        _try_trigger()
    _tick(delta)
    _check_hazards()


func _check_hazards() -> void:
    if not _can_hurt():
        return
    for area in _hazards:
        var a := area as Area2D
        if a == null or not a.monitoring:
            continue
        for body in a.get_overlapping_bodies():
            if body.is_in_group("player"):
                _on_hit(body)
                AudioManager.play_sfx(p_str("sfx_hit", "spike"))
                body.hurt(trap_id)
                return
