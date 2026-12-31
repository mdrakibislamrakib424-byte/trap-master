extends "res://scripts/levels/level_base.gd"
## Plays a real level described by data/levels/level_NN.json (Phase 6 - 8).
## The JSON holds the geometry, checkpoints, traps, signs, hints, secrets, enemies, boss and the exit.
## Reaching the exit completes the level, unlocks the next one and shows the result screen.
## The world of the level decides the colours, the ambient effect and the music.

const ExitDoorScript = preload("res://scripts/levels/exit_door.gd")
const SecretPickupScript = preload("res://scripts/levels/secret_pickup.gd")
const RoomArt = preload("res://scripts/levels/room/room_art.gd")
const MazeTheme = preload("res://scripts/levels/room/maze_theme.gd")
const MazeBackdrop = preload("res://scripts/levels/room/maze_backdrop.gd")
const ReplayStore = preload("res://scripts/replay/replay_store.gd")
const ReplayPlayer = preload("res://scripts/replay/replay_player.gd")
const SwingBall = preload("res://scripts/levels/room/swing_ball.gd")
const PopSpike = preload("res://scripts/levels/room/pop_spike.gd")
const FakeFloor = preload("res://scripts/levels/room/fake_floor.gd")
const ChasingWall = preload("res://scripts/levels/room/chasing_wall.gd")
const RoomKey = preload("res://scripts/levels/room/room_key.gd")
const DoorLock = preload("res://scripts/levels/room/door_lock.gd")
const CELL := 48.0
const VIEW_COLS := 32           # maze levels: width of one screen
const MAP_HEIGHT_SHARE := 0.86   # the rest of the screen height is rock under the thumbs
const EXIT_DELAY := 1.3           # leaves time for the victory animation
const SPEED_BOOST := 1.15         # moving traps are faster than their data from level 4 on
const BOOSTED := ["moving_saw", "moving_wall", "moving_spikes"]

var _level := 1
var _data: Dictionary = {}
var _complete_layer: CanvasLayer = null
var _secret_label: Label = null
var _secret_total := 0
var _secret_got := 0
var _death_x := 0.0
var _room := false               # maze level, built from a "map"
var _lock: Node2D = null
var _cam_zoom := 1.0
var _door: Area2D = null
var _replay_mode := false          # Phase 15: the level shows a recorded run instead of being played
var _replay_player: Node = null
var _compare: Dictionary = {}      # Phase 15: this run against the best run (result screen)


func _ready() -> void:
    _level = clampi(GameData.selected_level, 1, GameData.TOTAL_LEVELS)
    if GameData.selected_level == GameData.SECRET_LEVEL and GameData.secret_level_open():
        _level = GameData.SECRET_LEVEL
    _data = _load_data(_level)
    var replay_request := ReplayStore.take_request(_level)
    _replay_mode = not replay_request.is_empty()
    if _level <= GameData.TOTAL_LEVELS and not _replay_mode:    # Continue never points at the secret level
        GameData.set_last_level(_level)
    add_to_group("lives_level")
    _prepare_room()
    super._ready()
    if _room:
        _fit_camera()
        get_viewport().size_changed.connect(_fit_camera)
        _compact_hud()
    _build_secret_label()
    if _replay_mode:
        _begin_replay(replay_request)
        return
    if _current_cp == 0:
        var sub := str(_data.get("name", ""))
        var diff := GameData.difficulty_name(_level)
        if diff != "":
            sub += "   -   " + diff
        if bool(_data.get("special", false)):
            sub += "   -   SPECIAL LEVEL"
        _show_banner(Loc.t("SECRET LEVEL") if _level == GameData.SECRET_LEVEL else Loc.t("LEVEL %d") % _level, sub)


## Phase 15.3: opens the level as a replay screen. The player is moved by the recording, the HUD
## and the touch buttons are hidden, nothing is saved (see replay_player.gd).
func _begin_replay(request: Dictionary) -> void:
    var kind := str(request.get("kind", ReplayStore.KIND_BEST))
    var back := str(request.get("back", SceneManager.LEVEL_SELECT))
    var run = ReplayStore.load_run(_level, kind)
    _finished = true              # no timer, no exit, no pause menu
    _touch.release_all()
    _touch.set_process_input(false)
    _hud_layer.visible = false
    if run == null:               # the file was deleted or the level changed: nothing to show
        SceneManager.change_scene.call_deferred(back)
        return
    _replay_player = ReplayPlayer.new()
    _replay_player.configure(self, player, run, kind, back, _level)
    add_child(_replay_player)


