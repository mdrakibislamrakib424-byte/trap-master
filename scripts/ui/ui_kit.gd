extends RefCounted
## Shared UI theme and helper builders for TRAP MASTER.
## Usage: const UIKit = preload("res://scripts/ui/ui_kit.gd")

const C_ACCENT := Color("e63946")
const C_ACCENT_HOVER := Color("f25563")
const C_ACCENT_DARK := Color("b02a35")
const C_GREEN := Color("2e9e5b")
const C_GREEN_DARK := Color("1f7a43")
const C_TEXT := Color("f4f4f8")
const C_MUTED := Color("9aa0b8")
const C_GOLD := Color("ffc857")
const C_CARD := Color(0.11, 0.12, 0.23, 0.88)
const C_PANEL := Color(0.07, 0.08, 0.16, 0.98)
const C_BORDER := Color(1, 1, 1, 0.16)

static var _theme: Theme = null

## Height kept free around the content of a modal (title, close button, margins).
const MODAL_RESERVE := 270.0


static func get_theme() -> Theme:
    if _theme == null:
        _theme = _build_theme()
    return _theme


## The theme is built once; call this after a setting that changes it (colour-friendly mode).
static func reset_theme() -> void:
    _theme = null


static func box(bg: Color, border: Color = Color(0, 0, 0, 0), border_w: int = 0, radius: int = 16, margin_h: int = 24, margin_v: int = 10) -> StyleBoxFlat:
    var s := StyleBoxFlat.new()
    s.bg_color = bg
    s.border_color = border
    s.set_border_width_all(border_w)
    s.set_corner_radius_all(radius)
    s.content_margin_left = margin_h
    s.content_margin_right = margin_h
    s.content_margin_top = margin_v
    s.content_margin_bottom = margin_v
    return s


## A raised button: rounded, a soft shadow and a thicker lower edge. Same size and margins as before.
static func _raised(bg: Color, border: Color, shadow: bool, pressed: bool = false) -> StyleBoxFlat:
    var s := box(bg, border, 2, 18)
    s.border_width_bottom = 2 if pressed else 5
    s.border_color = border
    if shadow:
        s.shadow_color = Color(0, 0, 0, 0.35)
        s.shadow_size = 5
        s.shadow_offset = Vector2(0, 3)
    return s


static func _style_button(t: Theme, type_name: String, normal: Color, hover: Color, pressed: Color, border: Color) -> void:
    t.set_stylebox("normal", type_name, _raised(normal, border, true))
    t.set_stylebox("hover", type_name, _raised(hover, border, true))
    t.set_stylebox("pressed", type_name, _raised(pressed, border, false, true))
    t.set_stylebox("hover_pressed", type_name, _raised(pressed, border, false, true))
    t.set_stylebox("disabled", type_name, _raised(Color(normal, 0.45), Color(border, 0.35), false))
    t.set_stylebox("focus", type_name, StyleBoxEmpty.new())
    t.set_color("font_color", type_name, C_TEXT)
    t.set_color("font_hover_color", type_name, Color.WHITE)
    t.set_color("font_pressed_color", type_name, Color.WHITE)
    t.set_color("font_hover_pressed_color", type_name, Color.WHITE)
    t.set_color("font_disabled_color", type_name, Color(C_TEXT, 0.38))
    t.set_font_size("font_size", type_name, 28)


