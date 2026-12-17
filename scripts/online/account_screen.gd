extends Control
## Phase 17.1 / 17.2 / 17.3 / 17.4: account (sign up, sign in, profile), cloud save, friends, delete account.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const P13UI = preload("res://scripts/phase13/p13_ui.gd")
const Util = preload("res://scripts/online/online_util.gd")
const OnlineUI = preload("res://scripts/online/online_ui.gd")
const AnimatedBackground = preload("res://scripts/ui/animated_background.gd")

var _box: VBoxContainer = null
var _email: LineEdit = null
var _password: LineEdit = null
var _name: LineEdit = null
var _status: Label = null
var _cloud_label: Label = null
var _friend_edit: LineEdit = null
var _friends_box: VBoxContainer = null
var _busy := false


func _ready() -> void:
    theme = UIKit.get_theme()
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    AudioManager.play_music(AudioManager.MUSIC_MENU)
    add_child(AnimatedBackground.new())
    var col := P13UI.page(self)
    var right := P13UI.header(col, "ACCOUNT", _on_back)
    right.text = ""
    _box = P13UI.scroll_area(col)
    SceneManager.back_requested.connect(_on_back)
    Online.state_changed.connect(_render)
    Online.cloud_restored.connect(_render)
    Online.queue_changed.connect(_render_pending)
    _render()


func _on_back() -> void:
    SceneManager.change_scene(Online.SCENE_LEADERBOARD)


func _section(title: String) -> VBoxContainer:
    _box.add_child(UIKit.label(Loc.t(title), 22, UIKit.C_MUTED))
    var card := PanelContainer.new()
    card.mouse_filter = Control.MOUSE_FILTER_PASS
    _box.add_child(card)
    var inner := VBoxContainer.new()
    inner.mouse_filter = Control.MOUSE_FILTER_PASS
    inner.add_theme_constant_override("separation", 10)
    card.add_child(inner)
    return inner


func _field(parent: Control, hint: String, secret: bool = false) -> LineEdit:
    var e := LineEdit.new()
    e.placeholder_text = Loc.t(hint)
    e.secret = secret
    e.custom_minimum_size = Vector2(0, 62)
    e.add_theme_font_size_override("font_size", 26)
    e.max_length = 120
    parent.add_child(e)
    return e


func _say(text: String, good: bool = false) -> void:
    if _status != null and is_instance_valid(_status):
        _status.text = text
        _status.add_theme_color_override("font_color", Color("7be08a") if good else Color("ff7b7b"))


func _render() -> void:
    if _box == null or not is_inside_tree():
        return
    P13UI.clear(_box)
    _status = null
    _cloud_label = null
    _friends_box = null
    _busy = false
    if not Online.is_configured():
        var inner := _section("ONLINE")
        inner.add_child(P13UI.wrapped(Loc.t("Online is not set up in this version of the game, so accounts, the cloud save and the rankings are switched off. Everything else works as always."), 24, UIKit.C_TEXT))
        return
    if not Online.is_signed_in():
        _render_sign_in()
        return
    if not Online.has_profile():
        _render_choose_name()
        return
    _render_profile()
    _render_cloud()
    _render_scores()
    _render_friends()
    _render_danger()


# ------------------------------------------------------------------ signed out
func _render_sign_in() -> void:
    var info := _section("WHY AN ACCOUNT?")
    info.add_child(P13UI.wrapped(Loc.t("With an account your progress is saved in the cloud (a new phone gets everything back), your times appear in the rankings and you can add friends and share levels. You can still play without one."), 22, UIKit.C_TEXT))
    var form := _section("SIGN IN OR CREATE AN ACCOUNT")
    _email = _field(form, "E-mail")
    _email.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_EMAIL_ADDRESS
    _password = _field(form, "Password (8 or more characters)", true)
    _name = _field(form, "Player name (only for a new account)")
    _name.max_length = 16
    _status = P13UI.wrapped("", 22, UIKit.C_MUTED)
    form.add_child(_status)
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 10)
    form.add_child(row)
    var sign_in := UIKit.button(Loc.t("SIGN IN"), "", Vector2(0, 68), 26)
    sign_in.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    sign_in.pressed.connect(_do_sign_in)
    row.add_child(sign_in)
    var sign_up := UIKit.button(Loc.t("CREATE ACCOUNT"), "", Vector2(0, 68), 26)
    sign_up.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    sign_up.pressed.connect(_do_sign_up)
    row.add_child(sign_up)
    var forgot := UIKit.button(Loc.t("FORGOT PASSWORD"), "", Vector2(0, 60), 22)
    forgot.pressed.connect(_do_reset)
    form.add_child(forgot)
    form.add_child(P13UI.wrapped(Loc.t("Your password is never saved on this phone. Only a sign-in key is kept, and SIGN OUT removes it."), 18, UIKit.C_MUTED))


