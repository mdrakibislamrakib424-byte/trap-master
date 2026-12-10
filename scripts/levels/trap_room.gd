extends "res://scripts/levels/level_base.gd"
## Trap gallery (Phase 4): one section per trap, in the order of data/traps.json.
## Every section starts with a checkpoint, so dying never costs much. Real levels come in Phase 5/6.

const SECTION := 760.0
const FLOOR_Y := 600.0
const WORLD := Rect2(-448.0, -896.0, 27008.0, 2048.0)
const END_X := 26200.0

# Section index of each demo
const S_HIDDEN := 1
const S_FAKE_GROUND := 2
const S_SAW := 3
const S_CEILING := 4
const S_DOOR := 5
const S_INVISIBLE := 6
const S_TELEPORT := 7
const S_GRAVITY := 8
const S_LASER := 9
const S_BOMB := 10
const S_WALL := 11
const S_FAKE_CP := 12
const S_PLATFORM := 13
const S_ROCK := 14
const S_MONSTER := 15
const S_EXIT := 16
const S_WIND := 17
const S_ICE := 18
const S_ELECTRIC := 19
const S_CRUSH := 20
const S_ROTATE := 21
const S_SPIKES := 22
const S_SAFE := 23
const S_WATER := 24
const S_CLONE := 25
const S_SUDDEN_SPIKE := 26
const S_SURPRISE_MONSTER := 27
const S_SUDDEN_WALL := 28
const S_FALLING_TRAP := 29
const S_SURPRISE_SAW := 30
const S_VISIT := 31
const S_JUMP_TRIGGER := 32
const S_END := 33


var _section_traps := {}   # section index -> trap id (used for the hints)


func _uses_save() -> bool:
    return true   # the gallery is long, so it remembers the last checkpoint


func _counts_stats() -> bool:
    return false  # test deaths must not change the player's statistics


func _show_debug() -> bool:
    return true


func _hint_for_checkpoint(index: int) -> String:
    var id := str(_section_traps.get(index - 1, ""))
    if id == "":
        return "Walk to the right. Every section teaches one trap."
    var def := TrapFactory.definition(id)
    return "%s. %s  Hint: %s" % [def.get("name", id), def.get("description", ""), def.get("tell", "")]


func _x(section: int, offset: float = 0.0) -> float:
    return section * SECTION + offset


func _world_rect() -> Rect2:
    return WORLD


func _spawn_point() -> Vector2:
    return Vector2(60.0, FLOOR_Y)


func _kill_y() -> float:
    return 1000.0


# Floor gaps (pits) as Vector2(from_x, to_x)
func _gaps() -> Array:
    return [
        Vector2(_x(S_FAKE_GROUND, 260.0), _x(S_FAKE_GROUND, 660.0)),
        Vector2(_x(S_PLATFORM, 200.0), _x(S_PLATFORM, 740.0)),
        Vector2(_x(S_WIND, 260.0), _x(S_WIND, 560.0)),
        Vector2(_x(S_ROTATE, 200.0), _x(S_ROTATE, 760.0)),
        Vector2(_x(S_WATER, 240.0), _x(S_WATER, 620.0)),
        Vector2(_x(S_CLONE, 420.0), _x(S_CLONE, 520.0)),
        Vector2(_x(S_JUMP_TRIGGER, 260.0), _x(S_JUMP_TRIGGER, 380.0)),
    ]


func _blocks() -> Array:
    var out: Array = []
    var x := -400.0
    for gap in _gaps():
        out.append(Rect2(x, FLOOR_Y, gap.x - x, 500.0))
        x = gap.y
    out.append(Rect2(x, FLOOR_Y, END_X - x, 500.0))
    # real tiles around the fake ground tile
    out.append(Rect2(_x(S_FAKE_GROUND, 260.0), FLOOR_Y, 120.0, 40.0))
    out.append(Rect2(_x(S_FAKE_GROUND, 500.0), FLOOR_Y, 160.0, 40.0))
    # ceiling above the reverse gravity tunnel
    out.append(Rect2(_x(S_GRAVITY, 160.0), 300.0, 520.0, 60.0))
    # ceiling the falling rock hangs from
    out.append(Rect2(_x(S_ROCK, 320.0), 40.0, 200.0, 80.0))
    # bottom of the swimming pool
    out.append(Rect2(_x(S_WATER, 240.0), 800.0, 380.0, 300.0))
    return out