static func _build_theme() -> Theme:
    var t := Theme.new()
    t.default_font_size = 28
    t.default_font = Loc.ui_font()       # normal font + Bangla fallbacks (Phase 12)

    t.set_color("font_color", "Label", C_TEXT)
    t.set_font_size("font_size", "Label", 28)
    # a soft shadow under every text, so it stays easy to read on the pictures
    t.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.5))
    t.set_constant("shadow_offset_x", "Label", 0)
    t.set_constant("shadow_offset_y", "Label", 2)

    t.set_stylebox("panel", "PanelContainer", box(C_CARD, C_BORDER, 2, 18, 20, 12))
    t.add_type("ModalPanel")
    t.set_type_variation("ModalPanel", "PanelContainer")
    t.set_stylebox("panel", "ModalPanel", box(C_PANEL, Color(C_ACCENT, 0.55), 3, 24, 32, 26))

    _style_button(t, "Button", Color(0.13, 0.14, 0.27, 0.92), Color(0.2, 0.21, 0.38, 0.95), Color(0.28, 0.29, 0.5, 1.0), C_BORDER)

    t.add_type("PrimaryButton")
    t.set_type_variation("PrimaryButton", "Button")
    _style_button(t, "PrimaryButton", C_ACCENT_DARK, C_ACCENT_HOVER, C_ACCENT, Color(1, 1, 1, 0.3))

    t.add_type("DangerButton")
    t.set_type_variation("DangerButton", "Button")
    _style_button(t, "DangerButton", Color(0.35, 0.1, 0.14, 0.95), Color(0.5, 0.14, 0.2, 1.0), C_ACCENT, Color(C_ACCENT, 0.7))

    t.add_type("ToggleButton")
    t.set_type_variation("ToggleButton", "Button")
    _style_button(t, "ToggleButton", Color(0.2, 0.2, 0.3, 0.95), Color(0.26, 0.26, 0.38, 1.0), GameData.safe_color(C_GREEN), C_BORDER)

    t.add_type("LevelDoneButton")
    t.set_type_variation("LevelDoneButton", "Button")
    _style_button(t, "LevelDoneButton", GameData.safe_color(C_GREEN_DARK), GameData.safe_color(C_GREEN), GameData.safe_color(C_GREEN), Color(0.6, 1, 0.75, 0.5))

    t.add_type("LevelSecretButton")
    t.set_type_variation("LevelSecretButton", "Button")
    _style_button(t, "LevelSecretButton", GameData.safe_color(C_GREEN_DARK), GameData.safe_color(C_GREEN), GameData.safe_color(C_GREEN), C_GOLD)

    t.add_type("LevelSpecialButton")
    t.set_type_variation("LevelSpecialButton", "Button")
    _style_button(t, "LevelSpecialButton", Color(0.3, 0.14, 0.45, 0.95), Color(0.42, 0.2, 0.6, 1.0), Color(0.5, 0.25, 0.7, 1.0), Color("b36bff"))
    _style_slider(t)
    return t


static func _circle_icon(radius: int, fill: Color, ring: Color) -> ImageTexture:
    var size := radius * 2
    var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
    var centre := Vector2(radius - 0.5, radius - 0.5)
    for y in size:
        for x in size:
            var d := Vector2(x, y).distance_to(centre)
            if d <= radius - 5.0:
                img.set_pixel(x, y, fill)
            elif d <= radius - 0.5:
                img.set_pixel(x, y, ring)
    return ImageTexture.create_from_image(img)


## Big, thumb-friendly slider (Phase 11 volume sliders).
static func _style_slider(t: Theme) -> void:
    t.set_stylebox("slider", "HSlider", box(Color(0.2, 0.2, 0.3, 0.95), C_BORDER, 1, 8, 0, 6))
    t.set_stylebox("grabber_area", "HSlider", box(C_GREEN, Color(0, 0, 0, 0), 0, 8, 0, 6))
    t.set_stylebox("grabber_area_highlight", "HSlider", box(Color("43c97a"), Color(0, 0, 0, 0), 0, 8, 0, 6))
    var knob := _circle_icon(22, Color("f4f4f8"), C_GREEN_DARK)
    var knob_hot := _circle_icon(22, Color.WHITE, C_GOLD)
    t.set_icon("grabber", "HSlider", knob)
    t.set_icon("grabber_highlight", "HSlider", knob_hot)
    t.set_icon("grabber_disabled", "HSlider", knob)


