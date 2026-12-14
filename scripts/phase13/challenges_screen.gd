extends Control
## Daily Challenge, Weekly Special Level, limited-time events and the login calendar (Phase 13.6 - 13.8).

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const P13UI = preload("res://scripts/phase13/p13_ui.gd")
const P13Clock = preload("res://scripts/phase13/p13_clock.gd")
const AnimatedBackground = preload("res://scripts/ui/animated_background.gd")

var _tab := "daily"
var _tab_row: HBoxContainer = null
var _content: VBoxContainer = null
var _tickers: Array = []      # [{label, fn}] countdown labels, updated twice a second
var _tick_time := 0.0


func _ready() -> void:
    theme = UIKit.get_theme()
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    AudioManager.play_music(AudioManager.MUSIC_MENU)
    add_child(AnimatedBackground.new())
    var col := P13UI.page(self)
    P13UI.header(col, "CHALLENGES", _on_back)
    _tab_row = HBoxContainer.new()
    _tab_row.add_theme_constant_override("separation", 10)
    col.add_child(_tab_row)
    _content = P13UI.scroll_area(col)
    Phase13.state_changed.connect(_refresh)
    SceneManager.back_requested.connect(_on_back)
    _refresh()


func _process(delta: float) -> void:
    _tick_time += delta
    if _tick_time < 0.5:
        return
    _tick_time = 0.0
    for t in _tickers:
        var td: Dictionary = t
        var l: Label = td["label"]
        if is_instance_valid(l):
            l.text = str((td["fn"] as Callable).call())


func _refresh() -> void:
    P13UI.clear(_tab_row)
    for t in [["daily", "DAILY"], ["weekly", "WEEKLY"], ["events", "EVENTS"], ["login", "LOGIN"]]:
        var b := UIKit.button(str(t[1]), "PrimaryButton" if _tab == str(t[0]) else "", Vector2(0, 58), 24)
        b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        b.pressed.connect(_set_tab.bind(str(t[0])))
        _tab_row.add_child(b)
    P13UI.clear(_content)
    _tickers.clear()
    match _tab:
        "daily":
            _build_daily()
        "weekly":
            _build_weekly()
        "events":
            _build_events()
        _:
            _build_login()


func _set_tab(t: String) -> void:
    _tab = t
    _refresh()


func _ticker(prefix: String, fn: Callable, size: int = 22, color: Color = UIKit.C_MUTED) -> Label:
    var shown: String = Loc.t(prefix.strip_edges()) + "  "
    var l := UIKit.label(shown + str(fn.call()), size, color)
    _tickers.append({"label": l, "fn": func() -> String: return shown + str(fn.call())})
    return l


func _card() -> VBoxContainer:
    var card := PanelContainer.new()
    card.mouse_filter = Control.MOUSE_FILTER_PASS
    _content.add_child(card)
    var box := VBoxContainer.new()
    box.mouse_filter = Control.MOUSE_FILTER_PASS
    box.add_theme_constant_override("separation", 8)
    card.add_child(box)
    return box


func _level_card(box: VBoxContainer, info: Dictionary, heading: String) -> void:
    box.add_child(UIKit.label(heading, 20, UIKit.C_MUTED))
    box.add_child(UIKit.label(Loc.t("LEVEL %d") % int(info["level"]) + "  -  " + Loc.t(str(info["level_name"])), 36, UIKit.C_TEXT))
    if str(info["difficulty"]) != "":
        box.add_child(UIKit.label(str(info["difficulty"]), 20, UIKit.C_MUTED))
    var obj: Dictionary = info["objective"]
    box.add_child(UIKit.label(Loc.t("Goal: ") + Loc.t(str(obj.get("text", ""))), 26, UIKit.C_GOLD))


func _play_button(box: VBoxContainer, info: Dictionary) -> void:
    var done := bool(info["done"])
    var text := Loc.t("PLAY LEVEL %d") % int(info["level"])
    if done:
        text = "COMPLETED  -  PLAY AGAIN"
    elif not bool(info["can_play"]):
        text = Loc.t("LOCKED  -  REACH LEVEL %d FIRST") % int(info["level"])
    var b := UIKit.button(text, "LevelDoneButton" if done else "PrimaryButton", Vector2(0, 72), 26)
    b.disabled = not bool(info["can_play"])
    b.pressed.connect(_play.bind(int(info["level"])))
    box.add_child(b)


func _play(level: int) -> void:
    SceneManager.play_level(level)


func _build_daily() -> void:
    var info: Dictionary = Phase13.daily_info()
    var box := _card()
    _level_card(box, info, "TODAY'S CHALLENGE")
    var obj: Dictionary = info["objective"]
    box.add_child(UIKit.label(Loc.t("Reward: %s") % Phase13.reward_text(obj), 24, UIKit.C_GOLD))
    var status := "COMPLETED" if bool(info["done"]) else "NOT COMPLETED YET"
    box.add_child(UIKit.label(status, 24, GameData.safe_color(UIKit.C_GREEN) if bool(info["done"]) else UIKit.C_ACCENT))
    box.add_child(_ticker("New challenge in  ", func() -> String: return P13Clock.duration_text(P13Clock.seconds_left_today())))
    var every := int(info["streak_every"])
    box.add_child(UIKit.label(Loc.t("Daily streak: %s   (bonus every %d days in a row)") % [Loc.days(int(info["streak"])), every], 20, UIKit.C_MUTED))
    _play_button(box, info)
    _content.add_child(P13UI.wrapped("The challenge level is chosen from the levels you already unlocked and stays the same all day.", 18))


