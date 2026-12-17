extends Control
## Phase 17.4 / 17.5 / 17.7: the rankings. OVERALL (levels finished), one LEVEL (fastest time or fewest deaths),
## the DAILY challenge and the WEEKLY ranking, for all players or only for your friends.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const P13UI = preload("res://scripts/phase13/p13_ui.gd")
const P13Clock = preload("res://scripts/phase13/p13_clock.gd")
const Util = preload("res://scripts/online/online_util.gd")
const OnlineUI = preload("res://scripts/online/online_ui.gd")
const AnimatedBackground = preload("res://scripts/ui/animated_background.gd")
const LevelCatalog = preload("res://scripts/levels/level_catalog.gd")

const TABS := [["overall", "OVERALL"], ["level", "LEVEL"], ["daily", "DAILY"], ["week", "WEEKLY"]]

static var _last_tab := "overall"
static var _last_scope := "global"
static var _last_level := 1
static var _last_metric := "time"

var _tab := "overall"
var _scope := "global"
var _level := 1
var _metric := "time"
var _req := 0
var _tab_buttons: Dictionary = {}
var _scope_buttons: Dictionary = {}
var _level_row: HBoxContainer = null
var _level_label: Label = null
var _metric_buttons: Dictionary = {}
var _info: Label = null
var _list: VBoxContainer = null
var _footer: Label = null


func _ready() -> void:
    theme = UIKit.get_theme()
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    AudioManager.play_music(AudioManager.MUSIC_MENU)
    add_child(AnimatedBackground.new())
    _tab = _last_tab
    _scope = _last_scope
    _level = _last_level
    _metric = _last_metric
    if not SceneManager.level_exists(_level):
        _level = 1
    var col := P13UI.page(self)
    var right := P13UI.header(col, "LEADERBOARD", _on_back)
    right.text = ""
    _build_controls(col)
    _info = P13UI.wrapped("", 22, UIKit.C_MUTED)
    col.add_child(_info)
    var box := P13UI.scroll_area(col)
    _list = box
    _footer = UIKit.label("", 20, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER)
    col.add_child(_footer)
    SceneManager.back_requested.connect(_on_back)
    Online.queue_changed.connect(_update_footer)
    Online.state_changed.connect(_reload)
    _reload()


func _exit_tree() -> void:
    _last_tab = _tab
    _last_scope = _scope
    _last_level = _level
    _last_metric = _metric


func _on_back() -> void:
    SceneManager.change_scene(SceneManager.MAIN_MENU if Online.return_scene == "" else Online.return_scene)


