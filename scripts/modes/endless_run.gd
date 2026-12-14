extends "res://scripts/levels/level_base.gd"
## Phase 14: Endless mode. The course is built in front of the player from the sections of
## data/endless_chunks.json while he runs, and thrown away behind him, so a run can be as long
## as the player survives without the game getting slower.
##   - the same seed always builds the same course (the seed is shown at the end of a run)
##   - one more tier of sections becomes possible every few sections: harder the further you go
##   - 3 lives, a checkpoint every few sections, +1 life at every new checkpoint
##   - the score is the distance in metres; every run is added to the records
## Nothing of the Adventure save is touched.

const ModeManager = preload("res://scripts/modes/mode_manager.gd")
const ModeRecords = preload("res://scripts/modes/mode_records.gd")
const ModeUI = preload("res://scripts/modes/mode_ui.gd")
const EndlessChunks = preload("res://scripts/modes/endless_chunks.gd")

const FLOOR_Y := 600.0
const WORLD_LEFT := -448.0
const WORLD_WIDTH := 4000000.0     # far more than anybody can run
const EDGE_OVERLAP := 12.0         # floors of two sections overlap, so no seam can catch the player
const PRUNE_INTERVAL := 0.5
const MAX_BUILD_PER_FRAME := 12

var _cfg: Dictionary = {}
var _seed: int = 1
var _rng := RandomNumberGenerator.new()
var _world_choice: int = 1
var _lives: int = 3
var _max_lives: int = 5

var _chunks: Array = []              # [{"node", "x0", "x1", "n"}], oldest first; n = number of the section (0 = start / rest)
var _next_x: float = 0.0
var _generated: int = 0              # sections built so far
var _challenges: int = 0             # obstacle sections built so far
var _since_rest: int = 0
var _recent: Array = []
var _cp_root: Node2D = null
var _back_wall: StaticBody2D = null
var _prune_timer: float = 0.0

var _start_x: float = 60.0
var _meters: int = 0
var _sections: int = 0
var _best_before: int = 0
var _mode_time: float = 0.0
var _dist_label: Label = null
var _shown_meters: int = -1
var _committed: bool = false
var _result: Dictionary = {}


func _ready() -> void:
    if not ModeManager.has_run(ModeManager.ENDLESS):
        ModeManager.prepare_endless(0)          # opened without a run (developer test)
    _cfg = ModeManager.config("endless")
    _seed = int(ModeManager.run_state().get("seed", 1))
    _rng.seed = _seed
    _max_lives = clampi(int(_cfg.get("max_lives", 5)), 1, GameData.MAX_LIVES)
    _lives = clampi(int(_cfg.get("start_lives", 3)), 1, _max_lives)
    _best_before = int(ModeRecords.endless_stats().get("best_distance", 0))
    _world_choice = _pick_world()
    super._ready()
    _start_x = player.global_position.x
    _build_distance_label()
    _show_banner("ENDLESS", Loc.t("Run right!   Seed %d") % _seed)


## The look of the course: one of the worlds the player has opened, chosen by the seed.
func _pick_world() -> int:
    var opened: Array = []
    for w in GameData.worlds:
        var wd: Dictionary = w
        if GameData.is_world_unlocked(int(wd.get("id", 0))):
            opened.append(int(wd.get("id", 1)))
    if opened.is_empty():
        return 1
    return int(opened[_seed % opened.size()])


# ------------------------------------------------------------------ rules of the mode
func _world_id() -> int:
    return _world_choice


func _world_rect() -> Rect2:
    return Rect2(WORLD_LEFT, -896.0, WORLD_WIDTH, 2048.0)


func _spawn_point() -> Vector2:
    return Vector2(60.0, FLOOR_Y)


func _kill_y() -> float:
    return 1000.0


func _blocks() -> Array:
    return []          # the sections add their own blocks


func level_key() -> String:
    return "endless"


func _uses_save() -> bool:
    return false


func _counts_stats() -> bool:
    return false


func _show_timer() -> bool:
    return true


func _uses_lives() -> bool:
    return true


func _lives_left() -> int:
    return _lives


func _lose_life() -> bool:
    _lives = maxi(_lives - 1, 0)
    return _lives <= 0


func _hint_for_checkpoint(_index: int) -> String:
    return "Every trap has a fair answer. Watch it once, then go."


func _quit_scene() -> String:
    _commit()
    ModeManager.clear_run()
    return ModeManager.SCENE_MODES


# ------------------------------------------------------------------ building the course
func _populate(parent: Node2D) -> void:
    _cp_root = Node2D.new()
    _cp_root.name = "Checkpoints"
    parent.add_child(_cp_root)

    # nobody walks back into the part of the course that was thrown away
    _back_wall = StaticBody2D.new()
    _back_wall.name = "BackWall"
    var cs := CollisionShape2D.new()
    var shape := RectangleShape2D.new()
    shape.size = Vector2(64.0, 3000.0)
    cs.shape = shape
    _back_wall.add_child(cs)
    _back_wall.position = Vector2(-32.0, 0.0)
    parent.add_child(_back_wall)

    _ensure_ahead(_spawn_point().x)


