extends Control
## TEMPORARY test screen. Real levels start in Phase 5/6.
## It lets us verify progress saving and opens the test rooms.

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
    col.custom_minimum_size = Vector2(780, 0)
    col.add_theme_constant_override("separation", 14)
    center.add_child(col)

    col.add_child(UIKit.outlined(UIKit.label("LEVEL %d" % _level, 72, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER)))
    var world_name := str(GameData.get_world(GameData.get_world_of_level(_level)).get("name", ""))
    col.add_child(UIKit.label(world_name, 28, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER))

    var note := UIKit.label("Real levels arrive in Phase 5 and 6. This screen is only for testing.", 22, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
    note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    col.add_child(note)

    _status = UIKit.label("", 24, UIKit.C_GREEN, HORIZONTAL_ALIGNMENT_CENTER)
    col.add_child(_status)
    _update_status("Total deaths: %d" % GameData.total_deaths)

    var row1 := HBoxContainer.new()
    row1.add_theme_constant_override("separation", 12)
    col.add_child(row1)
    var die := UIKit.button("TEST: DIE  (+1 death)", "DangerButton", Vector2(0, 64), 22)
    die.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    die.pressed.connect(_on_die)
    row1.add_child(die)
    var done := UIKit.button("TEST: COMPLETE LEVEL", "PrimaryButton", Vector2(0, 64), 22)
    done.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    done.pressed.connect(_on_complete)
    row1.add_child(done)

    var row2 := HBoxContainer.new()
    row2.add_theme_constant_override("separation", 12)
    col.add_child(row2)
    var room := UIKit.button("MOVEMENT TEST ROOM", "", Vector2(0, 64), 20)
    room.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    room.pressed.connect(_on_test_room)
    row2.add_child(room)
    var gallery := UIKit.button("TRAP GALLERY", "", Vector2(0, 64), 20)
    gallery.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    gallery.pressed.connect(_on_trap_room)
    row2.add_child(gallery)

    var back := UIKit.button("BACK TO MENU", "", Vector2(0, 64), 22)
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


func _on_trap_room() -> void:
    SceneManager.change_scene(SceneManager.TRAP_ROOM)


func _on_back() -> void:
    SceneManager.change_scene(SceneManager.MAIN_MENU)
