extends Node
## Automatic check of the Phase 14 game modes, run by the GitHub build (not part of the APK):
##   godot --headless --fixed-fps 60 res://tools/smoke_modes.tscn
## Opens the Game Modes screen, plays a speedrun (single level and world run), an endless run
## (hundreds of metres, many sections, game over), and every boss of the rush. Records and the
## adventure save are put back to what they were before the test.

const ModeManager = preload("res://scripts/modes/mode_manager.gd")
const ModeRecords = preload("res://scripts/modes/mode_records.gd")
const EndlessChunks = preload("res://scripts/modes/endless_chunks.gd")
const CustomLevels = preload("res://scripts/modes/custom_levels.gd")

var _failed: int = 0
var _saved_game: Dictionary = {}
var _saved_records: Dictionary = {}


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    _run.call_deferred()


func _ok(condition: bool, message: String) -> void:
    if not condition:
        _failed += 1
        printerr("SCRIPT ERROR: modes smoke test: ", message)


func _run() -> void:
    _snapshot()
    print("SMOKE MODES scripts")
    _check_scripts("res://scripts/modes")
    print("SMOKE MODES data")
    _check_data()
    print("SMOKE MODES custom level data")
    _check_custom_data()
    print("SMOKE MODES records")
    _check_records()
    print("SMOKE MODES screen")
    await _check_screen()
    print("SMOKE MODES speedrun")
    await _check_speedrun()
    print("SMOKE MODES endless")
    await _check_endless()
    print("SMOKE MODES boss rush")
    await _check_boss_rush()
    print("SMOKE MODES custom levels")
    await _check_custom()
    _restore()
    print("SMOKE MODES DONE, problems: ", _failed)
    get_tree().quit(1 if _failed > 0 else 0)


# ------------------------------------------------------------------ safety: keep the player's data
func _snapshot() -> void:
    _saved_records = ModeRecords.export_dict()
    _saved_game = {
        "completed_levels": GameData.completed_levels.duplicate(), "best_level": GameData.best_level,
        "last_level": GameData.last_level, "current_world": GameData.current_world,
        "selected_level": GameData.selected_level, "badges": GameData.badges.duplicate(),
        "coins": GameData.coins, "xp": GameData.xp, "total_deaths": GameData.total_deaths,
        "level_fails": GameData.level_fails.duplicate(), "level_checkpoints": GameData.level_checkpoints.duplicate(),
        "secrets_found": GameData.secrets_found.duplicate(), "best_times": GameData.best_times.duplicate(),
    }


func _restore() -> void:
    ModeRecords.import_dict(_saved_records)
    GameData.completed_levels = _saved_game["completed_levels"]
    GameData.best_level = int(_saved_game["best_level"])
    GameData.last_level = int(_saved_game["last_level"])
    GameData.current_world = int(_saved_game["current_world"])
    GameData.selected_level = int(_saved_game["selected_level"])
    GameData.badges = _saved_game["badges"]
    GameData.coins = int(_saved_game["coins"])
    GameData.xp = int(_saved_game["xp"])
    GameData.total_deaths = int(_saved_game["total_deaths"])
    GameData.level_fails = _saved_game["level_fails"]
    GameData.level_checkpoints = _saved_game["level_checkpoints"]
    GameData.secrets_found = _saved_game["secrets_found"]
    GameData.best_times = _saved_game["best_times"]
    GameData.save_data()


# ------------------------------------------------------------------ scripts and data
func _check_scripts(path: String) -> void:
    for file in DirAccess.get_files_at(path):
        if file.ends_with(".gd"):
            var script = load(path + "/" + file)
            _ok(script != null and script.can_instantiate(), "cannot load " + path + "/" + file)


func _sequence(run_seed: int) -> Array:
    var rng := RandomNumberGenerator.new()
    rng.seed = run_seed
    var recent: Array = []
    var out: Array = []
    for i in 60:
        var def := EndlessChunks.pick(rng, EndlessChunks.tier_cap(i, 5), recent)
        out.append(str(def.get("id", "")))
        recent.append(str(def.get("id", "")))
        recent.append("family:" + str(def.get("family", "")))
        while recent.size() > 6:
            recent.pop_front()
    return out


