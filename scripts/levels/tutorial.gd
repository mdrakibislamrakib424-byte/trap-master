extends "res://scripts/levels/level_base.gd"
## Practice course (Phase 12.7). One short course that teaches running, jumping, spikes,
## double jump, wall jump and dash, step by step. It uses the same player and controls as the
## real levels, has unlimited lives and checkpoints, and does not count in the statistics.
## Finishing it (or skipping it from the menu) sets GameData.tutorial_done.

const ExitDoorScript = preload("res://scripts/levels/exit_door.gd")

# The course is a copy of the movement test room geometry, which is known to be passable.
const BLOCKS := [
    Rect2(-400, 600, 1400, 500),    # start ground
    Rect2(1160, 600, 440, 500),     # ground after the first gap
    Rect2(1600, 504, 200, 596),     # step 1
    Rect2(1800, 408, 200, 692),     # step 2
    Rect2(2000, 312, 600, 788),     # plateau
    Rect2(2930, 312, 470, 788),     # platform after the double-jump gap
    Rect2(3400, 900, 200, 200),     # bottom of the wall-jump pit
    Rect2(3600, 312, 800, 788),     # plateau after the pit
    Rect2(4640, 312, 1000, 788),    # end platform after the dash gap
]
const EXIT_POS := Vector2(5300.0, 312.0)

## A step is finished when the player has passed x. Texts are keys of data/lang/bn.json.
const STEPS := [
    {"x": 420.0, "text": "Hold the LEFT and RIGHT buttons to run."},
    {"x": 1200.0, "text": "Tap JUMP to leap over the gap. Hold it longer to jump higher."},
    {"x": 1560.0, "text": "Spikes hurt! Jump over them. Dying here is free, just try again."},
    {"x": 2020.0, "text": "Climb the steps by jumping from one to the next."},
    {"x": 2960.0, "text": "Too far for one jump! Tap JUMP again in the air: double jump."},
    {"x": 3640.0, "text": "In the pit, press toward a wall to slide, then tap JUMP to wall jump."},
    {"x": 4680.0, "text": "Tap DASH to fly across the long gap."},
    {"x": 100000.0, "text": "Enter the golden door to finish. Real traps are sneakier!"},
]

var _step := 0
var _step_panel: PanelContainer = null
var _step_label: Label = null
var _step_count: Label = null
var _done_layer: CanvasLayer = null


# ------------------------------------------------------------------ level description
func _world_id() -> int:
    return 1


func _world_rect() -> Rect2:
    return Rect2(-448.0, -896.0, 6208.0, 2048.0)       # multiples of 64 for the grid


func _spawn_point() -> Vector2:
    return Vector2(0.0, 600.0)


func _blocks() -> Array:
    return BLOCKS


func _quit_scene() -> String:
    return SceneManager.MAIN_MENU


func _hint_for_checkpoint(index: int) -> String:
    match index:
        0:
            return "Hold RIGHT to run, then tap JUMP just before the edge of the gap."
        1:
            return "Tap JUMP when you reach the spikes. You can also hold JUMP to fly higher."
        2:
            return "Jump, then tap JUMP again in the air. Or tap DASH while you fly."
    return "Fall into the pit, press toward a wall and tap JUMP when you slide. Repeat to climb."


func _populate(parent: Node2D) -> void:
    add_sign(parent, Vector2(-300.0, 520.0), "RUN  <  >")
    add_sign(parent, Vector2(300.0, 520.0), "JUMP  (hold = higher, tap = low)")
    add_sign(parent, Vector2(880.0, 470.0), "GAP: single jump")
    add_checkpoint(parent, Vector2(1200.0, 600.0))
    add_spikes(parent, Vector2(1330.0, 600.0), 3)
    add_sign(parent, Vector2(1290.0, 470.0), "SPIKES")
    add_sign(parent, Vector2(1610.0, 400.0), "STEPS")
    add_sign(parent, Vector2(2300.0, 230.0), "GAP: DOUBLE JUMP or DASH")
    add_checkpoint(parent, Vector2(2960.0, 312.0))
    add_sign(parent, Vector2(3080.0, 230.0), "PIT: WALL JUMP out")
    add_checkpoint(parent, Vector2(3680.0, 312.0))
    add_sign(parent, Vector2(4180.0, 230.0), "GAP: DASH")
    add_checkpoint(parent, Vector2(4700.0, 312.0))
    add_sign(parent, Vector2(5000.0, 230.0), "The exit is just ahead!")
    var door := ExitDoorScript.new()
    door.position = EXIT_POS
    door.reached.connect(_on_exit_reached)
    parent.add_child(door)


