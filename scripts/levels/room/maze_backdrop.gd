extends Node2D
## Sky and two layers of scenery behind a maze level. Lives in screen space and
## scrolls a little with the camera, so the scenery looks far away.

const MazeTheme = preload("res://scripts/levels/room/maze_theme.gd")

const FAR := 0.12
const NEAR := 0.3

var theme := 1
var _sky: Texture2D = null
var _far: Texture2D = null
var _near: Texture2D = null
var _last := Vector3(INF, INF, INF)


func _ready() -> void:
    texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
    _sky = MazeTheme.tex(theme, "sky")
    _far = MazeTheme.tex(theme, "far")
    _near = MazeTheme.tex(theme, "near")


func _camera_scroll() -> float:
    var cam := get_viewport().get_camera_2d()
    if cam == null:
        return 0.0
    return cam.global_position.x * cam.zoom.x


func _process(_delta: float) -> void:
    var view := get_viewport().get_visible_rect().size
    var now := Vector3(snappedf(_camera_scroll(), 0.5), view.x, view.y)
    if now != _last:
        _last = now
        queue_redraw()


func _draw() -> void:
    var view := get_viewport().get_visible_rect().size
    if _sky != null:
        var size := _sky.get_size()
        var k := maxf(view.x / size.x, view.y / size.y)
        draw_texture_rect(_sky, Rect2((view - size * k) / 2.0, size * k), false)
    var scroll := _camera_scroll()
    _band(_far, scroll * FAR, view)
    _band(_near, scroll * NEAR, view)


func _band(t: Texture2D, offset: float, view: Vector2) -> void:
    if t == null:
        return
    var width := t.get_width() * view.y / t.get_height()
    var x := -fposmod(offset, width)
    while x < view.x:
        draw_texture_rect(t, Rect2(x, 0.0, width, view.y), false)
        x += width
