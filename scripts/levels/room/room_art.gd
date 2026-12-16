extends Node2D
## Look of a maze level: textured walls with a floor surface, shading, ornaments and the
## fixed spikes. The sky behind it is maze_backdrop.gd. Without art it draws flat colours.

const MazeTheme = preload("res://scripts/levels/room/maze_theme.gd")

const C := 48.0
const PAD_SIDE := 3      # rock drawn outside the map
const PAD_TOP := 3
const PAD_BOTTOM := 11

var map: Array = []
var palette: Dictionary = {}
var theme := 1
var balls: Array = []    # columns of the swinging balls: no lamps near them
var ornaments := true

var _wall: Texture2D = null
var _cap: Texture2D = null
var _under: Texture2D = null
var _decor: Texture2D = null
var _hang: Texture2D = null


func _col(key: String, fallback: String) -> Color:
    return Color.html(str(palette.get(key, fallback)))


func _char(c: int, r: int) -> String:
    if r < 0 or r >= map.size() or c < 0 or c >= str(map[r]).length():
        return "#"
    return str(map[r])[c]


## Fake floors and secret rooms must look exactly like rock, so they count as solid here.
func _solid(c: int, r: int) -> bool:
    var ch := _char(c, r)
    return ch == "#" or ch == "f" or ch == "s"


func _ready() -> void:
    texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
    _wall = MazeTheme.tex(theme, "wall")
    _cap = MazeTheme.tex(theme, "cap")
    _under = MazeTheme.tex(theme, "under")
    _decor = MazeTheme.tex(theme, "decor")
    _hang = MazeTheme.tex(theme, "hang")


func _draw() -> void:
    if _wall == null:
        _draw_flat()
        return
    var cols := str(map[0]).length()
    var rows := map.size()
    for r in rows:
        for c in cols:
            if not _solid(c, r):
                _draw_shade(c, r)
    if ornaments:
        for r in rows:
            for c in cols:
                _draw_ornament(c, r)
    var tile := _wall.get_width() / 4.0
    for r in range(-PAD_TOP, rows + PAD_BOTTOM):
        for c in range(-PAD_SIDE, cols + PAD_SIDE):
            if _char(c, r) != "#":
                continue
            var src := Rect2(posmod(c, 4) * tile, posmod(r, 4) * tile, tile, tile)
            draw_texture_rect_region(_wall, Rect2(c * C, r * C, C, C), src, _rock_light(c, r))
    var rim := MazeTheme.edge(theme)
    rim.a = 0.6
    for r in rows:
        for c in cols:
            if _char(c, r) != "#":
                continue
            var at := Vector2(c * C, r * C)
            if not _solid(c - 1, r):
                draw_rect(Rect2(at, Vector2(4.0, C)), rim)
                draw_rect(Rect2(at, Vector2(1.0, C)), Color(0, 0, 0, 0.6))
            if not _solid(c + 1, r):
                draw_rect(Rect2(at + Vector2(C - 4.0, 0.0), Vector2(4.0, C)), rim)
                draw_rect(Rect2(at + Vector2(C - 1.0, 0.0), Vector2(1.0, C)), Color(0, 0, 0, 0.6))
    for r in rows:
        for c in cols:
            if _char(c, r) == "#":
                draw_trim(self, theme, Vector2(c * C, r * C), c, not _solid(c, r - 1), not _solid(c, r + 1))
    for r in rows:
        for c in cols:
            var ch := _char(c, r)
            if ch == "^" or ch == "v" or ch == "<" or ch == ">":
                draw_spike_cell(self, Vector2(c * C, r * C), ch, _col("spike", "#5c160e"), 1.0, theme)


## Rock that is buried on all sides is darker, which gives the walls depth.
func _rock_light(c: int, r: int) -> Color:
    for j in [-1, 0, 1]:
        for i in [-1, 0, 1]:
            if not _solid(c + i, r + j):
                return Color.WHITE
    return Color(0.66, 0.66, 0.66)


## Soft shadow in the open cells next to rock.
func _draw_shade(c: int, r: int) -> void:
    var at := Vector2(c * C, r * C)
    if _solid(c, r - 1):
        var steps := [0.27, 0.19, 0.11, 0.05]
        for i in 4:
            var a: float = steps[i]
            draw_rect(Rect2(at + Vector2(0.0, i * 4.0), Vector2(C, 4.0)), Color(0, 0, 0, a))
    if _solid(c - 1, r):
        draw_rect(Rect2(at, Vector2(8.0, C)), Color(0, 0, 0, 0.14))
    if _solid(c + 1, r):
        draw_rect(Rect2(at + Vector2(C - 8.0, 0.0), Vector2(8.0, C)), Color(0, 0, 0, 0.14))


