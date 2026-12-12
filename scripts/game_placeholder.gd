extends Control
## "Coming soon" screen for levels that are not built yet.
## Debug builds also show the developer test rooms here.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const AnimatedBackground = preload("res://scripts/ui/animated_background.gd")


func _ready() -> void:
    theme = UIKit.get_theme()
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    AudioManager.play_music(AudioManager.MUSIC_MENU)
    add_child(AnimatedBackground.new())

    var center := CenterContainer.new()
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(center)

    var col := VBoxContainer.new()
    col.custom_minimum_size = Vector2(780, 0)
    col.add_theme_constant_override("separation", 14)
    center.add_child(col)

    col.add_child(UIKit.outlined(UIKit.label("COMING SOON", 72, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER)))
    col.add_child(UIKit.label("More levels are on the way.", 26, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER))

    var select := UIKit.button("LEVEL SELECT", "PrimaryButton", Vector2(0, 64), 22)
    select.pressed.connect(_on_select)
    col.add_child(select)

    if OS.is_debug_build():
        var row := HBoxContainer.new()
        row.add_theme_constant_override("separation", 12)
        col.add_child(row)
        for item in [["MOVEMENT ROOM", SceneManager.TEST_ROOM], ["TRAP GALLERY", SceneManager.TRAP_ROOM], ["BOSS ROOM", SceneManager.BOSS_ROOM]]:
            var b := UIKit.button(str(item[0]), "", Vector2(0, 64), 20)
            b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
            b.pressed.connect(SceneManager.change_scene.bind(item[1]))
            row.add_child(b)

    var back := UIKit.button("BACK TO MENU", "", Vector2(0, 64), 22)
    back.pressed.connect(_on_back)
    col.add_child(back)

    SceneManager.back_requested.connect(_on_back)


func _on_select() -> void:
    SceneManager.change_scene(SceneManager.LEVEL_SELECT)


func _on_back() -> void:
    SceneManager.change_scene(SceneManager.MAIN_MENU)
