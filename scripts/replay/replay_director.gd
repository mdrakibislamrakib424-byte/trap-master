extends Node
## Phase 15 inside a real level. One director per level:
##   15.1  records every attempt (start -> death or exit) 30 times a second
##   15.2  shows the BEST run and the LAST attempt as ghosts
##   15.4  remembers where the player died and draws skulls there
##   15.5  hands the comparison "this run / best run" to the result screen
## The level creates it (level_base.gd, only for levels that return a number from
## _replay_level()). It listens to the player's `died` and `respawned` signals, so it needs no
## other change in the level code.

const ReplayData = preload("res://scripts/replay/replay_data.gd")
const ReplayStore = preload("res://scripts/replay/replay_store.gd")
const GhostActor = preload("res://scripts/replay/ghost_actor.gd")
const DeathMarks = preload("res://scripts/replay/death_marks.gd")

const BEST_TINT := Color(1.0, 0.82, 0.3, 0.55)
const LAST_TINT := Color(0.55, 0.8, 1.0, 0.5)
const MIN_KEEP_SECONDS := 0.5       # an attempt shorter than this is not kept
const MAX_CATCH_UP := 4             # samples taken in one physics frame at most

# live comparison with the best run (15.5)
const COMPARE_INTERVAL := 0.1       # seconds between two updates of the label
const MATCH_BACK := 15              # the best run is searched from 15 samples back ...
const MATCH_AHEAD := 90             # ... to 90 samples ahead (3 seconds) of the last match
const MATCH_MAX_DIST := 200.0       # px; further away than this the player is off the best route
const MATCH_TIE := 8.0              # px; positions this close to the nearest one count as equal
const MATCH_LOST_UPDATES := 10      # after this many updates (1 s) off the route the whole best run is searched
const AHEAD_COLOUR := Color("5ee08a")
const BEHIND_COLOUR := Color("ff6b6b")

var level := 0

var _player = null                  # the Player node
var _world: Node2D = null           # ghosts and skulls are drawn inside the world
var _rec = null                     # ReplayData of the attempt that is running
var _clock := 0.0                   # seconds since the attempt started
var _active := false                # an attempt is being recorded
var _fingerprint := 0
var _best = null                    # ReplayData of the best run (or null)
var _last = null                    # ReplayData of the last attempt (or null)
var _best_actor: Node2D = null
var _last_actor: Node2D = null
var _marks: Node2D = null
var _deaths: Dictionary = {}        # death map data of this level (replay_store.gd)
var _hud_box: Control = null        # HUD column that gets the comparison label
var _time_label: Control = null     # the label shows only while the time of the level is shown
var _cmp_label: Label = null
var _cmp_index := 0                 # sample of the best run that matches the player's place
var _cmp_timer := 0.0
var _cmp_delta := 0.0               # seconds; negative = ahead of the best run
var _cmp_valid := false             # the player is on the route of the best run
var _cmp_miss := 0                  # updates in a row without a match


func configure(player_node: Node, world_node: Node2D, level_number: int, hud_box: Control = null, time_label: Control = null) -> void:
    _player = player_node
    _world = world_node
    level = level_number
    _hud_box = hud_box
    _time_label = time_label


func _ready() -> void:
    _fingerprint = ReplayStore.fingerprint(level)
    _best = ReplayStore.load_run(level, ReplayStore.KIND_BEST)
    _last = ReplayStore.load_run(level, ReplayStore.KIND_LAST)
    _deaths = ReplayStore.load_deaths(level)
    _marks = DeathMarks.new()
    _world.add_child(_marks)
    _marks.set_spots(ReplayStore.hot_spots(_deaths))
    _build_compare_label()
    _refresh_ghosts()
    _player.died.connect(_on_player_died)
    _player.respawned.connect(_on_player_respawned)
    _begin_attempt()


# ------------------------------------------------------------------ 15.1 recording
func _begin_attempt() -> void:
    _rec = ReplayData.new()
    _rec.level = level
    _rec.fingerprint = _fingerprint
    _rec.character = GameData.selected_character
    _rec.skin = GameData.selected_skin(GameData.selected_character)
    _rec.created = int(Time.get_unix_time_from_system())
    _clock = 0.0
    _active = true
    _cmp_index = 0
    _cmp_miss = 0
    _cmp_timer = 0.0
    _sample()
    _sync_ghosts()
    _update_compare()


func _sample() -> void:
    _rec.add_sample(_player.global_position, _player.replay_anim(), _player.facing_dir(), _player.gravity_scale < 0.0)