func _on_back() -> void:
    if _replay_player != null:
        _replay_player.exit_replay()
        return
    super._on_back()


func _load_data(number: int) -> Dictionary:
    var f := FileAccess.open(SceneManager.level_data_path(number), FileAccess.READ)
    if f == null:
        push_error("Level data not found for level %d" % number)
        return {}
    var parsed: Variant = JSON.parse_string(f.get_as_text())
    f.close()
    if typeof(parsed) == TYPE_DICTIONARY:
        return parsed
    push_error("Level data is invalid for level %d" % number)
    return {}


func _v(value: Variant, fallback: Vector2 = Vector2.ZERO) -> Vector2:
    if value is Vector2:
        return value
    if value is Array and (value as Array).size() >= 2:
        return Vector2(float((value as Array)[0]), float((value as Array)[1]))
    return fallback


func _list(key: String) -> Array:
    var v: Variant = _data.get(key, [])
    if v is Array:
        return v
    return []


# ------------------------------------------------------------------ level description
func _world_id() -> int:
    return int(_data.get("world", 1))


func _world_rect() -> Rect2:
    var b := _list("bounds")
    if b.size() >= 4:
        return Rect2(float(b[0]), float(b[1]), float(b[2]), float(b[3]))
    return super._world_rect()


func _spawn_point() -> Vector2:
    return _v(_data.get("spawn"), Vector2(60.0, 600.0))


func _kill_y() -> float:
    return float(_data.get("kill_y", 1000.0))


func _blocks() -> Array:
    var out: Array = []
    for b in _list("blocks"):
        if b is Array and (b as Array).size() >= 4:
            out.append(Rect2(float(b[0]), float(b[1]), float(b[2]), float(b[3])))
    return out


func _populate(parent: Node2D) -> void:
    if _room:
        _build_room(parent)
    for s in _list("signs"):
        if s is Dictionary:
            add_sign(parent, _v(s.get("pos")), str(s.get("text", "")), int(s.get("size", 22)))
    for sp in _list("spikes"):
        if sp is Array and (sp as Array).size() >= 3:
            var down := (sp as Array).size() > 3 and str(sp[3]) == "down"
            add_spikes(parent, Vector2(float(sp[0]), float(sp[1])), int(sp[2]), down)
    for t in _list("traps"):
        if t is Dictionary:
            var params: Dictionary = {}
            var pp: Variant = t.get("params", {})
            if pp is Dictionary:
                params = (pp as Dictionary).duplicate()
            if _room:     # maze levels: traps are drawn with the art of the level's own world
                var colors: Dictionary = _data.get("palette", {})
                params["theme"] = int(_data.get("theme", _level))
                if not params.has("fill"):
                    params["fill"] = str(colors.get("wall", "#1b1d3a"))
                if not params.has("top"):
                    params["top"] = str(colors.get("edge", "#4a4f9c"))
            # traps that draw blocks use the colours of the world
            if not params.has("fill"):
                params["fill"] = str(_theme.get("block_fill", "#1b1d3a"))
            if not params.has("top"):
                params["top"] = str(_theme.get("block_top", "#4a4f9c"))
            params["world"] = _world_id()
            var type := str(t.get("type", ""))
            var trap := TrapFactory.definition(type)
            if _level >= 4 and BOOSTED.has(type) and str(params.get("mode", "patrol")) == "patrol":
                var base_speed: Variant = params.get("speed", (trap.get("defaults", {}) as Dictionary).get("speed", null))
                if base_speed != null:
                    params["speed"] = float(base_speed) * SPEED_BOOST
            place_trap(type, _v(t.get("pos")), params)
    _secret_total = _list("secrets").size()
    for sc in _list("secrets"):
        var star := SecretPickupScript.new()
        star.position = _v(sc)
        star.set_dim(GameData.has_secret(_level))
        star.collected.connect(_on_secret_collected)
        parent.add_child(star)
    for e in _list("enemies"):
        if e is Dictionary:
            var eparams: Dictionary = {}
            var ep: Variant = e.get("params", {})
            if ep is Dictionary:
                eparams = ep
            var enemy: Node2D = EnemyFactory.create(str(e.get("type", "")), _v(e.get("pos")), eparams)
            if enemy != null:
                parent.add_child(enemy)
    var boss: Node2D = null
    var bd: Variant = _data.get("boss", null)
    if bd is Dictionary:
        var bparams: Dictionary = {}
        var bp: Variant = bd.get("params", {})
        if bp is Dictionary:
            bparams = bp
        boss = BossFactory.create(str(bd.get("type", "")), _v(bd.get("pos")), bparams)
        if boss != null:
            parent.add_child(boss)
    var door := ExitDoorScript.new()
    door.position = _v(_data.get("exit"), Vector2(1000.0, 600.0))
    door.reached.connect(_on_exit_reached)
    parent.add_child(door)
    _door = door
    if _room:
        _add_key(parent)
    if boss != null and bool(_data.get("exit_locked_until_boss", false)):
        door.visible = false
        door.monitoring = false
        boss.connect("defeated", _unlock_exit.bind(door))


