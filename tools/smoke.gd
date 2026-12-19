extends Node
## Automatic check run by the GitHub build (not part of the APK):
##   godot --headless --fixed-fps 60 res://tools/smoke.tscn
## Loads every script, opens every screen and level, walks the player through it, fires the
## traps and plays the death and victory animations. Script errors show up in the log.

const SCREENS := ["main_menu", "level_select", "characters", "controls_editor", "game_placeholder", "test_room", "trap_room", "boss_room", "tutorial"]

var _failed := 0


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    _run.call_deferred()


func _run() -> void:
    _check_scripts("res://scripts")
    _check_audio()
    await _check_phase12()
    await _check_phase15()
    await _check_touch_scroll()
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

    GameData.secrets_found = {"33": true, "39": true}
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
        GameData.quality = turn % 3                # levels run on low, medium and high graphics
        GameData.reduce_shake = turn % 4 == 1
        GameData.color_friendly = turn % 5 == 2
        turn += 1
        GameData.selected_level = number
        var level = await _open("res://scenes/level.tscn")
        if level == null:
            continue
        await _exercise(level)
        await _close(level)

    GameData.quality = GameData.QUALITY_HIGH
    GameData.reduce_shake = false
    GameData.color_friendly = false
    print("SMOKE DONE, problems: ", _failed)
    get_tree().quit(1 if _failed > 0 else 0)


## v0.17.1: a finger that drags inside a scroll box scrolls it (also over buttons); a tap does not.
func _check_touch_scroll() -> void:
    print("SMOKE touch scroll")
    var host := Control.new()
    host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(host)
    var box := ScrollContainer.new()
    box.position = Vector2(100.0, 100.0)
    box.size = Vector2(300.0, 200.0)
    box.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    host.add_child(box)
    var list := VBoxContainer.new()
    list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    box.add_child(list)
    for i in 20:
        var b := Button.new()
        b.text = "row %d" % i
        b.custom_minimum_size = Vector2(0.0, 50.0)
        list.add_child(b)
    await _frames(4)
    _expect(TouchScroll.can_scroll(box, TouchScroll.AXIS_VERTICAL), "the test box can scroll up and down")
    _expect(not TouchScroll.can_scroll(box, TouchScroll.AXIS_HORIZONTAL), "the test box does not scroll sideways")

    # a tap does not scroll
    var down := InputEventScreenTouch.new()
    down.index = 0
    down.pressed = true
    down.position = Vector2(200.0, 250.0)
    TouchScroll._input(down)
    var up := InputEventScreenTouch.new()
    up.index = 0
    up.pressed = false
    up.position = Vector2(200.0, 250.0)
    TouchScroll._input(up)
    _expect(box.scroll_vertical == 0, "a tap does not scroll")

    # a drag upwards by 120 pixels scrolls by about 120
    TouchScroll._input(down)
    for step in range(1, 7):
        var drag := InputEventScreenDrag.new()
        drag.index = 0
        drag.position = Vector2(200.0, 250.0 - 20.0 * step)
        drag.relative = Vector2(0.0, -20.0)
        drag.velocity = Vector2(0.0, -80.0)
        TouchScroll._input(drag)
    up.position = Vector2(200.0, 130.0)
    TouchScroll._input(up)
    _expect(absi(box.scroll_vertical - 120) <= 3, "a drag scrolls the box (scrolled %d of 120)" % box.scroll_vertical)

    # a drag outside of the box does nothing
    var before := box.scroll_vertical
    down.position = Vector2(800.0, 250.0)
    TouchScroll._input(down)
    var far := InputEventScreenDrag.new()
    far.index = 0
    far.position = Vector2(800.0, 100.0)
    far.velocity = Vector2(0.0, -80.0)
    TouchScroll._input(far)
    up.position = Vector2(800.0, 100.0)
    TouchScroll._input(up)
    _expect(box.scroll_vertical == before, "a drag outside of the box does not scroll it")
    await _frames(2)
    host.queue_free()


func _expect(ok: bool, what: String) -> void:
    if not ok:
        _failed += 1
        printerr("SCRIPT ERROR: phase 12 check failed: ", what)