func _physics_process(delta: float) -> void:
    if not _active:
        return
    _clock += delta
    var taken := 0
    while float(_rec.count()) * ReplayData.SAMPLE_DT <= _clock and taken < MAX_CATCH_UP and not _rec.is_full():
        _sample()
        taken += 1
    _sync_ghosts()
    _cmp_timer += delta
    if _cmp_timer >= COMPARE_INTERVAL:
        _cmp_timer = 0.0
        _update_compare()


func _on_player_respawned() -> void:
    # a new attempt starts. An attempt that was cut off by RESTART is thrown away.
    _begin_attempt()


func _on_player_died() -> void:
    if not _active:
        return
    _sample()                                    # last sample: the pose of the death
    _active = false
    _show_compare(false)
    _rec.result = ReplayData.RESULT_DIED
    _rec.cause = str(_player.last_death_cause)
    _rec.duration = _rec.end_time()
    _note_death(_player.global_position, _rec.cause)
    if _rec.is_valid() and _rec.duration >= MIN_KEEP_SECONDS and not _rec.is_full():
        if ReplayStore.save_run(_rec, ReplayStore.KIND_LAST):
            _last = _rec
            _refresh_ghosts()


## The level was finished. `official_time` is the time of the result screen, `deaths` the number
## of deaths before this run. Returns the comparison for the result screen (15.5):
##   had_best, best_time, best_deaths   the best run BEFORE this one
##   new_best                           this run is the new best run
##   saved                              the run could be stored
func finish_level(official_time: float, deaths: int) -> Dictionary:
    var info := {"had_best": false, "best_time": 0.0, "best_deaths": 0, "new_best": false, "saved": false}
    var before := ReplayStore.meta(level, ReplayStore.KIND_BEST)
    if not before.is_empty():
        info["had_best"] = true
        info["best_time"] = float(before.get("time", 0.0))
        info["best_deaths"] = int(before.get("deaths", 0))
    if not _active or _rec == null:
        return info
    _sample()
    _active = false
    _show_compare(false)
    _rec.result = ReplayData.RESULT_FINISHED
    _rec.cause = ""
    _rec.time = official_time
    _rec.deaths = deaths
    _rec.duration = _rec.end_time()
    if not _rec.is_valid() or _rec.is_full():
        return info
    if not ReplayStore.save_run(_rec, ReplayStore.KIND_LAST):
        return info
    info["saved"] = true
    _last = _rec
    if before.is_empty() or official_time < float(before.get("time", 0.0)):
        if ReplayStore.save_run(_rec, ReplayStore.KIND_BEST):
            _best = _rec
            info["new_best"] = true
    _refresh_ghosts()
    return info


# ------------------------------------------------------------------ 15.2 ghosts
func _refresh_ghosts() -> void:
    if _best_actor != null:
        _best_actor.queue_free()
        _best_actor = null
    if _last_actor != null:
        _last_actor.queue_free()
        _last_actor = null
    if _best != null:
        _best_actor = GhostActor.new()
        _best_actor.setup(_best, "BEST  " + GameData.format_time(float(_best.time)), BEST_TINT)
        _world.add_child(_best_actor)
    if _last != null and not _last.same_run_as(_best):       # the best run is not drawn twice
        _last_actor = GhostActor.new()
        _last_actor.setup(_last, "LAST", LAST_TINT)
        _world.add_child(_last_actor)
    _apply_mode()
    _sync_ghosts()


func _sync_ghosts() -> void:
    if _best_actor != null:
        _best_actor.set_time(_clock)
    if _last_actor != null:
        _last_actor.set_time(_clock)


func _apply_mode() -> void:
    var mode := GameData.ghost_mode
    if _best_actor != null:
        _best_actor.enabled = mode == GameData.GHOST_BEST or mode == GameData.GHOST_BOTH
    if _last_actor != null:
        _last_actor.enabled = mode == GameData.GHOST_LAST or mode == GameData.GHOST_BOTH
    if _marks != null:
        _marks.apply_setting()


## Pause menu button: OFF -> BEST -> LAST -> BOTH -> OFF. Returns the new mode.
func cycle_ghost_mode() -> int:
    GameData.ghost_mode = (GameData.ghost_mode + 1) % GameData.GHOST_NAMES.size()
    GameData.save_data()
    _apply_mode()
    _sync_ghosts()
    return GameData.ghost_mode


func toggle_marks() -> bool:
    GameData.death_marks = not GameData.death_marks
    GameData.save_data()
    _apply_mode()
    return GameData.death_marks


