extends RefCounted
## Phase 17: windows and small helpers shared by the online screens.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const Util = preload("res://scripts/online/online_util.gd")


## "12 levels  -  340 coins  -  1h 20m played"
static func summary_text(s: Dictionary) -> String:
    if s.is_empty():
        return Loc.t("empty")
    var secs := int(s.get("play_seconds", 0))
    var played := "%dh %02dm" % [floori(secs / 3600.0), floori((secs % 3600) / 60.0)]
    return Loc.t("%d levels") % int(s.get("levels", 0)) + "  -  " + Loc.t("%d coins") % int(s.get("coins", 0)) \
            + "  -  " + Loc.t("%s played") % played


static func wrapped(text: String, size: int = 22, color: Color = UIKit.C_MUTED) -> Label:
    var l := UIKit.label(text, size, color, HORIZONTAL_ALIGNMENT_CENTER)
    l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    return l


## A window with a text and one close button. Returns the window root (queue_free it to close).
static func message_box(host: Control, title: String, text: String) -> Control:
    var holder: Array = []
    var closer := func() -> void:
        if not holder.is_empty() and is_instance_valid(holder[0]):
            (holder[0] as Control).queue_free()
    var d := UIKit.make_modal(host, Loc.t(title), 760.0, Loc.t("OK"), closer)
    var root := d["root"] as Control
    holder.append(root)
    (d["content"] as VBoxContainer).add_child(wrapped(text, 24, UIKit.C_TEXT))
    return root


## Yes / No window. on_yes is called when the player agrees.
static func confirm(host: Control, title: String, text: String, yes_text: String, on_yes: Callable) -> void:
    var holder: Array = []
    var closer := func() -> void:
        if not holder.is_empty() and is_instance_valid(holder[0]):
            (holder[0] as Control).queue_free()
    var d := UIKit.make_modal(host, Loc.t(title), 760.0, Loc.t("CANCEL"), closer)
    var root := d["root"] as Control
    holder.append(root)
    var content := d["content"] as VBoxContainer
    content.add_child(wrapped(text, 24, UIKit.C_TEXT))
    var yes := UIKit.button(Loc.t(yes_text), "", Vector2(0, 68), 26)
    var do_yes := func() -> void:
        if is_instance_valid(root):
            root.queue_free()
        on_yes.call()
    yes.pressed.connect(do_yes)
    content.add_child(yes)


## Both this phone and the cloud changed: the player chooses which progress to keep.
## info = {"cloud": summary, "local": summary} (the "cloud_conflict" signal) or the answer of cloud_info.
static func show_conflict(host: Control, info: Dictionary) -> void:
    var cloud: Dictionary = Util.clean_dict(info.get("cloud", info.get("summary", {})))
    var local: Dictionary = Util.clean_dict(info.get("local", Online.local_summary()))
    var holder: Array = []
    var closer := func() -> void:
        if not holder.is_empty() and is_instance_valid(holder[0]):
            (holder[0] as Control).queue_free()
    var d := UIKit.make_modal(host, Loc.t("WHICH PROGRESS DO YOU WANT?"), 860.0, Loc.t("DECIDE LATER"), closer)
    var root := d["root"] as Control
    holder.append(root)
    var content := d["content"] as VBoxContainer
    content.add_child(wrapped(Loc.t("The progress on this phone and the progress in the cloud are different."), 24, UIKit.C_TEXT))
    content.add_child(wrapped(Loc.t("THIS PHONE") + ":  " + summary_text(local), 22, UIKit.C_GOLD))
    content.add_child(wrapped(Loc.t("CLOUD") + ":  " + summary_text(cloud), 22, UIKit.C_GOLD))
    content.add_child(wrapped(Loc.t("The one you do not choose is not lost: a safety copy of this phone is kept before the cloud is loaded."), 20))
    var status := wrapped("", 22, UIKit.C_TEXT)
    var use_cloud := UIKit.button(Loc.t("USE THE CLOUD PROGRESS"), "", Vector2(0, 68), 26)
    var use_phone := UIKit.button(Loc.t("USE THIS PHONE'S PROGRESS"), "", Vector2(0, 68), 26)
    var done := func(result: Dictionary, reload: bool) -> void:
        if not bool(result.get("ok", false)):
            status.text = Util.error_text(result)
            use_cloud.disabled = false
            use_phone.disabled = false
            return
        if is_instance_valid(root):
            root.queue_free()
        if reload and is_instance_valid(host) and host.is_inside_tree():
            host.get_tree().reload_current_scene()
    var on_cloud := func(r: Dictionary) -> void:
        done.call(r, true)
    var on_phone := func(r: Dictionary) -> void:
        done.call(r, false)
    var choose := func(cloud_wins: bool) -> void:
        use_cloud.disabled = true
        use_phone.disabled = true
        status.text = Loc.t("Please wait ...")
        Online.resolve_conflict(cloud_wins, on_cloud if cloud_wins else on_phone)
    use_cloud.pressed.connect(choose.bind(true))
    use_phone.pressed.connect(choose.bind(false))
    content.add_child(use_cloud)
    content.add_child(use_phone)
    content.add_child(status)