# ------------------------------------------------------------------ maze levels
## Turns the letters of the map into spawn, exit, bounds and solid rectangles.
func _prepare_room() -> void:
    var map := _list("map")
    _room = not map.is_empty()
    if not _room:
        return
    var cols := str(map[0]).length()
    var used := {}
    var blocks: Array = []
    for r in map.size():
        for c in cols:
            var ch := str(map[r])[c]
            if ch == "P":
                _data["spawn"] = [c * CELL + 24.0, r * CELL + CELL]
            elif ch == "D":
                _data["exit"] = [c * CELL + 24.0, r * CELL + CELL]
            if ch != "#" or used.has(Vector2i(c, r)):
                continue
            # grow one rectangle to the right, then downwards
            var w := 1
            while c + w < cols and str(map[r])[c + w] == "#" and not used.has(Vector2i(c + w, r)):
                w += 1
            var h := 1
            while r + h < map.size() and _row_free(map, used, c, r + h, w):
                h += 1
            for y in h:
                for x in w:
                    used[Vector2i(c + x, r + y)] = true
            blocks.append([c * CELL, r * CELL, w * CELL, h * CELL])
    _data["blocks"] = blocks
    _data["bounds"] = [0.0, 0.0, cols * CELL, map.size() * CELL]
    _data["kill_y"] = map.size() * CELL + 100.0


func _row_free(map: Array, used: Dictionary, c: int, r: int, w: int) -> bool:
    for x in w:
        if str(map[r])[c + x] != "#" or used.has(Vector2i(c + x, r)):
            return false
    return true


func _plain_look() -> bool:
    return _room


## In a maze level the blocks only collide; RoomArt draws them.
func add_block(parent: Node, rect: Rect2) -> void:
    if not _room:
        super.add_block(parent, rect)
        return
    var body := StaticBody2D.new()
    body.position = rect.position + rect.size / 2.0
    var cs := CollisionShape2D.new()
    var shape := RectangleShape2D.new()
    shape.size = rect.size
    cs.shape = shape
    body.add_child(cs)
    parent.add_child(body)


func _room_object(parent: Node, script: GDScript, at: Vector2, params: Dictionary, id: String) -> Node2D:
    var node: Node2D = script.new()
    node.position = at
    node.call("configure", id, params)
    parent.add_child(node)
    return node


