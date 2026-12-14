extends RefCounted
## Phase 14: small UI helpers shared by the game mode screens and result windows.

const UIKit = preload("res://scripts/ui/ui_kit.gd")


## 83.4 seconds -> "01:23.4"
static func format_time(seconds: float) -> String:
    var s := maxf(seconds, 0.0)
    return "%02d:%04.1f" % [int(s / 60.0), fmod(s, 60.0)]


## Like format_time, but "--:--.-" when there is no record yet.
static func time_or_dash(seconds: float) -> String:
    if seconds <= 0.0:
        return "--:--.-"
    return format_time(seconds)


## "-1.2s" when the new time is faster than the old one, "+3.4s" when slower. Empty without an old time.
static func delta_text(new_time: float, old_time: float) -> String:
    if old_time <= 0.0:
        return ""
    var d := new_time - old_time
    return ("+" if d >= 0.0 else "-") + "%.1fs" % absf(d)


static func wrapped(text: String, size: int = 22, color: Color = UIKit.C_MUTED) -> Label:
    var l := UIKit.label(text, size, color, HORIZONTAL_ALIGNMENT_CENTER)
    l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    return l


## One row of stat tiles. pairs = [[title, value], ...]
static func stat_row(pairs: Array, value_size: int = 28) -> HBoxContainer:
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 12)
    for pair in pairs:
        var p: Array = pair
        row.add_child(UIKit.stat_tile(str(p[0]), str(p[1]), value_size))
    return row


## A window on top of a running game (result screens). Returns {"layer", "root", "content"}.
## pause = true freezes the game behind the window (the window itself keeps running).
static func open_modal(owner: Node, title: String, width: float, close_text: String, on_close: Callable, pause: bool = true) -> Dictionary:
    var layer := CanvasLayer.new()
    layer.layer = 60
    layer.process_mode = Node.PROCESS_MODE_WHEN_PAUSED if pause else Node.PROCESS_MODE_INHERIT
    owner.add_child(layer)
    if pause:
        owner.get_tree().paused = true
    var host := Control.new()
    host.theme = UIKit.get_theme()
    host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    host.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(host)
    var d: Dictionary = UIKit.make_modal(host, title, width, close_text, on_close)
    d["layer"] = layer
    return d
