extends "res://scripts/levels/level_runner.gd"
## Phase 14: Speedrun mode. Plays the real levels of data/levels, with these differences:
##   - unlimited retries: no lives, no game over, so the adventure save is never touched
##   - the clock never stops when you die: every mistake costs time
##   - Continue, level progress, coins and best times of the Adventure are left alone
## A single level run ends at the exit door. A world run goes through every built level of the
## world; the run state (time so far, splits) lives in ModeManager.run_state().

const ModeManager = preload("res://scripts/modes/mode_manager.gd")
const ModeRecords = preload("res://scripts/modes/mode_records.gd")
const ModeUI = preload("res://scripts/modes/mode_ui.gd")

var _mode_time: float = 0.0           # time in this level (all attempts)
var _run_view: Dictionary = {}        # the shared run state
var _result_layer: CanvasLayer = null


func _ready() -> void:
    if not ModeManager.has_run(ModeManager.SPEEDRUN):
        # opened without a run (developer test): a single level run of the selected level
        ModeManager.prepare_speedrun([clampi(GameData.selected_level, 1, GameData.TOTAL_LEVELS)], 0)
    _run_view = ModeManager.run_state()
    var levels: Array = _run_view.get("levels", [])
    var index := clampi(int(_run_view.get("index", 0)), 0, levels.size() - 1)
    GameData.selected_level = int(levels[index])
    _mode_time = float(_run_view.get("level_time", 0.0))
    # the level scene sets "last played" for Continue; a speedrun must not change it
    var keep_last: int = GameData.last_level
    var keep_world: int = GameData.current_world
    super._ready()
    GameData.last_level = keep_last
    GameData.current_world = keep_world
    GameData.save_data()
    if _time_label != null:
        _time_label.visible = true        # maze levels hide the timer, a speedrun needs it


# ------------------------------------------------------------------ rules of the mode
func level_key() -> String:
    return "speedrun_%02d" % _level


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


## Phase 15: speedruns do not record ghosts, replays or death marks (those belong to the Adventure levels).
func _replay_level() -> int:
    return 0


func _quit_scene() -> String:
    ModeManager.clear_run()
    return ModeManager.SCENE_MODES


# ------------------------------------------------------------------ clock
func _total_time() -> float:
    return float(_run_view.get("base_time", 0.0)) + _mode_time


func _process(delta: float) -> void:
    if player != null and not _finished:
        _mode_time += delta
        _run_view["level_time"] = _mode_time
    super._process(delta)
    if _time_label != null:
        _time_label.text = Loc.t("RUN") + "  " + ModeUI.format_time(_total_time())


func _on_player_died() -> void:
    super._on_player_died()
    _run_view["deaths"] = int(_run_view.get("deaths", 0)) + 1


# ------------------------------------------------------------------ finishing a level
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
    var splits: Dictionary = _run_view.get("splits", {})
    splits[str(_level)] = snappedf(_mode_time, 0.01)
    _run_view["base_time"] = float(_run_view.get("base_time", 0.0)) + _mode_time
    _run_view["level_time"] = 0.0
    get_tree().create_timer(EXIT_DELAY).timeout.connect(_show_result)


func _is_last_level() -> bool:
    var levels: Array = _run_view.get("levels", [])
    return int(_run_view.get("index", 0)) >= levels.size() - 1


