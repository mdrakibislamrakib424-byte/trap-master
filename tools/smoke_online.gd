extends Node
## Automatic check of the Phase 17 online parts, run by the GitHub build (not part of the APK):
##   godot --headless --fixed-fps 60 res://tools/smoke_online.tscn
## No real server is used. The test loads every online script and scene, tests the helper functions,
## builds the screens (not set up / signed in with a server that cannot be reached) and checks that a
## score that cannot be sent waits in the queue. The online state of the player is put back afterwards.

const Util = preload("res://scripts/online/online_util.gd")
const OnlineUI = preload("res://scripts/online/online_ui.gd")
const ReplayData = preload("res://scripts/replay/replay_data.gd")

var _failed: int = 0
var _saved: Dictionary = {}


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    _run.call_deferred()


func _ok(condition: bool, message: String) -> void:
    if not condition:
        _failed += 1
        printerr("SCRIPT ERROR: online smoke test: ", message)


func _frames(n: int) -> void:
    for i in n:
        await get_tree().process_frame


func _run() -> void:
    _snapshot()
    print("SMOKE ONLINE scripts")
    _check_scripts()
    print("SMOKE ONLINE helpers")
    _check_helpers()
    print("SMOKE ONLINE config")
    _check_config()
    print("SMOKE ONLINE screens (online switched off)")
    await _check_screens_off()
    print("SMOKE ONLINE menu button")
    await _check_menu()
    print("SMOKE ONLINE server that cannot be reached")
    await _check_dead_server()
    print("SMOKE ONLINE windows")
    await _check_windows()
    _restore()
    print("SMOKE ONLINE DONE, problems: ", _failed)
    get_tree().quit(1 if _failed > 0 else 0)


func _snapshot() -> void:
    _saved = {
        "configured": Online.configured, "url": Online._url, "key": Online._key,
        "session": Online.session.duplicate(true), "profile": Online.profile.duplicate(true),
        "queue": Online.queue.duplicate(true), "sync": Online.sync.duplicate(true),
        "had_file": FileAccess.file_exists(Online.STATE_PATH),
    }


func _restore() -> void:
    Online.configured = bool(_saved["configured"])
    Online._url = str(_saved["url"])
    Online._key = str(_saved["key"])
    Online.session = (_saved["session"] as Dictionary).duplicate(true)
    Online.profile = (_saved["profile"] as Dictionary).duplicate(true)
    Online.queue = (_saved["queue"] as Array).duplicate(true)
    Online.sync = (_saved["sync"] as Dictionary).duplicate(true)
    if bool(_saved["had_file"]):
        Online._save_state()
    elif FileAccess.file_exists(Online.STATE_PATH):
        DirAccess.remove_absolute(Online.STATE_PATH)


func _check_scripts() -> void:
    for dir_path in ["res://scripts/online", "res://scenes/online"]:
        var dir := DirAccess.open(dir_path)
        _ok(dir != null, "cannot open " + dir_path)
        if dir == null:
            continue
        for file in dir.get_files():
            if file.ends_with(".gd") or file.ends_with(".tscn"):
                _ok(load(dir_path + "/" + file) != null, "cannot load " + dir_path + "/" + file)


func _check_helpers() -> void:
    _ok(str(Util.classify(400, {"message": "name_taken"})["error"]) == "name_taken", "classify name_taken")
    _ok(str(Util.classify(400, {"error_code": "invalid_credentials", "msg": "Invalid login credentials"})["error"]) == "invalid_credentials", "classify invalid_credentials")
    _ok(str(Util.classify(422, {"error_code": "weak_password", "msg": "Password should be at least 6 characters"})["error"]) == "weak_password", "classify weak_password")
    _ok(str(Util.classify(500, null)["error"]) == "server", "classify 500")
    _ok(str(Util.classify(429, null)["error"]) == "rate_limited", "classify 429")
    _ok(str(Util.classify(401, {"message": "JWT expired"})["error"]) == "auth", "classify 401")
    _ok(Util.error_text(Util.make_fail("offline")) != "", "error text")
    _ok(Util.valid_email("a@b.com") and not Util.valid_email("a@b") and not Util.valid_email("a b@c.de") and not Util.valid_email(""), "valid_email")
    _ok(Util.valid_name("Abc_12") and not Util.valid_name("ab") and not Util.valid_name("a b c") and not Util.valid_name("x".repeat(17)), "valid_name")
    _ok(Util.week_of_day(20800) == floori((20800 + 3) / 7.0), "week_of_day")
    _ok(Util.value_text("time:1", 9500, 0) == GameData.format_time(9.5), "value_text time")
    _ok(Util.value_text("deaths:1", 2 * Util.DEATH_FACTOR + 9500, 2).find("2") >= 0, "value_text deaths")
    # the record of a run
    var run := ReplayData.new()
    for i in 60:
        run.add_sample(Vector2(100.0 + float(i) * 10.0, 500.0), 1, 1, false)
    run.add_sample(Vector2(1500.0, 300.0), 1, 1, false)           # a jump of 900+ px
    var proof := Util.proof_from_replay(run)
    _ok(int(proof.get("n", 0)) == 61, "proof n")
    _ok(int(proof.get("dur", 0)) == roundi(run.end_time() * 1000.0), "proof dur")
    _ok(int(proof.get("step", 0)) > 800, "proof step")
    _ok(int(proof.get("ex", 0)) == 1500 and int(proof.get("ey", 0)) == 300, "proof end")
    _ok(Util.proof_from_replay(null).is_empty(), "proof of nothing")
    # the key check
    var payload := Marshalls.raw_to_base64(JSON.stringify({"role": "service_role"}).to_utf8_buffer()).replace("+", "-").replace("/", "_").trim_suffix("=")
    _ok(Online.key_role("aaa." + payload + ".ccc") == "service_role", "key_role service_role")
    var payload2 := Marshalls.raw_to_base64(JSON.stringify({"role": "anon"}).to_utf8_buffer()).replace("+", "-").replace("/", "_").trim_suffix("=")
    _ok(Online.key_role("aaa." + payload2 + ".ccc") == "anon", "key_role anon")
    _ok(Online.key_role("nonsense") == "", "key_role nonsense")
    # progress numbers
    var sig := Online.local_signature()
    _ok(sig == Online.local_signature(), "signature is stable")
    _ok(Online.local_progress() >= 0, "local progress")
    _ok(not Online.local_summary().is_empty(), "local summary")
    _ok(OnlineUI.summary_text({"levels": 3, "coins": 10, "play_seconds": 4000}) != "", "summary text")


