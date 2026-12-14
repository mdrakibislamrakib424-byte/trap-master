extends "res://scripts/levels/level_base.gd"
## Phase 14: Boss Rush mode. The bosses of data/bosses.json one after the other, each in the
## arena of its own world (colours, music, background of that world).
##   - 5 lives for the whole rush, 1 life is healed after every boss
##   - a death puts you back at the start of the phase of the boss, like in the Adventure
##   - one scene per boss: the state of the rush (time, lives, bosses defeated) lives in
##     ModeManager.run_state()
## The arena is the same one the boss test room uses, so every boss works as it was tested.
## Nothing of the Adventure save is touched. Rewards are paid once per boss.

const ModeManager = preload("res://scripts/modes/mode_manager.gd")
const ModeRecords = preload("res://scripts/modes/mode_records.gd")
const ModeUI = preload("res://scripts/modes/mode_ui.gd")

const FLOOR_Y := 600.0
const ARENA_HALF := 784.0           # the floor is 1568 px wide, the boss stands in the middle
const RESULT_DELAY := 1.0           # after the boss is gone

var _boss_id: String = ""
var _boss: Node2D = null
var _boss_index: int = 0
var _boss_total: int = 0
var _mode_time: float = 0.0
var _run_view: Dictionary = {}
var _cfg: Dictionary = {}
var _committed: bool = false
var _result: Dictionary = {}


func _ready() -> void:
    if not ModeManager.has_run(ModeManager.BOSS_RUSH):
        ModeManager.prepare_boss_rush()          # opened without a run (developer test)
    _run_view = ModeManager.run_state()
    _cfg = ModeManager.config("boss_rush")
    var order: Array = _run_view.get("order", [])
    _boss_total = order.size()
    _boss_index = clampi(int(_run_view.get("index", 0)), 0, maxi(_boss_total - 1, 0))
    if _boss_total > 0:
        _boss_id = str(order[_boss_index])
    _mode_time = float(_run_view.get("level_time", 0.0))
    super._ready()
    if _boss == null:
        _show_banner("NO BOSSES", "data/bosses.json has no boss for the rush.")
    else:
        _show_banner(Loc.t("BOSS %d / %d") % [_boss_index + 1, _boss_total], Loc.t(ModeManager.boss_name(_boss_id)))


# ------------------------------------------------------------------ the arena
func _world_id() -> int:
    return int(BossFactory.definition(_boss_id).get("world", 1))


func _world_rect() -> Rect2:
    return Rect2(-ARENA_HALF, -896.0, ARENA_HALF * 2.0, 2048.0)


func _spawn_point() -> Vector2:
    return Vector2(-660.0, FLOOR_Y)       # just outside the arena: walking in starts the fight


func _kill_y() -> float:
    return 1400.0


## Floor, two walls, ceiling and the two platforms (the same arena as the boss test room).
func _blocks() -> Array:
    return [
        Rect2(-ARENA_HALF, FLOOR_Y, ARENA_HALF * 2.0, 500.0),
        Rect2(-ARENA_HALF, -200.0, 64.0, 800.0),
        Rect2(ARENA_HALF - 64.0, -200.0, 64.0, 800.0),
        Rect2(-720.0, 20.0, 1440.0, 60.0),
        Rect2(-420.0, 504.0, 250.0, 24.0),
        Rect2(170.0, 504.0, 250.0, 24.0),
    ]


func _populate(parent: Node2D) -> void:
    if _boss_id == "":
        return
    add_sign(parent, Vector2(-700.0, 330.0), ModeManager.boss_name(_boss_id).to_upper(), 30)
    add_sign(parent, Vector2(-700.0, 372.0), _hint_for_checkpoint(0), 18)
    _boss = BossFactory.create(_boss_id, Vector2(0.0, FLOOR_Y))
    if _boss == null:
        return
    parent.add_child(_boss)
    _boss.connect("defeated", _on_boss_defeated)


# ------------------------------------------------------------------ rules of the mode
func level_key() -> String:
    return "boss_rush"


