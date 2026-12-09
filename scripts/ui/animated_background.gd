extends Control
## Animated menu background: gradient, drifting red spikes, swaying floor spikes.

const TOP := Color("090a16")
const BOTTOM := Color("2b1033")
const SPIKE := Color("e63946")
const FLOOR_SPIKE := Color("12061a")
const COUNT := 26

var _parts: Array = []
var _time := 0.0


func _ready() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    var vs := get_viewport_rect().size
    for i in COUNT:
        _parts.append(_spawn(vs, true))


func _spawn(vs: Vector2, anywhere: bool) -> Dictionary:
    var y := randf() * vs.y
    if not anywhere:
        y = vs.y + randf_range(20.0, 160.0)
    return {
        "x": randf() * vs.x,
        "y": y,
        "speed": randf_range(14.0, 46.0),
        "size": randf_range(10.0, 34.0),
        "rot": randf() * TAU,
        "spin": randf_range(-0.6, 0.6),
        "alpha": randf_range(0.06, 0.22),
    }


func _process(delta: float) -> void:
    _time += delta
    var vs := get_viewport_rect().size
    for p in _parts:
        p["y"] = float(p["y"]) - float(p["speed"]) * delta
        p["rot"] = float(p["rot"]) + float(p["spin"]) * delta
        if float(p["y"]) < -60.0:
            p.merge(_spawn(vs, false), true)
    queue_redraw()


func _draw() -> void:
    var w := size.x
    var h := size.y
    if w <= 0.0 or h <= 0.0:
        return

    draw_polygon(
        PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h), Vector2(0, h)]),
        PackedColorArray([TOP, TOP, BOTTOM, BOTTOM])
    )

    for i in 6:
        draw_circle(Vector2(w * 0.78, h * 0.28), 380.0 - i * 55.0, Color(SPIKE, 0.022))

    for p in _parts:
        var c := Vector2(float(p["x"]), float(p["y"]))
        var s := float(p["size"])
        var r := float(p["rot"])
        var pts := PackedVector2Array([
            c + Vector2(0, -s).rotated(r),
            c + Vector2(s * 0.7, s * 0.6).rotated(r),
            c + Vector2(-s * 0.7, s * 0.6).rotated(r),
        ])
        draw_colored_polygon(pts, Color(SPIKE, float(p["alpha"])))

    var step := 64.0
    var count := int(w / step) + 2
    for i in count:
        var x := i * step
        var sway := sin(_time * 1.2 + i * 0.7) * 6.0
        var tip := h - 44.0 - sway - float(i % 3) * 10.0
        draw_colored_polygon(
            PackedVector2Array([Vector2(x, h + 2.0), Vector2(x + step * 0.5, tip), Vector2(x + step, h + 2.0)]),
            FLOOR_SPIKE
        )
        draw_polyline(
            PackedVector2Array([Vector2(x + step * 0.25, tip + 22.0), Vector2(x + step * 0.5, tip), Vector2(x + step * 0.75, tip + 22.0)]),
            Color(SPIKE, 0.35), 2.0
        )