func _check_data() -> void:
    for id in ["adventure", "speedrun", "endless", "boss_rush", "custom"]:
        _ok(not ModeManager.mode(id).is_empty(), "mode missing: " + id)
    _ok(ModeManager.boss_rush_order().size() == 5, "the boss rush must have 5 bosses")
    _ok(EndlessChunks.count() >= 20, "too few endless sections")
    _ok(_sequence(777) == _sequence(777), "the same seed must build the same course")
    _ok(_sequence(777) != _sequence(778), "different seeds should build different courses")
    _ok(EndlessChunks.tier_cap(0, 5) == 1 and EndlessChunks.tier_cap(100, 5) == EndlessChunks.MAX_TIER, "tier ramp is wrong")
    _ok(ModeManager.is_available("custom"), "custom levels must be available")


func _check_records() -> void:
    ModeRecords.reset_all()
    var r := ModeRecords.submit_speedrun_level(6, 40.0, 3)
    _ok(bool(r["record"]) and bool(r["first"]), "first level time must be a record")
    r = ModeRecords.submit_speedrun_level(6, 50.0, 1)
    _ok(not bool(r["record"]), "a slower time must not be a record")
    r = ModeRecords.submit_speedrun_level(6, 35.0, 2)
    _ok(bool(r["record"]) and is_equal_approx(float(r["old"]), 40.0), "a faster time must be a record")
    r = ModeRecords.submit_speedrun_level(6, -5.0, 0)
    _ok(not bool(r["record"]), "a negative time must be refused")
    r = ModeRecords.submit_custom("sample:sample_01", 61.5, 2)
    _ok(bool(r["record"]) and bool(r["first"]), "first custom level time must be a record")
    r = ModeRecords.submit_custom("sample:sample_01", 70.0, 0)
    _ok(not bool(r["record"]) and ModeRecords.custom_count() == 1, "a slower custom time must not be a record")
    ModeRecords.submit_speedrun_world(1, 300.0, 9, {"1": 10.0, "2": 20.0})
    ModeRecords.submit_endless(640, 28, 99)
    var e := ModeRecords.submit_endless(100, 4, 98)
    _ok(not bool(e["record"]) and int(ModeRecords.endless_stats()["runs"]) == 2, "endless records are wrong")
    var b := ModeRecords.submit_boss_rush(5, 5, 400.0, {"root_golem": 30.0})
    _ok(bool(b["completed"]) and bool(b["record_time"]), "a full boss rush must be completed")
    # export / import
    var snap := ModeRecords.export_dict()
    ModeRecords.reset_all()
    _ok(ModeRecords.speedrun_level_count() == 0, "reset must clear the records")
    ModeRecords.import_dict(snap)
    ModeRecords.save()
    _ok(ModeRecords.speedrun_level_count() == 1 and int(ModeRecords.endless_stats()["best_distance"]) == 640, "import must bring the records back")
    _ok(ModeRecords.custom_count() == 1, "import must bring the custom level records back")
    # a damaged file must fall back to the backup
    var f := FileAccess.open(ModeRecords.SAVE_PATH, FileAccess.WRITE)
    f.store_string("{ this is not json")
    f.close()
    ModeRecords.reload()
    _ok(is_equal_approx(float(ModeRecords.speedrun_level(6).get("time", 0.0)), 35.0), "a damaged save must fall back to the backup")
    # edited values must be cleaned
    ModeRecords.import_dict({"speedrun": {"levels": {"3": {"time": "abc", "deaths": -4}, "4": {"time": 12.0, "deaths": 2}}}, "endless": {"best_distance": -50}})
    _ok(ModeRecords.speedrun_level(3).is_empty() and not ModeRecords.speedrun_level(4).is_empty(), "bad record values must be dropped")
    _ok(int(ModeRecords.endless_stats()["best_distance"]) == 0, "a negative distance must be cleaned")


func _good_level() -> Dictionary:
    return {"name": "Smoke Level", "spawn": [60, 600], "exit": [500, 600], "blocks": [[-400, 600, 1200, 500]]}