func _begin(text: String) -> bool:
    if _busy:
        return false
    _busy = true
    _say(text, true)
    return true


func _do_sign_in() -> void:
    if not _begin(Loc.t("Please wait ...")):
        return
    Online.sign_in(_email.text, _password.text, _on_signed_in)


func _do_sign_up() -> void:
    if not _begin(Loc.t("Please wait ...")):
        return
    Online.sign_up(_email.text, _password.text, _name.text, _on_signed_up)


func _do_reset() -> void:
    if not _begin(Loc.t("Please wait ...")):
        return
    Online.request_reset(_email.text, _on_reset)


func _on_signed_in(result: Dictionary) -> void:
    _busy = false
    if not bool(result.get("ok", false)):
        _say(Util.error_text(result))
        return
    _render()


func _on_signed_up(result: Dictionary) -> void:
    _busy = false
    if not bool(result.get("ok", false)):
        _say(Util.error_text(result))
        return
    if bool(result.get("need_confirm", false)):
        _say(Loc.t("Almost done! We sent you an e-mail. Open it, confirm your address and then press SIGN IN."), true)
        return
    var name_error := str(result.get("name_error", ""))
    if name_error != "":
        _render()
        _say(Util.error_text({"error": name_error}))
        return
    _render()


func _on_reset(result: Dictionary) -> void:
    _busy = false
    if bool(result.get("ok", false)):
        _say(Loc.t("If this e-mail has an account, we sent a link to choose a new password."), true)
    else:
        _say(Util.error_text(result))


# ------------------------------------------------------------------ signed in, no name yet
func _render_choose_name() -> void:
    var form := _section("CHOOSE YOUR PLAYER NAME")
    form.add_child(P13UI.wrapped(Loc.t("This name is shown in the rankings. 3 to 16 letters, numbers or _ ."), 22, UIKit.C_TEXT))
    _name = _field(form, "Player name")
    _name.max_length = 16
    _status = P13UI.wrapped("", 22, UIKit.C_MUTED)
    form.add_child(_status)
    var save := UIKit.button(Loc.t("SAVE NAME"), "", Vector2(0, 68), 26)
    save.pressed.connect(_do_choose_name)
    form.add_child(save)
    var out := UIKit.button(Loc.t("SIGN OUT"), "", Vector2(0, 60), 22)
    out.pressed.connect(_do_sign_out)
    form.add_child(out)


func _do_choose_name() -> void:
    if not _begin(Loc.t("Please wait ...")):
        return
    Online.choose_name(_name.text, _on_name_done)


func _on_name_done(result: Dictionary) -> void:
    _busy = false
    if not bool(result.get("ok", false)):
        _say(Util.error_text(result))
        return
    _render()


# ------------------------------------------------------------------ profile
func _render_profile() -> void:
    var inner := _section("PROFILE")
    var p: Dictionary = Phase13.level_progress()
    inner.add_child(UIKit.outlined(UIKit.label(Online.player_name(), 40, UIKit.C_GOLD), 6))
    inner.add_child(UIKit.label(Loc.t("LEVEL %d") % int(p.get("level", 1)) + "  -  " + str(Online.session.get("email", "")), 22, UIKit.C_MUTED))
    var code_row := HBoxContainer.new()
    code_row.add_theme_constant_override("separation", 12)
    inner.add_child(code_row)
    var code_label := UIKit.label(Loc.t("Friend code") + ":  " + Online.friend_code(), 28, UIKit.C_TEXT)
    code_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    code_row.add_child(code_label)
    var copy := UIKit.button(Loc.t("COPY"), "", Vector2(160, 56), 22)
    copy.pressed.connect(_copy_code)
    code_row.add_child(copy)
    _name = _field(inner, "New player name")
    _name.max_length = 16
    _status = P13UI.wrapped("", 22, UIKit.C_MUTED)
    inner.add_child(_status)
    var rename := UIKit.button(Loc.t("CHANGE NAME"), "", Vector2(0, 60), 22)
    rename.pressed.connect(_do_rename)
    inner.add_child(rename)


func _copy_code() -> void:
    DisplayServer.clipboard_set(Online.friend_code())
    _say(Loc.t("Copied."), true)


func _do_rename() -> void:
    if not _begin(Loc.t("Please wait ...")):
        return
    Online.rename(_name.text, _on_rename_done)


