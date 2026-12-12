extends "res://scripts/levels/level_base.gd"
## Enemy and boss gallery (Phase 8). Not a real level: a test room.
## Part 1: the ten enemies, one 800 px section each (a sign names the enemy and its tell).
## Part 2: five closed boss arenas. Walk through the door at the end of the gallery to
## reach the first arena. After a boss falls, a gold door takes you to the next arena.

const ExitDoorScript = preload("res://scripts/levels/exit_door.gd")

const GALLERY := ["patroller", "hopper", "flyer", "shooter", "chaser", "mimic_stump", "sand_worm", "lava_leaper", "ice_slider", "shadow_echo"]
const BOSSES := ["root_golem", "sand_pharaoh", "magma_titan", "frost_queen", "devil_king"]
const BOSS_HINTS := [
    "Dodge the shockwave, rocks and vine. After a slam: stomp the sunk head.",
    "Survive wind, tail and burrow. When he is stunned: press the switch!",
    "Stand on a platform for the fire. After it: stomp the kneeling head.",
    "Mind the ice floor and the flip. When she is stunned: press the switch!",
    "Stomp the head of the REAL king (faint red glow around the eyes).",
]
const PLACE := {
    "patroller": {"x": 420.0, "params": {"range": 260}},
    "hopper": {"x": 400.0, "params": {"range": 260}},
    "flyer": {"x": 420.0, "params": {}},
    "shooter": {"x": 720.0, "params": {"dir": [-1, 0]}},
    "chaser": {"x": 520.0, "params": {}},
    "mimic_stump": {"x": 400.0, "params": {}},
    "sand_worm": {"x": 400.0, "params": {}},
    "lava_leaper": {"x": 380.0, "params": {"span": 160}},
    "ice_slider": {"x": 400.0, "params": {}},
    "shadow_echo": {"x": 400.0, "params": {}},
}
const SECTION := 800.0
const FLOOR_Y := 600.0
const ARENA_X0 := 9400.0
const ARENA_STEP := 1800.0
const PIT_SECTION := 7

var _bosses: Array = []
var _door_made: Array = [false, false, false, false, false]
var _info: Label = null


func _world_rect() -> Rect2:
    return Rect2(-448.0, -896.0, 17984.0, 2048.0)


func _spawn_point() -> Vector2:
    return Vector2(60.0, FLOOR_Y)


func _kill_y() -> float:
    return 1400.0


func level_key() -> String:
    return "boss_room"


func _uses_save() -> bool:
    return false


func _counts_stats() -> bool:
    return false


func _show_debug() -> bool:
    return true


func _quit_scene() -> String:
    return SceneManager.GAME


func _hint_for_checkpoint(_index: int) -> String:
    return "Read the sign, wait for the tell, then move."


func _arena_cx(i: int) -> float:
    return ARENA_X0 + float(i) * ARENA_STEP


func _blocks() -> Array:
    var b: Array = []
    var pit_x: float = float(PIT_SECTION) * SECTION + 300.0
    b.append(Rect2(-464.0, -200.0, 64.0, 800.0))
    b.append(Rect2(-400.0, FLOOR_Y, pit_x + 400.0, 500.0))
    b.append(Rect2(pit_x + 160.0, FLOOR_Y, 8300.0 - pit_x - 160.0, 500.0))
    for i in BOSSES.size():
        var cx: float = _arena_cx(i)
        b.append(Rect2(cx - 784.0, FLOOR_Y, 1568.0, 500.0))
        b.append(Rect2(cx - 784.0, -200.0, 64.0, 800.0))
        b.append(Rect2(cx + 720.0, -200.0, 64.0, 800.0))
        b.append(Rect2(cx - 720.0, 20.0, 1440.0, 60.0))
        b.append(Rect2(cx - 420.0, 504.0, 250.0, 24.0))
        b.append(Rect2(cx + 170.0, 504.0, 250.0, 24.0))
    return b