func _show_result() -> void:
    var total := float(_run_view.get("base_time", 0.0))
    var deaths := int(_run_view.get("deaths", 0))
    var world := int(_run_view.get("world", 0))
    if not _is_last_level():
        _show_split_window(total)
        return

    var record := false
    var old := 0.0
    var first := false
    var reward_line := ""
    if world > 0:
        var r := ModeRecords.submit_speedrun_world(world, total, deaths, _run_view.get("splits", {}))
        record = bool(r["record"])
        old = float(r["old"])
        first = bool(r["first"])
        if first:
            var cfg: Dictionary = ModeManager.config("speedrun").get("rewards", {})
            var wf: Dictionary = cfg.get("world_first", {})
            if ModeManager.pay("speedrun_world_%d" % world, int(wf.get("coins", 0)), int(wf.get("xp", 0))):
                reward_line = Loc.t("First world run!   +%d coins   +%d XP") % [int(wf.get("coins", 0)), int(wf.get("xp", 0))]
    else:
        var r := ModeRecords.submit_speedrun_level(_level, total, deaths)
        record = bool(r["record"])
        old = float(r["old"])
        first = bool(r["first"])
        if first:
            var cfg: Dictionary = ModeManager.config("speedrun").get("rewards", {})
            var lf: Dictionary = cfg.get("level_first", {})
            if ModeManager.pay("speedrun_level_%d" % _level, int(lf.get("coins", 0)), int(lf.get("xp", 0))):
                reward_line = Loc.t("First speedrun of this level!   +%d coins   +%d XP") % [int(lf.get("coins", 0)), int(lf.get("xp", 0))]

    var title := Loc.t("WORLD %d RUN COMPLETE!") % world if world > 0 else Loc.t("LEVEL %d RUN COMPLETE!") % _level
    var d: Dictionary = ModeUI.open_modal(self, title, 800.0, "MODES", _go_modes)
    _result_layer = d["layer"]
    var c: VBoxContainer = d["content"]
    c.add_theme_constant_override("separation", 14)
    c.add_child(UIKit.label(ModeUI.format_time(total), 56, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER))
    if record:
        var line := Loc.t("NEW RECORD!")
        if old > 0.0:
            line += "   " + Loc.t("(before: %s,  %s)") % [ModeUI.format_time(old), ModeUI.delta_text(total, old)]
        c.add_child(UIKit.label(line, 26, GameData.safe_color(UIKit.C_GREEN), HORIZONTAL_ALIGNMENT_CENTER))
    else:
        c.add_child(UIKit.label(Loc.t("Best: %s") % ModeUI.format_time(old), 24, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER))
    c.add_child(ModeUI.stat_row([["Time", ModeUI.format_time(total)], ["Deaths", str(deaths)], ["Levels", str(_level_count())]]))
    if reward_line != "":
        c.add_child(UIKit.label(reward_line, 22, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER))
    var again := UIKit.button("TRY AGAIN", "PrimaryButton", Vector2(0, 68), 26)
    again.pressed.connect(_on_try_again)
    c.add_child(again)


func _level_count() -> int:
    var levels: Array = _run_view.get("levels", [])
    return levels.size()


## World run, between two levels: the split of the level just finished.
func _show_split_window(total: float) -> void:
    var world := int(_run_view.get("world", 0))
    var index := int(_run_view.get("index", 0))
    var best_splits: Dictionary = ModeRecords.speedrun_world(world).get("splits", {})
    var split := float((_run_view.get("splits", {}) as Dictionary).get(str(_level), 0.0))
    var d: Dictionary = ModeUI.open_modal(self, Loc.t("LEVEL %d DONE") % _level, 760.0, "GIVE UP", _on_give_up)
    _result_layer = d["layer"]
    var c: VBoxContainer = d["content"]
    c.add_theme_constant_override("separation", 14)
    c.add_child(UIKit.label(Loc.t("RUN") + "  " + ModeUI.format_time(total), 52, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER))
    var best_split := float(best_splits.get(str(_level), 0.0))
    var split_text := Loc.t("This level: %s") % ModeUI.format_time(split)
    if best_split > 0.0:
        split_text += "     " + Loc.t("Best: %s  (%s)") % [ModeUI.format_time(best_split), ModeUI.delta_text(split, best_split)]
    c.add_child(UIKit.label(split_text, 24, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER))
    c.add_child(ModeUI.stat_row([["Level", "%d / %d" % [index + 1, _level_count()]], ["Deaths", str(int(_run_view.get("deaths", 0)))]]))
    var next := UIKit.button("NEXT LEVEL", "PrimaryButton", Vector2(0, 72), 28)
    next.pressed.connect(_on_next_level)
    c.add_child(next)


func _on_next_level() -> void:
    get_tree().paused = false
    ModeManager.advance_speedrun()


func _on_try_again() -> void:
    get_tree().paused = false
    ModeManager.retry_speedrun()


func _on_give_up() -> void:
    get_tree().paused = false
    ModeManager.clear_run()
    SceneManager.change_scene(ModeManager.SCENE_MODES)


func _go_modes() -> void:
    get_tree().paused = false
    ModeManager.clear_run()
    SceneManager.change_scene(ModeManager.SCENE_MODES)