func _build_room(parent: Node2D) -> void:
    var map := _list("map")
    var palette: Dictionary = _data.get("palette", {})
    var art := RoomArt.new()
    art.map = map
    art.palette = palette
    var world_look := int(_data.get("theme", _level))
    art.theme = world_look
    art.ornaments = GameData.fx_scenery()
    for b in _list("balls"):
        if b is Dictionary:
            art.balls.append(_v(b.get("cell")).x)
    parent.add_child(art)
    _build_maze_sky(world_look)

    var spikes := Area2D.new()
    spikes.monitorable = false
    var look := {"spike": str(palette.get("spike", "#5c160e")), "fill": str(palette.get("wall", "#8f2a1c")),
            "top": str(palette.get("edge", "#c4512f")), "theme": str(world_look)}
    for r in map.size():
        for c in str(map[r]).length():
            var ch := str(map[r])[c]
            var at := Vector2(c * CELL, r * CELL)
            var rect := Rect2()
            match ch:
                "^":
                    rect = Rect2(8.0, 26.0, 32.0, 22.0)
                "v":
                    rect = Rect2(8.0, 0.0, 32.0, 22.0)
                "<":
                    rect = Rect2(26.0, 8.0, 22.0, 32.0)
                ">":
                    rect = Rect2(0.0, 8.0, 22.0, 32.0)
                "h":
                    _room_object(parent, PopSpike, at, look.duplicate(), "hidden_spike")
                "f":
                    var fake := look.duplicate()
                    fake["open_above"] = "1" if r > 0 and str(map[r - 1])[c] != "#" else "0"
                    fake["open_below"] = "1" if r + 1 < map.size() and str(map[r + 1])[c] != "#" else "0"
                    _room_object(parent, FakeFloor, at, fake, "fake_ground")
            if rect.size.x > 0.0:
                var cs := CollisionShape2D.new()
                var shape := RectangleShape2D.new()
                shape.size = rect.size
                cs.shape = shape
                cs.position = at + rect.position + rect.size / 2.0
                spikes.add_child(cs)
    spikes.body_entered.connect(func(body: Node2D) -> void:
        if body == player:
            player.hurt("spikes")
    )
    parent.add_child(spikes)

    for b in _list("balls"):
        if b is Dictionary:
            var params: Dictionary = (b as Dictionary).duplicate()
            params["spike"] = look["spike"]
            var cell := _v(b.get("cell"))
            _room_object(parent, SwingBall, Vector2(cell.x * CELL + 24.0, cell.y * CELL), params, "swing_ball")
    var wall: Variant = _data.get("wall", null)
    if wall is Dictionary:
        # "delay" is used by the trap base, so the wall gets its own name for it
        _room_object(parent, ChasingWall, Vector2.ZERO, {"speed": wall.get("speed", 80.0), "start": wall.get("delay", 3.0)}, "chasing_wall")


## Sky, scenery, particles and soft dark corners of the level's own world.
func _build_maze_sky(world_look: int) -> void:
    if MazeTheme.tex(world_look, "sky") == null:
        return
    var back := CanvasLayer.new()
    back.layer = -9
    var scenery := MazeBackdrop.new()
    scenery.theme = world_look
    back.add_child(scenery)
    add_child(back)
    if GameData.fx_scenery():
        var front := CanvasLayer.new()
        front.layer = -5
        front.add_child(MazeTheme.air(world_look, get_viewport().get_visible_rect().size))
        add_child(front)
        if GameData.fx_lights():
            _build_vignette()


## Signs need a dark outline to stay readable on the bright skies.
func add_sign(parent: Node, pos: Vector2, text: String, size: int = 22) -> void:
    if not _room:
        super.add_sign(parent, pos, text, size)
        return
    var l := UIKit.outlined(UIKit.label(text, size, Color(1, 1, 1, 0.9)), 6)
    l.position = pos
    parent.add_child(l)


func _add_key(parent: Node2D) -> void:
    var map := _list("map")
    for r in map.size():
        var c := str(map[r]).find("K")
        if c < 0:
            continue
        var key := _room_object(parent, RoomKey, Vector2(c * CELL + 24.0, r * CELL + 24.0), {}, "room_key")
        _lock = DoorLock.new()
        _lock.position = _door.position
        parent.add_child(_lock)
        _door.set_deferred("monitoring", false)
        key.connect("taken_changed", _on_key)


func _on_key(taken: bool) -> void:
    _lock.visible = not taken
    _door.set_deferred("monitoring", taken)
    if taken:
        _show_banner("GOT THE KEY!", "The door is open.")


