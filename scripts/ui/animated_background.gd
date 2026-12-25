extends Control
## Animated background of every menu and screen: a nature picture (assets/backgrounds) that drifts
## slowly, a soft dark layer so the texts stay easy to read, and floating specks of light.
## Without the pictures it draws the old gradient with red spikes.
##
## The picture is chosen by the screen that owns it (PAGE_PICTURES) or by set_variant().

const TOP := Color("090a16")
const BOTTOM := Color("2b1033")
const SPIKE := Color("e63946")
const FLOOR_SPIKE := Color("12061a")
const COUNT := 26
const PICTURE_DIR := "res://assets/backgrounds/bg_%s.jpg"
const DEFAULT_PICTURE := "forest"
## picture of a screen, by the name of its script file
const PAGE_PICTURES := {
    "main_menu": "home",    # only the home page: replace assets/backgrounds/bg_home.jpg with your own picture
    "level_select": "forest",
    "modes_screen": "meadow",
    "characters_screen": "cherry",
    "shop_screen": "cliff",
    "achievements_screen": "peaks",
    "profile_screen": "aurora",
    "challenges_screen": "lavender",
    "leaderboard_screen": "snow",
    "account_screen": "snow",
    "online_levels_screen": "snow",
    "game_placeholder": "castle",
}
## picture of a world (level select)
const WORLD_PICTURES := {1: "forest", 2: "desert", 3: "lava", 4: "snow", 5: "castle", 6: "void"}
const SPECKS := 34

var _parts: Array = []
var _specks: Array = []
var _time := 0.0
var _picture: Texture2D = null
var _picture_name := ""


func _ready() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    var vs := get_viewport_rect().size
    for i in COUNT:
        _parts.append(_spawn(vs, true))
    for i in SPECKS:
        _specks.append(_new_speck(vs, true))
    if _picture == null:
        set_picture(_auto_picture())


## Name of the picture that fits the screen this background was added to.
func _auto_picture() -> String:
    var owner_node := get_parent()
    if owner_node != null:
        var script := owner_node.get_script() as Script
        if script != null:
            var file := script.resource_path.get_file().get_basename()
            if PAGE_PICTURES.has(file):
                return str(PAGE_PICTURES[file])
    return DEFAULT_PICTURE


## Shows the picture bg_<name>.jpg. An unknown name keeps the old look.
func set_picture(picture_name: String) -> void:
    if picture_name == _picture_name and _picture != null:
        return
    _picture_name = picture_name
    var path := PICTURE_DIR % picture_name
    _picture = null
    if ResourceLoader.exists(path):
        _picture = load(path) as Texture2D
    queue_redraw()


func set_world(world_id: int) -> void:
    set_picture(str(WORLD_PICTURES.get(world_id, DEFAULT_PICTURE)))


func _new_speck(vs: Vector2, anywhere: bool) -> Dictionary:
    var y := randf() * vs.y
    if not anywhere:
        y = vs.y + randf_range(10.0, 80.0)
    return {
        "x": randf() * vs.x,
        "y": y,
        "speed": randf_range(8.0, 26.0),
        "r": randf_range(1.6, 5.5),
        "alpha": randf_range(0.10, 0.34),
        "sway": randf_range(0.4, 1.4),
        "phase": randf() * TAU,
    }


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
    if _picture != null:
        for q in _specks:
            q["y"] = float(q["y"]) - float(q["speed"]) * delta
            if float(q["y"]) < -20.0:
                q.merge(_new_speck(vs, false), true)
    else:
        for p in _parts:
            p["y"] = float(p["y"]) - float(p["speed"]) * delta
            p["rot"] = float(p["rot"]) + float(p["spin"]) * delta
            if float(p["y"]) < -60.0:
                p.merge(_spawn(vs, false), true)
    queue_redraw()


## The picture, slightly larger than the screen and drifting, then a dark layer and light specks.
func _draw_picture(w: float, h: float) -> void:
    var tsize := _picture.get_size()
    var k := maxf(w / tsize.x, h / tsize.y) * 1.08
    var shown := tsize * k
    var drift := Vector2(sin(_time * 0.11) * (shown.x - w) * 0.42, cos(_time * 0.08) * (shown.y - h) * 0.4)
    draw_texture_rect(_picture, Rect2((Vector2(w, h) - shown) / 2.0 + drift, shown), false)
    # dark layer: lighter at the top, darker at the bottom, so texts and panels stand out
    var top := Color(0.02, 0.03, 0.08, 0.30)
    var bottom := Color(0.03, 0.02, 0.07, 0.66)
    draw_polygon(
        PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h), Vector2(0, h)]),
        PackedColorArray([top, top, bottom, bottom])
    )
    # soft dark edges
    var edge := Color(0, 0, 0, 0.0)
    var edge_dark := Color(0, 0, 0, 0.34)
    draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w * 0.16, 0), Vector2(w * 0.16, h), Vector2(0, h)]),
        PackedColorArray([edge_dark, edge, edge, edge_dark]))
    draw_polygon(PackedVector2Array([Vector2(w * 0.84, 0), Vector2(w, 0), Vector2(w, h), Vector2(w * 0.84, h)]),
        PackedColorArray([edge, edge_dark, edge_dark, edge]))
    for q in _specks:
        var sx := float(q["x"]) + sin(_time * float(q["sway"]) + float(q["phase"])) * 14.0
        draw_circle(Vector2(sx, float(q["y"])), float(q["r"]), Color(1, 1, 0.9, float(q["alpha"])))


func _draw() -> void:
    var w := size.x
    var h := size.y
    if w <= 0.0 or h <= 0.0:
        return
    if _picture != null:
        _draw_picture(w, h)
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
