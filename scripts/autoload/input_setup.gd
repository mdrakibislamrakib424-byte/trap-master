extends Node
## Registers the gameplay input actions. Keyboard keys are for testing on PC;
## on phones the touch controls press the same actions.

func _ready() -> void:
    _add("move_left", [KEY_A, KEY_LEFT])
    _add("move_right", [KEY_D, KEY_RIGHT])
    _add("jump", [KEY_SPACE, KEY_W, KEY_UP, KEY_Z])
    _add("dash", [KEY_SHIFT, KEY_X])


func _add(action: String, keys: Array) -> void:
    if not InputMap.has_action(action):
        InputMap.add_action(action, 0.2)
    for k in keys:
        var ev := InputEventKey.new()
        ev.physical_keycode = k
        InputMap.action_add_event(action, ev)