func _populate(parent: Node2D) -> void:
    for i in range(0, S_END + 1):
        add_checkpoint(parent, Vector2(_x(i, 80.0), FLOOR_Y))

    add_sign(parent, Vector2(_x(0, 40.0), 380.0), "TRAP GALLERY", 40)
    add_sign(parent, Vector2(_x(0, 40.0), 440.0), "One trap per section. Every trap has a fair solution.", 22)
    add_sign(parent, Vector2(_x(0, 40.0), 475.0), "Dying is part of learning. Retry is instant.", 22)

    _label(parent, S_HIDDEN, "hidden_spike")
    place_trap("hidden_spike", Vector2(_x(S_HIDDEN, 380.0), FLOOR_Y))

    _label(parent, S_FAKE_GROUND, "fake_ground")
    place_trap("fake_ground", Vector2(_x(S_FAKE_GROUND, 380.0), FLOOR_Y), {"w": 120.0, "h": 40.0})

    _label(parent, S_SAW, "moving_saw")
    place_trap("moving_saw", Vector2(_x(S_SAW, 300.0), FLOOR_Y - 26.0), {"to": Vector2(300.0, 0.0)})

    _label(parent, S_CEILING, "falling_ceiling")
    place_trap("falling_ceiling", Vector2(_x(S_CEILING, 360.0), 280.0))

    _label(parent, S_DOOR, "fake_door")
    place_trap("fake_door", Vector2(_x(S_DOOR, 420.0), FLOOR_Y))

    _label(parent, S_INVISIBLE, "invisible_trap")
    place_trap("invisible_trap", Vector2(_x(S_INVISIBLE, 380.0), FLOOR_Y))

    _label(parent, S_TELEPORT, "teleport_trap")
    place_trap("teleport_trap", Vector2(_x(S_TELEPORT, 420.0), FLOOR_Y), {"target": Vector2(-320.0, 0.0)})

    _label(parent, S_GRAVITY, "reverse_gravity")
    place_trap("reverse_gravity", Vector2(_x(S_GRAVITY, 200.0), 360.0), {"zone": Rect2(0.0, 0.0, 440.0, 240.0)})
    add_spikes(parent, Vector2(_x(S_GRAVITY, 260.0), FLOOR_Y), 10)

    _label(parent, S_LASER, "laser_trap")
    place_trap("laser_trap", Vector2(_x(S_LASER, 400.0), 350.0), {"dir": "down", "length": 250.0})

    _label(parent, S_BOMB, "time_bomb")
    place_trap("time_bomb", Vector2(_x(S_BOMB, 420.0), FLOOR_Y))

    _label(parent, S_WALL, "moving_wall")
    place_trap("moving_wall", Vector2(_x(S_WALL, 300.0), FLOOR_Y - 96.0), {"to": Vector2(320.0, 0.0)})

    _label(parent, S_FAKE_CP, "fake_checkpoint")
    place_trap("fake_checkpoint", Vector2(_x(S_FAKE_CP, 340.0), FLOOR_Y))

    _label(parent, S_PLATFORM, "disappearing_platform")
    place_trap("disappearing_platform", Vector2(_x(S_PLATFORM, 240.0), FLOOR_Y), {"phase": 0.0})
    place_trap("disappearing_platform", Vector2(_x(S_PLATFORM, 420.0), FLOOR_Y), {"phase": 1.0})
    place_trap("disappearing_platform", Vector2(_x(S_PLATFORM, 600.0), FLOOR_Y), {"phase": 2.0})

    _label(parent, S_ROCK, "falling_rock")
    place_trap("falling_rock", Vector2(_x(S_ROCK, 420.0), 150.0))

    _label(parent, S_MONSTER, "monster_trap")
    place_trap("monster_trap", Vector2(_x(S_MONSTER, 420.0), FLOOR_Y))

    _label(parent, S_EXIT, "fake_exit")
    place_trap("fake_exit", Vector2(_x(S_EXIT, 420.0), FLOOR_Y))

    _label(parent, S_WIND, "wind_trap")
    place_trap("wind_trap", Vector2(_x(S_WIND, 200.0), 320.0), {"zone": Rect2(0.0, 0.0, 420.0, 280.0)})

    _label(parent, S_ICE, "ice_trap")
    place_trap("ice_trap", Vector2(_x(S_ICE, 200.0), FLOOR_Y), {"zone": Rect2(0.0, -30.0, 420.0, 30.0)})
    add_spikes(parent, Vector2(_x(S_ICE, 640.0), FLOOR_Y), 3)

    _label(parent, S_ELECTRIC, "electric_trap")
    place_trap("electric_trap", Vector2(_x(S_ELECTRIC, 300.0), FLOOR_Y - 22.0))

    _label(parent, S_CRUSH, "crushing_trap")
    place_trap("crushing_trap", Vector2(_x(S_CRUSH, 360.0), 220.0))

    _label(parent, S_ROTATE, "rotating_platform")
    place_trap("rotating_platform", Vector2(_x(S_ROTATE, 480.0), 560.0))

    _label(parent, S_SPIKES, "moving_spikes")
    place_trap("moving_spikes", Vector2(_x(S_SPIKES, 260.0), FLOOR_Y))

    _label(parent, S_SAFE, "fake_safe_zone")
    place_trap("fake_safe_zone", Vector2(_x(S_SAFE, 280.0), FLOOR_Y))

    _label(parent, S_WATER, "water_trap")
    place_trap("water_trap", Vector2(_x(S_WATER, 240.0), FLOOR_Y), {"zone": Rect2(0.0, 0.0, 380.0, 200.0), "drown_time": 9.0})

    _label(parent, S_CLONE, "clone_trap")
    place_trap("clone_trap", Vector2(_x(S_CLONE, 220.0), FLOOR_Y))

    _label(parent, S_SUDDEN_SPIKE, "sudden_spike")
    place_trap("sudden_spike", Vector2(_x(S_SUDDEN_SPIKE, 400.0), FLOOR_Y))

    _label(parent, S_SURPRISE_MONSTER, "surprise_monster")
    place_trap("surprise_monster", Vector2(_x(S_SURPRISE_MONSTER, 400.0), FLOOR_Y))

    _label(parent, S_SUDDEN_WALL, "sudden_wall")
    place_trap("sudden_wall", Vector2(_x(S_SUDDEN_WALL, 420.0), FLOOR_Y))

    _label(parent, S_FALLING_TRAP, "falling_trap")
    place_trap("falling_trap", Vector2(_x(S_FALLING_TRAP, 420.0), 150.0))

    _label(parent, S_SURPRISE_SAW, "surprise_saw")
    place_trap("surprise_saw", Vector2(_x(S_SURPRISE_SAW, 660.0), FLOOR_Y - 26.0))

    _label(parent, S_VISIT, "visit_trap")
    place_trap("visit_trap", Vector2(_x(S_VISIT, 360.0), FLOOR_Y))
    add_sign(parent, Vector2(_x(S_VISIT, 20.0), 500.0), "Walk through, die somewhere, come back.", 20)

    add_sign(parent, Vector2(_x(S_JUMP_TRIGGER, 20.0), 395.0), "Jump trigger: fires only while you are in the air", 20)
    add_sign(parent, Vector2(_x(S_JUMP_TRIGGER, 20.0), 440.0), "Hidden Spike with trigger_when = airborne", 20)
    place_trap("hidden_spike", Vector2(_x(S_JUMP_TRIGGER, 380.0), FLOOR_Y), {
        "count": 2,
        "trigger_when": "airborne",
        "trigger_rect": Rect2(-150.0, -300.0, 250.0, 300.0),
        "delay": 0.0,
    })

    add_sign(parent, Vector2(_x(S_END, 40.0), 440.0), "END OF THE TRAP GALLERY", 36)


