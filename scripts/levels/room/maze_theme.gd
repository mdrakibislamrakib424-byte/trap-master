extends RefCounted
## The ten worlds of the maze levels (art made by tools/make_maze_art.py).

const DIR := "res://assets/art/maze/"
const COUNT := 110
## colour of the light rim on the sides of walls, one per world
const EDGES := ["#8fd64b", "#ffd98a", "#e8f6ff", "#ff8a2a", "#9c92d8", "#b9a04a", "#35e0ff", "#c9a6ff", "#7fe0c4", "#ffe27a",
    "#f2a62a", "#e8b874", "#35e0b0", "#f2c230", "#c8c8e0", "#a8e03a", "#b8b070", "#ff9ac4", "#ffffff", "#8affd0",
    "#9be04a", "#5cc080", "#b898f0", "#9adc6a", "#f0fcff", "#f4a868", "#f0c060", "#e8b830", "#b07a44", "#e8b830",
    "#d8a838", "#4aa850", "#f2c230", "#6a8a34", "#ffd0c8", "#c84030", "#d8f0f0", "#a8f070", "#ffe070", "#e8c040",
    "#ff7a2a", "#b070ff", "#ff9a3a", "#f4f070", "#ff8a2a", "#ff5a4a", "#c8bcb8", "#ff8a4a", "#8a90b0", "#ffe070",
    "#e8dcb0", "#f2a040", "#e8783a", "#ff6a8a", "#c8a060", "#d8a030", "#4ad8b0", "#e8a070", "#ffc888", "#ff3a4a", "#e8f6ff", "#9ae0ff", "#ffe0b0", "#8affd8", "#d0c0ff", "#e8fbff", "#ffffff", "#c8f8ff", "#ffffff", "#e8f6ff", "#f0f4f8", "#d8f8ff", "#f0f4ff", "#9ad0ff", "#ffe8c0", "#e8f0ff", "#e8f4ff", "#9ad0ff", "#e8eeff", "#cfe8ff", "#c8a0ff", "#d8d0c0", "#ff9a50", "#8affb0", "#ffb050", "#ffd870", "#b8a0ff", "#ff6a5a", "#f0d070", "#ff8a3a", "#c070ff", "#ff7a2a", "#c8d8ff", "#9a70ff", "#ff3a4a", "#ff8a3a", "#ffd070", "#a0c0ff", "#ff5a2a", "#ff2a5a", "#2affe4", "#f3ffc8", "#70ffe2", "#ff3acd", "#3aff69", "#c3ff70", "#ffe7a0", "#482aff", "#ff3ae0", "#ff2aa1"]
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
    ["#ffb02a", 40.0, 34.0, 36, 0.080],    # falling leaves
    ["#d8a860", 12.0, 8.0, 26, 0.045],     # sawdust
    ["#6affc0", -14.0, 6.0, 40, 0.055],    # spores
    ["#aab8d8", -6.0, 30.0, 22, 0.050],    # smoke flecks
    ["#ffffff", 2.0, 14.0, 60, 0.030],     # drifting stars
    ["#c8f060", -24.0, 6.0, 30, 0.065],    # swamp bubbles
    ["#d8ecff", 520.0, -90.0, 90, 0.022],  # rain
    ["#ffb8d4", 34.0, 40.0, 50, 0.070],    # petals
    ["#ff8ac0", 26.0, 10.0, 40, 0.050],    # sprinkles
    ["#8affd0", -20.0, 10.0, 36, 0.055],   # fireflies
    ["#fff6a0", -10.0, 14.0, 30, 0.050],   # dandelion seeds
    ["#ffffff", 8.0, 40.0, 24, 0.050],     # sea spray
    ["#e8c8ff", -12.0, 10.0, 40, 0.050],   # lavender petals
    ["#b8f080", 28.0, 22.0, 30, 0.070],    # bamboo leaves
    ["#ffffff", 40.0, 10.0, 80, 0.045],    # snow
    ["#f0b070", 4.0, 110.0, 50, 0.040],    # canyon dust
    ["#e8d8c0", -30.0, 10.0, 30, 0.080],   # steam
    ["#ffffff", -6.0, 20.0, 26, 0.060],    # cloud wisps
    ["#c8fff0", -18.0, 14.0, 34, 0.040],   # sea mist
    ["#ffe0a0", -10.0, 8.0, 40, 0.040],    # golden dust
    ["#ffe8b8", -4.0, 6.0, 46, 0.030],     # dust motes
    ["#fffbc0", -12.0, 10.0, 34, 0.050],   # pollen
    ["#ff8ac0", 14.0, 20.0, 40, 0.060],    # confetti
    ["#ffb060", -30.0, 14.0, 30, 0.050],   # ash
    ["#ffe05a", -14.0, 24.0, 50, 0.050],   # sparks
    ["#ffb060", -22.0, 12.0, 30, 0.060],   # lantern embers
    ["#ffffff", 30.0, 40.0, 60, 0.050],    # flurry
    ["#ffe85a", -20.0, 6.0, 24, 0.090],    # pixels
    ["#fff0a0", -10.0, 12.0, 34, 0.050],   # pollen
    ["#ffd84a", -12.0, 8.0, 50, 0.040],    # gold sparkle
    ["#ff8a2a", -52.0, 14.0, 50, 0.060],   # 41 embers
    ["#c890ff", -18.0, 10.0, 40, 0.050],   # 42 violet sparks
    ["#ffb040", -34.0, 16.0, 60, 0.050],   # 43 embers and ash
    ["#f4f070", -12.0, 10.0, 34, 0.060],   # 44 sulfur fumes
    ["#ffb030", -40.0, 30.0, 50, 0.040],   # 45 forge sparks
    ["#ff7a4a", -20.0, 8.0, 40, 0.045],    # 46 candle sparks
    ["#e0d8d4", 30.0, 36.0, 80, 0.040],    # 47 falling ash
    ["#ffa040", -44.0, 20.0, 56, 0.050],   # 48 burning flecks
    ["#9a9ab0", 6.0, 20.0, 40, 0.035],     # 49 coal dust
    ["#ffe880", -26.0, 12.0, 50, 0.050],   # 50 golden sparks
    ["#e8c898", 10.0, 40.0, 40, 0.040],    # 51 dust
    ["#ff9a3a", -46.0, 10.0, 46, 0.055],   # 52 temple embers
    ["#ff8a40", -30.0, 60.0, 44, 0.045],   # 53 canyon embers
    ["#ff9ab0", -8.0, 6.0, 40, 0.040],     # 54 crystal glints
    ["#b8a8a0", -14.0, 20.0, 34, 0.070],   # 55 battle smoke
    ["#ffb050", -28.0, 14.0, 46, 0.060],   # 56 burning paper
    ["#d8fff4", -22.0, 8.0, 36, 0.080],    # 57 steam
    ["#f0e8e0", -34.0, 10.0, 34, 0.085],   # 58 steam
    ["#fff0b0", -10.0, 14.0, 50, 0.040],   # 59 cloud sparks
    ["#ff4a3a", -46.0, 12.0, 70, 0.055],   # 60 hell sparks
    ["#ffffff", 46.0, 14.0, 70, 0.06],
    ["#bfe8ff", 30.0, 10.0, 40, 0.05],
    ["#ffffff", 52.0, 22.0, 80, 0.055],
    ["#8affd8", 12.0, 18.0, 34, 0.05],
    ["#e0d0ff", 18.0, 10.0, 36, 0.05],
    ["#ffffff", 24.0, 40.0, 50, 0.045],
    ["#ffffff", 90.0, 120.0, 160, 0.05],
    ["#c8f8ff", 16.0, 8.0, 36, 0.05],
    ["#ffffff", 40.0, 12.0, 60, 0.06],
    ["#e8f6ff", 44.0, 18.0, 66, 0.06],
    ["#f0f4f8", 34.0, 20.0, 54, 0.055],
    ["#d8f8ff", 60.0, 6.0, 60, 0.05],
    ["#f0f4ff", 30.0, 12.0, 56, 0.055],
    ["#9ad0ff", 14.0, 8.0, 30, 0.045],
    ["#ffe8c0", 36.0, 16.0, 50, 0.055],
    ["#e8f0ff", 48.0, 26.0, 84, 0.055],
    ["#e8f4ff", 26.0, 10.0, 44, 0.05],
    ["#9ad0ff", 18.0, 10.0, 40, 0.045],
    ["#e8eeff", 70.0, 70.0, 140, 0.05],
    ["#cfe8ff", 40.0, 12.0, 70, 0.06],
    ["#ffb040", -40.0, 10.0, 30, 0.055],
    ["#9a9aa8", -8.0, 8.0, 36, 0.045],
    ["#ff9a50", -44.0, 12.0, 40, 0.055],
    ["#8affb0", -14.0, 8.0, 32, 0.05],
    ["#ffb050", -30.0, 10.0, 34, 0.055],
    ["#ffd870", -18.0, 8.0, 30, 0.045],
    ["#b8a0ff", -10.0, 12.0, 34, 0.05],
    ["#ff6a5a", -36.0, 10.0, 40, 0.055],
    ["#f0d070", -14.0, 8.0, 30, 0.045],
    ["#ff8a3a", -56.0, 12.0, 56, 0.06],
    ["#c070ff", -16.0, 10.0, 36, 0.05],
    ["#ff7a2a", -60.0, 12.0, 60, 0.06],
    ["#c8d8ff", -8.0, 8.0, 30, 0.045],
    ["#9a70ff", -20.0, 10.0, 40, 0.05],
    ["#ff3a4a", -46.0, 12.0, 46, 0.055],
    ["#ff8a3a", -62.0, 12.0, 64, 0.06],
    ["#ffd070", -24.0, 8.0, 36, 0.05],
    ["#a0c0ff", 50.0, 40.0, 90, 0.045],
    ["#ff5a2a", -66.0, 12.0, 72, 0.06],
    ["#ff2a5a", -58.0, 12.0, 70, 0.06],
    ["#2affe4", -60.0, 12.0, 60, 0.06],    # 101
    ["#f3ffc8", -8.0, 8.0, 30, 0.045],    # 102
    ["#70ffe2", -20.0, 10.0, 40, 0.05],    # 103
    ["#ff3acd", -46.0, 12.0, 46, 0.055],    # 104
    ["#3aff69", -62.0, 12.0, 64, 0.06],    # 105
    ["#c3ff70", -24.0, 8.0, 36, 0.05],    # 106
    ["#ffe7a0", 50.0, 40.0, 90, 0.045],    # 107
    ["#482aff", -66.0, 12.0, 72, 0.06],    # 108
    ["#ff3ae0", -56.0, 12.0, 56, 0.06],    # 109
    ["#ff2aa1", -58.0, 12.0, 70, 0.06],    # 110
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


