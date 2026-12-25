extends Control
## Level select: world tabs + a scrolling list of level cards (picture of the real level, number,
## name, state). Locked levels are only a little greyed out, show a padlock and cannot be opened.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const AnimatedBackground = preload("res://scripts/ui/animated_background.gd")
const LevelCatalog = preload("res://scripts/levels/level_catalog.gd")
const ReplayPanel = preload("res://scripts/replay/replay_panel.gd")
const LevelCard = preload("res://scripts/ui/level_card.gd")

const THUMB_PATH := "res://assets/thumbs/level_%02d.jpg"
const COLUMNS := 5

var _world: int = 1
var _tab_buttons: Array = []
var _grid: GridContainer = null
var _scroll: ScrollContainer = null
var _current_card: Control = null
var _bg: Control = null
var _info_name: Label = null
var _info_sub: Label = null
var _secret_button: Button = null
var _modal: Control = null


func _ready() -> void:
    theme = UIKit.get_theme()
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _world = clampi(GameData.current_world, 1, maxi(1, GameData.worlds.size()))
    AudioManager.play_music(AudioManager.MUSIC_MENU)
    _bg = AnimatedBackground.new()
    add_child(_bg)
    _build()
    _refresh()
    SceneManager.back_requested.connect(_on_back)


func _build() -> void:
    var margin := MarginContainer.new()
    margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    margin.add_theme_constant_override("margin_left", 64)
    margin.add_theme_constant_override("margin_right", 64)
    margin.add_theme_constant_override("margin_top", 20)
    margin.add_theme_constant_override("margin_bottom", 18)
    add_child(margin)

    var col := VBoxContainer.new()
    col.add_theme_constant_override("separation", 10)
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
        var tab := UIKit.button(text, "", Vector2(0, 54), 21)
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
    _info_name = UIKit.outlined(UIKit.label("", 32), 6)
    _info_sub = UIKit.label("", 19, UIKit.C_MUTED)
    info.add_child(_info_name)
    info.add_child(_info_sub)
    col.add_child(card)

    # level cards (scroll with a finger)
    _scroll = ScrollContainer.new()
    _scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    _scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
    _scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    col.add_child(_scroll)
    _grid = GridContainer.new()
    _grid.columns = COLUMNS
    _grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _grid.add_theme_constant_override("h_separation", 14)
    _grid.add_theme_constant_override("v_separation", 14)
    _scroll.add_child(_grid)

    _secret_button = UIKit.button("SECRET LEVEL  -  HIDDEN GROVE", "LevelSpecialButton", Vector2(0, 56), 24)
    _secret_button.pressed.connect(_on_level.bind(GameData.SECRET_LEVEL))
    col.add_child(_secret_button)

    col.add_child(UIKit.label("Green = completed    Gold edge = secret found    Purple = special level    Dim = locked", 16, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER))


func _refresh() -> void:
    for i in _tab_buttons.size():
        var b := _tab_buttons[i] as Button
        b.theme_type_variation = "PrimaryButton" if (i + 1) == _world else ""

    if _bg != null:
        _bg.call("set_world", _world)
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
        GameData.completed_in_world(_world), GameData.world_size(_world),
    ]

    _secret_button.visible = _world == 1 and GameData.secret_level_open()

    for c in _grid.get_children():
        _grid.remove_child(c)
        c.queue_free()
    _current_card = null
    var highest := GameData.highest_unlocked_level()
    for n in range(first, last + 1):
        var info := LevelCatalog.info(n)
        var unlocked := GameData.is_level_unlocked(n)
        var done := GameData.is_level_completed(n)
        var level_state := LevelCard.STATE_OPEN
        if not bool(info["exists"]):
            level_state = LevelCard.STATE_SOON if unlocked else LevelCard.STATE_LOCKED
        elif not unlocked:
            level_state = LevelCard.STATE_LOCKED
        elif done:
            level_state = LevelCard.STATE_DONE
        elif bool(info["special"]):
            level_state = LevelCard.STATE_SPECIAL
        var picture: Texture2D = null
        var thumb := THUMB_PATH % n
        if bool(info["exists"]) and ResourceLoader.exists(thumb):
            picture = load(thumb) as Texture2D
        var card := LevelCard.new()
        var shown_name := str(info["name"])
        if shown_name == "":
            shown_name = Loc.t("Level") + " %d" % n
        card.setup(n, shown_name, level_state, picture, done and GameData.has_secret(n))
        if unlocked:
            card.pressed.connect(_on_level.bind(n))
        _grid.add_child(card)
        if n == highest and not done:
            _current_card = card
    _scroll.scroll_vertical = 0
    if _current_card != null:
        get_tree().create_timer(0.06).timeout.connect(_show_current)


## Scrolls to the level the player has to play next.
func _show_current() -> void:
    if _current_card != null and is_instance_valid(_current_card) and _scroll != null and is_instance_valid(_scroll):
        _scroll.ensure_control_visible(_current_card)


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
