extends Control
## Phase 14: the Game Modes screen. Five mode cards on the left, the details of the chosen
## mode on the right: records, rules and the buttons that start it.
## The modes themselves live in speedrun_level.gd, endless_run.gd and boss_rush.gd; this
## screen only starts them through ModeManager. Locked modes show how to unlock them.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const AnimatedBackground = preload("res://scripts/ui/animated_background.gd")
const ModeManager = preload("res://scripts/modes/mode_manager.gd")
const ModeRecords = preload("res://scripts/modes/mode_records.gd")
const ModeUI = preload("res://scripts/modes/mode_ui.gd")
const CustomLevels = preload("res://scripts/modes/custom_levels.gd")
const EditorSession = preload("res://scripts/editor/editor_session.gd")

const CARD_HEIGHT := 92.0

var _selected: String = "adventure"
var _cards: Dictionary = {}          # mode id -> PanelContainer
var _status_labels: Dictionary = {}  # mode id -> Label
var _detail: VBoxContainer = null
var _modal: Control = null


func _ready() -> void:
    theme = UIKit.get_theme()
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    AudioManager.play_music(AudioManager.MUSIC_MENU)
    add_child(AnimatedBackground.new())
    if not ModeManager.mode(ModeManager.last_mode()).is_empty():
        _selected = ModeManager.last_mode()        # opens on the mode that was played last
    _build()
    _select(_selected)
    SceneManager.back_requested.connect(_on_back)