## A maze level shows at least 32 columns at a time, with free rock below for the touch buttons.
## Levels wider than that scroll sideways with the player.
func _fit_camera() -> void:
    var view := get_viewport().get_visible_rect().size
    var size := _world_rect().size
    var zoom := minf(view.x / minf(size.x, VIEW_COLS * CELL), view.y / size.y * MAP_HEIGHT_SHARE)
    player.lock_camera(Vector2(_camera_x(view.x / zoom), view.y / zoom / 2.0), zoom)
    _cam_zoom = zoom


func _camera_x(visible_width: float) -> float:
    var width := _world_rect().size.x
    if visible_width >= width:
        return width / 2.0
    var facing := float(player.get("_facing"))
    return clampf(player.global_position.x + facing * 160.0, visible_width / 2.0, width - visible_width / 2.0)


func _follow_camera(delta: float) -> void:
    var view := get_viewport().get_visible_rect().size
    var seen := view.x / _cam_zoom
    var target := _camera_x(seen)
    var cam := get_viewport().get_camera_2d()
    if cam == null:
        return
    var x := cam.global_position.x
    # after a respawn or a jump in a replay, go there at once
    x = target if absf(target - x) > seen * 0.6 else lerpf(x, target, 1.0 - exp(-8.0 * delta))
    cam.global_position = Vector2(x, view.y / _cam_zoom / 2.0)


func _process(delta: float) -> void:
    super._process(delta)
    if _room and player != null:
        _follow_camera(delta)


## Lives and deaths side by side, so the HUD stays on the top wall.
func _compact_hud() -> void:
    if _rage != null:
        _rage.visible = false
    if _time_label != null:
        _time_label.visible = false
    if _life_meter != null and _death_label != null:
        var row := HBoxContainer.new()
        row.mouse_filter = Control.MOUSE_FILTER_IGNORE
        row.add_theme_constant_override("separation", 18)
        _hud_left.add_child(row)
        _hud_left.move_child(row, 0)
        _life_meter.reparent(row)
        _death_label.reparent(row)


## Boss levels keep the exit door locked and hidden until the boss is defeated.
## The reward is paid only the first time.
func _unlock_exit(reward: Dictionary, door: Area2D) -> void:
    door.visible = true
    door.set_deferred("monitoring", true)
    var sub := "The exit is open."
    if GameData.claim_boss_reward(reward):
        sub = Loc.t("+%d coins   +%d XP   The exit is open.") % [int(reward.get("coins", 0)), int(reward.get("xp", 0))]
    _show_banner("BOSS DEFEATED!", sub)
    celebrate(player.global_position + Vector2(0.0, -80.0))


func level_key() -> String:
    return "level_%02d" % _level


func _uses_save() -> bool:
    return true


func _counts_stats() -> bool:
    return not _replay_mode


## Phase 15: real levels record their runs, show ghosts and death marks (not while a replay is watched).
func _replay_level() -> int:
    return 0 if _replay_mode else _level


func _show_timer() -> bool:
    return true


func _uses_lives() -> bool:
    return not _replay_mode


func _lives_left() -> int:
    return GameData.lives_left(_level)


func _lose_life() -> bool:
    return GameData.lose_life(_level)


## The data still lists the sections of a level ("checkpoints"); they pick the hint
## and nothing else.
func _hint_index() -> int:
    var index := 0
    for c in _list("checkpoints"):
        if _v(c).x <= _death_x:
            index += 1
    return index


func _is_almost() -> bool:
    var dx: float = _v(_data.get("exit")).x - player.global_position.x
    return dx > 0.0 and dx < ALMOST_DISTANCE


func _on_player_died() -> void:
    _death_x = player.global_position.x
    super._on_player_died()


func _on_player_respawned() -> void:
    super._on_player_respawned()
    _elapsed = 0.0       # a best time is one clean run from the start


func _hint_for_checkpoint(index: int) -> String:
    var hints := _list("hints")
    if index >= 0 and index < hints.size():
        return str(hints[index])
    return super._hint_for_checkpoint(index)


func _quit_scene() -> String:
    return SceneManager.LEVEL_SELECT


# ------------------------------------------------------------------ secrets
func _build_secret_label() -> void:
    if _secret_total <= 0 or _hud_left == null:
        return
    _secret_label = UIKit.outlined(UIKit.label("", 20, UIKit.C_GOLD), 5)
    _hud_left.add_child(_secret_label)
    _update_secret_label()


