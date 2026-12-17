extends Control
## Phase 17 (16.7 / 16.8): levels made by players. NEW, TOP (most liked) and MINE (levels you shared).
## A level you download goes into the list of custom levels; you can like it or report it.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const P13UI = preload("res://scripts/phase13/p13_ui.gd")
const Util = preload("res://scripts/online/online_util.gd")
const OnlineUI = preload("res://scripts/online/online_ui.gd")
const Share = preload("res://scripts/editor/editor_share.gd")
const Reports = preload("res://scripts/editor/editor_reports.gd")
const AnimatedBackground = preload("res://scripts/ui/animated_background.gd")

const PAGE := 20
const WORLD_NAMES := ["Green Forest", "Dead Desert", "Ice World", "Lava Cave", "Dark Castle"]

static var return_scene := "res://scenes/modes.tscn"

var _tab := "new"
var _req := 0
var _offset := 0
var _tab_buttons: Dictionary = {}
var _list: VBoxContainer = null
var _info: Label = null
var _more: Button = null


func _ready() -> void:
    theme = UIKit.get_theme()
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    AudioManager.play_music(AudioManager.MUSIC_MENU)
    add_child(AnimatedBackground.new())
    var col := P13UI.page(self)
    var right := P13UI.header(col, "ONLINE LEVELS", _on_back)
    right.text = ""
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 8)
    col.add_child(row)
    for t in [["new", "NEWEST"], ["top", "MOST LIKED"], ["popular", "MOST PLAYED"], ["mine", "MY LEVELS"]]:
        var b := UIKit.button(Loc.t(str(t[1])), "", Vector2(0, 56), 22)
        b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        b.pressed.connect(_set_tab.bind(str(t[0])))
        row.add_child(b)
        _tab_buttons[str(t[0])] = b
    _info = P13UI.wrapped("", 22, UIKit.C_MUTED)
    col.add_child(_info)
    _list = P13UI.scroll_area(col)
    SceneManager.back_requested.connect(_on_back)
    Online.state_changed.connect(_reload)
    _reload()


func _on_back() -> void:
    SceneManager.change_scene(return_scene)


func _set_tab(tab: String) -> void:
    _tab = tab
    _reload()


func _reload() -> void:
    if not is_inside_tree() or _list == null:
        return
    _req += 1
    _offset = 0
    for key in _tab_buttons.keys():
        (_tab_buttons[key] as Button).disabled = (key == _tab)
    P13UI.clear(_list)
    _more = null
    if not Online.is_configured():
        _info.text = Loc.t("Online is not set up in this version of the game.")
        return
    if _tab == "mine" and not Online.is_signed_in():
        _info.text = Loc.t("Sign in (ACCOUNT in the rankings) to share levels and to see your own.")
        return
    _info.text = Loc.t("Download a level to play it. It is added to your custom levels.") if _tab != "mine" else Loc.t("Levels you shared. Share a finished level from the level editor.")
    _fetch()


func _fetch() -> void:
    _list.add_child(UIKit.label(Loc.t("Loading ..."), 26, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER))
    if _tab == "mine":
        Online.call_server("my_levels", {}, _on_list.bind(_req))
    else:
        Online.call_server("list_levels", {"p_sort": _tab, "p_limit": PAGE, "p_offset": _offset}, _on_list.bind(_req), false)


func _on_list(result: Dictionary, req: int) -> void:
    if req != _req or not is_inside_tree():
        return
    # remove the "Loading" label (the last child)
    if _list.get_child_count() > 0:
        var last := _list.get_child(_list.get_child_count() - 1)
        if last is Label:
            last.queue_free()
    if _more != null and is_instance_valid(_more):
        _more.queue_free()
        _more = null
    if not bool(result.get("ok", false)):
        _list.add_child(P13UI.wrapped(Util.error_text(result), 24, Color("ff7b7b")))
        return
    var rows := Util.clean_array(result.get("data", []))
    if rows.is_empty() and _offset == 0:
        _list.add_child(P13UI.wrapped(Loc.t("No levels here yet."), 24, UIKit.C_MUTED))
        return
    for item in rows:
        _list.add_child(_make_row(Util.clean_dict(item)))
    if rows.size() >= PAGE and _tab != "mine":
        _more = UIKit.button(Loc.t("SHOW MORE"), "", Vector2(0, 60), 22)
        _more.pressed.connect(_show_more)
        _list.add_child(_more)


func _show_more() -> void:
    _offset += PAGE
    _fetch()


func _make_row(item: Dictionary) -> PanelContainer:
    var id := str(item.get("id", ""))
    var card := PanelContainer.new()
    card.mouse_filter = Control.MOUSE_FILTER_PASS
    card.add_theme_stylebox_override("panel", P13UI.card_style(Color("1d2140"), Color("3a4066")))
    var h := HBoxContainer.new()
    h.add_theme_constant_override("separation", 10)
    card.add_child(h)
    var text := VBoxContainer.new()
    text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    h.add_child(text)
    var name_label := UIKit.label(str(item.get("name", "?")), 26, UIKit.C_TEXT)
    name_label.clip_text = true
    text.add_child(name_label)
    var world := clampi(int(item.get("world", 1)), 1, WORLD_NAMES.size())
    var who := str(item.get("author", Online.player_name()))
    var line := Loc.t("by %s") % who + "   -   " + Loc.t(str(WORLD_NAMES[world - 1])) \
            + "   -   " + Loc.t("%d likes") % int(item.get("likes", 0)) + "   -   " + Loc.t("%d downloads") % int(item.get("downloads", 0))
    if bool(item.get("hidden", false)):
        line += "   -   " + Loc.t("HIDDEN (reported)")
    text.add_child(UIKit.label(line, 18, UIKit.C_MUTED))
    var dl := UIKit.button(Loc.t("DOWNLOAD"), "", Vector2(170, 56), 20)
    dl.pressed.connect(_do_download.bind(id, dl))
    h.add_child(dl)
    if _tab == "mine":
        var del := UIKit.button(Loc.t("DELETE"), "", Vector2(130, 56), 20)
        del.pressed.connect(_ask_delete.bind(id, str(item.get("name", ""))))
        h.add_child(del)
    else:
        var like := UIKit.button(("* " if bool(item.get("liked", false)) else "") + Loc.t("LIKE"), "", Vector2(130, 56), 20)
        like.pressed.connect(_do_like.bind(id, like))
        h.add_child(like)
        if not bool(item.get("mine", false)):
            var rep := UIKit.button(Loc.t("REPORT"), "", Vector2(140, 56), 20)
            rep.pressed.connect(_ask_report.bind(id))
            h.add_child(rep)
    return card


