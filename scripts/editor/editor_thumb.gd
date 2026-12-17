extends Control
## Phase 16: a small picture of a level, used in the lists (My Levels, Level Library).
## Draws the ground, the spikes, the traps and enemies as coloured dots, the flags, the start and the exit.

const Catalog = preload("res://scripts/editor/editor_catalog.gd")

var data: Dictionary = {}


func setup(level: Dictionary, picture_size: Vector2) -> void:
    data = level
    custom_minimum_size = picture_size
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    queue_redraw()


func _list(key: String) -> Array:
    var v: Variant = data.get(key, [])
    return v if v is Array else []


func _num(a: Variant, i: int) -> float:
    if a is Array and (a as Array).size() > i and ((a as Array)[i] is float or (a as Array)[i] is int):
        return float((a as Array)[i])
    return 0.0


func _bounds() -> Rect2:
    var first := true
    var out := Rect2()
    for b in _list("blocks"):
        var r := Rect2(_num(b, 0), _num(b, 1), _num(b, 2), _num(b, 3))
        out = r if first else out.merge(r)
        first = false
    for key in ["spawn", "exit"]:
        var p := Vector2(_num(data.get(key, []), 0), _num(data.get(key, []), 1))
        var pr := Rect2(p - Vector2(40, 120), Vector2(80, 160))
        out = pr if first else out.merge(pr)
        first = false
    if first:
        return Rect2(0, 0, 1000, 600)
    # the picture shows the playing area, not the deep ground below it
    var top := out.position.y - 120.0
    var spawn_y := _num(data.get("spawn", []), 1)
    out = Rect2(out.position.x - 40.0, top, out.size.x + 80.0, minf(out.end.y, spawn_y + 260.0) - top)
    return out


func _draw() -> void:
    var vs := size
    var top := Color("0d1020")
    var bottom := Color("1d2440")
    var fill := Color("26304f")
    var edge := Color("6f8cff")
    var w := int(_num([data.get("world", 1)], 0))
    if w >= 1 and w <= GameData.worlds.size():
        var th: Variant = (GameData.worlds[w - 1] as Dictionary).get("theme", {})
        if th is Dictionary:
            top = Color(str((th as Dictionary).get("bg_top", "#0d1020")))
            bottom = Color(str((th as Dictionary).get("bg_bottom", "#1d2440")))
            fill = Color(str((th as Dictionary).get("block_fill", "#26304f")))
            edge = Color(str((th as Dictionary).get("block_top", "#6f8cff")))
    draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(vs.x, 0), vs, Vector2(0, vs.y)]),
            PackedColorArray([top, top, bottom, bottom]))
    var b := _bounds()
    if b.size.x <= 1.0 or b.size.y <= 1.0:
        return
    var pad := 6.0
    var s := minf((vs.x - pad * 2.0) / b.size.x, (vs.y - pad * 2.0) / b.size.y)
    var origin := Vector2(pad, pad) + ((vs - Vector2(pad, pad) * 2.0) - b.size * s) * 0.5
    var clip := Rect2(Vector2.ZERO, vs)
    for blk in _list("blocks"):
        var r := Rect2(origin + (Vector2(_num(blk, 0), _num(blk, 1)) - b.position) * s, Vector2(_num(blk, 2), _num(blk, 3)) * s).intersection(clip)
        if r.size.x > 0.0 and r.size.y > 0.0:
            draw_rect(r, fill)
            draw_rect(Rect2(r.position, Vector2(r.size.x, minf(2.0, r.size.y))), edge)
    for sp in _list("spikes"):
        var p := origin + (Vector2(_num(sp, 0), _num(sp, 1)) - b.position) * s
        draw_line(p, p + Vector2(_num(sp, 2) * 32.0 * s, 0.0), Color(0.9, 0.92, 1.0), 2.0)
    for key in ["traps", "enemies"]:
        for item in _list(key):
            if not (item is Dictionary):
                continue
            var d: Dictionary = item
            var pos: Variant = d.get("pos", [])
            var tp := origin + (Vector2(_num(pos, 0), _num(pos, 1)) - b.position) * s
            var kind := "trap" if key == "traps" else "enemy"
            if clip.has_point(tp):
                draw_circle(tp, 2.4, Catalog.color_of(kind, str(d.get("type", ""))))
    for c in _list("checkpoints"):
        var cp := origin + (Vector2(_num(c, 0), _num(c, 1)) - b.position) * s
        draw_rect(Rect2(cp - Vector2(1.0, 7.0), Vector2(2.0, 8.0)), Color("2e9e5b"))
    var sp2 := origin + (Vector2(_num(data.get("spawn", []), 0), _num(data.get("spawn", []), 1)) - b.position) * s
    var ep := origin + (Vector2(_num(data.get("exit", []), 0), _num(data.get("exit", []), 1)) - b.position) * s
    draw_circle(sp2 - Vector2(0, 4), 3.5, Color(0.3, 0.65, 1.0))
    draw_circle(ep - Vector2(0, 5), 3.5, Color(1.0, 0.8, 0.35))
    draw_rect(clip, Color(1, 1, 1, 0.22), false, 1.5)