func _on_rename_done(result: Dictionary) -> void:
    _busy = false
    if bool(result.get("ok", false)):
        _render()
    else:
        _say(Util.error_text(result))


# ------------------------------------------------------------------ cloud save
func _render_cloud() -> void:
    var inner := _section("CLOUD SAVE")
    _cloud_label = P13UI.wrapped(Loc.t("Checking the cloud ..."), 22, UIKit.C_TEXT)
    inner.add_child(_cloud_label)
    inner.add_child(P13UI.wrapped(Loc.t("THIS PHONE") + ":  " + OnlineUI.summary_text(Online.local_summary()), 20, UIKit.C_MUTED))
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 10)
    inner.add_child(row)
    var sync := UIKit.button(Loc.t("SYNC NOW"), "", Vector2(0, 64), 22)
    sync.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    sync.pressed.connect(_do_sync)
    row.add_child(sync)
    var up := UIKit.button(Loc.t("SAVE TO CLOUD"), "", Vector2(0, 64), 22)
    up.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    up.pressed.connect(_do_upload)
    row.add_child(up)
    var down := UIKit.button(Loc.t("LOAD FROM CLOUD"), "", Vector2(0, 64), 22)
    down.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    down.pressed.connect(_ask_download)
    row.add_child(down)
    Online.call_server("cloud_info", {}, _on_cloud_info)


func _on_cloud_info(result: Dictionary) -> void:
    if _cloud_label == null or not is_instance_valid(_cloud_label):
        return
    if not bool(result.get("ok", false)):
        _cloud_label.text = Util.error_text(result)
        return
    var d := Util.clean_dict(result.get("data", {}))
    if not bool(d.get("exists", false)):
        _cloud_label.text = Loc.t("CLOUD") + ":  " + Loc.t("nothing saved yet")
    else:
        _cloud_label.text = Loc.t("CLOUD") + ":  " + OnlineUI.summary_text(Util.clean_dict(d.get("summary", {})))


func _cloud_say(text: String, good: bool) -> void:
    if _cloud_label != null and is_instance_valid(_cloud_label):
        _cloud_label.text = text
        _cloud_label.add_theme_color_override("font_color", Color("7be08a") if good else Color("ff7b7b"))


func _do_sync() -> void:
    _cloud_say(Loc.t("Please wait ..."), true)
    Online.auto_sync(true, _on_sync_done)


func _on_sync_done(result: Dictionary) -> void:
    if not bool(result.get("ok", false)):
        if str(result.get("error", "")) == "busy":
            _cloud_say(Loc.t("Please wait ..."), true)
        else:
            _cloud_say(Util.error_text(result), false)
        return
    match str(result.get("action", "none")):
        "uploaded":
            _cloud_say(Loc.t("Progress saved to the cloud"), true)
        "downloaded":
            _cloud_say(Loc.t("Progress loaded from the cloud"), true)
        "conflict":
            OnlineUI.show_conflict(self, Util.clean_dict(result.get("data", {})))
        _:
            _cloud_say(Loc.t("Everything is up to date."), true)


func _do_upload() -> void:
    _cloud_say(Loc.t("Please wait ..."), true)
    Online.cloud_upload(_on_upload_done)


func _on_upload_done(result: Dictionary) -> void:
    if bool(result.get("ok", false)):
        _cloud_say(Loc.t("Progress saved to the cloud"), true)
        Online.call_server("cloud_info", {}, _on_cloud_info_quiet)
    else:
        _cloud_say(Util.error_text(result), false)


func _on_cloud_info_quiet(_result: Dictionary) -> void:
    pass


func _ask_download() -> void:
    OnlineUI.confirm(self, "LOAD FROM CLOUD", Loc.t("The progress on this phone will be replaced by the cloud progress. A safety copy of this phone is kept first."), "LOAD", _do_download)


func _do_download() -> void:
    _cloud_say(Loc.t("Please wait ..."), true)
    Online.cloud_download(_on_download_done)


func _on_download_done(result: Dictionary) -> void:
    if bool(result.get("ok", false)):
        _cloud_say(Loc.t("Progress loaded from the cloud"), true)
    else:
        _cloud_say(Util.error_text(result), false)


# ------------------------------------------------------------------ waiting scores
var _pending_label: Label = null


func _render_scores() -> void:
    var inner := _section("SCORES")
    _pending_label = P13UI.wrapped("", 22, UIKit.C_TEXT)
    inner.add_child(_pending_label)
    var send := UIKit.button(Loc.t("SEND NOW"), "", Vector2(0, 60), 22)
    send.pressed.connect(Online.send_now)
    inner.add_child(send)
    _render_pending()


