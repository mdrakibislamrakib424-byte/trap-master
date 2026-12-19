extends Node2D
## BossZone: one generic timed boss hazard (shockwave, vine, geyser, beam, spike
## burst, clone body, warning marker). It shows a warning for `tele_time` seconds,
## then is deadly for `active_time` seconds while moving at `velocity`, then frees
## itself. Zones join the "traps" group, so a respawn frees them.

var rect: Rect2 = Rect2(-20.0, -40.0, 40.0, 40.0)
var tele_time: float = 0.8
var active_time: float = 0.6
var velocity: Vector2 = Vector2.ZERO
var cause: String = "boss"
var color: Color = Color(1.0, 0.3, 0.2)
var style: String = "block"
var sfx: String = ""
var lethal: bool = true
var source: Node = null

var _age: float = 0.0
var _fired: bool = false
var _player: Node2D = null


func setup(r: Rect2, tele: float, active: float, col: Color, cause_id: String, src: Node, vel: Vector2 = Vector2.ZERO, st: String = "block", sound: String = "", is_lethal: bool = true) -> void:
    rect = r
    tele_time = tele
    active_time = active
    color = col
    cause = cause_id
    source = src
    velocity = vel
    style = st
    sfx = sound
    lethal = is_lethal


## The smoke test calls trigger() on every node of the "traps" group; a boss zone just has nothing to trigger.
func trigger() -> void:
    pass


func _ready() -> void:
    add_to_group("traps")
    add_to_group("boss_spawn")
    _player = get_tree().get_first_node_in_group("player") as Node2D


func reset_trap() -> void:
    queue_free()


func _physics_process(delta: float) -> void:
    _age += delta
    if _age >= tele_time + active_time:
        queue_free()
        return
    if _age >= tele_time:
        if not _fired:
            _fired = true
            if sfx != "":
                AudioManager.play_sfx(sfx)
        position += velocity * delta
        if lethal:
            _check_player()
    queue_redraw()


func _check_player() -> void:
    if _player == null or not is_instance_valid(_player):
        return
    if source != null and is_instance_valid(source) and source.has_method("grace_ok"):
        if not bool(source.call("grace_ok")):
            return
    var pr := Rect2(_player.global_position + Vector2(-16.0, -52.0), Vector2(32.0, 50.0))
    var zr := Rect2(global_position + rect.position, rect.size)
    if zr.intersects(pr):
        AudioManager.play_sfx("thud")
        _player.call("hurt", cause)


func _draw() -> void:
    if _age < tele_time:
        _draw_warning()
    elif style != "marker":
        _draw_active()


func _draw_warning() -> void:
    var pulse: float = 0.5 + 0.5 * sin(_age * 16.0)
    var warn := Color(color.r, color.g, color.b, 0.9)
    if style == "column" or style == "spike" or style == "clone":
        var strip := Rect2(rect.position.x, -8.0, rect.size.x, 8.0)
        draw_rect(strip, Color(color.r, color.g, color.b, 0.35 + 0.45 * pulse))
        draw_rect(rect, Color(color.r, color.g, color.b, 0.12), false, 2.0)
        return
    draw_rect(rect, Color(color.r, color.g, color.b, 0.10 + 0.18 * pulse))
    draw_rect(rect, warn, false, 3.0)
    if style == "marker":
        var c := Vector2(rect.get_center().x, rect.position.y - 14.0)
        draw_colored_polygon(PackedVector2Array([c + Vector2(-9.0, -10.0), c + Vector2(9.0, -10.0), c + Vector2(0.0, 8.0)]), warn)


func _draw_active() -> void:
    var dark := color.darkened(0.45)
    match style:
        "wave":
            var w: float = rect.size.x
            var h: float = rect.size.y
            var b: float = rect.position.y + h
            draw_colored_polygon(PackedVector2Array([
                Vector2(-w * 0.5, b), Vector2(-w * 0.5, b - h * 0.55), Vector2(-w * 0.2, b - h * 0.95),
                Vector2(w * 0.2, b - h * 0.95), Vector2(w * 0.5, b - h * 0.55), Vector2(w * 0.5, b)]), color)
            draw_line(Vector2(-w * 0.3, b - h * 0.6), Vector2(w * 0.3, b - h * 0.6), dark, 3.0)
        "column":
            draw_rect(rect, color)
            draw_rect(Rect2(rect.position.x + rect.size.x * 0.25, rect.position.y, rect.size.x * 0.5, rect.size.y), color.lightened(0.45))
            for i in 3:
                var fx: float = rect.position.x + rect.size.x * (0.2 + 0.3 * i)
                draw_colored_polygon(PackedVector2Array([Vector2(fx - 12.0, rect.position.y), Vector2(fx, rect.position.y - 26.0 - 8.0 * sin(_age * 20.0 + i)), Vector2(fx + 12.0, rect.position.y)]), color)
        "beam":
            draw_rect(rect, Color(color.r, color.g, color.b, 0.7))
            draw_rect(Rect2(rect.position.x, rect.position.y + rect.size.y * 0.25, rect.size.x, rect.size.y * 0.5), Color(1.0, 0.95, 0.6, 0.95))
        "spike":
            var count: int = maxi(int(rect.size.x / 30.0), 1)
            var sw: float = rect.size.x / float(count)
            for i in count:
                var sx: float = rect.position.x + i * sw
                draw_colored_polygon(PackedVector2Array([Vector2(sx, rect.end.y), Vector2(sx + sw * 0.5, rect.position.y), Vector2(sx + sw, rect.end.y)]), color)
        "clone":
            draw_rect(rect, Color(0.16, 0.05, 0.25, 0.92))
            draw_rect(rect, Color(0.75, 0.3, 1.0, 0.9), false, 3.0)
            var ey: Vector2 = Vector2(rect.get_center().x, rect.position.y + rect.size.y * 0.2)
            draw_circle(ey + Vector2(-16.0, 0.0), 7.0, Color(1.0, 0.85, 0.2))
            draw_circle(ey + Vector2(16.0, 0.0), 7.0, Color(1.0, 0.85, 0.2))
            for i in 3:
                var cx: float = rect.get_center().x - 40.0 + i * 40.0
                draw_colored_polygon(PackedVector2Array([Vector2(cx - 14.0, rect.position.y), Vector2(cx, rect.position.y - 26.0), Vector2(cx + 14.0, rect.position.y)]), Color(0.95, 0.75, 0.15))
        _:
            draw_rect(rect, color)
            draw_rect(rect, dark, false, 3.0)