# ------------------------------------------------------------------ steps
func _ready() -> void:
    super._ready()
    player.wall_chain = true                     # practice course: chained wall jumps climb the pit
    _build_step_panel()
    _show_step()


func _build_step_panel() -> void:
    var layer := CanvasLayer.new()
    layer.layer = 9
    add_child(layer)
    var host := Control.new()
    host.theme = UIKit.get_theme()
    host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    host.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(host)

    var center := CenterContainer.new()
    center.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
    center.offset_top = 86.0
    center.mouse_filter = Control.MOUSE_FILTER_IGNORE
    host.add_child(center)

    _step_panel = PanelContainer.new()
    _step_panel.custom_minimum_size = Vector2(760.0, 0.0)
    _step_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    center.add_child(_step_panel)

    var box := VBoxContainer.new()
    box.add_theme_constant_override("separation", 2)
    _step_panel.add_child(box)
    _step_count = UIKit.label("", 18, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
    box.add_child(_step_count)
    _step_label = UIKit.label("", 24, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
    _step_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    box.add_child(_step_label)


func _show_step() -> void:
    if _step_label == null:
        return
    var info: Dictionary = STEPS[_step]
    _step_count.text = Loc.t("STEP %d OF %d") % [_step + 1, STEPS.size()]
    _step_label.text = Loc.t(str(info["text"]))
    _step_panel.modulate.a = 0.0
    create_tween().tween_property(_step_panel, "modulate:a", 1.0, 0.25)


func _process(delta: float) -> void:
    super._process(delta)
    if player == null or _finished or _step >= STEPS.size() - 1:
        return
    if player.global_position.x >= float((STEPS[_step] as Dictionary)["x"]):
        _step += 1
        AudioManager.play_sfx("ui_tick")
        _show_step()


# ------------------------------------------------------------------ finish
func _on_exit_reached() -> void:
    if _finished:
        return
    _finished = true
    _touch.release_all()
    player.invulnerable = true
    player.set_physics_process(false)
    player.play_victory()
    celebrate(player.global_position + Vector2(0.0, -60.0))
    AudioManager.play_sfx("level_complete")
    AudioManager.duck_music(1.4)
    GameData.tutorial_done = true
    GameData.save_data()
    get_tree().create_timer(1.3).timeout.connect(_show_done)


func _show_done() -> void:
    _paused = true
    get_tree().paused = true
    _done_layer = CanvasLayer.new()
    _done_layer.layer = 60
    _done_layer.process_mode = Node.PROCESS_MODE_WHEN_PAUSED
    add_child(_done_layer)
    var host := Control.new()
    host.theme = UIKit.get_theme()
    host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    host.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _done_layer.add_child(host)
    var d: Dictionary = UIKit.make_modal(host, "TUTORIAL COMPLETE!", 740.0, "BACK TO MENU", _go_menu)
    var c: VBoxContainer = d["content"]
    var msg := UIKit.label("You know the basics. Now the real traps are waiting for you!", 26, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
    msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    c.add_child(msg)
    var start := UIKit.button("START LEVEL 1", "PrimaryButton", Vector2(0, 68), 26)
    start.pressed.connect(_start_game)
    c.add_child(start)


func _go_menu() -> void:
    get_tree().paused = false
    SceneManager.change_scene(SceneManager.MAIN_MENU)


func _start_game() -> void:
    get_tree().paused = false
    SceneManager.play_level(GameData.highest_unlocked_level())
