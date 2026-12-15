extends RefCounted
## The ten worlds of the maze levels (art made by tools/make_maze_art.py).

const DIR := "res://assets/art/maze/"
const COUNT := 10
## colour of the light rim on the sides of walls, one per world
const EDGES := ["#8fd64b", "#ffd98a", "#e8f6ff", "#ff8a2a", "#9c92d8", "#b9a04a", "#35e0ff", "#c9a6ff", "#7fe0c4", "#ffe27a"]
## particles in the air: [colour, fall speed (negative rises), drift, amount, size]
const AIR := [
    ["#c8e86a", 38.0, 26.0, 26, 0.075],    # leaves
    ["#ffe0a0", 6.0, 90.0, 46, 0.040],     # blowing sand
    ["#ffffff", 46.0, 14.0, 70, 0.060],    # snow
    ["#ffa22e", -52.0, 12.0, 44, 0.060],   # embers
    ["#ff9ad0", -8.0, 10.0, 24, 0.050],    # dim sparks
    ["#f08a2a", 34.0, 30.0, 26, 0.075],    # autumn leaves
    ["#52e8ff", 110.0, 2.0, 40, 0.035],    # neon rain
    ["#bff4ff", -10.0, 8.0, 40, 0.050],    # crystal dust
    ["#d8fbff", -44.0, 8.0, 34, 0.070],    # bubbles
    ["#fff2a8", -16.0, 12.0, 34, 0.055],   # golden motes
]


## Texture `part` of world `theme`, or null when the art is missing.
static func tex(theme: int, part: String) -> Texture2D:
    if theme < 1 or theme > COUNT:
        return null
    var path := DIR + "%d_%s.png" % [theme, part]
    if not ResourceLoader.exists(path):
        return null
    return load(path) as Texture2D


static func edge(theme: int) -> Color:
    return Color.html(str(EDGES[clampi(theme - 1, 0, COUNT - 1)]))


## Slow particles across the screen. `view` is the visible screen size.
static func air(theme: int, view: Vector2) -> CPUParticles2D:
    var look: Array = AIR[clampi(theme - 1, 0, COUNT - 1)]
    var fall: float = look[1]
    var drift: float = look[2]
    var size: float = look[4]
    var p := CPUParticles2D.new()
    if ResourceLoader.exists("res://assets/art/glow.png"):
        p.texture = load("res://assets/art/glow.png") as Texture2D
        p.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
    p.color = Color.html(str(look[0]))
    p.amount = int(look[3])
    p.lifetime = 12.0
    p.preprocess = 12.0
    p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
    p.emission_rect_extents = view / 2.0
    p.position = view / 2.0
    p.gravity = Vector2.ZERO
    p.direction = Vector2(drift, fall).normalized()
    p.spread = 18.0
    var speed := Vector2(drift, fall).length()
    p.initial_velocity_min = speed * 0.6
    p.initial_velocity_max = speed * 1.3
    p.scale_amount_min = size * 0.6
    p.scale_amount_max = size * 1.6
    return p
