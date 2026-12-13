extends "res://scripts/traps/trap_base.gd"
## Shared base of every enemy (Phase 8). Subclasses override small hooks and
## never touch _physics_process.
## Hooks: _max_height(), _make_body_hazard(), _build_enemy(), _init_motion(),
## _enemy_tick(delta), _enemy_reset(), _on_wake(), _always_awake().

var _w: float = 44.0
var _h: float = 40.0
var _t: float = 0.0
var _awake: bool = true
var _asleep_once: bool = false
var _inited: bool = false
var _active_range_sq: float = 810000.0
var _player: Node2D = null
var _facing: float = 1.0
var _squint: bool = false
var _body_hazard: Area2D = null


func _build() -> void:
    add_to_group("enemies")
    _w = p_float("w", 44.0)
    _h = minf(p_float("h", 40.0), _max_height())
    var ar: float = p_float("active_range", 900.0)
    _active_range_sq = ar * ar
    _body_hazard = _make_body_hazard()
    _build_enemy()


func _tick(delta: float) -> void:
    if _player == null or not is_instance_valid(_player):
        _player = player_node() as Node2D
    var near: bool = true
    if _player != null:
        near = global_position.distance_squared_to(_player.global_position) <= _active_range_sq
    if not near and _always_awake():
        near = true
    if near != _awake:
        _awake = near
        if near and _asleep_once:
            _on_wake()
    if not _awake:
        _asleep_once = true
        return
    if not _inited:
        _inited = true
        _init_motion()
    _t += delta
    _enemy_tick(delta)
    queue_redraw()


func _on_reset() -> void:
    _t = 0.0
    _awake = true
    _asleep_once = false
    _inited = false
    _squint = false
    _facing = 1.0
    _enemy_reset()
    queue_redraw()


# ---- hooks ------------------------------------------------------------
func _max_height() -> float:
    return 9999.0


func _make_body_hazard() -> Area2D:
    return add_hazard_rect(Rect2(-_w * 0.5, -_h, _w, _h))


func _build_enemy() -> void:
    pass


func _init_motion() -> void:
    pass


func _enemy_tick(_delta: float) -> void:
    pass


func _enemy_reset() -> void:
    pass


func _on_wake() -> void:
    pass


func _always_awake() -> bool:
    return false


# ---- helpers ----------------------------------------------------------
func dist_to_player() -> float:
    if _player == null or not is_instance_valid(_player):
        return INF
    return global_position.distance_to(_player.global_position)


func face_player() -> void:
    if _player != null and is_instance_valid(_player):
        _facing = 1.0 if _player.global_position.x >= global_position.x else -1.0


func reset_to_origin() -> void:
    position = _origin
    modulate = Color.WHITE
    _t = 0.0


## Two-frame body sprite stretched into `rect`; false if the art is missing.
func draw_body(sheet: String, rect: Rect2, frame: int = -1, mod: Color = Color.WHITE) -> bool:
    var f := int(_t * 6.0) if frame < 0 else frame
    return Art.put_frame(self, sheet, f, 2, rect, mod)


func draw_blob(c: Vector2, rx: float, ry: float, col: Color) -> void:
    draw_set_transform(c, 0.0, Vector2(rx, ry))
    draw_circle(Vector2.ZERO, 1.0, col)
    draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func draw_eyes(center: Vector2, facing: float, s: float = 1.0) -> void:
    var closed: bool = _squint or fposmod(_t, 2.6) < 0.12
    _draw_eye(center + Vector2(-7.0 * s, 0.0), 5.5 * s, facing, closed)
    _draw_eye(center + Vector2(7.0 * s, 0.0), 5.5 * s, facing, closed)


func _draw_eye(c: Vector2, r: float, facing: float, closed: bool) -> void:
    if closed:
        draw_line(c + Vector2(-r, 0.0), c + Vector2(r, 0.0), Color(0.1, 0.07, 0.07), 2.5)
        return
    draw_circle(c, r, Color(1.0, 1.0, 0.95))
    draw_circle(c + Vector2(facing * r * 0.35, 0.0), r * 0.5, Color(0.08, 0.08, 0.1))