## Every kind of broken level must be refused with a reason, a good level must pass.
func _check_custom_data() -> void:
    _ok(CustomLevels.validate(_good_level()) == "", "a plain good level was refused: " + CustomLevels.validate(_good_level()))
    var cases: Array = []
    var v := _good_level()
    v.erase("name")
    cases.append(["no name", v])
    v = _good_level()
    v["map"] = ["#"]
    cases.append(["maze level", v])
    v = _good_level()
    v["boss"] = {"type": "root_golem", "pos": [300, 600]}
    cases.append(["boss", v])
    v = _good_level()
    v["world"] = 99
    cases.append(["bad world", v])
    v = _good_level()
    v.erase("spawn")
    cases.append(["no spawn", v])
    v = _good_level()
    v["exit"] = [500, 300]
    cases.append(["exit in the air", v])
    v = _good_level()
    v["spawn"] = [60, 300]
    cases.append(["spawn in the air", v])
    v = _good_level()
    v["blocks"] = [[-400, 600, 600, 500], [800, 600, 600, 500]]
    v["exit"] = [1000, 600]
    cases.append(["a gap that cannot be jumped", v])
    v = _good_level()
    v["blocks"] = [[-400, 600, 1200, 500], [100, 650, 200, 100]]
    cases.append(["overlapping blocks", v])
    v = _good_level()
    v["traps"] = [{"type": "no_such_trap", "pos": [300, 600]}]
    cases.append(["unknown trap", v])
    v = _good_level()
    v["traps"] = [{"type": "hidden_spike", "pos": [300, 600], "params": {"colour": "red"}}]
    cases.append(["unknown trap setting", v])
    v = _good_level()
    v["spikes"] = [[40, 600, 2]]
    cases.append(["spikes at the spawn point", v])
    v = _good_level()
    v["traps"] = [{"type": "moving_saw", "pos": [60, 574]}]
    cases.append(["saw at the spawn point", v])
    v = _good_level()
    var many: Array = []
    for i in 401:
        many.append([i * 10, 700, 5, 5])
    v["blocks"] = many
    cases.append(["too many blocks", v])
    v = _good_level()
    v["enemies"] = [{"type": "patroller", "pos": [100, 600]}]
    cases.append(["enemy at the spawn point", v])
    for c in cases:
        var pair: Array = c
        _ok(CustomLevels.validate(pair[1]) != "", "this broken level was accepted: " + str(pair[0]))
    # a double jump level must declare it
    var hard := _good_level()
    hard["blocks"] = [[-400, 600, 600, 500], [400, 440, 700, 700]]
    hard["exit"] = [900, 440]
    _ok(CustomLevels.validate(hard) != "", "a 160 px step needs max_tier 2")
    hard["max_tier"] = 2
    _ok(CustomLevels.validate(hard) == "", "a 160 px step is fine with max_tier 2: " + CustomLevels.validate(hard))

    # the sample levels that come with the game
    var samples := 0
    for e in CustomLevels.list_levels():
        var d: Dictionary = e
        if str(d.get("source", "")) == "sample":
            samples += 1
            _ok(bool(d.get("ok", false)), "sample level refused: %s (%s)" % [str(d.get("file", "")), str(d.get("error", ""))])
    _ok(samples >= 4, "the 4 sample levels are missing")

    # saving, listing and deleting a level of the player (what the Level Editor does)
    _ok(CustomLevels.save_user_level("Smoke Test Level!", _good_level()) == "", "saving a good level failed")
    var found := CustomLevels.find("user:smoke_test_level")
    _ok(not found.is_empty() and bool(found.get("ok", false)), "the saved level is not in the list")
    _ok(CustomLevels.save_user_level("bad", {"name": "x"}) != "", "saving a broken level must be refused")
    var junk := FileAccess.open(CustomLevels.USER_DIR.path_join("junk_file.json"), FileAccess.WRITE)
    junk.store_string("{ not json")
    junk.close()
    var junk_entry := CustomLevels.find("user:junk_file")
    _ok(not junk_entry.is_empty() and not bool(junk_entry.get("ok", true)), "a broken file must be listed as not playable")
    _ok(CustomLevels.delete_user_level("junk_file"), "cannot delete the broken test file")


# ------------------------------------------------------------------ scenes
func _frames(count: int) -> void:
    for i in count:
        await get_tree().physics_frame
    await get_tree().process_frame


func _open_scene(path: String) -> Node:
    var packed = load(path)
    if packed == null:
        _ok(false, "cannot load " + path)
        return null
    var node: Node = packed.instantiate()
    add_child(node)
    await _frames(10)
    return node