func _build_controls(col: VBoxContainer) -> void:
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 8)
    col.add_child(row)
    for t in TABS:
        var b := UIKit.button(Loc.t(str(t[1])), "", Vector2(0, 56), 22)
        b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        b.pressed.connect(_set_tab.bind(str(t[0])))
        row.add_child(b)
        _tab_buttons[str(t[0])] = b
    for s in [["global", "EVERYONE"], ["friends", "FRIENDS"]]:
        var sb := UIKit.button(Loc.t(str(s[1])), "", Vector2(0, 56), 22)
        sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        sb.pressed.connect(_set_scope.bind(str(s[0])))
        row.add_child(sb)
        _scope_buttons[str(s[0])] = sb
    var account := UIKit.button(Loc.t("ACCOUNT"), "", Vector2(0, 56), 22)
    account.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    account.pressed.connect(_open_account)
    row.add_child(account)

    _level_row = HBoxContainer.new()
    _level_row.add_theme_constant_override("separation", 8)
    col.add_child(_level_row)
    var prev := UIKit.button("<", "", Vector2(80, 52), 24)
    prev.pressed.connect(_step_level.bind(-1))
    _level_row.add_child(prev)
    _level_label = UIKit.label("", 24, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
    _level_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _level_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    _level_row.add_child(_level_label)
    var next := UIKit.button(">", "", Vector2(80, 52), 24)
    next.pressed.connect(_step_level.bind(1))
    _level_row.add_child(next)
    for m in [["time", "FASTEST"], ["deaths", "FEWEST DEATHS"]]:
        var mb := UIKit.button(Loc.t(str(m[1])), "", Vector2(0, 52), 20)
        mb.pressed.connect(_set_metric.bind(str(m[0])))
        _level_row.add_child(mb)
        _metric_buttons[str(m[0])] = mb


func _set_tab(tab: String) -> void:
    _tab = tab
    _reload()


func _set_scope(scope: String) -> void:
    _scope = scope
    _reload()


func _set_metric(metric: String) -> void:
    _metric = metric
    _reload()


func _step_level(dir: int) -> void:
    var n := _level
    for i in GameData.TOTAL_LEVELS:
        n += dir
        if n < 1:
            n = GameData.TOTAL_LEVELS
        elif n > GameData.TOTAL_LEVELS:
            n = 1
        if SceneManager.level_exists(n):
            break
    _level = n
    _reload()


func _board() -> String:
    match _tab:
        "level":
            return "%s:%d" % [_metric, _level]
        "daily":
            return "daily:%d" % P13Clock.day_index()
        "week":
            return "week:%d" % Util.week_of_day(P13Clock.day_index())
    return "overall"


func _mark_buttons() -> void:
    for key in _tab_buttons.keys():
        (_tab_buttons[key] as Button).disabled = (key == _tab)
    for key in _scope_buttons.keys():
        (_scope_buttons[key] as Button).disabled = (key == _scope)
    for key in _metric_buttons.keys():
        (_metric_buttons[key] as Button).disabled = (key == _metric)
    _level_row.visible = (_tab == "level")
    var lv_info: Dictionary = LevelCatalog.info(_level)
    _level_label.text = Loc.t("LEVEL %d") % _level + "  -  " + Loc.t(str(lv_info.get("name", "")))


func _reload() -> void:
    if not is_inside_tree() or _list == null:
        return
    _req += 1
    _mark_buttons()
    P13UI.clear(_list)
    _update_footer()
    if not Online.is_configured():
        _info.text = Loc.t("Online is not set up in this version of the game. The rankings will be here as soon as the server is connected.")
        return
    if _scope == "friends" and not Online.is_signed_in():
        _info.text = Loc.t("Sign in to see the ranking of your friends.")
        return
    if _tab == "daily":
        var d: Dictionary = Phase13.daily_info()
        var lv_info: Dictionary = LevelCatalog.info(int(d.get("level", 1)))
        _info.text = Loc.t("Today's challenge:  level %d  -  %s") % [int(d.get("level", 1)), Loc.t(str(lv_info.get("name", "")))]
    elif _tab == "week":
        _info.text = Loc.t("Points of this week. Every level you finish gives points once a week; no deaths gives more.")
    elif _tab == "overall":
        _info.text = Loc.t("Ranking by the number of levels finished, then by the total of the best times.")
    else:
        _info.text = ""
    _list.add_child(UIKit.label(Loc.t("Loading ..."), 26, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER))
    Online.call_server("leaderboard", {"p_board": _board(), "p_scope": _scope, "p_limit": 50}, _on_board.bind(_req, _board()), false)


func _on_board(result: Dictionary, req: int, board: String) -> void:
    if req != _req or not is_inside_tree():
        return
    P13UI.clear(_list)
    if not bool(result.get("ok", false)):
        _list.add_child(P13UI.wrapped(Util.error_text(result), 24, Color("ff7b7b")))
        return
    var rows := Util.clean_array(result.get("data", []))
    if rows.is_empty():
        var empty := "Nobody is here yet. Be the first!" if _scope == "global" else "None of your friends has a result here yet."
        _list.add_child(P13UI.wrapped(Loc.t(empty), 24, UIKit.C_MUTED))
        return
    var shown_me := false
    for item in rows:
        var row := Util.clean_dict(item)
        var is_me := bool(row.get("is_me", false))
        var rank := int(row.get("rank", 0))
        if is_me and rank > 50 and not shown_me:
            _list.add_child(UIKit.label("...", 24, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER))
        shown_me = shown_me or is_me
        _list.add_child(_make_row(row, board, is_me))


func _make_row(row: Dictionary, board: String, is_me: bool) -> PanelContainer:
    var rank := int(row.get("rank", 0))
    var card := PanelContainer.new()
    card.mouse_filter = Control.MOUSE_FILTER_PASS
    var border := UIKit.C_GOLD if is_me else Color("3a4066")
    card.add_theme_stylebox_override("panel", P13UI.card_style(Color("1d2140") if not is_me else Color("2c2f5a"), border))
    var h := HBoxContainer.new()
    h.add_theme_constant_override("separation", 14)
    card.add_child(h)
    var medal := UIKit.C_TEXT
    if rank == 1:
        medal = Color("ffd34d")
    elif rank == 2:
        medal = Color("d4d9e6")
    elif rank == 3:
        medal = Color("e0894a")
    var rank_label := UIKit.label("#%d" % rank, 28, medal)
    rank_label.custom_minimum_size = Vector2(90, 0)
    h.add_child(rank_label)
    var name_text := str(row.get("name", "?"))
    if is_me:
        name_text += "  (" + Loc.t("you") + ")"
    var name_label := UIKit.label(name_text, 26, UIKit.C_GOLD if is_me else UIKit.C_TEXT)
    name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    name_label.clip_text = true
    h.add_child(name_label)
    var value := Util.value_text(board, int(row.get("value", 0)), int(row.get("extra", 0)))
    h.add_child(UIKit.label(value, 24, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_RIGHT))
    return card


func _update_footer() -> void:
    if _footer == null:
        return
    var parts: Array = []
    if Online.is_signed_in():
        parts.append(Loc.t("Signed in as %s") % Online.player_name())
    else:
        parts.append(Loc.t("Not signed in. Open ACCOUNT to save your progress and appear in the rankings."))
    if Online.pending_count() > 0:
        parts.append(Loc.t("%d scores waiting to be sent") % Online.pending_count())
    _footer.text = "   |   ".join(parts)


func _open_account() -> void:
    SceneManager.change_scene(Online.SCENE_ACCOUNT)
