extends Control
## A small padlock, drawn with shapes (no font symbol needed). Used on locked level cards.

const BODY := Color("e9ecf6")
const BODY_SHADE := Color("aab1c8")
const KEYHOLE := Color("3a4060")


func _init() -> void:
    custom_minimum_size = Vector2(46.0, 56.0)
    mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
    var w := size.x
    var h := size.y
    if w <= 0.0 or h <= 0.0:
        return
    var body_top := h * 0.42
    # shackle
    var cx := w * 0.5
    var r := w * 0.27
    var shackle_y := body_top
    draw_arc(Vector2(cx, shackle_y), r, PI, TAU, 24, BODY_SHADE, 6.0, true)
    draw_line(Vector2(cx - r, shackle_y), Vector2(cx - r, body_top + 2.0), BODY_SHADE, 6.0)
    draw_line(Vector2(cx + r, shackle_y), Vector2(cx + r, body_top + 2.0), BODY_SHADE, 6.0)
    # body
    var body := StyleBoxFlat.new()
    body.bg_color = BODY
    body.set_corner_radius_all(8)
    body.draw(get_canvas_item(), Rect2(Vector2(w * 0.08, body_top), Vector2(w * 0.84, h - body_top)))
    # keyhole
    var ky := body_top + (h - body_top) * 0.42
    draw_circle(Vector2(cx, ky), w * 0.09, KEYHOLE)
    draw_rect(Rect2(cx - w * 0.035, ky, w * 0.07, (h - body_top) * 0.3), KEYHOLE)