func _uses_save() -> bool:
    return false


func _counts_stats() -> bool:
    return false


func _show_timer() -> bool:
    return true


func _uses_lives() -> bool:
    return true


func _lives_left() -> int:
    return int(_run_view.get("lives", 0))


func _lose_life() -> bool:
    var left := maxi(int(_run_view.get("lives", 0)) - 1, 0)
    _run_view["lives"] = left
    return left <= 0


func _hint_for_checkpoint(_index: int) -> String:
    var hints: Variant = _cfg.get("hints", {})
    if hints is Dictionary:
        return str((hints as Dictionary).get(_boss_id, "Watch the tell, then move."))
    return "Watch the tell, then move."


func _quit_scene() -> String:
    _commit(_boss_index)
    ModeManager.clear_run()
    return ModeManager.SCENE_MODES


func _on_player_died() -> void:
    super._on_player_died()
    _run_view["deaths"] = int(_run_view.get("deaths", 0)) + 1


# ------------------------------------------------------------------ clock
func _total_time() -> float:
    return float(_run_view.get("base_time", 0.0)) + _mode_time


func _process(delta: float) -> void:
    if player != null and not _finished:
        _mode_time += delta
        _run_view["level_time"] = _mode_time
    super._process(delta)
    if _time_label != null:
        _time_label.text = Loc.t("RUSH") + "  " + ModeUI.format_time(_total_time())


# ------------------------------------------------------------------ boss defeated
func _on_boss_defeated(_reward: Dictionary) -> void:
    if _finished:
        return
    _finished = true
    _touch.release_all()
    player.invulnerable = true
    player.play_victory()
    celebrate(player.global_position + Vector2(0.0, -60.0))
    AudioManager.play_sfx("level_complete")
    AudioManager.duck_music(1.4)
    var times: Dictionary = _run_view.get("times", {})
    times[_boss_id] = snappedf(_mode_time, 0.01)
    _run_view["base_time"] = float(_run_view.get("base_time", 0.0)) + _mode_time
    _run_view["level_time"] = 0.0
    get_tree().create_timer(RESULT_DELAY).timeout.connect(_show_defeat_window)


func _boss_reward_line() -> String:
    var rewards: Dictionary = _cfg.get("rewards", {})
    var br: Dictionary = rewards.get("boss", {})
    var coins := int(br.get("coins", 0))
    var xp_gain := int(br.get("xp", 0))
    if ModeManager.pay("rush_boss_" + _boss_id, coins, xp_gain):
        return Loc.t("First time in the rush!   +%d coins   +%d XP") % [coins, xp_gain]
    return ""


func _show_defeat_window() -> void:
    var reward_line := _boss_reward_line()
    var last := _boss_index + 1 >= _boss_total
    var total := float(_run_view.get("base_time", 0.0))
    if last:
        var res := _commit(_boss_total)
        _show_end_window("BOSS RUSH COMPLETE!", res, reward_line)
        return
    var heal := int(_cfg.get("heal_between", 1))
    var max_lives := int(_cfg.get("max_lives", 5))
    var lives_next := mini(int(_run_view.get("lives", 0)) + heal, max_lives)
    var d: Dictionary = ModeUI.open_modal(self, Loc.t("%s DEFEATED!") % Loc.t(ModeManager.boss_name(_boss_id)).to_upper(), 780.0, "GIVE UP", _on_give_up)
    var c: VBoxContainer = d["content"]
    c.add_theme_constant_override("separation", 14)
    c.add_child(UIKit.label(Loc.t("RUSH") + "  " + ModeUI.format_time(total), 52, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER))
    c.add_child(ModeUI.stat_row([
        ["Boss", "%d / %d" % [_boss_index + 1, _boss_total]],
        ["This Boss", ModeUI.format_time(_mode_time)],
        ["Lives", "%d / %d" % [lives_next, max_lives]],
    ]))
    if heal > 0:
        c.add_child(UIKit.label(Loc.t("+%d life for the next boss") % heal, 22, GameData.safe_color(UIKit.C_GREEN), HORIZONTAL_ALIGNMENT_CENTER))
    if reward_line != "":
        c.add_child(UIKit.label(reward_line, 22, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER))
    var next_name := ""
    var order: Array = _run_view.get("order", [])
    if _boss_index + 1 < order.size():
        next_name = ModeManager.boss_name(str(order[_boss_index + 1]))
    var next := UIKit.button(Loc.t("NEXT:") + "  " + Loc.t(next_name).to_upper(), "PrimaryButton", Vector2(0, 72), 26)
    next.pressed.connect(_on_next_boss)
    c.add_child(next)


