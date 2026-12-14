extends CanvasLayer
## Slide-in notifications for Phase 13: achievements, level-ups, daily rewards.
## Several toasts in a row are queued and shown one after the other. Never blocks touches.

const UIKit = preload("res://scripts/ui/ui_kit.gd")

const SHOW_TIME := 2.4
const SHOW_TIME_BUSY := 1.2      # when many toasts are waiting
const HIDDEN_Y := -190.0

var _queue: Array = []
var _busy := false
var _host: Control = null


func _ready() -> void:
    layer = 90
    process_mode = Node.PROCESS_MODE_ALWAYS
    _host = Control.new()
    _host.theme = UIKit.get_theme()
    _host.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(_host)


## kind: "achievement", "levelup" or anything else (plain reward).
func push(kind: String, title: String, item_name: String, detail: String = "") -> void:
    _queue.append({"kind": kind, "title": title, "name": item_name, "detail": detail})
    if not _busy:
        _next()


func _next() -> void:
    if _queue.is_empty():
        _busy = false
        return
    _busy = true
    var item: Dictionary = _queue.pop_front()
    var kind := str(item["kind"])
    var accent := UIKit.C_GOLD
    match kind:
        "achievement":
            accent = UIKit.C_GOLD
            AudioManager.play_sfx("secret")
        "levelup":
            accent = Color("6fd8ff")
            AudioManager.play_sfx("victory")
        _:
            accent = GameData.safe_color(UIKit.C_GREEN)
            AudioManager.play_sfx("ui_tick")

    var panel := PanelContainer.new()
    panel.theme_type_variation = "ModalPanel"
    panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    panel.custom_minimum_size = Vector2(560, 0)
    var box := VBoxContainer.new()
    box.mouse_filter = Control.MOUSE_FILTER_IGNORE
    box.add_theme_constant_override("separation", 2)
    panel.add_child(box)
    box.add_child(UIKit.label(str(item["title"]), 18, accent, HORIZONTAL_ALIGNMENT_CENTER))
    box.add_child(UIKit.outlined(UIKit.label(str(item["name"]), 32, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER), 5))
    if str(item["detail"]) != "":
        box.add_child(UIKit.label(str(item["detail"]), 20, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER))

    var slot := CenterContainer.new()
    slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
    slot.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
    slot.add_child(panel)
    _host.add_child(slot)
    slot.position.y = HIDDEN_Y

    var hold := SHOW_TIME_BUSY if _queue.size() >= 2 else SHOW_TIME
    var tw := create_tween()
    tw.tween_property(slot, "position:y", 14.0, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
    tw.tween_interval(hold)
    tw.tween_property(slot, "position:y", HIDDEN_Y, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
    tw.tween_callback(_finished.bind(slot))


func _finished(slot: Control) -> void:
    if is_instance_valid(slot):
        slot.queue_free()
    _next()
