extends RefCounted
## Small layout helpers shared by the Phase 13 screens, so they all look like the rest of the game.

const UIKit = preload("res://scripts/ui/ui_kit.gd")


## Margin + column that fills the screen. Add widgets to the returned column.
static func page(host: Control) -> VBoxContainer:
    var margin := MarginContainer.new()
    margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    margin.add_theme_constant_override("margin_left", 56)
    margin.add_theme_constant_override("margin_right", 56)
    margin.add_theme_constant_override("margin_top", 24)
    margin.add_theme_constant_override("margin_bottom", 24)
    host.add_child(margin)
    var col := VBoxContainer.new()
    col.add_theme_constant_override("separation", 12)
    margin.add_child(col)
    return col


## BACK button, title and a label on the right. Returns that right-hand label.
static func header(col: VBoxContainer, title: String, on_back: Callable) -> Label:
    var top := HBoxContainer.new()
    var back := UIKit.button("BACK", "", Vector2(160, 60), 24)
    back.pressed.connect(on_back)
    top.add_child(back)
    var t := UIKit.label(title, 44, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
    t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    top.add_child(t)
    var right := UIKit.label("", 26, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
    right.custom_minimum_size = Vector2(200, 0)
    right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    top.add_child(right)
    col.add_child(top)
    return right


static func bar(ratio: float, fill: Color = UIKit.C_GREEN, height: float = 14.0) -> ProgressBar:
    var b := ProgressBar.new()
    b.min_value = 0.0
    b.max_value = 1.0
    b.step = 0.001
    b.value = clampf(ratio, 0.0, 1.0)
    b.show_percentage = false
    b.custom_minimum_size = Vector2(0, height)
    b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    b.mouse_filter = Control.MOUSE_FILTER_IGNORE
    b.add_theme_stylebox_override("background", UIKit.box(Color(0, 0, 0, 0.55), Color(1, 1, 1, 0.12), 1, 6, 0, 0))
    b.add_theme_stylebox_override("fill", UIKit.box(fill, Color(0, 0, 0, 0), 0, 6, 0, 0))
    return b


## A vertical scroll area that takes all free space. Returns the box to add rows to.
static func scroll_area(parent: Control) -> VBoxContainer:
    var sc := ScrollContainer.new()
    sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
    sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    parent.add_child(sc)
    var box := VBoxContainer.new()
    box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    box.add_theme_constant_override("separation", 10)
    sc.add_child(box)
    return box


static func clear(node: Node) -> void:
    for child in node.get_children():
        node.remove_child(child)
        child.queue_free()


static func wrapped(text: String, size: int = 22, color: Color = UIKit.C_MUTED) -> Label:
    var l := UIKit.label(text, size, color)
    l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    return l


static func card_style(fill: Color, border: Color) -> StyleBoxFlat:
    return UIKit.box(fill, border, 2, 18, 20, 12)


## A tinted round badge with one or two letters in it.
static func badge(text: String, color: Color, size: float = 64.0) -> Panel:
    var p := Panel.new()
    p.custom_minimum_size = Vector2(size, size)
    p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    p.mouse_filter = Control.MOUSE_FILTER_IGNORE
    p.add_theme_stylebox_override("panel", UIKit.box(Color(color, 0.28), color, 4, int(size / 2.0), 0, 0))
    var l := UIKit.label(text, int(size * 0.46), color, HORIZONTAL_ALIGNMENT_CENTER)
    l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    p.add_child(l)
    return p
