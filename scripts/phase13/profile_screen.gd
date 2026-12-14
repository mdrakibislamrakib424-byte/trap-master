extends Control
## Player profile (Phase 13.1 / 13.3): level, XP, rank, badges and the level reward ladder.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const P13UI = preload("res://scripts/phase13/p13_ui.gd")
const P13Data = preload("res://scripts/phase13/p13_data.gd")
const AnimatedBackground = preload("res://scripts/ui/animated_background.gd")


func _ready() -> void:
    theme = UIKit.get_theme()
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    AudioManager.play_music(AudioManager.MUSIC_MENU)
    add_child(AnimatedBackground.new())
    var col := P13UI.page(self)
    var coins := P13UI.header(col, "PLAYER PROFILE", _on_back)
    coins.text = Loc.t("COINS") + "  %d" % GameData.coins
    var box := P13UI.scroll_area(col)
    _build_level(box)
    _build_stats(box)
    _build_badges(box)
    _build_ladder(box)
    SceneManager.back_requested.connect(_on_back)


func _section(box: VBoxContainer, title: String) -> VBoxContainer:
    box.add_child(UIKit.label(title, 22, UIKit.C_MUTED))
    var card := PanelContainer.new()
    card.mouse_filter = Control.MOUSE_FILTER_PASS
    box.add_child(card)
    var inner := VBoxContainer.new()
    inner.mouse_filter = Control.MOUSE_FILTER_PASS
    inner.add_theme_constant_override("separation", 8)
    card.add_child(inner)
    return inner


func _build_level(box: VBoxContainer) -> void:
    var p: Dictionary = Phase13.level_progress()
    var lv := int(p["level"])
    var inner := _section(box, "LEVEL")
    inner.add_child(UIKit.outlined(UIKit.label(Loc.t("LEVEL %d") % lv + "  -  " + Phase13.rank_title(lv), 40, UIKit.C_GOLD), 6))
    inner.add_child(P13UI.bar(float(p["ratio"]), Color("6fd8ff"), 18.0))
    if bool(p["maxed"]):
        inner.add_child(UIKit.label(Loc.t("MAX LEVEL  -  %d XP") % int(p["xp"]), 22, UIKit.C_TEXT))
    else:
        inner.add_child(UIKit.label(Loc.t("%d / %d XP to level %d") % [int(p["into"]), int(p["need"]), lv + 1], 22, UIKit.C_TEXT))
        var ms: Dictionary = Phase13.next_milestone()
        if not ms.is_empty():
            inner.add_child(UIKit.label(Loc.t("Next special reward at level %d:  %s") % [int(ms["level"]), Phase13.reward_text(ms)], 20, UIKit.C_MUTED))


func _build_stats(box: VBoxContainer) -> void:
    var inner := _section(box, "STATS")
    var grid := GridContainer.new()
    grid.columns = 3
    grid.mouse_filter = Control.MOUSE_FILTER_PASS
    grid.add_theme_constant_override("h_separation", 10)
    grid.add_theme_constant_override("v_separation", 10)
    inner.add_child(grid)
    var tiles := [
        ["Levels Cleared", str(Phase13.stat("levels_cleared"))],
        ["Flawless Levels", str(Phase13.stat("flawless_levels"))],
        ["Records Broken", str(Phase13.stat("records_broken"))],
        ["Jumps", str(Phase13.stat("jumps"))],
        ["Dashes", str(Phase13.stat("dashes"))],
        ["Bosses Defeated", "%d / 5" % Phase13.stat("bosses_defeated")],
        ["Achievements", "%d / %d" % [Phase13.unlocked_count(), Phase13.achievements().size()]],
        ["Daily Done", str(Phase13.stat("daily_done"))],
        ["Weekly Done", str(Phase13.stat("weekly_done"))],
        ["Best Login Streak", str(Phase13.stat("login_streak_max"))],
        ["Events Done", str(Phase13.stat("events_done"))],
        ["Costumes Owned", str(Phase13.stat("costumes_owned"))],
        ["Best Streak", str(GameData.best_streak)],
        ["Trap Escapes", str(GameData.trap_escapes)],
        ["Play Time", GameData.format_duration(GameData.play_seconds)],
    ]
    for t in tiles:
        grid.add_child(UIKit.stat_tile(str(t[0]), str(t[1]), 28))


func _build_badges(box: VBoxContainer) -> void:
    var inner := _section(box, Loc.t("BADGES") + "  (%d)" % GameData.badges.size())
    if GameData.badges.is_empty():
        inner.add_child(P13UI.wrapped("No badges yet. Beat a boss, unlock an achievement or reach a new rank!", 20))
        return
    var grid := GridContainer.new()
    grid.columns = 3
    grid.mouse_filter = Control.MOUSE_FILTER_PASS
    grid.add_theme_constant_override("h_separation", 10)
    grid.add_theme_constant_override("v_separation", 10)
    inner.add_child(grid)
    for b in GameData.badges:
        var id := str(b)
        var color: Color = Phase13.tier_color(Phase13.badge_tier(id))
        var row := HBoxContainer.new()
        row.mouse_filter = Control.MOUSE_FILTER_PASS
        row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        row.add_theme_constant_override("separation", 10)
        row.add_child(P13UI.badge(Phase13.badge_name(id).substr(0, 1).to_upper(), color, 48.0))
        var name_label := UIKit.label(Phase13.badge_name(id), 20, UIKit.C_TEXT)
        name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
        name_label.clip_text = true
        name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        row.add_child(name_label)
        grid.add_child(row)


func _build_ladder(box: VBoxContainer) -> void:
    var inner := _section(box, "LEVEL REWARDS")
    var lv: int = Phase13.level_for_xp(GameData.xp)
    var cfg: Dictionary = P13Data.dict("progression.json", "level_up")
    inner.add_child(P13UI.wrapped(Loc.t("Every new level pays %d coins + %d per level. Special rewards:") % [int(cfg.get("coins_base", 40)), int(cfg.get("coins_per_level", 10))], 20))
    for m in P13Data.list("progression.json", "milestones"):
        var md: Dictionary = m
        var reached := lv >= int(md.get("level", 0))
        var line := Loc.t("Level %d  -  %s  -  %s") % [int(md["level"]), Phase13.rank_title(int(md["level"])), Phase13.reward_text(md)]
        inner.add_child(UIKit.label(("[x]  " if reached else "[  ]  ") + line, 21, GameData.safe_color(UIKit.C_GREEN) if reached else UIKit.C_MUTED))


func _on_back() -> void:
    SceneManager.change_scene(SceneManager.MAIN_MENU)
