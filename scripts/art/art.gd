extends RefCounted
## Phase 10: loads the pixel art of assets/art (made by tools/make_art.py).
## Every helper returns false / null when a file is missing, so drawers keep their code art.

const DIR := "res://assets/art/"
const TILE := 64.0

static var _cache: Dictionary = {}


static func tex(name: String) -> Texture2D:
    if _cache.has(name):
        return _cache[name]
    var path := DIR + name + ".png"
    var found: Texture2D = null
    if ResourceLoader.exists(path):
        found = load(path) as Texture2D
    _cache[name] = found
    return found


## Whole texture stretched into `rect`.
static func put(canvas: CanvasItem, name: String, rect: Rect2, mod: Color = Color.WHITE) -> bool:
    var t := tex(name)
    if t == null:
        return false
    canvas.draw_texture_rect(t, rect, false, mod)
    return true


## One frame of a sideways sprite sheet with `count` frames.
static func put_frame(canvas: CanvasItem, name: String, frame: int, count: int, rect: Rect2, mod: Color = Color.WHITE) -> bool:
    var t := tex(name)
    if t == null:
        return false
    var fw := float(t.get_width()) / float(count)
    canvas.draw_texture_rect_region(t, rect, Rect2(float(posmod(frame, count)) * fw, 0.0, fw, float(t.get_height())), mod)
    return true


## World tiles: inner tile everywhere, surface tile along the top.
## The canvas item needs texture_repeat enabled.
static func block(canvas: CanvasItem, world: int, rect: Rect2, surface: bool = true, alpha: float = 1.0) -> bool:
    var fill := tex("tile_fill_%d" % world)
    var top := tex("tile_top_%d" % world)
    if fill == null or top == null:
        return false
    var mod := Color(1.0, 1.0, 1.0, alpha)
    canvas.draw_texture_rect(fill, rect, true, mod)
    if surface:
        canvas.draw_texture_rect(top, Rect2(rect.position, Vector2(rect.size.x, minf(TILE, rect.size.y))), true, mod)
    return true


## Soft additive light. Add it as a child; it is skipped by callers on low graphics.
static func glow(color: Color, radius: float) -> Sprite2D:
    var s := Sprite2D.new()
    s.texture = tex("glow")
    s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
    s.scale = Vector2.ONE * (radius / 64.0)
    s.modulate = color
    var m := CanvasItemMaterial.new()
    m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
    s.material = m
    s.show_behind_parent = true
    return s


## Small burst of coloured squares that falls like confetti.
static func confetti() -> CPUParticles2D:
    var p := CPUParticles2D.new()
    p.amount = 70
    p.lifetime = 1.6
    p.one_shot = true
    p.explosiveness = 0.9
    p.direction = Vector2.UP
    p.spread = 70.0
    p.initial_velocity_min = 260.0
    p.initial_velocity_max = 620.0
    p.gravity = Vector2(0.0, 700.0)
    p.scale_amount_min = 4.0
    p.scale_amount_max = 8.0
    p.angular_velocity_min = -360.0
    p.angular_velocity_max = 360.0
    var colors := Gradient.new()
    colors.set_color(0, Color("ffd43b"))
    colors.set_color(1, Color("5ad1ff"))
    colors.add_point(0.33, Color("ff6fae"))
    colors.add_point(0.66, Color("58c46c"))
    p.color_initial_ramp = colors
    return p