func _close_scene(node: Node) -> void:
    get_tree().paused = false
    node.queue_free()
    await _frames(3)


func _player() -> Node:
    return get_tree().get_first_node_in_group("player")


func _check_screen() -> void:
    GameData.best_level = 20
    if not GameData.badges.has("forest_guardian"):
        GameData.badges.append("forest_guardian")
    var screen := await _open_scene(ModeManager.SCENE_MODES)
    if screen == null:
        return
    for id in ["adventure", "speedrun", "endless", "boss_rush", "custom"]:
        screen.call("_select", id)
        await _frames(3)
    for id in ["speedrun", "endless", "boss_rush"]:
        _ok(ModeManager.is_unlocked(id), "mode should be unlocked: " + id)
    screen.call("_open_level_picker")
    await _frames(3)
    screen.call("_close_modal")
    screen.call("_open_world_picker")
    await _frames(3)
    screen.call("_close_modal")
    screen.call("_select", "custom")
    screen.call("_open_custom_picker")
    await _frames(3)
    screen.call("_close_modal")
    await _close_scene(screen)


func _check_speedrun() -> void:
    var done: Array = []
    for n in range(1, 41):
        done.append(n)
    GameData.completed_levels = done
    var keep_last := GameData.last_level

    # a single level: die once, then reach the exit
    _ok(ModeManager.prepare_speedrun([7], 0), "cannot prepare a speedrun")
    var level := await _open_scene(ModeManager.SCENE_SPEEDRUN)
    if level != null:
        await _frames(20)
        var player := _player()
        _ok(player != null, "speedrun level has no player")
        if player != null:
            player.call("hurt", "smoke_test")
            await _frames(60)
        level.call("_on_exit_reached")
        await _frames(100)
        _ok(float(ModeRecords.speedrun_level(7).get("time", 0.0)) > 0.0, "the single level record was not saved")
        _ok(int(ModeManager.run_state().get("deaths", 0)) >= 1, "the death was not counted")
        _ok(GameData.last_level == keep_last, "a speedrun must not change the Continue level")
        await _close_scene(level)

    # a world run: first level gives a split window, the last level saves the world record
    var levels := ModeManager.speedrun_levels(1)
    _ok(levels.size() >= 2, "world 1 should have built levels")
    _ok(ModeManager.world_run_available(1), "world 1 run should be available when all its levels are done")
    ModeManager.prepare_speedrun(levels, 1)
    level = await _open_scene(ModeManager.SCENE_SPEEDRUN)
    if level != null:
        await _frames(10)
        level.call("_on_exit_reached")
        await _frames(100)
        var splits: Dictionary = ModeManager.run_state().get("splits", {})
        _ok(splits.has(str(levels[0])), "the split of the first level is missing")
        _ok(float(ModeManager.run_state().get("base_time", 0.0)) > 0.0, "the run time was not carried on")
        await _close_scene(level)
    ModeManager.run_state()["index"] = levels.size() - 1
    ModeManager.run_state()["level_time"] = 0.0
    GameData.selected_level = int(levels[levels.size() - 1])
    level = await _open_scene(ModeManager.SCENE_SPEEDRUN)
    if level != null:
        await _frames(10)
        level.call("_on_exit_reached")
        await _frames(100)
        _ok(not ModeRecords.speedrun_world(1).is_empty(), "the world record was not saved")
        await _close_scene(level)
    ModeManager.clear_run()