## Phase 12: safe saving, recovery from a damaged save, backup code, language and the new screens.
func _check_phase12() -> void:
    print("SMOKE phase 12")
    GameData.completed_levels = [1, 2, 3]
    GameData.coins = 77
    GameData.jump_count = 5
    GameData.best_streak = 4
    GameData.save_data()
    GameData.save_data()                                   # the second save creates the .bak copy
    _expect(FileAccess.file_exists(GameData.SAVE_BACKUP_PATH), "backup copy (.bak) is written")

    var code := GameData.make_backup_code()
    GameData.completed_levels = []
    GameData.coins = 0
    var restored := GameData.restore_from_code(code)
    _expect(bool(restored["ok"]) and GameData.completed_levels.size() == 3 and GameData.coins == 77, "backup code round trip")
    _expect(not bool(GameData.restore_from_code("not a code")["ok"]), "garbage code is refused")
    _expect(not bool(GameData.restore_from_code("TM2.10.AAAA")["ok"]), "damaged code is refused")

    GameData.create_local_backup()
    _expect(not GameData.local_backup_info().is_empty(), "local backup can be read")

    # Phase 14 mode records are part of every backup and are cleared by a reset
    var records = load("res://scripts/modes/mode_records.gd")
    records.reset_all()
    records.submit_endless(1234, 6, 99)
    var code14 := GameData.make_backup_code()
    records.reset_all()
    _expect(int(records.endless_stats().get("best_distance", 0)) == 0, "mode records reset")
    var back14 := GameData.restore_from_code(code14)
    _expect(bool(back14["ok"]) and int(records.endless_stats().get("best_distance", 0)) == 1234, "mode records are restored from a backup code")
    records.reset_all()

    # Phase 13 rewards state is part of every backup
    var p13_state: Dictionary = Phase13.export_state()
    (p13_state["stats"] as Dictionary)["daily_done"] = 7
    Phase13.import_state(p13_state)
    var code13 := GameData.make_backup_code()
    (Phase13.state["stats"] as Dictionary)["daily_done"] = 0
    var back13 := GameData.restore_from_code(code13)
    _expect(bool(back13["ok"]) and int((Phase13.state["stats"] as Dictionary)["daily_done"]) == 7, "Phase 13 state is restored from a backup code")
    GameData.completed_levels = [1, 2, 3]
    GameData.coins = 77

    # damaged main save: the game must come back from the .bak copy
    var f := FileAccess.open(GameData.SAVE_PATH, FileAccess.WRITE)
    f.store_string("TMSAVE2 0000\n{broken")
    f.close()
    GameData.completed_levels = []
    GameData.coins = 0
    GameData.load_data()
    _expect(GameData.load_status == "restored" and GameData.coins == 77, "damaged save is restored from .bak")

    GameData.note_level_finished(0, 3)
    GameData.note_level_finished(0, 0)
    _expect(GameData.current_streak == 2 and GameData.best_streak >= 2 and GameData.trap_escapes >= 3, "streak and trap escapes")
    GameData.add_death()
    _expect(GameData.current_streak == 0, "a death resets the streak")

    GameData.high_quality = false
    _expect(GameData.quality == GameData.QUALITY_LOW and not GameData.fx_scenery(), "low quality switches effects off")
    GameData.quality = GameData.QUALITY_HIGH

    Loc.apply("bn")
    _expect(Loc.t("PLAY GAME") != "PLAY GAME", "Bangla text is loaded")
    _expect(Loc.t("Level %d") % 5 != "Level 5", "Bangla text with a number")
    var menu = await _open("res://scenes/main_menu.tscn")
    if menu != null:
        var panels = load("res://scripts/ui/menu_panels.gd")
        panels.settings(menu)
        await _frames(3)
        panels.statistics(menu)
        await _frames(3)
        panels.backup(menu)
        await _frames(3)
        panels.tutorial_prompt(menu)
        await _frames(3)
        await _close(menu)
    Loc.apply("en")
    GameData.save_data()