## Plants, lamps and other harmless things. Cells with hidden spikes are treated like
## empty ones, so an ornament never gives a hidden spike away.
func _draw_ornament(c: int, r: int) -> void:
    var ch := _char(c, r)
    if ch != "." and ch != "h":
        return
    var at := Vector2(c * C, r * C)
    if _decor != null and _solid(c, r + 1) and posmod(c * 73 + r * 151, 9) == 0:
        var w := _decor.get_width() / 4.0
        var src := Rect2(posmod(c * 7 + r * 3, 4) * w, 0.0, w, _decor.get_height())
        draw_texture_rect_region(_decor, Rect2(at, Vector2(C, C)), src, Color(0.88, 0.88, 0.88))
    if _hang != null and _solid(c, r - 1) and not _solid(c, r + 1) and posmod(c * 41 + r * 97, 13) == 0:
        for b in balls:
            if absi(c - int(b)) <= 4:
                return
        draw_texture_rect(_hang, Rect2(at, Vector2(C, C * 2.0)), false, Color(1, 1, 1, 0.66))


## The floor surface above a rock cell and the trim below it. Also used by fake floors.
static func draw_trim(canvas: CanvasItem, world: int, at: Vector2, c: int, open_above: bool, open_below: bool) -> void:
    var under := MazeTheme.tex(world, "under")
    if open_below and under != null:
        var uw := under.get_width() / 4.0
        canvas.draw_texture_rect_region(under, Rect2(at + Vector2(0.0, C), Vector2(C, 16.0)),
                Rect2(posmod(c, 4) * uw, 0.0, uw, under.get_height()))
    var cap := MazeTheme.tex(world, "cap")
    if open_above and cap != null:
        var w := cap.get_width() / 4.0
        canvas.draw_texture_rect_region(cap, Rect2(at + Vector2(0.0, -8.0), Vector2(C, 32.0)),
                Rect2(posmod(c, 4) * w, 0.0, w, cap.get_height()))


## Two teeth on one side of a cell; `dir` is the way they point. Also used by hidden spikes.
static func draw_spike_cell(canvas: CanvasItem, at: Vector2, dir: String, color: Color, grow: float = 1.0, world: int = 0) -> void:
    if grow <= 0.05:
        return
    var part := "spike_u"
    match dir:
        "v":
            part = "spike_d"
        "<":
            part = "spike_l"
        ">":
            part = "spike_r"
    var art := MazeTheme.tex(world, part)
    if art != null:
        var grown := Rect2(at, Vector2(C, C))
        match dir:
            "^":
                grown = Rect2(at + Vector2(0.0, C * (1.0 - grow)), Vector2(C, C * grow))
            "v":
                grown = Rect2(at, Vector2(C, C * grow))
            "<":
                grown = Rect2(at + Vector2(C * (1.0 - grow), 0.0), Vector2(C * grow, C))
            _:
                grown = Rect2(at, Vector2(C * grow, C))
        canvas.draw_texture_rect(art, grown, false)
        return
    var h := 30.0 * grow
    for i in 2:
        var a := float(i) * 24.0
        var pts: PackedVector2Array
        match dir:
            "^":
                pts = PackedVector2Array([at + Vector2(a, C), at + Vector2(a + 12.0, C - h), at + Vector2(a + 24.0, C)])
            "v":
                pts = PackedVector2Array([at + Vector2(a, 0.0), at + Vector2(a + 24.0, 0.0), at + Vector2(a + 12.0, h)])
            "<":
                pts = PackedVector2Array([at + Vector2(C, a), at + Vector2(C - h, a + 12.0), at + Vector2(C, a + 24.0)])
            _:
                pts = PackedVector2Array([at + Vector2(0.0, a), at + Vector2(h, a + 12.0), at + Vector2(0.0, a + 24.0)])
        canvas.draw_colored_polygon(pts, color)


func _draw_flat() -> void:
    var wall := _col("wall", "#8f2a1c")
    var edge := _col("edge", "#c4512f")
    var back := _col("back", "#ffbe6b")
    var spike := _col("spike", "#5c160e")
    var cols := str(map[0]).length()
    var size := Vector2(cols * C, map.size() * C)
    draw_rect(Rect2(-1200.0, -1200.0, size.x + 2400.0, size.y + 2400.0), wall)
    draw_rect(Rect2(Vector2.ZERO, size), back)
    for r in map.size():
        for c in cols:
            var at := Vector2(c * C, r * C)
            var ch := _char(c, r)
            if ch == "#":
                draw_rect(Rect2(at, Vector2(C, C)), wall)
                if not _solid(c, r - 1):
                    draw_rect(Rect2(at, Vector2(C, 6.0)), edge)
            elif ch == "^" or ch == "v" or ch == "<" or ch == ">":
                draw_spike_cell(self, at, ch, spike)
