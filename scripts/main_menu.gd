extends Control
## Main Menu (Phase 1). Buttons for features from later phases open a "coming soon" panel.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const AnimatedBackground = preload("res://scripts/ui/animated_background.gd")
const MenuPanels = preload("res://scripts/ui/menu_panels.gd")

const VERSION_TEXT := "v0.15  -  40 levels: new 1-20, old ones are 21-40"

var _modal: Control = null
var _logo_trap: Label = null


func _ready() -> void:
    theme = UIKit.get_theme()
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    AudioManager.play_music(AudioManager.MUSIC_MENU)
    add_child(AnimatedBackground.new())
    _build_layout()
    _start_logo_pulse()
    SceneManager.back_requested.connect(_on_back_requested)
    _open_pending.call_deferred()        # after the Phase 13 top bar was added, so modals stay above it


func _open_pending() -> void:
    if MenuPanels.reopen_settings:       # the menu was rebuilt after a language or colour change
        MenuPanels.reopen_settings = false
        MenuPanels.settings(self)
    else:
        MenuPanels.show_load_notice(self)


# ------------------------------------------------------------------ layout
func _build_layout() -> void:
    var margin := MarginContainer.new()
    margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    margin.add_theme_constant_override("margin_left", 64)
    margin.add_theme_constant_override("margin_right", 64)
    margin.add_theme_constant_override("margin_top", 32)
    margin.add_theme_constant_override("margin_bottom", 32)
    add_child(margin)

    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 48)
    margin.add_child(row)
    row.add_child(_build_left_column())
    row.add_child(_build_right_column())


func _build_left_column() -> Control:
    var col := VBoxContainer.new()
    col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    col.size_flags_stretch_ratio = 1.0
    col.alignment = BoxContainer.ALIGNMENT_CENTER
    col.add_theme_constant_override("separation", 14)

    var logo_row := HBoxContainer.new()
    logo_row.add_theme_constant_override("separation", 20)
    var icon := TextureRect.new()
    icon.texture = load("res://icon.svg") as Texture2D
    icon.custom_minimum_size = Vector2(112, 112)
    icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
    logo_row.add_child(icon)

    var titles := VBoxContainer.new()
    titles.add_theme_constant_override("separation", -10)
    _logo_trap = UIKit.outlined(UIKit.label("TRAP", 84, UIKit.C_ACCENT))
    titles.add_child(_logo_trap)
    titles.add_child(UIKit.outlined(UIKit.label("MASTER", 84, UIKit.C_TEXT)))
    logo_row.add_child(titles)
    col.add_child(logo_row)

    col.add_child(UIKit.label("Hard to Beat. Impossible to Forget.", 22, UIKit.C_MUTED))

    var gap := Control.new()
    gap.custom_minimum_size = Vector2(0, 8)
    col.add_child(gap)

    var grid := GridContainer.new()
    grid.columns = 2
    grid.add_theme_constant_override("h_separation", 12)
    grid.add_theme_constant_override("v_separation", 12)
    grid.add_child(UIKit.stat_tile("Completed", "%d / %d" % [GameData.completed_levels.size(), GameData.TOTAL_LEVELS]))
    grid.add_child(UIKit.stat_tile("Total Deaths", str(GameData.total_deaths)))
    grid.add_child(UIKit.stat_tile("Current World", _current_world_name()))
    grid.add_child(UIKit.stat_tile("Last Played", _last_played_text()))
    col.add_child(grid)

    var bottom := HBoxContainer.new()
    bottom.add_theme_constant_override("separation", 16)
    var exit_btn := UIKit.button("EXIT", "", Vector2(140, 52), 20)
    exit_btn.pressed.connect(_on_exit)
    bottom.add_child(exit_btn)
    var version := UIKit.label(VERSION_TEXT, 18, UIKit.C_MUTED)
    version.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    bottom.add_child(version)
    col.add_child(bottom)
    return col


func _build_right_column() -> Control:
    var col := VBoxContainer.new()
    col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    col.size_flags_stretch_ratio = 1.3
    col.alignment = BoxContainer.ALIGNMENT_CENTER
    col.add_theme_constant_override("separation", 12)

    var play := UIKit.button("PLAY GAME", "PrimaryButton", Vector2(0, 92), 38)
    play.pressed.connect(_on_play)
    col.add_child(play)

    var cont_text := "CONTINUE"
    if GameData.last_level > 0:
        cont_text = "CONTINUE  -  Level %d" % GameData.last_level
    var cont := UIKit.button(cont_text, "", Vector2(0, 72), 28)
    cont.disabled = GameData.last_level <= 0
    cont.pressed.connect(_on_continue)
    col.add_child(cont)

    var grid := GridContainer.new()
    grid.columns = 2
    grid.add_theme_constant_override("h_separation", 12)
    grid.add_theme_constant_override("v_separation", 12)
    col.add_child(grid)

    var items := [
        ["SELECT LEVEL", _on_select_level],
        ["WORLDS", _on_worlds],
        ["GAME MODES", _on_game_modes],
        ["CHARACTERS", _on_characters],
        ["DAILY CHALLENGE", _on_daily],
        ["ACHIEVEMENTS", _on_achievements],
        ["LEADERBOARD", _on_leaderboard],
        ["STATISTICS", _on_statistics],
        ["SETTINGS", _on_settings],
        ["ABOUT", _on_about],
    ]
    for item in items:
        var b := UIKit.button(str(item[0]), "", Vector2(0, 64), 21)
        b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        b.pressed.connect(item[1])
        grid.add_child(b)
    return col


