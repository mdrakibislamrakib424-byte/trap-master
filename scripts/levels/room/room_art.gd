extends Node2D
## Flat, bold look of a maze level: background, walls with a light rim and the fixed spikes.

const C := 48.0

var map: Array = []
var palette: Dictionary = {}


func _col(key: String, fallback: String) -> Color:
    return Color.html(str(palette.get(key, fallback)))


func _solid(c: int, r: int) -> bool:
    if r < 0 or r >= map.size() or c < 0 or c >= str(map[r]).length():
        return true
    return str(map[r])[c] == "#"


func _draw() -> void:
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
            var ch := str(map[r])[c]
            if ch == "#":
                draw_rect(Rect2(at, Vector2(C, C)), wall)
                if (c * 7 + r * 13) % 5 == 0:
                    draw_rect(Rect2(at + Vector2(10.0, 14.0), Vector2(14.0, 8.0)), wall.darkened(0.2))
                if not _solid(c, r - 1):
                    draw_rect(Rect2(at, Vector2(C, 6.0)), edge)
                if not _solid(c, r + 1):
                    draw_rect(Rect2(at + Vector2(0.0, C - 5.0), Vector2(C, 5.0)), wall.darkened(0.35))
                if not _solid(c - 1, r):
                    draw_rect(Rect2(at, Vector2(5.0, C)), edge)
                if not _solid(c + 1, r):
                    draw_rect(Rect2(at + Vector2(C - 5.0, 0.0), Vector2(5.0, C)), edge)
            elif ch == "^" or ch == "v" or ch == "<" or ch == ">":
                draw_spike_cell(self, at, ch, spike)


## Two teeth on one side of a cell; `dir` is the way they point. Also used by hidden spikes.
static func draw_spike_cell(canvas: CanvasItem, at: Vector2, dir: String, color: Color, grow: float = 1.0) -> void:
    if grow <= 0.05:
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