## A solid piece of a trap (platform, sliding wall, press) in the rock of the world.
## `world_at` is where the piece sits in the level, so that it lines up with the walls around it.
static func draw_block(canvas: CanvasItem, theme: int, rect: Rect2, world_at: Vector2, surface: bool, alpha: float) -> bool:
    var wall := tex(theme, "wall")
    if wall == null:
        return false
    canvas.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
    var k := wall.get_width() / 192.0            # texture pixels per pixel of the level
    var start := Vector2(fposmod(world_at.x, 192.0), fposmod(world_at.y, 192.0))
    var y := 0.0
    while y < rect.size.y:
        var ty := fposmod(start.y + y, 192.0)
        var h := minf(192.0 - ty, rect.size.y - y)
        var x := 0.0
        while x < rect.size.x:
            var tx := fposmod(start.x + x, 192.0)
            var w := minf(192.0 - tx, rect.size.x - x)
            canvas.draw_texture_rect_region(wall, Rect2(rect.position + Vector2(x, y), Vector2(w, h)),
                    Rect2(Vector2(tx, ty) * k, Vector2(w, h) * k), Color(1.0, 1.0, 1.0, alpha))
            x += w
        y += h
    var rim := edge(theme)
    rim.a = 0.85 * alpha
    canvas.draw_rect(rect, rim, false, 2.0)
    var cap := tex(theme, "cap")
    if surface and cap != null:
        var cw := cap.get_width() / 4.0
        var x := 0.0
        while x < rect.size.x:
            var w := minf(48.0, rect.size.x - x)
            canvas.draw_texture_rect_region(cap, Rect2(rect.position + Vector2(x, -8.0), Vector2(w, 32.0)),
                    Rect2(0.0, 0.0, cw * w / 48.0, cap.get_height()), Color(1.0, 1.0, 1.0, alpha))
            x += w
    return true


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