func _check_config() -> void:
    var cfg: Variant = JSON.parse_string(FileAccess.get_file_as_string(Online.CONFIG_PATH))
    _ok(cfg is Dictionary, "online_config.json is not valid")
    if cfg is Dictionary:
        _ok((cfg as Dictionary).has("url") and (cfg as Dictionary).has("anon_key"), "online_config.json needs url and anon_key")


func _open_scene(path: String) -> Node:
    var packed: PackedScene = load(path)
    if packed == null:
        _ok(false, "cannot load " + path)
        return null
    var node: Node = packed.instantiate()
    add_child(node)
    await _frames(8)
    return node


func _check_screens_off() -> void:
    Online.configured = false
    for path in [Online.SCENE_LEADERBOARD, Online.SCENE_ACCOUNT, Online.SCENE_LEVELS]:
        var screen := await _open_scene(path)
        if screen == null:
            continue
        _ok(screen.get_child_count() > 1, "%s built nothing" % path)
        screen.queue_free()
        await _frames(2)


func _check_menu() -> void:
    # the menu opens with the online hook active (it may start a cloud check when signed in)
    var menu := await _open_scene("res://scenes/main_menu.tscn")
    _ok(menu != null and menu.has_method("_on_leaderboard"), "main menu has no _on_leaderboard")
    if menu != null:
        menu.queue_free()
    await _frames(2)


func _check_dead_server() -> void:
    # a server that is not there: everything must fail politely
    Online.configured = true
    Online._url = "https://127.0.0.1:9"
    Online._key = "smoke-key"
    Online.session = {"access": "a", "refresh": "r", "expires": int(Time.get_unix_time_from_system()) + 3000, "user_id": "u", "email": "smoke@example.com", "meta_name": ""}
    Online.profile = {"name": "SmokeTest", "friend_code": "ABCD2345", "player_level": 1}
    Online.sync["base_stamp"] = 0
    var r: Dictionary = await Online.call_api("leaderboard", {"p_board": "overall", "p_scope": "global", "p_limit": 5}, false)
    _ok(not bool(r["ok"]), "a dead server answered")
    _ok(["offline", "timeout", "server"].has(str(r["error"])), "unexpected error " + str(r["error"]))
    var sign_in: Array = []
    Online.sign_in("smoke@example.com", "password1", func(res: Dictionary) -> void: sign_in.append(res))
    await get_tree().create_timer(2.0).timeout
    _ok(not sign_in.is_empty() and not bool((sign_in[0] as Dictionary)["ok"]), "sign in to a dead server")
    for path in [Online.SCENE_LEADERBOARD, Online.SCENE_ACCOUNT, Online.SCENE_LEVELS]:
        Online.session["refresh"] = "r"                 # a failed refresh may have removed it
        Online.profile = {"name": "SmokeTest", "friend_code": "ABCD2345", "player_level": 1}
        var screen := await _open_scene(path)
        if screen == null:
            continue
        await get_tree().create_timer(1.0).timeout
        _ok(screen.get_child_count() > 1, "%s built nothing (signed in)" % path)
        screen.queue_free()
        await _frames(2)
    # a score that cannot be sent waits in the queue
    Online.session = {"access": "a", "refresh": "r", "expires": int(Time.get_unix_time_from_system()) + 3000, "user_id": "u", "email": "smoke@example.com", "meta_name": ""}
    Online.profile = {"name": "SmokeTest", "friend_code": "ABCD2345", "player_level": 1}
    Online.queue.clear()
    Online.queue_run({"level": 1, "time_ms": 9000, "deaths": 0, "daily_day": -1, "proof": null, "quiet": true})
    await get_tree().create_timer(2.0).timeout
    _ok(Online.queue.size() == 1, "the score of a dead server must stay in the queue (%d)" % Online.queue.size())
    _ok(FileAccess.file_exists(Online.STATE_PATH), "the queue was not saved")
    Online.queue.clear()


func _check_windows() -> void:
    var host := Control.new()
    host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(host)
    OnlineUI.message_box(host, "OK", "text")
    OnlineUI.confirm(host, "DELETE", "sure?", "DELETE", func() -> void: pass)
    OnlineUI.show_conflict(host, {"cloud": {"levels": 4, "coins": 5, "play_seconds": 60}, "local": {"levels": 6, "coins": 1, "play_seconds": 99}})
    await _frames(5)
    _ok(host.get_child_count() >= 3, "windows were not built")
    host.queue_free()
    await _frames(2)