func _update_secret_label() -> void:
    if _secret_label != null:
        _secret_label.text = Loc.t("SECRET") + "  %d / %d" % [_secret_got, _secret_total]


func _on_secret_collected() -> void:
    if _replay_mode:              # watching a replay never changes the save
        AudioManager.play_sfx("secret")
        return
    _secret_got += 1
    _update_secret_label()
    AudioManager.play_sfx("secret")
    var first_time := GameData.mark_secret(_level)
    var message := "Well done!" if first_time else "You already knew this one."
    if first_time and GameData.secret_level_open():
        message = "A secret level opened in Level Select!"
    _show_banner("SECRET FOUND!", message)


# ------------------------------------------------------------------ level complete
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
    GameData.note_level_finished(_deaths, _count_escapes())
    GameData.complete_level(_level)
    if _level == GameData.SECRET_LEVEL:
        GameData.claim_boss_reward({"badge": "hidden_grove", "coins": 150, "xp": 250})
    GameData.set_checkpoint(level_key(), 0)
    var old_best := GameData.get_best_time(_level)
    var stored := GameData.record_time(_level, _elapsed)
    var record := stored and old_best > 0.0
    if _director != null:          # Phase 15: save the run, compare it with the best run
        _compare = _director.finish_level(_elapsed, _deaths)
        _compare["summary"] = _director.death_summary()
    get_tree().create_timer(EXIT_DELAY).timeout.connect(func() -> void:
        AdManager.show_interstitial(_show_complete.bind(old_best, record))    # an ad after every finished level
    )


## Traps that went off during the successful run and did not stop the player (Statistics).
func _count_escapes() -> int:
    var n := 0
    for t in get_tree().get_nodes_in_group("traps"):
        if is_ancestor_of(t) and not t.is_in_group("enemies") and bool(t.get("triggered")):
            n += 1
    return n


func _show_complete(old_best: float, record: bool) -> void:
    _paused = true
    get_tree().paused = true
    _complete_layer = CanvasLayer.new()
    _complete_layer.layer = 60
    _complete_layer.process_mode = Node.PROCESS_MODE_WHEN_PAUSED
    add_child(_complete_layer)
    var host := Control.new()
    host.theme = UIKit.get_theme()
    host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    host.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _complete_layer.add_child(host)

    var world_done := _level <= GameData.TOTAL_LEVELS and _level == int(GameData.get_world(GameData.get_world_of_level(_level)).get("last_level", -1))
    var world_id := GameData.get_world_of_level(_level)
    var title := Loc.t("LEVEL %d COMPLETE!") % _level
    if world_done:
        title = Loc.t("WORLD %d COMPLETE!") % world_id
    if _level == GameData.SECRET_LEVEL:
        title = "SECRET LEVEL COMPLETE!"
    var d: Dictionary = UIKit.make_modal(host, title, 780.0, "LEVEL SELECT", _go_select, 400.0)
    var c: VBoxContainer = d["content"]
    c.add_theme_constant_override("separation", 14)

    var line := "Flawless! You never died."
    if _deaths == 1:
        line = "You died 1 time."
    elif _deaths > 1:
        line = Loc.t("You died %d times.") % _deaths
    c.add_child(UIKit.label(line, 30, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER))

    var row := HBoxContainer.new()
    row.add_theme_constant_override("separation", 12)
    row.add_child(UIKit.stat_tile("Time", _format_time(_elapsed)))
    row.add_child(UIKit.stat_tile("Best Time", _format_time(GameData.get_best_time(_level))))
    row.add_child(UIKit.stat_tile("Deaths", str(_deaths)))
    if _secret_total > 0:
        row.add_child(UIKit.stat_tile("Secret", "Found" if GameData.has_secret(_level) else "Missed"))
    c.add_child(row)

    if record:
        c.add_child(UIKit.label(Loc.t("NEW RECORD!  (before: %s)") % _format_time(old_best), 24, GameData.safe_color(UIKit.C_GREEN), HORIZONTAL_ALIGNMENT_CENTER))
    _add_compare_block(c)
    if world_done:
        var next_world := GameData.get_world(world_id + 1)
        if not next_world.is_empty():
            var msg := Loc.t("World %d (%s) is unlocked!") % [world_id + 1, str(next_world.get("name", ""))]
            c.add_child(UIKit.label(msg, 24, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER))

    var buttons := HBoxContainer.new()
    buttons.add_theme_constant_override("separation", 12)
    c.add_child(buttons)
    var replay := UIKit.button("REPLAY", "", Vector2(0, 64), 22)
    replay.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    replay.pressed.connect(_replay)
    buttons.add_child(replay)
    if _level < GameData.TOTAL_LEVELS and SceneManager.level_exists(_level + 1):
        var next := UIKit.button("NEXT LEVEL", "PrimaryButton", Vector2(0, 64), 22)
        next.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        next.pressed.connect(_next_level)
        buttons.add_child(next)
    elif _level < GameData.TOTAL_LEVELS:
        c.add_child(UIKit.label("More levels are coming soon.", 20, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER))

    if _director != null:           # Phase 15.3: watch the run that was just finished, or the best run
        var watch := HBoxContainer.new()
        watch.add_theme_constant_override("separation", 12)
        c.add_child(watch)
        var this_run := UIKit.button("WATCH THIS RUN", "", Vector2(0, 56), 20)
        this_run.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        this_run.disabled = not ReplayStore.has_run(_level, ReplayStore.KIND_LAST)
        this_run.pressed.connect(_watch.bind(ReplayStore.KIND_LAST))
        watch.add_child(this_run)
        var best_run := UIKit.button("WATCH BEST RUN", "", Vector2(0, 56), 20)
        best_run.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        best_run.disabled = not ReplayStore.has_run(_level, ReplayStore.KIND_BEST)
        best_run.pressed.connect(_watch.bind(ReplayStore.KIND_BEST))
        watch.add_child(best_run)


