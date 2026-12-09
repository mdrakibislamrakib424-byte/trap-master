extends RefCounted
## Shared maths + drawing for the on-screen controls (used by the game and the editor).
## Each button is stored as: anchor ("left" or "right"), x = distance from that screen
## edge to the button centre, y = distance from the bottom edge to the button centre.

const BASE_DIAMETER := {
    "move_left": 150.0,
    "move_right": 150.0,
    "jump": 172.0,
    "dash": 150.0,
}
const LABELS := {
    "move_left": "<",
    "move_right": ">",
    "jump": "JUMP",
    "dash": "DASH",
}
const EDGE_PADDING := 8.0


## Left / right inset (in viewport units) for phone cut-outs and rounded corners.
static func safe_insets(vs: Vector2) -> Vector2:
    var win := DisplayServer.window_get_size()
    if win.x <= 0:
        return Vector2.ZERO
    var safe := DisplayServer.get_display_safe_area()
    var k := vs.x / float(win.x)
    var left := clampf(float(safe.position.x) * k, 0.0, 120.0)
    var right := clampf(float(win.x - safe.end.x) * k, 0.0, 120.0)
    return Vector2(left, right)


static func diameter(action: String) -> float:
    return float(BASE_DIAMETER[action]) * GameData.controls_scale


static func center_of(action: String, vs: Vector2) -> Vector2:
    var d := GameData.get_control(action)
    var half := diameter(action) / 2.0
    var insets := safe_insets(vs)
    var cx := 0.0
    if str(d["anchor"]) == "left":
        cx = float(d["x"]) + insets.x
    else:
        cx = vs.x - float(d["x"]) - insets.y
    var cy := vs.y - float(d["y"])
    cx = clampf(cx, half + EDGE_PADDING, vs.x - half - EDGE_PADDING)
    cy = clampf(cy, half + EDGE_PADDING, vs.y - half - EDGE_PADDING)
    return Vector2(cx, cy)


static func get_rects(vs: Vector2) -> Dictionary:
    var out := {}
    for action in GameData.CONTROL_ACTIONS:
        var a := str(action)
        var half := diameter(a) / 2.0
        var c := center_of(a, vs)
        out[a] = Rect2(c - Vector2(half, half), Vector2(half * 2.0, half * 2.0))
    return out


## Call from inside a CanvasItem's _draw(). `held` maps action -> bool.
static func draw_buttons(canvas: CanvasItem, rects: Dictionary, held: Dictionary, selected: String = "") -> void:
    var font := ThemeDB.fallback_font
    var op := GameData.controls_opacity
    for action in rects:
        var a := str(action)
        var r: Rect2 = rects[a]
        var center := r.get_center()
        var radius := r.size.x / 2.0
        var is_held := bool(held.get(a, false))
        var fill_alpha := op * (0.55 if is_held else 0.28)
        var ring_alpha := op * (1.0 if is_held else 0.75)
        var text_alpha := clampf(op + 0.25, 0.4, 1.0)
        canvas.draw_circle(center, radius, Color(1, 1, 1, fill_alpha))
        canvas.draw_arc(center, radius, 0.0, TAU, 56, Color(1, 1, 1, ring_alpha), 3.0)
        if a == selected:
            canvas.draw_arc(center, radius + 7.0, 0.0, TAU, 56, Color("ffc857"), 4.0)
        var is_arrow := a == "move_left" or a == "move_right"
        var font_size := int(54.0 * GameData.controls_scale) if is_arrow else int(30.0 * GameData.controls_scale)
        canvas.draw_string(font, Vector2(r.position.x, center.y + font_size * 0.35), str(LABELS[a]), HORIZONTAL_ALIGNMENT_CENTER, r.size.x, font_size, Color(1, 1, 1, text_alpha))
