extends "res://scripts/levels/level_runner.gd"
## Phase 14.5: plays a custom level (a sample level or a level of the player, see custom_levels.gd).
## It is the normal level scene with these differences:
##   - the level comes from the chosen file instead of data/levels
##   - unlimited retries (no lives), nothing is saved to the Adventure, no stats, no coins or XP
##     (custom levels give no rewards, otherwise an easy level could be farmed)
##   - the best time of every custom level is kept in ModeRecords
## Moving traps keep exactly the speed written in the file: the speed boost of the real levels
## (level 4 and up) is not applied, so the author's timing is what the player gets.

const ModeManager = preload("res://scripts/modes/mode_manager.gd")
const ModeRecords = preload("res://scripts/modes/mode_records.gd")
const ModeUI = preload("res://scripts/modes/mode_ui.gd")
const CustomLevels = preload("res://scripts/modes/custom_levels.gd")
const EditorSession = preload("res://scripts/editor/editor_session.gd")
const EditorModel = preload("res://scripts/editor/editor_model.gd")

## The level scene needs a level number. Level 3 has no secret star and is below the level (4)
## where moving traps get faster, so nothing of the real levels leaks into a custom level.
const SCENE_LEVEL_NUMBER := 3

var _entry: Dictionary = {}
var _level_data: Dictionary = {}
var _failed_to_load: bool = false
## Phase 16.4: a test run of the Level Editor: the level comes from the editor, nothing is recorded,
## and leaving goes back to the editor.
var _editor_test: bool = false
var _tested_hash: String = ""
var _partial_test: bool = false


func _ready() -> void:
    _editor_test = ModeManager.is_editor_test()
    if _editor_test:
        var test_data: Dictionary = ModeManager.run_state().get("data", {})
        _partial_test = ModeManager.is_editor_partial()
        _tested_hash = "" if _partial_test else EditorModel.hash_of(test_data)
        _entry = {"key": str(ModeManager.run_state().get("key", "")), "name": str(test_data.get("name", "")),
                "author": str(test_data.get("author", ""))}
        _level_data = CustomLevels.runtime_data(test_data)
    else:
        if not ModeManager.has_run(ModeManager.CUSTOM):
            # opened without a run (developer test): the first playable level of the list
            for e in CustomLevels.list_levels():
                if bool((e as Dictionary).get("ok", false)):
                    ModeManager.prepare_custom(str((e as Dictionary).get("key", "")))
                    break
        var key := str(ModeManager.run_state().get("key", ""))
        _entry = CustomLevels.find(key)
        var loaded := CustomLevels.load_file(str(_entry.get("path", "")))
        if _entry.is_empty() or str(loaded["error"]) != "":
            # the file was changed or removed after the list was made: go back to the list
            _failed_to_load = true
            _level_data = CustomLevels.runtime_data({"name": "?", "spawn": [60, 600], "exit": [400, 600], "blocks": [[-400, 600, 1200, 500]]})
        else:
            _level_data = CustomLevels.runtime_data(loaded["data"])
    GameData.selected_level = SCENE_LEVEL_NUMBER
    # the level scene sets "last played" for Continue; a custom level must not change it
    var keep_last: int = GameData.last_level
    var keep_world: int = GameData.current_world
    super._ready()
    GameData.last_level = keep_last
    GameData.current_world = keep_world
    GameData.save_data()
    if _failed_to_load:
        ModeManager.clear_run()
        SceneManager.change_scene.call_deferred(ModeManager.SCENE_MODES)
        return
    var sub := str(_level_data.get("name", ""))
    var author := str(_entry.get("author", ""))
    if author != "":
        sub += "   -   by " + author
    _show_banner("TEST RUN" if _editor_test else "CUSTOM LEVEL", sub)


func _load_data(_number: int) -> Dictionary:
    return _level_data


# ------------------------------------------------------------------ rules of the mode
func level_key() -> String:
    return "custom_level"


func _uses_save() -> bool:
    return false


func _counts_stats() -> bool:
    return false


func _uses_lives() -> bool:
    return false


func _lives_left() -> int:
    return GameData.MAX_LIVES


func _lose_life() -> bool:
    return false


## Phase 15: custom levels do not record ghosts, replays or death marks (those belong to the Adventure levels).
func _replay_level() -> int:
    return 0


func _quit_scene() -> String:
    ModeManager.clear_run()
    if _editor_test:
        return EditorSession.SCENE_EDITOR if EditorSession.is_open() else EditorSession.SCENE_HOME
    return ModeManager.SCENE_MODES


## A secret star counts for this run only.
func _on_secret_collected() -> void:
    _secret_got += 1
    _update_secret_label()
    AudioManager.play_sfx("secret")
    _show_banner("SECRET FOUND!", "%d / %d" % [_secret_got, _secret_total])


