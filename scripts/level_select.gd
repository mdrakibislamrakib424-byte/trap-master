extends Control
## Level select: world tabs + 20 level buttons per world. Locked levels are disabled.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const AnimatedBackground = preload("res://scripts/ui/animated_background.gd")
const LevelCatalog = preload("res://scripts/levels/level_catalog.gd")
const ReplayPanel = preload("res://scripts/replay/replay_panel.gd")

var _world: int = 1
var _tab_buttons: Array = []
var _grid: GridContainer = null
var _info_name: Label = null
var _info_sub: Label = null
var _secret_button: Button = null
var _modal: Control = null


func _ready() -> void:
    theme = UIKit.get_theme()
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _world = clampi(GameData.current_world, 1, maxi(1, GameData.worlds.size()))
    AudioManager.play_music(AudioManager.MUSIC_MENU)
    add_child(AnimatedBackground.new())
    _build()
    _refresh()
    SceneManager.back_requested.connect(_on_back)


func _build() -> void:
    var margin := MarginContainer.new()
    margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    margin.add_theme_constant_override("margin_left", 64)
    margin.add_theme_constant_override("margin_right", 64)
    margin.add_theme_constant_override("margin_top", 28)
    margin.add_theme_constant_override("margin_bottom", 28)
    add_child(margin)

    var col := VBoxContainer.new()
    col.alignment = BoxContainer.ALIGNMENT_CENTER
    col.add_theme_constant_override("separation", 16)
    margin.add_child(col)

    # top bar
    var top := HBoxContainer.new()
    var back := UIKit.button("BACK", "", Vector2(160, 60), 24)
    back.pressed.connect(_on_back)
    top.add_child(back)
    var title := UIKit.label("SELECT LEVEL", 44, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
    title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    top.add_child(title)
    var replays := UIKit.button("REPLAYS", "", Vector2(170, 60), 22)
    replays.pressed.connect(_on_replays)
    top.add_child(replays)
    var progress := UIKit.label("%d / %d" % [GameData.completed_levels.size(), GameData.TOTAL_LEVELS], 26, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
    progress.custom_minimum_size = Vector2(120, 0)
    progress.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    top.add_child(progress)
    col.add_child(top)

    # world tabs
    var tabs := HBoxContainer.new()
    tabs.add_theme_constant_override("separation", 10)
    for w in GameData.worlds:
        var id := int(w["id"])
        var unlocked := GameData.is_world_unlocked(id)
        var text := "%d  " % id + Loc.t("LOCKED")
        if unlocked:
            text = "%d  %s" % [id, str(w["short"])]
        var tab := UIKit.button(text, "", Vector2(0, 64), 22)
        tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        tab.disabled = not unlocked
        tab.pressed.connect(_on_tab.bind(id))
        tabs.add_child(tab)
        _tab_buttons.append(tab)
    col.add_child(tabs)

    # world info card
    var card := PanelContainer.new()
    var info := VBoxContainer.new()
    info.add_theme_constant_override("separation", 2)
    card.add_child(info)
    _info_name = UIKit.label("", 36)
    _info_sub = UIKit.label("", 21, UIKit.C_MUTED)
    info.add_child(_info_name)
    info.add_child(_info_sub)
    col.add_child(card)

    # level grid
    _grid = GridContainer.new()
    _grid.columns = 10
    _grid.add_theme_constant_override("h_separation", 12)
    _grid.add_theme_constant_override("v_separation", 12)
    col.add_child(_grid)

    _secret_button = UIKit.button("SECRET LEVEL  -  HIDDEN GROVE", "LevelSpecialButton", Vector2(0, 60), 24)
    _secret_button.pressed.connect(_on_level.bind(GameData.SECRET_LEVEL))
    col.add_child(_secret_button)

    col.add_child(UIKit.label("Green = completed    Gold edge = secret found    Purple = special level    Dim = locked", 18, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER))


func _refresh() -> void:
    for i in _tab_buttons.size():
        var b := _tab_buttons[i] as Button
        b.theme_type_variation = "PrimaryButton" if (i + 1) == _world else ""

    var w := GameData.get_world(_world)
    var first := int(w.get("first_level", 1))
    var last := int(w.get("last_level", GameData.LEVELS_PER_WORLD))
    _info_name.text = str(w.get("name", "")).to_upper()
    _info_name.add_theme_color_override("font_color", Color.html(str(w.get("color", "#ffffff"))))
    var diff_a := GameData.difficulty_name(first)
    var diff_b := GameData.difficulty_name(last)
    var diff_text := diff_a if diff_a == diff_b else Loc.t("%s to %s") % [diff_a, diff_b]
    _info_sub.text = Loc.t("%s  |  Levels %d-%d  |  %s  |  %d / %d done") % [
        str(w.get("subtitle", "")), first, last, diff_text,
        GameData.completed_in_world(_world), GameData.LEVELS_PER_WORLD,
    ]

    _secret_button.visible = _world == 1 and GameData.secret_level_open()

    for c in _grid.get_children():
        _grid.remove_child(c)
        c.queue_free()
    for n in range(first, last + 1):
        var variation := ""
        var info := LevelCatalog.info(n)
        if GameData.is_level_completed(n):
            variation = "LevelSecretButton" if GameData.has_secret(n) else "LevelDoneButton"
        elif bool(info["special"]):
            variation = "LevelSpecialButton"
        var b := UIKit.button(str(n), variation, Vector2(0, 96), 34)
        b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        if GameData.is_level_unlocked(n):
            b.pressed.connect(_on_level.bind(n))
        else:
            b.disabled = true
        _grid.add_child(b)


func _on_tab(id: int) -> void:
    _world = id
    _refresh()


func _on_level(n: int) -> void:
    SceneManager.play_level(n)


## Phase 15: best runs and last attempts, with WATCH buttons.
func _on_replays() -> void:
    _close_modal()
    var d: Dictionary = UIKit.make_modal(self, "REPLAYS AND RECORDS", 900.0, "CLOSE", _close_modal, 440.0)
    _modal = d["root"]
    ReplayPanel.fill(d["content"], SceneManager.LEVEL_SELECT)


func _close_modal() -> void:
    if _modal != null and is_instance_valid(_modal):
        _modal.queue_free()
    _modal = null


func _on_back() -> void:
    if _modal != null:
        _close_modal()
        return
    SceneManager.change_scene(SceneManager.MAIN_MENU)