func _ensure_ahead(from_x: float) -> void:
    var ahead := float(_cfg.get("ahead_px", 3400))
    var built := 0
    while _next_x < from_x + ahead and built < MAX_BUILD_PER_FRAME:
        _generate_next()
        built += 1


func _generate_next() -> void:
    var def: Dictionary = {}
    var number := 0
    if _generated == 0:
        def = EndlessChunks.start_chunk()
    elif _since_rest >= int(_cfg.get("checkpoint_every", 4)):
        def = EndlessChunks.rest_chunk()
        _since_rest = 0
    else:
        var cap := EndlessChunks.tier_cap(_challenges, int(_cfg.get("ramp_sections", 5)))
        def = EndlessChunks.pick(_rng, cap, _recent)
        _challenges += 1
        _since_rest += 1
        number = _challenges
        _recent.append(str(def.get("id", "")))
        _recent.append("family:" + str(def.get("family", "")))
        while _recent.size() > 6:
            _recent.pop_front()
    _build_chunk(def, _next_x, number)
    _next_x += maxf(float(def.get("width", 1000.0)), 400.0)
    _generated += 1


func _list_of(def: Dictionary, key: String) -> Array:
    var v: Variant = def.get(key, [])
    if v is Array:
        return v
    return []


func _vec(value: Variant, x0: float) -> Vector2:
    if value is Array and (value as Array).size() >= 2:
        return Vector2(x0 + float(value[0]), float(value[1]))
    return Vector2(x0, FLOOR_Y)


func _build_chunk(def: Dictionary, x0: float, number: int) -> void:
    var width := maxf(float(def.get("width", 1000.0)), 400.0)
    var holder := Node2D.new()
    holder.name = "Section%d" % _generated
    world.add_child(holder)

    for b in _list_of(def, "blocks"):
        if b is Array and (b as Array).size() >= 4:
            var rect := Rect2(x0 + float(b[0]), float(b[1]), float(b[2]), float(b[3]))
            if float(b[0]) <= 0.0:
                rect.position.x -= EDGE_OVERLAP
                rect.size.x += EDGE_OVERLAP
            if float(b[0]) + float(b[2]) >= width - 0.5:
                rect.size.x += EDGE_OVERLAP
            add_block(holder, rect)
    for sp in _list_of(def, "spikes"):
        if sp is Array and (sp as Array).size() >= 3:
            var down := (sp as Array).size() > 3 and str(sp[3]) == "down"
            add_spikes(holder, Vector2(x0 + float(sp[0]), float(sp[1])), int(sp[2]), down)
    for t in _list_of(def, "traps"):
        if t is Dictionary:
            _add_trap(holder, t, x0)
    for e in _list_of(def, "enemies"):
        if e is Dictionary:
            _add_enemy(holder, e, x0)
    for s in _list_of(def, "signs"):
        if s is Array and (s as Array).size() >= 3:
            var size := int(s[3]) if (s as Array).size() > 3 else 22
            add_sign(holder, Vector2(x0 + float(s[0]), float(s[1])), str(s[2]), size)
    var cp: Variant = def.get("checkpoint", null)
    if cp is Array and (cp as Array).size() >= 2:
        add_checkpoint(_cp_root, _vec(cp, x0))
    _chunks.append({"node": holder, "x0": x0, "x1": x0 + width, "n": number})


func _add_trap(holder: Node2D, t: Dictionary, x0: float) -> void:
    var params: Dictionary = {}
    var pp: Variant = t.get("params", {})
    if pp is Dictionary:
        params = (pp as Dictionary).duplicate()
    # traps that draw blocks use the colours of the world, like in the real levels
    if not params.has("fill"):
        params["fill"] = str(_theme.get("block_fill", "#1b1d3a"))
    if not params.has("top"):
        params["top"] = str(_theme.get("block_top", "#4a4f9c"))
    params["world"] = _world_id()
    var trap: Node2D = TrapFactory.create(str(t.get("type", "")), _vec(t.get("pos"), x0), params)
    if trap != null:
        holder.add_child(trap)


func _add_enemy(holder: Node2D, e: Dictionary, x0: float) -> void:
    var params: Dictionary = {}
    var ep: Variant = e.get("params", {})
    if ep is Dictionary:
        params = ep
    var enemy: Node2D = EnemyFactory.create(str(e.get("type", "")), _vec(e.get("pos"), x0), params)
    if enemy != null:
        holder.add_child(enemy)


