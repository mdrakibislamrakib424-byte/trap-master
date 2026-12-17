extends Button
## One card of the level select screen: a picture of the real level, its number and name,
## and a state. A locked card is only a little greyed out and shows a padlock and LOCKED.
##
##   var card := LevelCard.new()
##   card.setup(12, "Level name", LevelCard.STATE_OPEN, texture)

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const LockIcon = preload("res://scripts/ui/lock_icon.gd")

const STATE_LOCKED := "locked"
const STATE_OPEN := "open"
const STATE_DONE := "done"
const STATE_SPECIAL := "special"
const STATE_SOON := "soon"

const CARD_HEIGHT := 196.0
const GREY_SHADER := """
shader_type canvas_item;
uniform float grey = 0.0;
uniform float shade = 1.0;
void fragment() {
    vec4 c = texture(TEXTURE, UV);
    float g = dot(c.rgb, vec3(0.299, 0.587, 0.114));
    COLOR = vec4(mix(c.rgb, vec3(g), grey) * shade, c.a);
}
"""

static var _grey_material: ShaderMaterial = null

var number := 0
var state := STATE_OPEN


static func _locked_material() -> ShaderMaterial:
    if _grey_material == null:
        var sh := Shader.new()
        sh.code = GREY_SHADER
        _grey_material = ShaderMaterial.new()
        _grey_material.shader = sh
        _grey_material.set_shader_parameter("grey", 0.72)
        _grey_material.set_shader_parameter("shade", 0.78)
    return _grey_material


static func _frame(bg: Color, border: Color, width: int) -> StyleBoxFlat:
    var s := StyleBoxFlat.new()
    s.bg_color = bg
    s.border_color = border
    s.set_border_width_all(width)
    s.set_corner_radius_all(14)
    s.shadow_color = Color(0, 0, 0, 0.45)
    s.shadow_size = 6
    s.shadow_offset = Vector2(0, 3)
    return s


static func _badge_box(bg: Color) -> StyleBoxFlat:
    var s := StyleBoxFlat.new()
    s.bg_color = bg
    s.set_corner_radius_all(9)
    s.content_margin_left = 10
    s.content_margin_right = 10
    s.content_margin_top = 2
    s.content_margin_bottom = 2
    return s


static func _badge(badge_text: String, bg: Color, font_px: int) -> Label:
    var l := Label.new()
    l.text = badge_text
    l.add_theme_font_size_override("font_size", font_px)
    l.add_theme_color_override("font_color", Color.WHITE)
    l.add_theme_stylebox_override("normal", _badge_box(bg))
    l.mouse_filter = Control.MOUSE_FILTER_IGNORE
    return l


## `has_secret`: the secret star of this level was found.
func setup(level_number: int, level_name: String, level_state: String, picture: Texture2D, has_secret: bool = false) -> void:
    number = level_number
    state = level_state
    custom_minimum_size = Vector2(0.0, CARD_HEIGHT)
    size_flags_horizontal = Control.SIZE_EXPAND_FILL
    focus_mode = Control.FOCUS_NONE
    text = ""
    clip_contents = false
    var locked := state == STATE_LOCKED
    disabled = locked

    var base := Color(0.1, 0.11, 0.21, 0.96)
    var border := Color(1, 1, 1, 0.22)
    var width := 2
    var status_text := Loc.t("PLAY")
    var status_color := Color("ffffff")
    match state:
        STATE_DONE:
            border = Color("57d283")
            width = 3
            status_text = Loc.t("DONE")
            status_color = Color("7ee5a1")
        STATE_SPECIAL:
            border = Color("b36bff")
            width = 3
            status_color = Color("d2a8ff")
        STATE_LOCKED:
            base = Color(0.1, 0.11, 0.2, 0.7)
            border = Color(1, 1, 1, 0.1)
            status_text = Loc.t("LOCKED")
            status_color = Color(0.72, 0.75, 0.85, 0.75)
        STATE_SOON:
            border = Color(1, 1, 1, 0.12)
            status_text = Loc.t("COMING SOON")
            status_color = Color(0.72, 0.75, 0.85, 0.8)
    if has_secret:
        border = Color("ffc857")
        width = 3
    var hover_border := Color(border.r, border.g, border.b, 1.0)
    add_theme_stylebox_override("normal", _frame(base, border, width))
    add_theme_stylebox_override("hover", _frame(base.lightened(0.12), hover_border, 3))
    add_theme_stylebox_override("pressed", _frame(base.lightened(0.2), hover_border, 3))
    add_theme_stylebox_override("hover_pressed", _frame(base.lightened(0.2), hover_border, 3))
    add_theme_stylebox_override("disabled", _frame(base, border, width))
    add_theme_stylebox_override("focus", StyleBoxEmpty.new())

    var column := VBoxContainer.new()
    column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    column.offset_left = 6
    column.offset_top = 6
    column.offset_right = -6
    column.offset_bottom = -6
    column.add_theme_constant_override("separation", 3)
    column.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(column)

    var pic := TextureRect.new()
    pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
    pic.size_flags_vertical = Control.SIZE_EXPAND_FILL
    pic.custom_minimum_size = Vector2(0.0, 96.0)
    pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
    pic.clip_contents = true
    pic.texture = picture
    if locked:
        pic.material = _locked_material()
    column.add_child(pic)

    if picture == null:
        # no picture yet (a level that is not built): a calm dark panel
        var plain := ColorRect.new()
        plain.color = Color(0.05, 0.06, 0.12, 0.9)
        plain.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        plain.mouse_filter = Control.MOUSE_FILTER_IGNORE
        pic.add_child(plain)

    # number (top left)
    var num := _badge(str(number), Color(0, 0, 0, 0.62), 22)
    num.position = Vector2(8.0, 8.0)
    pic.add_child(num)

    # DONE / secret badges (top right)
    var tags := HBoxContainer.new()
    tags.add_theme_constant_override("separation", 6)
    tags.mouse_filter = Control.MOUSE_FILTER_IGNORE
    if state == STATE_DONE:
        tags.add_child(_badge(Loc.t("DONE"), Color(0.13, 0.5, 0.3, 0.92), 16))
    if has_secret:
        tags.add_child(_badge(Loc.t("SECRET"), Color(0.62, 0.45, 0.08, 0.95), 16))
    if tags.get_child_count() > 0:
        pic.add_child(tags)
        tags.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 8)

    # padlock (locked cards)
    if locked:
        var shade := ColorRect.new()
        shade.color = Color(0.03, 0.04, 0.1, 0.22)
        shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
        shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
        pic.add_child(shade)
        var lock := LockIcon.new()
        pic.add_child(lock)
        lock.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_MINSIZE)

    # name and state
    var title := Label.new()
    title.text = Loc.t(level_name)
    title.add_theme_font_size_override("font_size", 20)
    title.add_theme_color_override("font_color", Color(0.96, 0.96, 1.0, 0.62) if locked else UIKit.C_TEXT)
    title.clip_text = true
    title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    title.mouse_filter = Control.MOUSE_FILTER_IGNORE
    column.add_child(title)

    var status := Label.new()
    status.text = status_text
    status.add_theme_font_size_override("font_size", 15)
    status.add_theme_color_override("font_color", status_color)
    status.mouse_filter = Control.MOUSE_FILTER_IGNORE
    column.add_child(status)

    pressed.connect(func() -> void: AudioManager.feedback())