func _build_weekly() -> void:
    var info: Dictionary = Phase13.weekly_info()
    var box := _card()
    _level_card(box, info, "WEEKLY SPECIAL LEVEL")
    box.add_child(UIKit.label(Loc.t("Reward: +%d coins   +%d XP") % [int(info["coins"]), int(info["xp"])], 24, UIKit.C_GOLD))
    var sk: Dictionary = info["skin_info"]
    if not sk.is_empty():
        var owned: bool = GameData.owned.has(str(info["skin"]))
        var line: String = Loc.t("Weekly costume: %s - %s") % [str(sk.get("character", "")), str(sk.get("name", ""))]
        box.add_child(UIKit.label(line + ("   " + Loc.t("(OWNED)") if owned else ""), 24, GameData.safe_color(UIKit.C_GREEN) if owned else UIKit.C_TEXT))
    box.add_child(UIKit.label("COMPLETED" if bool(info["done"]) else "NOT COMPLETED YET", 24, GameData.safe_color(UIKit.C_GREEN) if bool(info["done"]) else UIKit.C_ACCENT))
    box.add_child(_ticker("Ends in  ", func() -> String: return P13Clock.duration_text(P13Clock.seconds_left_week(P13Clock.day_index()))))
    _play_button(box, info)


func _build_events() -> void:
    for e in Phase13.events_info():
        var ev: Dictionary = e
        var box := _card()
        var head := HBoxContainer.new()
        head.mouse_filter = Control.MOUSE_FILTER_PASS
        box.add_child(head)
        var title := UIKit.label(str(ev["name"]), 30, UIKit.C_TEXT)
        title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        head.add_child(title)
        var state_text := "DONE" if bool(ev["done"]) else ("ACTIVE" if bool(ev["active"]) else "NOT ACTIVE")
        head.add_child(UIKit.label(state_text, 22, GameData.safe_color(UIKit.C_GREEN) if bool(ev["done"]) or bool(ev["active"]) else UIKit.C_MUTED))
        box.add_child(UIKit.label(str(ev["text"]), 22, UIKit.C_MUTED))
        var row := HBoxContainer.new()
        row.mouse_filter = Control.MOUSE_FILTER_PASS
        row.add_theme_constant_override("separation", 12)
        var bar := P13UI.bar(float(ev["progress"]) / float(maxi(int(ev["target"]), 1)), GameData.safe_color(UIKit.C_GREEN), 14.0)
        bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        row.add_child(bar)
        row.add_child(UIKit.label("%d / %d" % [int(ev["progress"]), int(ev["target"])], 20, UIKit.C_MUTED))
        box.add_child(row)
        var seconds := int(ev["seconds"])
        var prefix := "Ends in  " if bool(ev["active"]) else "Starts in  "
        var started := Time.get_ticks_msec()
        box.add_child(_ticker(prefix, func() -> String: return P13Clock.duration_text(seconds - int((Time.get_ticks_msec() - started) / 1000.0))))
        box.add_child(UIKit.label(Loc.t("Reward: +%d coins   +%d XP") % [int(ev["coins"]), int(ev["xp"])], 20, UIKit.C_GOLD))


func _build_login() -> void:
    var info: Dictionary = Phase13.login_info()
    var cycle: Array = info["cycle"]
    var pos := int(info["pos"])
    var can := bool(info["can_claim"])
    var box := _card()
    box.add_child(UIKit.label("DAILY LOGIN REWARD", 20, UIKit.C_MUTED))
    box.add_child(UIKit.label(Loc.t("Login streak: %s") % Loc.days(int(info["streak"])), 30, UIKit.C_TEXT))
    var grid := HBoxContainer.new()
    grid.mouse_filter = Control.MOUSE_FILTER_PASS
    grid.add_theme_constant_override("separation", 8)
    box.add_child(grid)
    for i in cycle.size():
        var claimed := i < pos or (i == pos and not can)
        var today := i == pos and can
        var tile := PanelContainer.new()
        tile.mouse_filter = Control.MOUSE_FILTER_PASS
        tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        var fill := Color(0.1, 0.24, 0.16, 0.92) if claimed else (Color(0.3, 0.2, 0.05, 0.95) if today else UIKit.C_CARD)
        var line := GameData.safe_color(UIKit.C_GREEN) if claimed else (UIKit.C_GOLD if today else UIKit.C_BORDER)
        tile.add_theme_stylebox_override("panel", UIKit.box(fill, line, 2, 14, 8, 8))
        var v := VBoxContainer.new()
        v.mouse_filter = Control.MOUSE_FILTER_PASS
        v.add_theme_constant_override("separation", 0)
        tile.add_child(v)
        v.add_child(UIKit.label(Loc.t("DAY %d") % (i + 1), 16, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER))
        var rd: Dictionary = cycle[i]
        v.add_child(UIKit.label("%d" % int(rd.get("coins", 0)), 28, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER))
        v.add_child(UIKit.label("coins", 14, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER))
        v.add_child(UIKit.label(("+%d XP" % int(rd["xp"])) if rd.has("xp") else " ", 16, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER))
        v.add_child(UIKit.label("CLAIMED" if claimed else ("TODAY" if today else ""), 14, line, HORIZONTAL_ALIGNMENT_CENTER))
        grid.add_child(tile)
    var claim := UIKit.button("CLAIM TODAY'S REWARD" if can else "COME BACK TOMORROW", "PrimaryButton" if can else "", Vector2(0, 72), 26)
    claim.disabled = not can
    claim.pressed.connect(_on_claim)
    box.add_child(claim)
    if not can:
        box.add_child(_ticker("Next reward in  ", func() -> String: return P13Clock.duration_text(P13Clock.seconds_left_today())))
    box.add_child(P13UI.wrapped("Miss a day and the streak starts again from Day 1.", 18))


func _on_claim() -> void:
    Phase13.claim_login()
    _refresh()


func _on_back() -> void:
    SceneManager.change_scene(SceneManager.MAIN_MENU)
