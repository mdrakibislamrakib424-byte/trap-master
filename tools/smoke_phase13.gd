extends Node
## Automatic check for Phase 13 (run by hand or by the GitHub build):
##   godot --headless --fixed-fps 60 res://tools/smoke_phase13.tscn
## Opens every Phase 13 screen and runs the reward logic once. Problems are printed as SCRIPT ERROR.

const SCREENS := ["achievements", "shop", "challenges", "profile"]
var _failed := 0


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    _run.call_deferred()


func _check(ok: bool, what: String) -> void:
    if not ok:
        _failed += 1
        printerr("SCRIPT ERROR: Phase 13 check failed: ", what)


func _frames(count: int) -> void:
    for i in count:
        await get_tree().process_frame


func _run() -> void:
    _check(Phase13.level_for_xp(0) == 1, "level 1 at 0 XP")
    _check(Phase13.level_for_xp(Phase13.xp_for_level(5)) == 5, "level 5 at its XP")
    _check(Phase13.level_for_xp(Phase13.xp_for_level(5) - 1) == 4, "level 4 just below")
    _check(Phase13.achievements().size() >= 8, "at least the 8 roadmap achievements")

    var coins_before: int = GameData.coins
    Phase13.process_finish({"level": 3, "deaths": 0, "elapsed": 20.0, "flawless": true, "clutch": false, "record": true, "secrets_now": 0})
    await _frames(5)
    _check(GameData.xp > 0, "finishing a level pays XP")
    _check(GameData.coins > coins_before, "flawless + record pays coins")
    _check(Phase13.is_unlocked("first_victory") or Phase13.stat("levels_cleared") == 0, "First Victory logic")

    var daily: Dictionary = Phase13.daily_info()
    _check(int(daily["level"]) >= 1, "daily level chosen")
    var weekly: Dictionary = Phase13.weekly_info()
    _check(int(weekly["level"]) >= 1, "weekly level chosen")
    _check(Phase13.events_info().size() == 3, "three events listed")
    var info: Dictionary = Phase13.login_info()
    _check((info["cycle"] as Array).size() == 7, "7 day login cycle")
    if bool(info["can_claim"]):
        _check(not Phase13.claim_login().is_empty(), "login claim pays")
    _check(not bool(Phase13.login_info()["can_claim"]), "login claimed only once a day")

    GameData.coins += 5000
    _check(Phase13.buy_skin("red:p13_ember", 200), "buying a costume works")
    _check(not Phase13.buy_skin("red:p13_ember", 200), "cannot buy twice")
    _check(GameData.owned.has("red:p13_ember"), "costume is owned")

    for screen_name in SCREENS:
        print("SMOKE phase13 screen ", screen_name)
        var packed: PackedScene = load("res://scenes/phase13/%s.tscn" % screen_name)
        _check(packed != null, "scene " + screen_name)
        if packed == null:
            continue
        var node: Node = packed.instantiate()
        add_child(node)
        await _frames(10)
        node.queue_free()
        await _frames(3)

    print("SMOKE PHASE13 DONE, problems: ", _failed)
    get_tree().quit(1 if _failed > 0 else 0)
