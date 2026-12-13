extends Node2D
## Shared kill-on-touch projectile (shooters and bosses).
## Frees itself on solids (raycast on layer 1), at end of lifetime and on
## reset_trap(). Global cap of MAX_LIVE; the oldest one is freed first.

const Art = preload("res://scripts/art/art.gd")
const MAX_LIVE := 40

static var _live: Array = []

var velocity: Vector2 = Vector2.ZERO
var radius: float = 12.0
var lifetime: float = 3.0
var gravity: float = 0.0
var cause: String = "projectile"
var style: String = "ball"
var color: Color = Color(1.0, 0.45, 0.15)
var source: Node = null

var _age: float = 0.0
var _area: Area2D = null
var _ray: PhysicsRayQueryParameters2D = null
var _player = null
var _gated: bool = false
var _poly: PackedVector2Array = PackedVector2Array()


func setup(vel: Vector2, r: float, life: float, grav: float = 0.0, cause_id: String = "projectile", src: Node = null, st: String = "ball", col: Color = Color(1.0, 0.45, 0.15)) -> void:
    velocity = vel
    radius = r
    lifetime = life
    gravity = grav
    cause = cause_id
    source = src
    style = st
    color = col
    _gated = src != null and src.has_method("grace_ok")


func _ready() -> void:
    add_to_group("traps")
    add_to_group("projectiles")
    add_to_group("spawned")
    _register()
    _area = Area2D.new()
    _area.collision_layer = 0
    _area.collision_mask = 1
    var cs := CollisionShape2D.new()
    var sh := CircleShape2D.new()
    sh.radius = radius
    cs.shape = sh
    _area.add_child(cs)
    add_child(_area)
    _ray = PhysicsRayQueryParameters2D.create(Vector2.ZERO, Vector2.ZERO, 1)
    _player = get_tree().get_first_node_in_group("player")
    if _player != null:
        _ray.exclude = [_player.get_rid()]
    _build_poly()
    if GameData.high_quality and (style == "meteor" or style == "ball") and Art.tex("glow") != null:
        add_child(Art.glow(Color(color.r, color.g, color.b, 0.55), radius * 3.0))
    queue_redraw()


func _exit_tree() -> void:
    _live.erase(self)


func _register() -> void:
    _live.append(self)
    var valid: int = 0
    for n in _live:
        if is_instance_valid(n) and not n.is_queued_for_deletion():
            valid += 1
    while valid > MAX_LIVE and not _live.is_empty():
        var old = _live.pop_front()
        if is_instance_valid(old) and not old.is_queued_for_deletion():
            old.queue_free()
            valid -= 1


func reset_trap() -> void:
    queue_free()


func _physics_process(delta: float) -> void:
    _age += delta
    if _age >= lifetime:
        queue_free()
        return
    var prev: Vector2 = global_position
    velocity.y += gravity * delta
    global_position = prev + velocity * delta
    _ray.from = prev
    _ray.to = global_position
    var hit: Dictionary = get_world_2d().direct_space_state.intersect_ray(_ray)
    if not hit.is_empty():
        queue_free()
        return
    if style == "meteor":
        queue_redraw()
    if _player != null and is_instance_valid(_player) and _area.overlaps_body(_player):
        if _gated and (not is_instance_valid(source) or not source.grace_ok()):
            return
        AudioManager.play_sfx("thud")
        _player.hurt(cause)


func _build_poly() -> void:
    if style == "icicle":
        _poly = PackedVector2Array([Vector2(-radius, -radius * 1.6), Vector2(radius, -radius * 1.6), Vector2(0.0, radius * 1.8)])
    elif style == "rock":
        for i in 8:
            var a: float = TAU * float(i) / 8.0
            var k: float = 0.82 + 0.18 * float((i * 5) % 3) / 2.0
            _poly.append(Vector2(cos(a), sin(a)) * radius * k)


func _draw() -> void:
    if _draw_sprite():
        return
    match style:
        "icicle":
            var p: PackedVector2Array = _poly
            if gravity < 0.0:
                p = PackedVector2Array([Vector2(-radius, radius * 1.6), Vector2(radius, radius * 1.6), Vector2(0.0, -radius * 1.8)])
            draw_colored_polygon(p, color)
            draw_circle(Vector2(0.0, 0.0), radius * 0.3, Color(1.0, 1.0, 1.0, 0.7))
        "rock":
            draw_colored_polygon(_poly, color)
            draw_line(Vector2(-radius * 0.4, -radius * 0.3), Vector2(radius * 0.1, radius * 0.2), color.darkened(0.4), 2.0)
        "meteor":
            var back: Vector2 = -velocity.normalized() * radius * 2.4
            draw_line(Vector2.ZERO, back, Color(1.0, 0.6, 0.1, 0.6), radius * 1.4)
            draw_circle(Vector2.ZERO, radius, Color(1.0, 0.35, 0.05))
            draw_circle(Vector2.ZERO, radius * 0.55, Color(1.0, 0.9, 0.4))
        "tumble":
            draw_circle(Vector2.ZERO, radius, Color(0.62, 0.45, 0.22))
            for i in 4:
                var a: float = float(i) * PI * 0.25 + float(Engine.get_physics_frames()) * 0.0
                draw_line(Vector2(cos(a), sin(a)) * radius, -Vector2(cos(a), sin(a)) * radius, Color(0.4, 0.27, 0.12), 2.0)
        "snow":
            draw_circle(Vector2.ZERO, radius, Color(0.95, 0.98, 1.0))
            draw_arc(Vector2.ZERO, radius, 0.0, TAU, 20, Color(0.55, 0.75, 0.95), 3.0)
        _:
            draw_circle(Vector2.ZERO, radius * 1.35, Color(color.r, color.g, color.b, 0.3))
            draw_circle(Vector2.ZERO, radius, color)
            draw_circle(Vector2.ZERO, radius * 0.5, color.lightened(0.6))


func _draw_sprite() -> bool:
    var r := radius
    match style:
        "icicle":
            var down := 1.0 if gravity >= 0.0 else -1.0
            if Art.tex("p_icicle") == null:
                return false
            draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, down))
            Art.put(self, "p_icicle", Rect2(-r * 1.2, -r * 1.8, r * 2.4, r * 3.8), color)
            draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
            return true
        "rock":
            return Art.put(self, "p_rock", Rect2(-r * 1.15, -r * 1.15, r * 2.3, r * 2.3), color)
        "meteor":
            var back: Vector2 = -velocity.normalized() * r * 2.4
            draw_line(Vector2.ZERO, back, Color(1.0, 0.6, 0.1, 0.6), r * 1.4)
            return Art.put(self, "p_meteor", Rect2(-r * 1.15, -r * 1.15, r * 2.3, r * 2.3))
        "snow":
            return Art.put(self, "p_snow", Rect2(-r * 1.1, -r * 1.1, r * 2.2, r * 2.2))
        "tumble":
            return Art.put(self, "p_tumble", Rect2(-r * 1.1, -r * 1.1, r * 2.2, r * 2.2))
        _:
            return Art.put(self, "p_orb", Rect2(-r * 1.2, -r * 1.2, r * 2.4, r * 2.4), color)