# ------------------------------------------------------------------ end of the rush
## Adds the run to the records (once). cleared = bosses defeated in this run.
func _commit(cleared: int) -> Dictionary:
    if _committed:
        return _result
    _committed = true
    _result = ModeRecords.submit_boss_rush(cleared, _boss_total, float(_run_view.get("base_time", 0.0)), _run_view.get("times", {}))
    _result["cleared"] = cleared
    _result["clear_reward"] = ""
    if bool(_result.get("completed", false)):
        var rewards: Dictionary = _cfg.get("rewards", {})
        var cr: Dictionary = rewards.get("clear", {})
        var coins := int(cr.get("coins", 0))
        var xp_gain := int(cr.get("xp", 0))
        if ModeManager.pay(str(cr.get("badge", "")), coins, xp_gain):
            _result["clear_reward"] = Loc.t("Boss Rush mastered!   +%d coins   +%d XP") % [coins, xp_gain]
    return _result


func _show_game_over() -> void:
    var res := _commit(_boss_index)
    _show_end_window("RUSH OVER", res, "")


func _show_end_window(title: String, res: Dictionary, reward_line: String) -> void:
    var total := float(_run_view.get("base_time", 0.0))
    if not bool(res.get("completed", false)):
        total += _mode_time
    var d: Dictionary = ModeUI.open_modal(self, title, 800.0, "MODES", _go_modes)
    var c: VBoxContainer = d["content"]
    c.add_theme_constant_override("separation", 14)
    c.add_child(UIKit.label(Loc.t("%d / %d BOSSES") % [int(res.get("cleared", 0)), _boss_total], 48, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER))
    if bool(res.get("record_time", false)):
        c.add_child(UIKit.label("NEW BEST TIME!", 26, GameData.safe_color(UIKit.C_GREEN), HORIZONTAL_ALIGNMENT_CENTER))
    elif bool(res.get("record_cleared", false)):
        c.add_child(UIKit.label("NEW RECORD: most bosses defeated!", 26, GameData.safe_color(UIKit.C_GREEN), HORIZONTAL_ALIGNMENT_CENTER))
    c.add_child(ModeUI.stat_row([
        ["Time", ModeUI.format_time(total)],
        ["Deaths", str(int(_run_view.get("deaths", 0)))],
        ["Best Run", "%d / %d" % [int(ModeRecords.boss_rush_stats().get("best_cleared", 0)), _boss_total]],
    ]))
    if reward_line != "":
        c.add_child(UIKit.label(reward_line, 22, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER))
    if str(res.get("clear_reward", "")) != "":
        c.add_child(UIKit.label(str(res["clear_reward"]), 24, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER))
    var again := UIKit.button("TRY AGAIN", "PrimaryButton", Vector2(0, 68), 26)
    again.pressed.connect(_on_try_again)
    c.add_child(again)


func _on_next_boss() -> void:
    get_tree().paused = false
    ModeManager.advance_boss_rush()


func _on_try_again() -> void:
    get_tree().paused = false
    ModeManager.start_boss_rush()


func _on_give_up() -> void:
    _commit(_boss_index + 1)
    get_tree().paused = false
    ModeManager.clear_run()
    SceneManager.change_scene(ModeManager.SCENE_MODES)


func _go_modes() -> void:
    get_tree().paused = false
    ModeManager.clear_run()
    SceneManager.change_scene(ModeManager.SCENE_MODES)
