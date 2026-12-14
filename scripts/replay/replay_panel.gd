extends RefCounted
## "Replays and Records" list (Phase 15.3 / 15.5). One row per level that has a saved run:
## best time, deaths of the best run, and buttons to watch the best run or the last attempt.
## The caller opens a modal and passes its content box:  ReplayPanel.fill(content, back_scene).
## `back_scene` is where the EXIT button of the replay screen returns to.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const ReplayStore = preload("res://scripts/replay/replay_store.gd")
const ReplayData = preload("res://scripts/replay/replay_data.gd")


static func fill(c: VBoxContainer, back_scene: String) -> void:
    for child in c.get_children():
        c.remove_child(child)
        child.queue_free()
    c.add_theme_constant_override("separation", 10)

    var note := UIKit.label("Your best run and your last attempt of each level are saved on this phone. Watch them again, or race them as ghosts.", 18, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER)
    note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    c.add_child(note)

    var levels := ReplayStore.levels()
    if levels.is_empty():
        var empty := UIKit.label("No replays yet. Play a level and it is recorded automatically.", 22, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
        empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        c.add_child(empty)
        return

    for n in levels:
        c.add_child(_row(int(n), back_scene))

    var size_text := Loc.t("Replay data on this phone: %s") % _size_text(ReplayStore.used_bytes())
    c.add_child(UIKit.label(size_text, 18, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER))
    var wipe := UIKit.button("DELETE ALL REPLAYS", "DangerButton", Vector2(0, 56), 22)
    _two_taps(wipe, "DELETE ALL REPLAYS", func() -> void:
        ReplayStore.clear_all()
        fill(c, back_scene)
    )
    c.add_child(wipe)


static func _row(level: int, back_scene: String) -> Control:
    var best := ReplayStore.meta(level, ReplayStore.KIND_BEST)
    var last := ReplayStore.meta(level, ReplayStore.KIND_LAST)

    var card := PanelContainer.new()
    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 12)
    card.add_child(row)

    var title := UIKit.label(Loc.t("Level %d") % level, 26, UIKit.C_GOLD)
    title.custom_minimum_size = Vector2(130, 0)
    title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    row.add_child(title)

    var info_text := Loc.t("No best run yet")
    if not best.is_empty():
        info_text = "%s  %s\n%s  %d" % [Loc.t("Best Time"), GameData.format_time(float(best.get("time", 0.0))), Loc.t("Deaths"), int(best.get("deaths", 0))]
    var info := UIKit.label(info_text, 20, UIKit.C_TEXT)
    info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    row.add_child(info)

    var best_btn := UIKit.button("BEST RUN", "PrimaryButton", Vector2(170, 56), 20)
    best_btn.disabled = best.is_empty()
    best_btn.pressed.connect(_watch.bind(level, ReplayStore.KIND_BEST, back_scene))
    row.add_child(best_btn)

    var last_btn := UIKit.button("LAST ATTEMPT", "", Vector2(190, 56), 20)
    last_btn.disabled = last.is_empty()
    last_btn.pressed.connect(_watch.bind(level, ReplayStore.KIND_LAST, back_scene))
    row.add_child(last_btn)
    return card


static func _watch(level: int, kind: String, back_scene: String) -> void:
    ReplayStore.request_replay(level, kind, back_scene)


static func _size_text(bytes: int) -> String:
    if bytes >= 1024 * 1024:
        return "%.1f MB" % (float(bytes) / (1024.0 * 1024.0))
    return "%d KB" % maxi(1, int(ceil(float(bytes) / 1024.0)))


## A button that needs a second tap within 3 seconds.
static func _two_taps(btn: Button, idle_text: String, on_confirm: Callable) -> void:
    var armed: Array = [false]
    btn.pressed.connect(func() -> void:
        if not armed[0]:
            armed[0] = true
            btn.text = "TAP AGAIN TO CONFIRM"
            btn.get_tree().create_timer(3.0).timeout.connect(func() -> void:
                armed[0] = false
                if is_instance_valid(btn):
                    btn.text = idle_text
            )
        else:
            armed[0] = false
            btn.text = idle_text
            on_confirm.call()
    )