## Phase 15: run recording, ghost files, death map, damaged files, the replay screen and the
## result screen with the comparison.
func _check_phase15() -> void:
    print("SMOKE phase 15")
    var RD = load("res://scripts/replay/replay_data.gd")
    var RS = load("res://scripts/replay/replay_store.gd")
    RS.clear_all()

    # a recorded run: 120 samples, running to the right, one teleport in the middle
    var run = RD.new()
    run.level = 1
    run.fingerprint = RS.fingerprint(1)
    run.result = RD.RESULT_FINISHED
    run.time = 4.0
    run.deaths = 2
    run.created = 1700000000
    run.character = "red"
    run.skin = "classic"
    for i in 120:
        var x := float(i) * 10.0 + (900.0 if i >= 60 else 0.0)
        run.add_sample(Vector2(x, 500.0), RD.A_RUN, 1 if i < 100 else -1, i == 7)
    run.duration = run.end_time()
    _expect(run.is_valid() and run.count() == 120, "run holds its samples")
    var mid: Dictionary = run.pose_at(RD.SAMPLE_DT * 0.5)
    _expect(absf((mid["pos"] as Vector2).x - 5.0) < 0.01, "pose between two samples is interpolated")
    var jump: Dictionary = run.pose_at(RD.SAMPLE_DT * 59.5)
    _expect(absf((jump["pos"] as Vector2).x - 590.0) < 0.01, "a teleport is not slid through")
    _expect(int(run.pose_at(RD.SAMPLE_DT * 110.0)["facing"]) == -1 and bool(run.pose_at(RD.SAMPLE_DT * 7.0)["flipped"]), "facing and gravity flags")
    _expect((run.pose_at(-5.0)["pos"] as Vector2).x == 0.0 and (run.pose_at(999.0)["pos"] as Vector2).x == run.end_position().x, "pose before the start and after the end")

    _expect(RS.save_run(run, RS.KIND_BEST), "ghost file is saved")
    var back = RS.load_run(1, RS.KIND_BEST)
    _expect(back != null and back.count() == 120 and back.result == RD.RESULT_FINISHED and absf(back.time - 4.0) < 0.001, "ghost file round trip")
    _expect(back != null and back.deaths == 2 and back.character == "red" and back.checksum() == run.checksum(), "ghost header and check sum")
    _expect(not RS.meta(1, RS.KIND_BEST).is_empty() and RS.levels().has(1) and RS.used_bytes() > 0, "index lists the saved run")

    # damaged file: it must be refused, never crash
    var f := FileAccess.open(RS.ghost_path(1, RS.KIND_BEST), FileAccess.WRITE)
    f.store_string("this is not a ghost")
    f.close()
    _expect(RS.load_run(1, RS.KIND_BEST) == null, "damaged ghost file is refused")
    run.fingerprint += 1                      # a run of an older version of the level
    _expect(RS.save_run(run, RS.KIND_BEST) and RS.load_run(1, RS.KIND_BEST) == null, "ghost of a changed level is ignored")
    run.fingerprint = RS.fingerprint(1)
    _expect(RS.save_run(run, RS.KIND_BEST) and RS.load_run(1, RS.KIND_BEST) != null, "good ghost is accepted again")

    # death map
    var deaths: Dictionary = RS.new_deaths(1)
    RS.record_death(deaths, Vector2(130.0, 210.0), "hidden_spike")
    RS.record_death(deaths, Vector2(150.0, 230.0), "hidden_spike")
    RS.record_death(deaths, Vector2(700.0, 210.0), "fall")
    var spots: Array = RS.hot_spots(deaths)
    _expect(int(deaths["total"]) == 3 and spots.size() == 2 and int(spots[0]["count"]) == 2, "death spots are grouped")
    _expect(absf((spots[0]["pos"] as Vector2).x - 140.0) < 0.01, "a spot is the mean of its deaths")
    _expect(str(RS.top_cause(deaths)[0]) == "hidden_spike", "deadliest trap")
    _expect(RS.save_deaths(1, deaths) and int(RS.load_deaths(1)["total"]) == 3, "death map round trip")
    for i in 400:                             # far more spots than the limit
        RS.record_death(deaths, Vector2(float(i) * 90.0, 100.0), "x")
    _expect((deaths["cells"] as Dictionary).size() <= RS.MAX_DEATH_CELLS, "death map stays small")

    # a real level records the attempt, shows ghosts and skulls, and saves the finished run
    GameData.selected_level = 1
    GameData.ghost_mode = GameData.GHOST_BOTH
    GameData.death_marks = true
    RS.clear_all()
    var level = await _open("res://scenes/level.tscn")
    if level != null:
        await _frames(70)
        var player = get_tree().get_first_node_in_group("player")
        player.teleport(player.global_position + Vector2(40.0, 0.0))
        await _frames(20)
        player.hurt("smoke_test")
        await _frames(40)
        _expect(RS.has_run(1, RS.KIND_LAST), "the last attempt is saved after a death")
        _expect(int(RS.load_deaths(1)["total"]) >= 1, "the death is counted on the death map")
        level._director.cycle_ghost_mode()
        level._director.cycle_ghost_mode()
        level._director.toggle_marks()
        level._director.toggle_marks()
        await _frames(60)
        level._on_exit_reached()
        await _frames(30)
        _expect(RS.has_run(1, RS.KIND_BEST) and RS.has_run(1, RS.KIND_LAST), "the finished run is saved as the best run")
        await _frames(120)                    # the result screen with the comparison and the WATCH buttons
        await _close(level)

    # the second finish is compared with the first
    level = await _open("res://scenes/level.tscn")
    if level != null:
        await _frames(40)
        _expect(level._director.compare_text().begins_with(Loc.t("BEST")), "the live comparison with the best run is shown")
        level._on_exit_reached()
        await _frames(150)
        _expect(not level._compare.is_empty() and bool(level._compare.get("had_best", false)), "the result screen compares with the best run")
        await _close(level)

    # the replay screen: the level opens, the recording plays, the controls work, nothing is saved
    var best = RS.load_run(1, RS.KIND_BEST)
    var end_t: float = best.end_time() if best != null else 3.0
    var coins_before := GameData.coins
    var deaths_before := GameData.total_deaths
    for kind in [RS.KIND_BEST, RS.KIND_LAST]:
        RS.set_request(1, kind, SceneManager.MAIN_MENU)
        level = await _open("res://scenes/level.tscn")
        if level == null:
            continue
        var rp = level._replay_player
        _expect(rp != null, "the level opens in replay mode")
        if rp != null:
            await _frames(40)
            rp._on_speed_pressed()
            rp._on_play_pressed()             # pause
            await _frames(5)
            rp._on_play_pressed()             # play
            rp._restart(0.5 * end_t)
            await _frames(10)
            var wait := int((end_t + 1.5) * 60.0)
            Engine.time_scale = 1.0
            rp._speed_index = 2
            rp._on_speed_pressed()            # back to 0.5x, then 1x below
            rp._on_speed_pressed()
            await _frames(mini(wait, 400))
            Engine.time_scale = 1.0
        await _close(level)
    _expect(Engine.time_scale == 1.0, "replay speed is reset")
    _expect(GameData.coins == coins_before and GameData.total_deaths == deaths_before, "watching a replay changes nothing in the save")
    _expect(RS.take_request(1).is_empty(), "the replay request is used up")

    # the list of saved runs
    var menu = await _open("res://scenes/main_menu.tscn")
    if menu != null:
        load("res://scripts/ui/menu_panels.gd").replays_screen(menu)
        await _frames(3)
        await _close(menu)
    RS.clear_all()
    _expect(RS.levels().is_empty() and RS.used_bytes() == 0, "all replays can be deleted")


