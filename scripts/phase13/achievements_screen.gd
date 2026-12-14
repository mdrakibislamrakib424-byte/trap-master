extends Control
## Achievements screen (Phase 13.4 / 13.5): all achievements with progress, rewards and a filter.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const P13UI = preload("res://scripts/phase13/p13_ui.gd")
const AnimatedBackground = preload("res://scripts/ui/animated_background.gd")

var _filter := "all"
var _list: VBoxContainer = null
var _count: Label = null
var _total_bar: ProgressBar = null
var _filter_row: HBoxContainer = null


func _ready() -> void:
    theme = UIKit.get_theme()
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    AudioManager.play_music(AudioManager.MUSIC_MENU)
    add_child(AnimatedBackground.new())
    var col := P13UI.page(self)
    _count = P13UI.header(col, "ACHIEVEMENTS", _on_back)
    _total_bar = P13UI.bar(0.0, UIKit.C_GOLD, 12.0)
    col.add_child(_total_bar)

    _filter_row = HBoxContainer.new()
    _filter_row.add_theme_constant_override("separation", 10)
    col.add_child(_filter_row)
    _list = P13UI.scroll_area(col)

    Phase13.achievement_unlocked.connect(_on_unlocked)
    SceneManager.back_requested.connect(_on_back)
    _refresh()


func _refresh() -> void:
    var total: int = Phase13.achievements().size()
    var got: int = Phase13.unlocked_count()
    _count.text = "%d / %d" % [got, total]
    _total_bar.value = float(got) / float(maxi(total, 1))

    P13UI.clear(_filter_row)
    for f in [["all", "ALL"], ["unlocked", "UNLOCKED"], ["locked", "LOCKED"]]:
        var b := UIKit.button(str(f[1]), "PrimaryButton" if _filter == str(f[0]) else "", Vector2(190, 56), 22)
        b.pressed.connect(_set_filter.bind(str(f[0])))
        _filter_row.add_child(b)

    P13UI.clear(_list)
    for a in Phase13.achievements():
        var ad: Dictionary = a
        var open: bool = Phase13.is_unlocked(str(ad.get("id", "")))
        if _filter == "unlocked" and not open:
            continue
        if _filter == "locked" and open:
            continue
        _list.add_child(_row(ad, open))


func _row(a: Dictionary, open: bool) -> PanelContainer:
    var hidden := bool(a.get("hidden", false)) and not open
    var tier := str(a.get("tier", "bronze"))
    var color: Color = Phase13.tier_color(tier)
    var card := PanelContainer.new()
    card.mouse_filter = Control.MOUSE_FILTER_PASS
    if open:
        card.add_theme_stylebox_override("panel", P13UI.card_style(Color(0.1, 0.24, 0.16, 0.92), Color(GameData.safe_color(UIKit.C_GREEN), 0.8)))
    var h := HBoxContainer.new()
    h.mouse_filter = Control.MOUSE_FILTER_PASS
    h.add_theme_constant_override("separation", 16)
    card.add_child(h)

    h.add_child(P13UI.badge(Phase13.tier_mark(tier) if not hidden else "?", color if open else Color(0.5, 0.52, 0.6)))

    var mid := VBoxContainer.new()
    mid.mouse_filter = Control.MOUSE_FILTER_PASS
    mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    mid.add_theme_constant_override("separation", 2)
    h.add_child(mid)
    mid.add_child(UIKit.label("???" if hidden else str(a.get("name", "")), 28, UIKit.C_TEXT if open else UIKit.C_MUTED))
    mid.add_child(P13UI.wrapped("Hidden achievement. Keep playing!" if hidden else str(a.get("desc", "")), 20))
    if not open and not hidden:
        var text: String = Phase13.progress_text(a)
        if text != "":
            var pr := HBoxContainer.new()
            pr.mouse_filter = Control.MOUSE_FILTER_PASS
            pr.add_theme_constant_override("separation", 12)
            var bar := P13UI.bar(Phase13.progress_ratio(a), color, 12.0)
            bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
            pr.add_child(bar)
            pr.add_child(UIKit.label(text, 18, UIKit.C_MUTED))
            mid.add_child(pr)

    var right := VBoxContainer.new()
    right.mouse_filter = Control.MOUSE_FILTER_PASS
    right.custom_minimum_size = Vector2(230, 0)
    right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    h.add_child(right)
    right.add_child(UIKit.label("UNLOCKED" if open else "LOCKED", 20, GameData.safe_color(UIKit.C_GREEN) if open else UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_RIGHT))
    var rt := P13UI.wrapped(Phase13.reward_text(a.get("reward", {})), 18, UIKit.C_GOLD)
    rt.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    right.add_child(rt)
    return card


func _set_filter(f: String) -> void:
    _filter = f
    _refresh()


func _on_unlocked(_id: String) -> void:
    _refresh()


func _on_back() -> void:
    SceneManager.change_scene(SceneManager.MAIN_MENU)