func _check_endless() -> void:
    EndlessChunks.count()
    ModeManager.prepare_endless(4242)
    var run := await _open_scene(ModeManager.SCENE_ENDLESS)
    if run == null:
        return
    await _frames(20)
    var player := _player()
    if player == null:
        _ok(false, "endless run has no player")
        await _close_scene(run)
        return
    player.set("invulnerable", true)
    var most := 0
    for i in 90:
        var x_now := 60.0 + 650.0 * float(i)
        player.call("teleport", Vector2(x_now, 540.0))
        # a real run walks through every checkpoint; these long jumps skip over the flags,
        # and nothing behind the respawn point may be thrown away, so touch the passed ones
        for cp in (run.get("_checkpoint_nodes") as Array):
            if (cp as Node2D).position.x <= x_now and int(cp.get("index")) > int(run.get("_current_cp")):
                run.call("_on_checkpoint_touched", cp)
        await _frames(6)
        most = maxi(most, (run.get("_chunks") as Array).size())
    _ok(int(run.get("_generated")) >= 40, "endless: too few sections were built")
    _ok(most <= 24, "endless: old sections are not thrown away (%d alive)" % most)
    _ok(int(run.get("_meters")) >= 1000, "endless: the distance is not counted")
    _ok(int(run.get("_sections")) >= 20, "endless: passed sections are not counted")
    _ok(get_tree().get_nodes_in_group("traps").size() < 400, "endless: far too many traps alive")

    # every section must build without a problem, also with the other worlds' look
    var x := 3000000.0
    for def in EndlessChunks.all():
        run.call("_build_chunk", def, x, 0)
        x += 2000.0
    await _frames(10)

    # game over: lives run out, the window opens and the run is recorded
    player.set("invulnerable", false)
    run.set("_lives", 1)
    var home: Vector2 = player.get("spawn_position")     # the start of the course is gone by now
    player.call("teleport", home + Vector2(40.0, -60.0))
    await _frames(30)
    player.call("hurt", "smoke_test")
    await _frames(140)
    _ok(int(ModeRecords.endless_stats().get("runs", 0)) >= 1, "endless: the run was not recorded")
    await _close_scene(run)
    ModeManager.clear_run()


func _check_boss_rush() -> void:
    var order := ModeManager.boss_rush_order()
    for i in order.size():
        _ok(ModeManager.prepare_boss_rush(), "cannot prepare the boss rush")
        ModeManager.run_state()["index"] = i
        var rush := await _open_scene(ModeManager.SCENE_BOSS_RUSH)
        if rush == null:
            continue
        await _frames(20)
        _ok(get_tree().get_nodes_in_group("bosses").size() == 1, "boss rush: expected one boss in " + str(order[i]))
        var player := _player()
        if player != null:
            player.set("invulnerable", true)
            player.call("teleport", Vector2(0.0, 540.0))      # inside the arena: the intro starts
            await _frames(240)
        # the boss falls (the stomp is not simulated here)
        rush.call("_on_boss_defeated", {})
        await _frames(100)
        var times: Dictionary = ModeManager.run_state().get("times", {})
        _ok(times.has(str(order[i])), "boss rush: the time of " + str(order[i]) + " was not stored")
        await _close_scene(rush)
    _ok(int(ModeRecords.boss_rush_stats().get("best_cleared", 0)) == order.size(), "boss rush: the full clear was not recorded")
    ModeManager.clear_run()

    # game over in the rush
    ModeManager.prepare_boss_rush()
    ModeManager.run_state()["lives"] = 1
    var rush2 := await _open_scene(ModeManager.SCENE_BOSS_RUSH)
    if rush2 != null:
        await _frames(20)
        var p2 := _player()
        if p2 != null:
            p2.call("hurt", "smoke_test")
            await _frames(140)
        await _close_scene(rush2)
    ModeManager.clear_run()


func _check_custom() -> void:
    var coins: int = GameData.coins
    var xp: int = GameData.xp
    var last: int = GameData.last_level
    var done_before: int = GameData.completed_levels.size()
    for key in ["sample:sample_01", "user:smoke_test_level"]:
        _ok(ModeManager.prepare_custom(key), "cannot prepare custom level " + key)
        var level := await _open_scene(ModeManager.SCENE_CUSTOM)
        if level == null:
            continue
        await _frames(20)
        var player := _player()
        _ok(player != null, "custom level has no player: " + key)
        if player != null:
            player.call("hurt", "smoke_test")
            await _frames(60)
        level.call("_on_exit_reached")
        await _frames(100)
        _ok(float(ModeRecords.custom_level(key).get("time", 0.0)) > 0.0, "the custom time was not saved: " + key)
        await _close_scene(level)
    _ok(GameData.coins == coins and GameData.xp == xp, "custom levels must not give coins or XP")
    _ok(GameData.last_level == last, "a custom level must not change the Continue level")
    _ok(GameData.completed_levels.size() == done_before, "a custom level must not complete an Adventure level")
    _ok(not ModeManager.prepare_custom("user:does_not_exist"), "a missing custom level must be refused")
    _ok(CustomLevels.delete_user_level("smoke_test_level"), "cannot delete the smoke test level")
    ModeManager.clear_run()