## Throws away the sections far behind both the player and his respawn point.
func _prune() -> void:
    var behind := float(_cfg.get("behind_px", 1700))
    var limit := minf(player.global_position.x, player.spawn_position.x) - behind
    while _chunks.size() > 3:
        var first: Dictionary = _chunks[0]
        if float(first["x1"]) >= limit:
            break
        (first["node"] as Node2D).queue_free()
        _chunks.pop_front()
    if not _chunks.is_empty():
        _back_wall.position.x = float((_chunks[0] as Dictionary)["x0"]) - 32.0


# ------------------------------------------------------------------ every frame
func _process(delta: float) -> void:
    super._process(delta)
    if player == null:
        return
    if not _finished:
        _mode_time += delta
    var px := player.global_position.x
    _ensure_ahead(px)
    _prune_timer -= delta
    if _prune_timer <= 0.0:
        _prune_timer = PRUNE_INTERVAL
        _prune()
    var m := int((px - _start_x) / maxf(float(_cfg.get("px_per_meter", 50)), 1.0))
    if m > _meters:
        _meters = m
        _refresh_distance()
    for c in _chunks:
        var cd: Dictionary = c
        if int(cd["n"]) > _sections and px > float(cd["x1"]):
            _sections = int(cd["n"])
    if _time_label != null:
        _time_label.text = Loc.t("TIME") + "  " + ModeUI.format_time(_mode_time)


func _build_distance_label() -> void:
    if _hud_left == null:
        return
    _dist_label = UIKit.outlined(UIKit.label("", 22, UIKit.C_GOLD), 5)
    _hud_left.add_child(_dist_label)
    _refresh_distance()


func _refresh_distance() -> void:
    if _dist_label == null or _meters == _shown_meters:
        return
    _shown_meters = _meters
    _dist_label.text = Loc.t("DISTANCE  %d m      BEST  %d m") % [_meters, maxi(_meters, _best_before)]


# ------------------------------------------------------------------ checkpoints and lives
func _on_checkpoint_touched(cp: Area2D) -> void:
    var fresh: bool = cp.index > _current_cp
    super._on_checkpoint_touched(cp)
    if fresh:
        _lives = mini(_lives + 1, _max_lives)
        _update_hud()
        _show_banner("CHECKPOINT!", Loc.t("+1 life      %d m") % _meters)


func _restart_level() -> void:
    _resume()
    _commit()
    ModeManager.start_endless(0)


# ------------------------------------------------------------------ end of a run
## Adds the run to the records (once) and pays the distance rewards.
func _commit() -> Dictionary:
    if _committed:
        return _result
    _committed = true
    _result = ModeRecords.submit_endless(_meters, _sections, _seed)
    var lines: Array = []
    var rewards: Variant = _cfg.get("rewards", [])
    if rewards is Array:
        for r in rewards:
            var rd: Dictionary = r
            if _meters >= int(rd.get("meters", 0)):
                var coins := int(rd.get("coins", 0))
                var xp_gain := int(rd.get("xp", 0))
                if ModeManager.pay(str(rd.get("badge", "")), coins, xp_gain):
                    lines.append(Loc.t("%d m reached!   +%d coins   +%d XP") % [int(rd.get("meters", 0)), coins, xp_gain])
    _result["rewards"] = lines
    return _result


func _show_game_over() -> void:
    var res := _commit()
    var d: Dictionary = ModeUI.open_modal(self, "RUN OVER", 780.0, "MODES", _go_modes)
    var c: VBoxContainer = d["content"]
    c.add_theme_constant_override("separation", 14)
    c.add_child(UIKit.label("%d m" % _meters, 64, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER))
    if bool(res.get("record", false)):
        var line := Loc.t("NEW RECORD!")
        if int(res.get("old", 0)) > 0:
            line += "   " + Loc.t("(before: %d m)") % int(res.get("old", 0))
        c.add_child(UIKit.label(line, 26, GameData.safe_color(UIKit.C_GREEN), HORIZONTAL_ALIGNMENT_CENTER))
    else:
        c.add_child(UIKit.label(Loc.t("Best: %d m") % _best_before, 24, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER))
    c.add_child(ModeUI.stat_row([["Sections", str(_sections)], ["Time", ModeUI.format_time(_mode_time)], ["Deaths", str(_deaths)]]))
    for line in _list_of(res, "rewards"):
        c.add_child(UIKit.label(str(line), 22, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER))
    c.add_child(UIKit.label(Loc.t("Seed %d") % _seed, 18, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER))
    var again := UIKit.button("TRY AGAIN", "PrimaryButton", Vector2(0, 68), 26)
    again.pressed.connect(_on_try_again)
    c.add_child(again)


func _on_try_again() -> void:
    get_tree().paused = false
    ModeManager.start_endless(0)


func _go_modes() -> void:
    get_tree().paused = false
    ModeManager.clear_run()
    SceneManager.change_scene(ModeManager.SCENE_MODES)