func _start_logo_pulse() -> void:
    var tw := create_tween().set_loops()
    tw.tween_property(_logo_trap, "modulate", Color(1.4, 1.1, 1.1), 1.3).set_trans(Tween.TRANS_SINE)
    tw.tween_property(_logo_trap, "modulate", Color.WHITE, 1.3).set_trans(Tween.TRANS_SINE)


# ------------------------------------------------------------------ helpers
func _current_world_name() -> String:
    return str(GameData.get_world(GameData.current_world).get("name", "-"))


func _last_played_text() -> String:
    if GameData.last_level > 0:
        return Loc.t("Level %d") % GameData.last_level
    return "-"


func _open_modal(title: String, width: float = 760.0, close_text: String = "CLOSE", max_height: float = 0.0) -> VBoxContainer:
    _close_modal()
    var d: Dictionary = UIKit.make_modal(self, title, width, close_text, _close_modal, max_height)
    _modal = d["root"]
    return d["content"]


func _close_modal() -> void:
    if _modal != null and is_instance_valid(_modal):
        _modal.queue_free()
    _modal = null


func _on_back_requested() -> void:
    if _modal != null:
        _close_modal()
    else:
        _on_exit()


func _wrapped(text: String, size: int, color: Color) -> Label:
    var l := UIKit.label(text, size, color, HORIZONTAL_ALIGNMENT_CENTER)
    l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    return l


func _coming_soon(title: String, phase: String, description: String) -> void:
    var c := _open_modal(title, 720.0)
    c.add_child(UIKit.label("Coming in %s" % phase, 32, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER))
    c.add_child(_wrapped(description, 24, UIKit.C_MUTED))


# ------------------------------------------------------------------ actions
func _on_play() -> void:
    if not GameData.tutorial_done and GameData.completed_levels.is_empty():
        MenuPanels.tutorial_prompt(self)       # first time: offer the practice course
        return
    SceneManager.play_level(GameData.highest_unlocked_level())


func _on_continue() -> void:
    if GameData.last_level <= 0:
        return
    SceneManager.play_level(GameData.last_level)


func _on_select_level() -> void:
    SceneManager.change_scene(SceneManager.LEVEL_SELECT)


func _on_worlds() -> void:
    var c := _open_modal("WORLDS", 760.0)
    for w in GameData.worlds:
        var id := int(w["id"])
        var unlocked := GameData.is_world_unlocked(id)
        var text := "WORLD %d  -  LOCKED" % id
        if unlocked:
            text = "WORLD %d  -  %s    (%d / %d)" % [id, str(w["name"]).to_upper(), GameData.completed_in_world(id), GameData.LEVELS_PER_WORLD]
        var b := UIKit.button(text, "", Vector2(0, 68), 24)
        b.disabled = not unlocked
        b.add_theme_color_override("font_color", Color.html(str(w["color"])))
        b.pressed.connect(_on_world_chosen.bind(id))
        c.add_child(b)


func _on_world_chosen(id: int) -> void:
    GameData.current_world = id
    GameData.save_data()
    SceneManager.change_scene(SceneManager.LEVEL_SELECT)


func _on_game_modes() -> void:
    SceneManager.change_scene("res://scenes/modes.tscn")


func _on_characters() -> void:
    SceneManager.change_scene(SceneManager.CHARACTERS)


func _on_daily() -> void:
    _coming_soon("DAILY CHALLENGE", "Phase 13", "A fresh, fully tested challenge every day, plus weekly special levels and rewards.")


func _on_achievements() -> void:
    _coming_soon("ACHIEVEMENTS", "Phase 13", "First Victory, Survivor, No Death, Speed Demon, Devil Hunter and more.")


func _on_leaderboard() -> void:
    _coming_soon("LEADERBOARD", "Phase 17", "Global and friends rankings. This needs an online backend, so it comes after the offline game is complete.")


func _on_statistics() -> void:
    MenuPanels.statistics(self)


func _on_settings() -> void:
    MenuPanels.settings(self)


func _on_about() -> void:
    var c := _open_modal("ABOUT", 700.0)
    c.add_child(UIKit.label("TRAP MASTER", 44, UIKit.C_ACCENT, HORIZONTAL_ALIGNMENT_CENTER))
    c.add_child(UIKit.label(VERSION_TEXT, 22, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER))
    c.add_child(_wrapped("Run  >  Surprise  >  Death  >  Retry  >  Learn  >  Win!", 26, UIKit.C_TEXT))
    c.add_child(_wrapped("An extreme trap platformer. Every trap has a fair solution.", 22, UIKit.C_MUTED))
    c.add_child(UIKit.label("Built with Godot 4.3", 20, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER))
    if OS.is_debug_build():
        var test := UIKit.button("DEVELOPER TEST ROOMS", "", Vector2(0, 56), 20)
        test.pressed.connect(SceneManager.change_scene.bind(SceneManager.GAME))
        c.add_child(test)


func _on_exit() -> void:
    var c := _open_modal("QUIT GAME?", 640.0, "STAY")
    c.add_child(_wrapped("Your progress is saved automatically.", 24, UIKit.C_MUTED))
    var yes := UIKit.button("YES, QUIT", "DangerButton", Vector2(0, 72), 28)
    yes.pressed.connect(func() -> void:
        GameData.flush()
        get_tree().quit()
    )
    c.add_child(yes)