# ------------------------------------------------------------------ builders
static func label(text: String, size: int = 28, color: Color = C_TEXT, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
    var l := Label.new()
    l.text = text
    l.add_theme_font_size_override("font_size", size)
    l.add_theme_color_override("font_color", color)
    l.horizontal_alignment = align
    return l


static func outlined(l: Label, outline: int = 8) -> Label:
    l.add_theme_constant_override("outline_size", outline)
    l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
    return l


static func button(text: String, variation: String = "", min_size: Vector2 = Vector2(0, 72), font_size: int = 28) -> Button:
    var b := Button.new()
    b.text = text
    b.custom_minimum_size = min_size
    b.focus_mode = Control.FOCUS_NONE
    b.add_theme_font_size_override("font_size", font_size)
    if variation != "":
        b.theme_type_variation = variation
    b.pressed.connect(func() -> void: AudioManager.feedback())
    return b


## One settings row: name, volume slider (0.0 - 1.0) and an ON/OFF button.
## on_volume(value) runs while dragging; on_commit() runs when the finger is lifted
## (save the settings and play a preview there); on_toggle(is_on) runs for the button.
static func volume_row(label_text: String, volume: float, enabled: bool, on_volume: Callable, on_commit: Callable, on_toggle: Callable, row_height: float = 60.0, font_size: int = 26) -> HBoxContainer:
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 14)

    var l := label(label_text, font_size)
    l.custom_minimum_size = Vector2(120, 0)
    l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    row.add_child(l)

    var slider := HSlider.new()
    slider.min_value = 0.0
    slider.max_value = 1.0
    slider.step = 0.05
    slider.value = volume
    slider.custom_minimum_size = Vector2(200, row_height)
    slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    slider.value_changed.connect(func(v: float) -> void: on_volume.call(v))
    slider.drag_ended.connect(func(_changed: bool) -> void: on_commit.call())
    row.add_child(slider)

    var t := button("ON" if enabled else "OFF", "ToggleButton", Vector2(120, row_height), font_size - 2)
    t.toggle_mode = true
    t.button_pressed = enabled
    t.toggled.connect(func(is_on: bool) -> void:
        t.text = "ON" if is_on else "OFF"
        on_toggle.call(is_on)
    )
    row.add_child(t)
    return row


static func stat_tile(title: String, value: String, value_size: int = 30) -> PanelContainer:
    var tile := PanelContainer.new()
    tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    var v := VBoxContainer.new()
    v.add_theme_constant_override("separation", 0)
    tile.add_child(v)
    v.add_child(label(Loc.t(title).to_upper(), 17, C_MUTED))
    var val := label(value, value_size, C_TEXT)
    val.clip_text = true
    val.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    v.add_child(val)
    return tile


## Builds a dimmed overlay with a centered panel. Returns {"root", "content"}.
## Callers add their widgets to "content"; a close button is appended automatically.
## With max_height > 0 the content scrolls inside a box of that height (long screens on a phone).
static func make_modal(host: Control, title: String, width: float, close_text: String, on_close: Callable, max_height: float = 0.0) -> Dictionary:
    var root := Control.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.mouse_filter = Control.MOUSE_FILTER_STOP

    var dim := ColorRect.new()
    dim.color = Color(0, 0, 0, 0.74)
    dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
    dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.add_child(dim)

    var center := CenterContainer.new()
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.add_child(center)

    var panel := PanelContainer.new()
    panel.theme_type_variation = "ModalPanel"
    panel.custom_minimum_size = Vector2(width, 0)
    center.add_child(panel)

    var vb := VBoxContainer.new()
    vb.add_theme_constant_override("separation", 16)
    panel.add_child(vb)
    vb.add_child(label(title, 40, C_GOLD, HORIZONTAL_ALIGNMENT_CENTER))

    var content := VBoxContainer.new()
    content.add_theme_constant_override("separation", 12)
    content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    if max_height > 0.0:
        var scroll := ScrollContainer.new()
        scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
        scroll.custom_minimum_size = Vector2(0.0, max_height)
        scroll.add_child(content)
        vb.add_child(scroll)
    else:
        # no fixed height: the box is as tall as the content, but never taller than the screen,
        # so a long list can always be scrolled with a finger
        var fit := ScrollContainer.new()
        fit.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
        fit.add_child(content)
        vb.add_child(fit)
        var refit := func() -> void:
            if not is_instance_valid(fit) or not fit.is_inside_tree():
                return
            var room := fit.get_viewport_rect().size.y - MODAL_RESERVE
            fit.custom_minimum_size = Vector2(0.0, clampf(content.get_combined_minimum_size().y, 0.0, maxf(room, 160.0)))
        content.minimum_size_changed.connect(refit)
        refit.call_deferred()

    var close := button(close_text, "", Vector2(0, 68), 26)
    close.pressed.connect(on_close)
    vb.add_child(close)

    host.add_child(root)
    root.modulate.a = 0.0
    host.create_tween().tween_property(root, "modulate:a", 1.0, 0.15)
    return {"root": root, "content": content}
