extends Node
## Automatic check run by the GitHub build (not part of the APK):
##   godot --headless --fixed-fps 60 res://tools/smoke.tscn
## Loads every script, opens every screen and level, walks the player through it, fires the
## traps and plays the death and victory animations. Script errors show up in the log.

const SCREENS := ["main_menu", "level_select", "characters", "controls_editor", "game_placeholder", "test_room", "trap_room", "boss_room"]

var _failed := 0


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    _run.call_deferred()


func _run() -> void:
    _check_scripts("res://scripts")
    for screen_name in SCREENS:
        print("SMOKE screen ", screen_name)
        var screen = await _open("res://scenes/%s.tscn" % screen_name)
        if screen == null:
            continue
        if screen_name == "main_menu" and screen.has_method("_on_settings"):
            screen._on_settings()
            await _frames(5)
        await _exercise(screen)
        await _close(screen)

    GameData.secrets_found = {"13": true, "19": true}
    var looks := []
    for c in load("res://scripts/characters/characters.gd").all():
        for s in c.get("skins", []):
            looks.append([str(c["id"]), str(s["id"])])
    var turn := 0
    for number in range(1, GameData.SECRET_LEVEL + 1):
        if not SceneManager.level_exists(number):
            continue
        print("SMOKE level ", number)
        var look: Array = looks[turn % looks.size()]
        GameData.selected_character = look[0]
        GameData.selected_skins[look[0]] = look[1]
        GameData.high_quality = turn % 5 != 4      # some levels run on low graphics
        turn += 1
        GameData.selected_level = number
        var level = await _open("res://scenes/level.tscn")
        if level == null:
            continue
        await _exercise(level)
        await _close(level)

    print("SMOKE DONE, problems: ", _failed)
    get_tree().quit(1 if _failed > 0 else 0)


func _check_scripts(path: String) -> void:
    for file in DirAccess.get_files_at(path):
        if file.ends_with(".gd"):
            var script = load(path + "/" + file)
            if script == null or not script.can_instantiate():
                _failed += 1
                printerr("SCRIPT ERROR: cannot load ", path, "/", file)
    for dir in DirAccess.get_directories_at(path):
        _check_scripts(path + "/" + dir)


func _open(path: String):
    var packed = load(path)
    if packed == null:
        _failed += 1
        printerr("SCRIPT ERROR: cannot load ", path)
        return null
    var node = packed.instantiate()
    add_child(node)
    await _frames(10)
    return node


func _close(node: Node) -> void:
    get_tree().paused = false
    node.queue_free()
    await _frames(3)


## Levels and rooms have a player: move it along, fire the traps, die once and cheer.
func _exercise(root: Node) -> void:
    var player = get_tree().get_first_node_in_group("player")
    if player == null:
        await _frames(20)
        return
    player.invulnerable = true
    var spots := []
    for trap in get_tree().get_nodes_in_group("traps"):
        if root.is_ancestor_of(trap):
            spots.append(trap.global_position)
    for spot in spots:
        player.teleport(spot + Vector2(-60.0, -80.0))
        await _frames(8)
    for trap in get_tree().get_nodes_in_group("traps"):
        if root.is_ancestor_of(trap) and not trap.is_in_group("enemies"):
            trap.trigger()
    await _frames(90)
    player.invulnerable = false
    player.hurt("smoke_test")
    await _frames(45)
    player.play_victory()
    await _frames(30)


func _frames(count: int) -> void:
    for i in count:
        await get_tree().physics_frame
    await get_tree().process_frame