func _populate(parent: Node2D) -> void:
    for i in GALLERY.size():
        _build_section(parent, i)
    _add_door(parent, Vector2(8100.0, FLOOR_Y), Vector2(_arena_cx(0) - 650.0, FLOOR_Y))
    add_sign(parent, Vector2(7960.0, 400.0), "NEXT: BOSS ARENAS", 24)
    for i in BOSSES.size():
        _build_arena(parent, i)
    var layer := CanvasLayer.new()
    layer.layer = 7
    add_child(layer)
    _info = UIKit.outlined(UIKit.label("", 20, Color(1.0, 0.9, 0.55)), 5)
    _info.position = Vector2(0.0, 96.0)
    _info.size = Vector2(1280.0, 28.0)
    _info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    layer.add_child(_info)


func _build_section(parent: Node2D, i: int) -> void:
    var id: String = GALLERY[i]
    var x0: float = float(i) * SECTION
    add_checkpoint(parent, Vector2(x0 + 80.0, FLOOR_Y))
    var def: Dictionary = EnemyFactory.definition(id)
    add_sign(parent, Vector2(x0 + 110.0, 410.0), str(def.get("name", id)).to_upper(), 26)
    add_sign(parent, Vector2(x0 + 110.0, 448.0), str(def.get("tell", "")), 18)
    var cfg: Dictionary = PLACE[id]
    var params: Dictionary = cfg["params"]
    var e: Node2D = EnemyFactory.create(id, Vector2(x0 + float(cfg["x"]), FLOOR_Y), params)
    if e != null:
        parent.add_child(e)


func _build_arena(parent: Node2D, i: int) -> void:
    var id: String = BOSSES[i]
    var cx: float = _arena_cx(i)
    add_checkpoint(parent, Vector2(cx - 660.0, FLOOR_Y))
    add_sign(parent, Vector2(cx - 700.0, 330.0), BossFactory.display_name(id).to_upper(), 30)
    add_sign(parent, Vector2(cx - 700.0, 372.0), BOSS_HINTS[i], 18)
    var b: Node2D = BossFactory.create(id, Vector2(cx, FLOOR_Y))
    if b == null:
        return
    parent.add_child(b)
    b.connect("defeated", _on_boss_defeated.bind(i))
    _bosses.append(b)


func _add_door(parent: Node2D, pos: Vector2, target: Vector2) -> void:
    var door := ExitDoorScript.new()
    door.position = pos
    door.reached.connect(_on_door.bind(door, parent, pos, target))
    parent.add_child(door)


func _on_door(door: Node, parent: Node2D, pos: Vector2, target: Vector2) -> void:
    player.teleport(target)
    door.queue_free()
    _add_door.call_deferred(parent, pos, target)


func _on_boss_defeated(_reward: Dictionary, i: int) -> void:
    if _door_made[i]:
        return
    _door_made[i] = true
    var cx: float = _arena_cx(i)
    if i + 1 < BOSSES.size():
        _add_door(world, Vector2(cx + 620.0, FLOOR_Y), Vector2(_arena_cx(i + 1) - 650.0, FLOOR_Y))
        _show_banner("BOSS DEFEATED!", "Take the golden door to the next arena.")
    else:
        _show_banner("ALL BOSSES DEFEATED!", "You are the Trap Master!")


func _process(delta: float) -> void:
    super._process(delta)
    if _info == null or player == null:
        return
    var best: Node = null
    var best_d: float = 1100.0
    for b in _bosses:
        var d: float = absf((b as Node2D).global_position.x - player.global_position.x)
        if d < best_d:
            best_d = d
            best = b
    if best != null:
        _info.text = str(best.call("debug_text"))
    elif player.global_position.x < ARENA_X0 - 1000.0:
        _info.text = "ENEMY GALLERY: walk right, one enemy per section"
    else:
        _info.text = ""