# ------------------------------------------------------------------ 15.5 live comparison
func _build_compare_label() -> void:
    if _hud_box == null:
        return
    _cmp_label = Label.new()
    _cmp_label.add_theme_font_size_override("font_size", 20)
    _cmp_label.add_theme_constant_override("outline_size", 5)
    _cmp_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
    _cmp_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _cmp_label.visible = false
    _hud_box.add_child(_cmp_label)
    if _time_label != null and _time_label.get_parent() == _hud_box:     # right below the time
        _hud_box.move_child(_cmp_label, _time_label.get_index() + 1)


## Where would the best run have been at the player's place, and how much earlier or later was
## that? The best run is followed with a moving window, so a route that crosses itself (mazes,
## backtracking) does not jump to the wrong part. While the player stands still and the best run
## did too, the match stays at the same second and the difference does not grow.
func _update_compare() -> void:
    if _best == null or not _active:
        _cmp_valid = false
        _show_compare(false)
        return
    var n: int = _best.count()
    var pos: Vector2 = _player.global_position
    var lo := maxi(0, _cmp_index - MATCH_BACK)
    var hi := mini(n - 1, _cmp_index + MATCH_AHEAD)
    if _cmp_miss >= MATCH_LOST_UPDATES:      # off the route for a second: look at the whole best run
        lo = 0
        hi = n - 1
    var nearest := INF
    for i in range(lo, hi + 1):
        nearest = minf(nearest, pos.distance_to(Vector2(float(_best.xs[i]), float(_best.ys[i]))))
    if nearest <= MATCH_MAX_DIST:
        var expected := _clock / ReplayData.SAMPLE_DT
        var pick := -1
        var pick_gap := INF
        for i in range(lo, hi + 1):
            if pos.distance_to(Vector2(float(_best.xs[i]), float(_best.ys[i]))) <= nearest + MATCH_TIE:
                var gap := absf(float(i) - expected)
                if gap < pick_gap:
                    pick_gap = gap
                    pick = i
        _cmp_index = pick
        _cmp_miss = 0
    else:
        _cmp_miss += 1
    _cmp_valid = nearest <= MATCH_MAX_DIST
    # when the player is far off the best route the last difference is kept (and shown dimmed)
    _cmp_delta = _clock - float(_cmp_index) * ReplayData.SAMPLE_DT
    _show_compare(true)


func _show_compare(on: bool) -> void:
    if _cmp_label == null:
        return
    if on and _best != null:                 # the text is always kept up to date
        var d := _cmp_delta
        var ahead := d < -0.05
        var sign_text := "-" if ahead else "+"
        _cmp_label.text = "%s  %s%.1fs" % [Loc.t("BEST"), sign_text, absf(d)]
        var colour := GameData.safe_color(AHEAD_COLOUR) if ahead else GameData.danger_color(BEHIND_COLOUR)
        colour.a = 1.0 if _cmp_valid else 0.5
        _cmp_label.add_theme_color_override("font_color", colour)
    # shown only while the time of the level is shown (not in the maze levels) and if switched on
    var wanted := on and _best != null and GameData.live_compare
    if wanted and _time_label != null:
        wanted = _time_label.is_visible_in_tree()
    _cmp_label.visible = wanted


## Text of the comparison label (used by the smoke test).
func compare_text() -> String:
    return _cmp_label.text if _cmp_label != null else ""


# ------------------------------------------------------------------ 15.4 death locations
func _note_death(pos: Vector2, cause: String) -> void:
    # a fall is marked at the edge of the pit, not far below the level
    var spot := pos
    spot.y = clampf(pos.y, float(_player.kill_top) + 340.0, float(_player.kill_y) - 30.0)
    ReplayStore.record_death(_deaths, spot, cause)
    ReplayStore.save_deaths(level, _deaths)
    _marks.set_spots(ReplayStore.hot_spots(_deaths))
    _marks.pulse(spot)


## Facts about the deaths in this level for the result screen:
## {total, cause (trap id or ""), cause_deaths, worst_spot_deaths}
func death_summary() -> Dictionary:
    var top := ReplayStore.top_cause(_deaths)
    var spots := ReplayStore.hot_spots(_deaths)
    return {
        "total": int(_deaths.get("total", 0)),
        "cause": str(top[0]) if not top.is_empty() else "",
        "cause_deaths": int(top[1]) if not top.is_empty() else 0,
        "worst_spot_deaths": int((spots[0] as Dictionary)["count"]) if not spots.is_empty() else 0,
    }