## Sign with the trap name and its "tell" (the small hint that makes the trap fair).
func _label(parent: Node, section: int, id: String) -> void:
    _section_traps[section] = id
    var def := TrapFactory.definition(id)
    add_sign(parent, Vector2(_x(section, 20.0), 395.0), str(def.get("name", id)).to_upper(), 24)
    add_sign(parent, Vector2(_x(section, 20.0), 430.0), "Hint: " + str(def.get("tell", "")), 18)


func add_spikes(parent: Node, pos: Vector2, count: int) -> void:
    var area := Area2D.new()
    area.position = pos
    var cs := CollisionShape2D.new()
    var shape := RectangleShape2D.new()
    shape.size = Vector2(count * 32.0 - 10.0, 20.0)
    cs.shape = shape
    cs.position = Vector2(count * 16.0, -12.0)
    area.add_child(cs)
    var vis := Node2D.new()
    area.add_child(vis)
    vis.draw.connect(func() -> void:
        for i in count:
            var x := i * 32.0
            vis.draw_colored_polygon(PackedVector2Array([Vector2(x, 0.0), Vector2(x + 16.0, -34.0), Vector2(x + 32.0, 0.0)]), Color("ff4d5e"))
    )
    area.body_entered.connect(func(body: Node2D) -> void:
        if body == player:
            player.hurt("spikes")
    )
    parent.add_child(area)