# ------------------------------------------------------------------ finishing the level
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
    if _editor_test:
        # the author finished the level: it can be published now (the editor checks that it is unchanged)
        if not _partial_test:
            EditorSession.on_test_cleared(_tested_hash)
        get_tree().create_timer(EXIT_DELAY).timeout.connect(_show_test_result.bind(_elapsed, _deaths))
        return
    var key := str(_entry.get("key", ""))
    var result := ModeRecords.submit_custom(key, _elapsed, _deaths)
    get_tree().create_timer(EXIT_DELAY).timeout.connect(_show_result.bind(result, _elapsed, _deaths))


func _show_test_result(seconds: float, deaths: int) -> void:
    var d: Dictionary = ModeUI.open_modal(self, "LEVEL FINISHED!", 780.0, "BACK TO EDITOR", _go_list)
    var c: VBoxContainer = d["content"]
    c.add_theme_constant_override("separation", 14)
    c.add_child(UIKit.label(str(_level_data.get("name", "")), 26, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER))
    c.add_child(UIKit.label(ModeUI.format_time(seconds), 56, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER))
    var line := Loc.t("Flawless! You never died.") if deaths == 0 else (Loc.t("You died 1 time.") if deaths == 1 else Loc.t("You died %d times.") % deaths)
    c.add_child(UIKit.label(line, 22, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER))
    if _partial_test:
        c.add_child(ModeUI.wrapped(Loc.t("This run started at a flag, so it does not count. Finish the whole level to publish it."), 22, UIKit.C_GOLD))
    else:
        c.add_child(ModeUI.wrapped(Loc.t("You finished your own level. You can publish it now."), 22, GameData.safe_color(UIKit.C_GREEN)))
    var again := UIKit.button("PLAY AGAIN", "", Vector2(0, 64), 24)
    again.pressed.connect(_on_test_again)
    c.add_child(again)


func _on_test_again() -> void:
    get_tree().paused = false
    ModeManager.start_editor_test(ModeManager.run_state().get("data", {}), str(ModeManager.run_state().get("stem", "")), _partial_test)


func _show_result(result: Dictionary, seconds: float, deaths: int) -> void:
    var d: Dictionary = ModeUI.open_modal(self, "LEVEL COMPLETE!", 780.0, "LEVEL LIST", _go_list)
    var c: VBoxContainer = d["content"]
    c.add_theme_constant_override("separation", 14)
    c.add_child(UIKit.label(str(_level_data.get("name", "")), 26, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER))
    c.add_child(UIKit.label(ModeUI.format_time(seconds), 56, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER))
    if bool(result.get("record", false)):
        var line := Loc.t("NEW BEST TIME!")
        if float(result.get("old", 0.0)) > 0.0:
            line += "   " + Loc.t("(before: %s,  %s)") % [ModeUI.format_time(float(result["old"])), ModeUI.delta_text(seconds, float(result["old"]))]
        c.add_child(UIKit.label(line, 26, GameData.safe_color(UIKit.C_GREEN), HORIZONTAL_ALIGNMENT_CENTER))
    else:
        c.add_child(UIKit.label(Loc.t("Best: %s") % ModeUI.format_time(float(result.get("old", 0.0))), 24, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER))
    var line2 := Loc.t("Flawless! You never died.") if deaths == 0 else (Loc.t("You died 1 time.") if deaths == 1 else Loc.t("You died %d times.") % deaths)
    c.add_child(UIKit.label(line2, 22, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER))
    var key := str(_entry.get("key", ""))
    var next_key := CustomLevels.next_key(key)
    if next_key != "":
        var next := UIKit.button("NEXT LEVEL", "PrimaryButton", Vector2(0, 68), 26)
        next.pressed.connect(_on_next_level.bind(next_key))
        c.add_child(next)
    var again := UIKit.button("PLAY AGAIN", "PrimaryButton" if next_key == "" else "", Vector2(0, 64), 24)
    again.pressed.connect(_on_play_again.bind(key))
    c.add_child(again)


func _on_next_level(key: String) -> void:
    get_tree().paused = false
    ModeManager.start_custom(key)


func _on_play_again(key: String) -> void:
    get_tree().paused = false
    ModeManager.start_custom(key)


func _go_list() -> void:
    get_tree().paused = false
    ModeManager.clear_run()
    if _editor_test:
        SceneManager.change_scene(EditorSession.SCENE_EDITOR if EditorSession.is_open() else EditorSession.SCENE_HOME)
        return
    SceneManager.change_scene(ModeManager.SCENE_MODES)