## Phase 15.5: this run against the best run, and what the level has done to the player so far.
func _add_compare_block(c: VBoxContainer) -> void:
    if _compare.is_empty() or not bool(_compare.get("saved", false)):
        return
    if bool(_compare.get("had_best", false)):
        var best_time := float(_compare.get("best_time", 0.0))
        var delta := _elapsed - best_time
        var sign_text := "+" if delta >= 0.0 else "-"
        var row := HBoxContainer.new()
        row.add_theme_constant_override("separation", 12)
        row.add_child(UIKit.stat_tile("Best Run", _format_time(best_time)))
        row.add_child(UIKit.stat_tile("Difference", "%s%.2fs" % [sign_text, absf(delta)]))
        row.add_child(UIKit.stat_tile("Best Run Deaths", str(int(_compare.get("best_deaths", 0)))))
        c.add_child(row)
        if bool(_compare.get("new_best", false)):
            c.add_child(UIKit.label("NEW BEST RUN! It is saved as your ghost.", 22, GameData.safe_color(UIKit.C_GREEN), HORIZONTAL_ALIGNMENT_CENTER))
    else:
        c.add_child(UIKit.label("First recorded run. It is now your ghost to beat!", 22, GameData.safe_color(UIKit.C_GREEN), HORIZONTAL_ALIGNMENT_CENTER))
    var summary: Variant = _compare.get("summary", {})
    if summary is Dictionary and int((summary as Dictionary).get("total", 0)) > 0:
        var text := Loc.t("All-time deaths in this level: %d") % int(summary["total"])
        if str(summary.get("cause", "")) != "":
            var killer := _cause_text(str(summary["cause"])).trim_prefix("Killed by: ")
            text += "   -   " + Loc.t("Deadliest: %s (%d)") % [killer, int(summary.get("cause_deaths", 0))]
        var line := UIKit.label(text, 20, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER)
        line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
        c.add_child(line)


func _watch(kind: String) -> void:
    get_tree().paused = false
    ReplayStore.request_replay(_level, kind, SceneManager.LEVEL_SELECT)


func _go_select() -> void:
    get_tree().paused = false
    SceneManager.change_scene(SceneManager.LEVEL_SELECT)


func _replay() -> void:
    get_tree().paused = false
    SceneManager.play_level(_level)


func _next_level() -> void:
    get_tree().paused = false
    SceneManager.play_level(_level + 1)
