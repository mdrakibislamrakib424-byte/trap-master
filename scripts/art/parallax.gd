extends Control
## Two scrolling mountain layers of a world (Phase 10). Lives in a CanvasLayer behind the
## level and follows the camera, repeating sideways for ever.

const Art = preload("res://scripts/art/art.gd")
const SIZE := Vector2(1920.0, 720.0)
const HORIZON := 0.64          # where the art's ground line sits on the screen
const ART_GROUND := 660.0

var world := 1
var _layers: Array = []        # [TextureRect, factor]
var _fill: ColorRect = null


func _ready() -> void:
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    for entry in [["bg_far_%d" % world, 0.10], ["bg_near_%d" % world, 0.25]]:
        var t := Art.tex(str(entry[0]))
        if t == null:
            continue
        var r := TextureRect.new()
        r.texture = t
        r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        r.stretch_mode = TextureRect.STRETCH_TILE
        r.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
        r.mouse_filter = Control.MOUSE_FILTER_IGNORE
        add_child(r)
        _layers.append([r, float(entry[1])])
    var near := Art.tex("bg_near_%d" % world)
    if near != null:
        # solid ground colour below the art (seen through pits)
        var img := near.get_image()
        if img != null:
            if img.is_compressed():
                img.decompress()
            _fill = ColorRect.new()
            _fill.color = img.get_pixel(0, img.get_height() - 1)
            _fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
            add_child(_fill)
    _update()


func _process(_delta: float) -> void:
    _update()


func _update() -> void:
    var view := get_viewport().get_visible_rect().size
    var cam := get_viewport().get_camera_2d()
    var centre := cam.get_screen_center_position() if cam != null else Vector2(0.0, 500.0)
    var base := view.y * HORIZON - ART_GROUND
    for layer in _layers:
        var r: TextureRect = layer[0]
        var factor: float = layer[1]
        var lift := clampf((500.0 - centre.y) * factor * 0.5, -60.0, 90.0)
        r.size = Vector2((ceilf(view.x / SIZE.x) + 1.0) * SIZE.x, SIZE.y)
        r.position = Vector2(-fposmod(centre.x * factor, SIZE.x), base + lift)
    if _fill != null and not _layers.is_empty():
        var last: TextureRect = _layers[_layers.size() - 1][0]
        var from := last.position.y + SIZE.y - 1.0
        _fill.position = Vector2(0.0, from)
        _fill.size = Vector2(view.x, maxf(view.y - from, 0.0))