# ------------------------------------------------------------------ layout
func _build() -> void:
    var margin := MarginContainer.new()
    margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    margin.add_theme_constant_override("margin_left", 56)
    margin.add_theme_constant_override("margin_right", 56)
    margin.add_theme_constant_override("margin_top", 28)
    margin.add_theme_constant_override("margin_bottom", 28)
    add_child(margin)

    var col := VBoxContainer.new()
    col.add_theme_constant_override("separation", 16)
    margin.add_child(col)

    var top := HBoxContainer.new()
    var back := UIKit.button("BACK", "", Vector2(160, 60), 24)
    back.pressed.connect(_on_back)
    top.add_child(back)
    var title := UIKit.label("GAME MODES", 44, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
    title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    top.add_child(title)
    var balance := Control.new()
    balance.custom_minimum_size = Vector2(160, 0)
    top.add_child(balance)
    col.add_child(top)

    var body := HBoxContainer.new()
    body.size_flags_vertical = Control.SIZE_EXPAND_FILL
    body.add_theme_constant_override("separation", 20)
    col.add_child(body)

    var list := VBoxContainer.new()
    list.custom_minimum_size = Vector2(430, 0)
    list.add_theme_constant_override("separation", 10)
    body.add_child(list)
    for m in ModeManager.modes():
        list.add_child(_make_card(m))

    var panel := PanelContainer.new()
    panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
    body.add_child(panel)
    _detail = VBoxContainer.new()
    _detail.add_theme_constant_override("separation", 12)
    panel.add_child(_detail)


func _make_card(m: Dictionary) -> PanelContainer:
    var id := str(m.get("id", ""))
    var card := PanelContainer.new()
    card.custom_minimum_size = Vector2(0, CARD_HEIGHT)
    var box := VBoxContainer.new()
    box.add_theme_constant_override("separation", 0)
    box.mouse_filter = Control.MOUSE_FILTER_IGNORE
    card.add_child(box)
    box.add_child(UIKit.label(str(m.get("name", "")), 30, ModeManager.mode_color(id)))
    var status := UIKit.label("", 18, UIKit.C_MUTED)
    box.add_child(status)
    _status_labels[id] = status

    # an invisible button on top takes the touch, so the whole card is one big button
    var hit := Button.new()
    hit.focus_mode = Control.FOCUS_NONE
    for style_name in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
        hit.add_theme_stylebox_override(str(style_name), StyleBoxEmpty.new())
    hit.pressed.connect(_on_card_pressed.bind(id))
    card.add_child(hit)
    _cards[id] = card
    return card


func _style_cards() -> void:
    for id in _cards:
        var card: PanelContainer = _cards[id]
        var unlocked := ModeManager.is_unlocked(str(id))
        var picked := str(id) == _selected
        var bg := Color(0.16, 0.17, 0.32, 0.95) if picked else UIKit.C_CARD
        var border := ModeManager.mode_color(str(id)) if picked else UIKit.C_BORDER
        card.add_theme_stylebox_override("panel", UIKit.box(bg, border, 3 if picked else 2, 18, 20, 10))
        card.modulate = Color(1, 1, 1, 1.0 if unlocked else 0.62)
        (_status_labels[id] as Label).text = _card_status(str(id))


func _card_status(id: String) -> String:
    if not ModeManager.is_available(id):
        return "Coming soon"
    if not ModeManager.is_unlocked(id):
        return "LOCKED"
    match id:
        "adventure":
            return Loc.t("%d / %d levels completed") % [GameData.completed_levels.size(), GameData.TOTAL_LEVELS]
        "speedrun":
            return Loc.t("%d level records,  %d world records") % [ModeRecords.speedrun_level_count(), ModeRecords.speedrun_world_count()]
        "endless":
            return Loc.t("Best distance  %d m") % int(ModeRecords.endless_stats().get("best_distance", 0))
        "boss_rush":
            return Loc.t("Best  %d / %d bosses") % [int(ModeRecords.boss_rush_stats().get("best_cleared", 0)), ModeManager.boss_rush_order().size()]
        "custom":
            return Loc.t("%d levels,  %d completed") % [_playable_custom_count(), ModeRecords.custom_count()]
    return ""


func _playable_custom_count() -> int:
    var count := 0
    for e in CustomLevels.visible_levels():
        if bool((e as Dictionary).get("ok", false)):
            count += 1
    return count


# ------------------------------------------------------------------ details
func _select(id: String) -> void:
    _selected = id
    _style_cards()
    _fill_detail()


func _clear(node: Node) -> void:
    for c in node.get_children():
        node.remove_child(c)
        c.queue_free()


func _fill_detail() -> void:
    _clear(_detail)
    var id := _selected
    var m := ModeManager.mode(id)
    _detail.add_child(UIKit.label(str(m.get("name", "")), 44, ModeManager.mode_color(id)))
    _detail.add_child(UIKit.label(str(m.get("tagline", "")), 22, UIKit.C_TEXT))
    var desc := ModeUI.wrapped(str(m.get("description", "")), 21, UIKit.C_MUTED)
    desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
    _detail.add_child(desc)

    if not ModeManager.is_unlocked(id):
        _detail.add_child(UIKit.label("LOCKED", 30, UIKit.C_ACCENT))
        var how := ModeUI.wrapped(ModeManager.locked_text(id), 22, UIKit.C_GOLD)
        how.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
        _detail.add_child(how)
        _add_filler()
        if OS.is_debug_build() and ModeManager.is_available(id):
            var dev := UIKit.button("DEBUG: UNLOCK ALL MODES", "", Vector2(0, 56), 20)
            dev.pressed.connect(_on_debug_unlock)
            _detail.add_child(dev)
        return

    match id:
        "adventure":
            _fill_adventure()
        "speedrun":
            _fill_speedrun()
        "endless":
            _fill_endless()
        "boss_rush":
            _fill_boss_rush()
        "custom":
            _fill_custom()


func _add_filler() -> void:
    var filler := Control.new()
    filler.size_flags_vertical = Control.SIZE_EXPAND_FILL
    _detail.add_child(filler)


func _fill_adventure() -> void:
    _detail.add_child(ModeUI.stat_row([
        ["Completed", "%d / %d" % [GameData.completed_levels.size(), GameData.TOTAL_LEVELS]],
        ["Best Level", str(GameData.best_level)],
        ["Total Deaths", str(GameData.total_deaths)],
    ]))
    _add_filler()
    var text := "PLAY  -  Level %d" % GameData.highest_unlocked_level()
    if GameData.last_level > 0:
        text = "CONTINUE  -  Level %d" % GameData.last_level
    var play := UIKit.button(text, "PrimaryButton", Vector2(0, 76), 28)
    play.pressed.connect(_on_adventure_play)
    _detail.add_child(play)
    var select := UIKit.button("SELECT LEVEL", "", Vector2(0, 64), 24)
    select.pressed.connect(_on_adventure_select)
    _detail.add_child(select)


func _fill_speedrun() -> void:
    _detail.add_child(ModeUI.stat_row([
        ["Level Records", str(ModeRecords.speedrun_level_count())],
        ["World Records", str(ModeRecords.speedrun_world_count())],
    ]))
    var rule := ModeUI.wrapped("The clock never stops while you retry. Quit to the menu to give a run up.", 19)
    rule.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
    _detail.add_child(rule)
    _add_filler()
    var single := UIKit.button("SINGLE LEVEL", "PrimaryButton", Vector2(0, 76), 28)
    single.pressed.connect(_open_level_picker)
    _detail.add_child(single)
    var world := UIKit.button("WORLD RUN", "", Vector2(0, 64), 24)
    world.pressed.connect(_open_world_picker)
    _detail.add_child(world)


func _fill_endless() -> void:
    var stats := ModeRecords.endless_stats()
    _detail.add_child(ModeUI.stat_row([
        ["Best Distance", "%d m" % int(stats.get("best_distance", 0))],
        ["Best Sections", str(int(stats.get("best_sections", 0)))],
        ["Runs", str(int(stats.get("runs", 0)))],
    ]))
    var rule := ModeUI.wrapped("Every run builds a new random course. Lives: 3, a checkpoint gives +1 life.", 19)
    rule.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
    _detail.add_child(rule)
    _add_filler()
    var start := UIKit.button("START RUN", "PrimaryButton", Vector2(0, 76), 30)
    start.pressed.connect(_on_start_endless)
    _detail.add_child(start)


func _fill_boss_rush() -> void:
    var stats := ModeRecords.boss_rush_stats()
    var total := ModeManager.boss_rush_order().size()
    _detail.add_child(ModeUI.stat_row([
        ["Best Run", Loc.t("%d / %d bosses") % [int(stats.get("best_cleared", 0)), total]],
        ["Best Clear Time", ModeUI.time_or_dash(float(stats.get("best_time", 0.0)))],
        ["Clears", str(int(stats.get("clears", 0)))],
    ], 26))
    var names: Array = []
    for id in ModeManager.boss_rush_order():
        names.append(ModeManager.boss_name(str(id)))
    var line := ModeUI.wrapped("  >  ".join(names), 19)
    line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
    _detail.add_child(line)
    _add_filler()
    var start := UIKit.button("START BOSS RUSH", "PrimaryButton", Vector2(0, 76), 30)
    start.pressed.connect(_on_start_boss_rush)
    _detail.add_child(start)


func _fill_custom() -> void:
    var levels := CustomLevels.visible_levels()
    var playable := 0
    var mine := 0
    for e in levels:
        var d: Dictionary = e
        if bool(d.get("ok", false)):
            playable += 1
        if str(d.get("source", "")) == "user":
            mine += 1
    _detail.add_child(ModeUI.stat_row([
        ["Playable", str(playable)],
        ["Your Levels", str(mine)],
        ["Completed", str(ModeRecords.custom_count())],
    ]))
    var info := ModeUI.wrapped(Loc.t("Levels you make in the Level Editor appear here by themselves. A level file (.json) can also be copied into:\n%s") % CustomLevels.user_dir_path(), 17)
    info.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
    _detail.add_child(info)
    _add_filler()
    var editor := UIKit.button("LEVEL EDITOR", "", Vector2(0, 68), 26)
    editor.pressed.connect(_open_level_editor)
    _detail.add_child(editor)
    var online_levels := UIKit.button("ONLINE LEVELS", "", Vector2(0, 68), 26)
    online_levels.pressed.connect(_open_online_levels)
    _detail.add_child(online_levels)
    var play := UIKit.button("PLAY CUSTOM LEVELS", "PrimaryButton", Vector2(0, 76), 28)
    play.pressed.connect(_open_custom_picker)
    play.disabled = playable == 0
    _detail.add_child(play)


func _open_online_levels() -> void:
    SceneManager.change_scene(Online.SCENE_LEVELS)


# ------------------------------------------------------------------ pickers (speedrun, custom)
func _open_modal(title: String, width: float, close_text: String = "CLOSE") -> VBoxContainer:
    _close_modal()
    var d: Dictionary = UIKit.make_modal(self, title, width, close_text, _close_modal)
    _modal = d["root"]
    return d["content"]


func _close_modal() -> void:
    if _modal != null and is_instance_valid(_modal):
        _modal.queue_free()
    _modal = null


func _open_level_picker() -> void:
    var c := _open_modal("SPEEDRUN  -  SELECT LEVEL", 1000.0)
    c.add_child(ModeUI.wrapped("Your best time is shown under the level number.", 20))
    var scroll := ScrollContainer.new()
    scroll.custom_minimum_size = Vector2(0, 340)
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    c.add_child(scroll)
    var grid := GridContainer.new()
    grid.columns = 5
    grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    grid.add_theme_constant_override("h_separation", 10)
    grid.add_theme_constant_override("v_separation", 10)
    scroll.add_child(grid)
    for n in range(1, GameData.TOTAL_LEVELS + 1):
        if not SceneManager.level_exists(n):
            continue
        var best := float(ModeRecords.speedrun_level(n).get("time", 0.0))
        var variation := "LevelDoneButton" if best > 0.0 else ""
        var b := UIKit.button("%d\n%s" % [n, ModeUI.time_or_dash(best)], variation, Vector2(0, 84), 22)
        b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        if ModeManager.level_run_available(n):
            b.pressed.connect(_on_pick_level.bind(n))
        else:
            b.disabled = true
        grid.add_child(b)


func _open_world_picker() -> void:
    var c := _open_modal("SPEEDRUN  -  WORLD RUN", 900.0)
    c.add_child(ModeUI.wrapped("Run every level of a world in a row. Finish all its levels in Adventure first.", 20))
    for w in GameData.worlds:
        var wd: Dictionary = w
        var id := int(wd.get("id", 0))
        var best := float(ModeRecords.speedrun_world(id).get("time", 0.0))
        var text := Loc.t("WORLD %d") % id + "  -  " + Loc.t(str(wd.get("name", ""))).to_upper()
        if ModeManager.speedrun_levels(id).is_empty():
            text += "   (coming soon)"
        elif ModeManager.world_run_available(id):
            text += "   BEST  " + ModeUI.time_or_dash(best)
        else:
            text += "   (finish all levels first)"
        var b := UIKit.button(text, "LevelDoneButton" if best > 0.0 else "", Vector2(0, 68), 22)
        if ModeManager.world_run_available(id):
            b.pressed.connect(_on_pick_world.bind(id))
        else:
            b.disabled = true
        c.add_child(b)


func _open_custom_picker() -> void:
    var c := _open_modal("CUSTOM LEVELS", 1000.0)
    c.add_child(ModeUI.wrapped("Pick a level. A level with a problem is shown with the reason and cannot be played.", 19))
    var scroll := ScrollContainer.new()
    scroll.custom_minimum_size = Vector2(0, 360)
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    c.add_child(scroll)
    var list := VBoxContainer.new()
    list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    list.add_theme_constant_override("separation", 8)
    scroll.add_child(list)
    for e in CustomLevels.visible_levels():
        var d: Dictionary = e
        var key := str(d.get("key", ""))
        var source := Loc.t("SAMPLE") if str(d.get("source", "")) == "sample" else Loc.t("YOURS")
        var text := ""
        if bool(d.get("ok", false)):
            var best := float(ModeRecords.custom_level(key).get("time", 0.0))
            var by := "   " + Loc.t("by") + " " + str(d.get("author", "")) if str(d.get("author", "")) != "" else ""
            text = ("%s%s   [%s]   " + Loc.t("BEST") + "  %s") % [str(d.get("name", "")), by, source, ModeUI.time_or_dash(best)]
        else:
            text = "%s   [%s]   %s" % [str(d.get("file", "")), source, str(d.get("error", "")).left(70)]
        var variation := "LevelDoneButton" if ModeRecords.custom_level(key).size() > 0 else ""
        var b := UIKit.button(text, variation, Vector2(0, 64), 20)
        b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        if bool(d.get("ok", false)):
            b.pressed.connect(_on_pick_custom.bind(key))
        else:
            b.disabled = true
        list.add_child(b)


# ------------------------------------------------------------------ actions
func _open_level_editor() -> void:
    SceneManager.change_scene(EditorSession.SCENE_HOME)


func _on_pick_custom(key: String) -> void:
    _close_modal()
    ModeManager.start_custom(key)


func _on_card_pressed(id: String) -> void:
    AudioManager.feedback()
    _select(id)


func _on_adventure_play() -> void:
    if GameData.last_level > 0:
        SceneManager.play_level(GameData.last_level)
    else:
        SceneManager.play_level(GameData.highest_unlocked_level())


func _on_adventure_select() -> void:
    SceneManager.change_scene(SceneManager.LEVEL_SELECT)


func _on_pick_level(level: int) -> void:
    _close_modal()
    ModeManager.start_speedrun_level(level)


func _on_pick_world(world: int) -> void:
    _close_modal()
    ModeManager.start_speedrun_world(world)


func _on_start_endless() -> void:
    ModeManager.start_endless()


func _on_start_boss_rush() -> void:
    ModeManager.start_boss_rush()


func _on_debug_unlock() -> void:
    ModeManager.set_debug_unlock(true)
    _style_cards()
    _fill_detail()


func _on_back() -> void:
    if _modal != null:
        _close_modal()
    else:
        SceneManager.change_scene(SceneManager.MAIN_MENU)