func _render_pending() -> void:
    if _pending_label == null or not is_instance_valid(_pending_label):
        return
    var n := Online.pending_count()
    _pending_label.text = Loc.t("%d scores waiting to be sent") % n if n > 0 else Loc.t("All your scores are sent.")


# ------------------------------------------------------------------ friends
func _render_friends() -> void:
    var inner := _section("FRIENDS")
    inner.add_child(P13UI.wrapped(Loc.t("Type the friend code of another player to follow them. Their times then show up in your FRIENDS ranking."), 20, UIKit.C_MUTED))
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 10)
    inner.add_child(row)
    _friend_edit = _field(row, "Friend code")
    _friend_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    _friend_edit.max_length = 12
    var add := UIKit.button(Loc.t("ADD"), "", Vector2(150, 62), 24)
    add.pressed.connect(_do_add_friend)
    row.add_child(add)
    _friends_box = VBoxContainer.new()
    _friends_box.add_theme_constant_override("separation", 6)
    inner.add_child(_friends_box)
    _load_friends()


func _load_friends() -> void:
    Online.call_server("list_friends", {}, _on_friends)


func _on_friends(result: Dictionary) -> void:
    if _friends_box == null or not is_instance_valid(_friends_box):
        return
    P13UI.clear(_friends_box)
    if not bool(result.get("ok", false)):
        _friends_box.add_child(P13UI.wrapped(Util.error_text(result), 20, Color("ff7b7b")))
        return
    var list := Util.clean_array(result.get("data", []))
    if list.is_empty():
        _friends_box.add_child(P13UI.wrapped(Loc.t("You do not follow anybody yet."), 20, UIKit.C_MUTED))
    for item in list:
        var f := Util.clean_dict(item)
        var line := HBoxContainer.new()
        _friends_box.add_child(line)
        var l := UIKit.label(str(f.get("name", "?")) + "   " + Loc.t("LEVEL %d") % int(f.get("player_level", 1)), 24, UIKit.C_TEXT)
        l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        line.add_child(l)
        var rm := UIKit.button(Loc.t("REMOVE"), "", Vector2(160, 50), 20)
        rm.pressed.connect(_do_remove_friend.bind(str(f.get("user_id", ""))))
        line.add_child(rm)


func _do_add_friend() -> void:
    var code := _friend_edit.text.strip_edges().to_upper()
    if code == "":
        return
    Online.call_server("add_friend", {"p_code": code}, _on_friend_added)


func _on_friend_added(result: Dictionary) -> void:
    if not bool(result.get("ok", false)):
        if _friends_box != null and is_instance_valid(_friends_box):
            _friends_box.add_child(P13UI.wrapped(Util.error_text(result), 20, Color("ff7b7b")))
        return
    if _friend_edit != null and is_instance_valid(_friend_edit):
        _friend_edit.text = ""
    _load_friends()


func _do_remove_friend(user_id: String) -> void:
    Online.call_server("remove_friend", {"p_friend": user_id}, _on_friend_removed)


func _on_friend_removed(_result: Dictionary) -> void:
    _load_friends()


# ------------------------------------------------------------------ sign out / delete
func _render_danger() -> void:
    var inner := _section("ACCOUNT")
    _status = P13UI.wrapped("", 22, UIKit.C_MUTED)
    inner.add_child(_status)
    var out := UIKit.button(Loc.t("SIGN OUT"), "", Vector2(0, 64), 24)
    out.pressed.connect(_do_sign_out)
    inner.add_child(out)
    var del := UIKit.button(Loc.t("DELETE MY ACCOUNT"), "", Vector2(0, 60), 22)
    del.pressed.connect(_ask_delete)
    inner.add_child(del)


func _do_sign_out() -> void:
    Online.sign_out(_on_signed_out)


func _on_signed_out(_result: Dictionary) -> void:
    _render()


func _ask_delete() -> void:
    OnlineUI.confirm(self, "DELETE MY ACCOUNT", Loc.t("Your account, your cloud save, your times in the rankings and your shared levels are deleted for good. The progress on this phone stays. This cannot be undone."), "DELETE FOR GOOD", _do_delete)


func _do_delete() -> void:
    _say(Loc.t("Please wait ..."), true)
    Online.delete_account(_on_deleted)


func _on_deleted(result: Dictionary) -> void:
    if bool(result.get("ok", false)):
        _render()
    else:
        _say(Util.error_text(result))