## Phase 11: every sound name used by a script or a data file must exist as a .wav, every music
## path must exist, the three buses must be there, and the sound manager must survive a short
## run through all its functions.
func _check_audio() -> void:
    print("SMOKE audio")
    for bus_name in ["Music", "SFX", "MusicFX"]:
        if AudioServer.get_bus_index(bus_name) == -1:
            _failed += 1
            printerr("SCRIPT ERROR: audio bus missing: ", bus_name)

    var sfx_names := {}
    var music_paths := {}
    var play_rx := RegEx.new()
    play_rx.compile("play_(?:sfx|near)\\(\"([a-z_0-9]+)\"")
    var zone_rx := RegEx.new()
    zone_rx.compile("Vector2\\.ZERO, \"([a-z_0-9]+)\"")
    var data_rx := RegEx.new()
    data_rx.compile("\"sfx_[a-z_]+\"\\s*:\\s*\"([a-z_0-9]+)\"")
    var music_rx := RegEx.new()
    music_rx.compile("\"music\"\\s*:\\s*\"(res://[^\"]+)\"")
    _scan_audio_refs("res://scripts", [play_rx, zone_rx], sfx_names)
    _scan_audio_refs("res://data", [data_rx], sfx_names)
    _scan_audio_refs("res://data", [music_rx], music_paths)

    for sfx_name in sfx_names:
        if not ResourceLoader.exists("res://assets/audio/sfx/%s.wav" % sfx_name):
            _failed += 1
            printerr("SCRIPT ERROR: missing sound effect '", sfx_name, "' used in ", sfx_names[sfx_name])
    for path in music_paths:
        if not ResourceLoader.exists(str(path)):
            _failed += 1
            printerr("SCRIPT ERROR: missing music file ", path, " used in ", music_paths[path])
    if not ResourceLoader.exists(AudioManager.MUSIC_MENU):
        _failed += 1
        printerr("SCRIPT ERROR: missing menu music")

    AudioManager.play_music(AudioManager.MUSIC_MENU)
    AudioManager.set_music_volume(0.5)
    AudioManager.set_sfx_volume(0.5)
    AudioManager.duck_music(0.1)
    AudioManager.set_muffled(true)
    AudioManager.set_muffled(false)
    AudioManager.feedback()
    for sfx_name in sfx_names:
        AudioManager.play_sfx(str(sfx_name))
    AudioManager.preview_sfx()
    AudioManager.stop_music(0.0)
    AudioManager.set_music_volume(1.0)
    AudioManager.set_sfx_volume(1.0)
    print("SMOKE audio checked: ", sfx_names.size(), " effects, ", music_paths.size(), " music files")


func _scan_audio_refs(path: String, patterns: Array, found: Dictionary) -> void:
    for file in DirAccess.get_files_at(path):
        if not (file.ends_with(".gd") or file.ends_with(".json")):
            continue
        var text := FileAccess.get_file_as_string(path + "/" + file)
        for rx in patterns:
            for m in (rx as RegEx).search_all(text):
                found[m.get_string(1)] = path + "/" + file
    for dir in DirAccess.get_directories_at(path):
        _scan_audio_refs(path + "/" + dir, patterns, found)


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
        if root.is_ancestor_of(trap) and not trap.is_in_group("enemies") and trap.has_method("trigger"):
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
