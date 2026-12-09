extends Control
## TEMPORARY test screen. Real gameplay starts in Phase 2 (player movement).
## It lets us verify progress saving, unlocking and the Continue button.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const AnimatedBackground = preload("res://scripts/ui/animated_background.gd")

var _level: int = 1
var _status: Label = null


func _ready() -> void:
    theme = UIKit.get_theme()
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _level = clampi(GameData.selected_level, 1, GameData.TOTAL_LEVELS)
    GameData.set_last_level(_level)
    add_child(AnimatedBackground.new())

    var center := CenterContainer.new()
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(center)

    var col := VBoxContainer.new()
    col.custom_minimum_size = Vector2(620, 0)
    col.add_theme_constant_override("separation", 14)
    center.add_child(col)

    col.add_child(UIKit.outlined(UIKit.label("LEVEL %d" % _level, 72, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER)))
    var world_name := str(GameData.get_world(GameData.get_world_of_level(_level)).get("name", ""))
    col.add_child(UIKit.label(world_name, 28, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER))

    var note := UIKit.label("Gameplay arrives in Phase 2. This screen is only for testing saves.", 22, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
    note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    col.add_child(note)

    _status = UIKit.label("", 24, UIKit.C_GREEN, HORIZONTAL_ALIGNMENT_CENTER)
    col.add_child(_status)
    _update_status("Total deaths: %d" % GameData.total_deaths)

    var die := UIKit.button("TEST: DIE  (+1 death)", "DangerButton", Vector2(0, 72), 26)
    die.pressed.connect(_on_die)
    col.add_child(die)

    var done := UIKit.button("TEST: COMPLETE LEVEL", "PrimaryButton", Vector2(0, 72), 26)
    done.pressed.connect(_on_complete)
    col.add_child(done)

    var room := UIKit.button("PHASE 2: MOVEMENT TEST ROOM", "", Vector2(0, 68), 22)
    room.pressed.connect(_on_test_room)
    col.add_child(room)

    var back := UIKit.button("BACK TO MENU", "", Vector2(0, 68), 24)
    back.pressed.connect(_on_back)
    col.add_child(back)

    SceneManager.back_requested.connect(_on_back)


func _update_status(text: String) -> void:
    _status.text = text


func _on_die() -> void:
    GameData.add_death()
    _update_status("Total deaths: %d" % GameData.total_deaths)


func _on_complete() -> void:
    GameData.complete_level(_level)
    if _level >= GameData.TOTAL_LEVELS:
        _update_status("All 100 levels completed!")
    else:
        _update_status("Level %d completed!  Level %d unlocked." % [_level, _level + 1])


func _on_test_room() -> void:
    SceneManager.change_scene(SceneManager.TEST_ROOM)


func _on_back() -> void:
    SceneManager.change_scene(SceneManager.MAIN_MENU)