func _do_download(id: String, button: Button) -> void:
    button.disabled = true
    button.text = Loc.t("Please wait ...")
    Online.call_server("download_level", {"p_id": id}, _on_downloaded.bind(button), false)


func _on_downloaded(result: Dictionary, button: Button) -> void:
    if not is_inside_tree():
        return
    if is_instance_valid(button):
        button.disabled = false
        button.text = Loc.t("DOWNLOAD")
    if not bool(result.get("ok", false)):
        OnlineUI.message_box(self, "DOWNLOAD", Util.error_text(result))
        return
    var data := Util.clean_dict(result.get("data", {}))
    var done := Share.import_code(str(data.get("code", "")))
    if str(done["error"]) != "":
        OnlineUI.message_box(self, "DOWNLOAD", str(done["error"]))
        return
    OnlineUI.message_box(self, "LEVEL ADDED", Loc.t("\"%s\" is now in GAME MODES > CUSTOM LEVELS.") % str(done["name"]))


func _do_like(id: String, button: Button) -> void:
    if not Online.is_signed_in():
        OnlineUI.message_box(self, "LIKE", Loc.t("Please sign in first."))
        return
    button.disabled = true
    Online.call_server("like_level", {"p_id": id}, _on_liked.bind(button))


func _on_liked(result: Dictionary, button: Button) -> void:
    if not is_instance_valid(button):
        return
    button.disabled = false
    if bool(result.get("ok", false)):
        var d := Util.clean_dict(result.get("data", {}))
        button.text = ("* " if bool(d.get("liked", false)) else "") + Loc.t("LIKE")


func _ask_report(id: String) -> void:
    if not Online.is_signed_in():
        OnlineUI.message_box(self, "REPORT", Loc.t("Please sign in first."))
        return
    var holder: Array = []
    var closer := func() -> void:
        if not holder.is_empty() and is_instance_valid(holder[0]):
            (holder[0] as Control).queue_free()
    var d := UIKit.make_modal(self, Loc.t("REPORT THIS LEVEL"), 760.0, Loc.t("CANCEL"), closer)
    holder.append(d["root"])
    var content := d["content"] as VBoxContainer
    content.add_child(OnlineUI.wrapped(Loc.t("Why do you report it? Three reports hide the level until it is checked."), 22, UIKit.C_TEXT))
    for reason in Reports.REASONS:
        var r: Dictionary = reason
        var b := UIKit.button(Loc.t(str(r["name"])), "", Vector2(0, 60), 22)
        b.pressed.connect(_send_report.bind(id, str(r["id"]), holder))
        content.add_child(b)


func _send_report(id: String, reason: String, holder: Array) -> void:
    if not holder.is_empty() and is_instance_valid(holder[0]):
        (holder[0] as Control).queue_free()
    Online.call_server("report_level", {"p_id": id, "p_reason": reason}, _on_reported)


func _on_reported(result: Dictionary) -> void:
    if not is_inside_tree():
        return
    if bool(result.get("ok", false)):
        OnlineUI.message_box(self, "REPORT", Loc.t("Thank you. The report was sent."))
    else:
        OnlineUI.message_box(self, "REPORT", Util.error_text(result))


func _ask_delete(id: String, level_name: String) -> void:
    OnlineUI.confirm(self, "DELETE", Loc.t("Remove \"%s\" from the online list?") % level_name, "DELETE", _do_delete.bind(id))


func _do_delete(id: String) -> void:
    Online.call_server("delete_level", {"p_id": id}, _on_deleted)


func _on_deleted(_result: Dictionary) -> void:
    _reload()


## Called by the level editor: shares a finished level. data = the level, stem = its file name.
static func share_level(host: Control, data: Dictionary) -> void:
    if not Online.is_configured():
        OnlineUI.message_box(host, "SHARE ONLINE", Loc.t("Online is not set up in this version of the game."))
        return
    if not Online.is_signed_in() or not Online.has_profile():
        OnlineUI.message_box(host, "SHARE ONLINE", Loc.t("Sign in first (ACCOUNT in the rankings)."))
        return
    var code := Share.make_code(data)
    var args := {"p_name": str(data.get("name", "Level")), "p_code": code, "p_world": int(data.get("world", 1))}
    var done := func(result: Dictionary) -> void:
        if not is_instance_valid(host) or not host.is_inside_tree():
            return
        if bool(result.get("ok", false)):
            OnlineUI.message_box(host, "SHARE ONLINE", Loc.t("Your level is online now. Other players can find it in ONLINE LEVELS."))
        else:
            OnlineUI.message_box(host, "SHARE ONLINE", Util.error_text(result))
    Online.call_server("share_level", args, done)
