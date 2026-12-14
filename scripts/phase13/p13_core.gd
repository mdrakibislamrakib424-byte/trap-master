extends Node
## Phase 13 core (autoload "Phase13"): XP and player level, coins, achievements, badges, costume
## rewards, Daily Challenge, Weekly Special Level, limited-time events and the daily login reward.
##
## Phase 13 lives in its own files and its own save file (user://trap_master_phase13.json).
## It does not edit any older script: it listens to the game (player signals, the exit door, the
## save signal of GameData) and adds its own buttons to the main menu while the menu is open.
## Rewards that change coins, XP, badges and costumes go through GameData, so every other screen
## (characters, statistics, ...) shows them without any extra work.

const P13Data = preload("res://scripts/phase13/p13_data.gd")
const P13Clock = preload("res://scripts/phase13/p13_clock.gd")
const P13Toast = preload("res://scripts/phase13/p13_toast.gd")
const Characters = preload("res://scripts/characters/characters.gd")
const LevelCatalog = preload("res://scripts/levels/level_catalog.gd")

signal achievement_unlocked(id: String)
signal player_leveled_up(level: int)
signal state_changed

const SAVE_PATH := "user://trap_master_phase13.json"
const BACKUP_PATH := "user://trap_master_phase13.bak"
const SAVE_VERSION := 1

const SCRIPT_RUNNER := "res://scripts/levels/level_runner.gd"
const SCRIPT_EXIT := "res://scripts/levels/exit_door.gd"
const SCRIPT_SECRET := "res://scripts/levels/secret_pickup.gd"
const SCRIPT_MENU := "res://scripts/main_menu.gd"
const MENU_BAR_SCRIPT := "res://scripts/phase13/p13_menu_bar.gd"
const MODE_RECORDS := "res://scripts/modes/mode_records.gd"
const FINISH_DELAY := 0.15      # lets the level script finish its own saving first

const TIER_COLORS := {
    "bronze": Color("d28b52"),
    "silver": Color("c7ccd9"),
    "gold": Color("ffc857"),
    "diamond": Color("6fd8ff"),
}
const TIER_MARKS := {"bronze": "B", "silver": "S", "gold": "G", "diamond": "D"}
const STAT_LABELS := {
    "levels_cleared": "Levels",
    "best_level": "Level",
    "jumps": "Jumps",
    "dashes": "Dashes",
    "flawless_levels": "Flawless",
    "records_broken": "Records",
    "clutch_finishes": "Last-life wins",
    "bosses_defeated": "Bosses",
    "secrets": "Secrets",
    "deaths": "Deaths",
    "login_streak_max": "Login days",
    "daily_done": "Dailies",
    "weekly_done": "Weeklies",
    "events_done": "Events",
    "player_level": "Player level",
    "shop_purchases": "Purchases",
    "costumes_owned": "Costumes",
}

var state: Dictionary = {}

var _toast: CanvasLayer = null
var _dirty := false              # Phase 13 save file needs writing
var _gd_dirty := false           # GameData (coins, XP, badges, costumes) needs saving
var _scheduled := false
var _busy := false
var _fresh_file := false
var _boss_badges: Array = []
var _skin_meta: Dictionary = {}  # "red:p13_ember" -> {earn, source, price}
var _level_node: Node = null
var _level_info: Dictionary = {}


# ================================================================== start up
func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    _boss_badges = _read_boss_badges()
    _load_state()
    _inject_skins()
    _toast = P13Toast.new()
    add_child(_toast)
    _seed_existing_progress()
    if _fresh_file:
        state["reward_level"] = level_for_xp(GameData.xp)    # no retroactive level-up rewards
    get_tree().node_added.connect(_on_node_added)
    GameData.data_changed.connect(_on_data_changed)
    var timer := Timer.new()
    timer.wait_time = 8.0
    timer.autostart = true
    timer.timeout.connect(_on_timer)
    add_child(timer)
    _schedule_process()


func _notification(what: int) -> void:
    if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
        _flush()


func _fresh_state() -> Dictionary:
    return {
        "version": SAVE_VERSION,
        "stats": {
            "levels_finished": 0, "records_broken": 0,
            "clutch_finishes": 0, "daily_done": 0, "weekly_done": 0, "events_done": 0,
            "shop_purchases": 0, "login_days": 0, "login_streak_max": 0,
        },
        "cleared": [],
        "flawless": [],
        "secrets_paid": [],
        "achievements": {},
        "reward_level": 1,
        "bonus": [],
        "login": {"last_claim_day": -1, "streak": 0},
        "daily": {"day": -1, "level": 0, "obj": "", "done": false, "streak": 0, "last_done_day": -1},
        "weekly": {"week": -1, "level": 0, "done": false, "skin": ""},
        "events": {},
        "repeat_xp": {"day": -1, "xp": 0},
    }


func _read_boss_badges() -> Array:
    var out: Array = []
    var path := "res://data/bosses.json"
    if FileAccess.file_exists(path):
        var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
        if parsed is Dictionary:
            var list: Variant = (parsed as Dictionary).get("bosses", [])
            if list is Array:
                for b in list:
                    if not (b is Dictionary):
                        continue
                    var defaults: Variant = (b as Dictionary).get("defaults", {})
                    if not (defaults is Dictionary):
                        continue
                    var rw: Variant = (defaults as Dictionary).get("reward", {})
                    if rw is Dictionary:
                        var badge := str((rw as Dictionary).get("badge", ""))
                        if badge != "" and not out.has(badge):
                            out.append(badge)
    if out.is_empty():
        out = ["forest_guardian", "desert_king", "lava_slayer", "ice_breaker", "devil_slayer"]
    return out


# ================================================================== save / load
func _load_state() -> void:
    state = _fresh_state()
    var loaded := _read_json(SAVE_PATH)
    if loaded.is_empty():
        loaded = _read_json(BACKUP_PATH)
    if loaded.is_empty():
        _fresh_file = true
        return
    _merge_into(state, loaded)
    _normalise(state)


func _read_json(path: String) -> Dictionary:
    if not FileAccess.file_exists(path):
        return {}
    var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
    if parsed is Dictionary:
        return parsed
    push_warning("Phase 13 save file %s is damaged" % path)
    return {}


## Copies values from `over` into `base`, keeping the shape of `base` (unknown keys are dropped,
## wrong types are ignored). Empty dictionaries in `base` are free-form maps and copied whole.
func _merge_into(base: Dictionary, over: Dictionary) -> void:
    for key in over:
        if not base.has(key):
            continue
        var b: Variant = base[key]
        var o: Variant = over[key]
        if b is Dictionary and o is Dictionary:
            if (b as Dictionary).is_empty():
                base[key] = o
            else:
                _merge_into(b, o)
        elif typeof(b) == TYPE_INT and (typeof(o) == TYPE_FLOAT or typeof(o) == TYPE_INT):
            base[key] = int(o)
        elif typeof(b) == typeof(o):
            base[key] = o


## JSON turns every number into a float: put integers and integer lists back.
func _normalise(s: Dictionary) -> void:
    for key in ["cleared", "flawless", "secrets_paid"]:
        var fixed: Array = []
        for v in (s[key] as Array):
            fixed.append(int(v))
        s[key] = fixed
    var weekdays_ok: Array = []
    for v in (s["bonus"] as Array):
        weekdays_ok.append(str(v))
    s["bonus"] = weekdays_ok


func _save_state() -> void:
    _dirty = false
    var tmp := SAVE_PATH + ".tmp"
    var f := FileAccess.open(tmp, FileAccess.WRITE)
    if f == null:
        push_error("Phase 13: cannot write save file: %s" % error_string(FileAccess.get_open_error()))
        _dirty = true
        return
    f.store_string(JSON.stringify(state, "  "))
    f.close()
    if FileAccess.file_exists(SAVE_PATH):
        DirAccess.copy_absolute(SAVE_PATH, BACKUP_PATH)
        DirAccess.remove_absolute(SAVE_PATH)
    DirAccess.rename_absolute(tmp, SAVE_PATH)


func _flush() -> void:
    if _dirty:
        _save_state()


## Every few seconds: write the save file and look for new achievements (the Phase 14 mode
## records are kept in their own file and do not announce changes).
func _on_timer() -> void:
    _flush()
    _schedule_process()


## For the Phase 12 backup / restore: include this in the backup file and give it back to import_state.
func export_state() -> Dictionary:
    return state.duplicate(true)


func import_state(data: Dictionary) -> void:
    var fresh := _fresh_state()
    _merge_into(fresh, data)
    _normalise(fresh)
    state = fresh
    _dirty = true
    _save_state()
    _schedule_process()
    state_changed.emit()


## Used by the Phase 12 backup / restore. A backup made before Phase 13 has no state: then the
## rewards start fresh from the restored game data, without paying old level-ups again.
func import_from_backup(data: Dictionary) -> void:
    if data.is_empty():
        state = _fresh_state()
        _seed_existing_progress()
        state["reward_level"] = level_for_xp(GameData.xp)
        _dirty = true
        _save_state()
        _schedule_process()
        state_changed.emit()
    else:
        import_state(data)


func _reset_state() -> void:
    state = _fresh_state()
    state["reward_level"] = 1
    _seed_existing_progress()
    _dirty = true
    _save_state()
    state_changed.emit()


## An achievement whose badge ("ach_<id>") is already in the game save was paid before - for
## example when the Phase 13 file is missing or the backup is older. It counts as unlocked and is
## NOT paid again.
func _sync_badges() -> void:
    var got: Dictionary = state["achievements"]
    for a in achievements():
        var ad: Dictionary = a
        var id := str(ad.get("id", ""))
        if id != "" and not got.has(id) and GameData.badges.has("ach_" + id):
            got[id] = int(Time.get_unix_time_from_system())
            _dirty = true


## Progress made before Phase 13 existed counts as "already cleared", so old saves are not
## paid first-clear rewards again.
func _seed_existing_progress() -> void:
    var cleared: Array = state["cleared"]
    for n in GameData.completed_levels:
        if not _has_int(cleared, int(n)):
            cleared.append(int(n))
    for n in range(1, GameData.best_level + 1):
        if not _has_int(cleared, n):
            cleared.append(n)
    var paid: Array = state["secrets_paid"]
    for k in GameData.secrets_found:
        var n2 := int(str(k))
        if not _has_int(paid, n2):
            paid.append(n2)
    _sync_badges()


func _has_int(list: Array, value: int) -> bool:
    for v in list:
        if int(v) == value:
            return true
    return false


## True after "Reset progress" in the settings: the game data is empty but Phase 13 still has progress.
func _looks_reset() -> bool:
    if GameData.xp != 0 or GameData.coins != 0 or GameData.best_level != 0:
        return false
    if not GameData.badges.is_empty() or not GameData.secrets_found.is_empty() or not GameData.owned.is_empty():
        return false
    var st: Dictionary = state["stats"]
    return not (state["achievements"] as Dictionary).is_empty() or int(st["levels_finished"]) > 0


func _on_data_changed() -> void:
    if _busy:
        return
    if _looks_reset():
        _reset_state()
    _schedule_process()


func _schedule_process() -> void:
    if _scheduled:
        return
    _scheduled = true
    process_progress.call_deferred()


# ================================================================== levels and XP
func _prog() -> Dictionary:
    return P13Data.load_file("progression.json")


func max_level() -> int:
    return int(_prog().get("max_level", 30))


## Total XP needed to reach `lv`.
func xp_for_level(lv: int) -> int:
    var curve: Dictionary = _prog().get("xp_curve", {})
    return int(curve.get("base", 50)) * lv * (lv - 1)


func level_for_xp(xp: int) -> int:
    var lv := 1
    while lv < max_level() and xp >= xp_for_level(lv + 1):
        lv += 1
    return lv


func rank_title(lv: int) -> String:
    return Loc.t(_rank_key(lv))


func _rank_key(lv: int) -> String:
    var out := "Rookie"
    for t in P13Data.list("progression.json", "titles"):
        var td: Dictionary = t
        if lv >= int(td.get("level", 1)):
            out = str(td.get("name", out))
    return out


## {level, xp, into, need, ratio, maxed}: where the player stands on the way to the next level.
func level_progress() -> Dictionary:
    var xp := GameData.xp
    var lv := level_for_xp(xp)
    var base := xp_for_level(lv)
    var maxed := lv >= max_level()
    var need := 0
    var ratio := 1.0
    if not maxed:
        need = xp_for_level(lv + 1) - base
        ratio = clampf(float(xp - base) / float(maxi(need, 1)), 0.0, 1.0)
    return {"level": lv, "xp": xp, "into": xp - base, "need": need, "ratio": ratio, "maxed": maxed}


func milestone_for(lv: int) -> Dictionary:
    for m in P13Data.list("progression.json", "milestones"):
        var md: Dictionary = m
        if int(md.get("level", 0)) == lv:
            return md
    return {}


func next_milestone() -> Dictionary:
    var lv := level_for_xp(GameData.xp)
    var best: Dictionary = {}
    for m in P13Data.list("progression.json", "milestones"):
        var md: Dictionary = m
        var at := int(md.get("level", 0))
        if at > lv and (best.is_empty() or at < int(best.get("level", 0))):
            best = md
    return best


func _check_player_level() -> bool:
    var lv := level_for_xp(GameData.xp)
    var paid := int(state["reward_level"])
    if lv <= paid:
        return false
    state["reward_level"] = lv
    _dirty = true
    for n in range(paid + 1, lv + 1):
        _pay_level_up(n)
    return true


func _pay_level_up(lv: int) -> void:
    var cfg: Dictionary = _prog().get("level_up", {})
    var reward: Dictionary = {"coins": int(cfg.get("coins_base", 40)) + int(cfg.get("coins_per_level", 10)) * lv}
    var ms := milestone_for(lv)
    if not ms.is_empty():
        reward["coins"] = int(reward["coins"]) + int(ms.get("coins", 0))
        if ms.has("xp"):
            reward["xp"] = int(ms["xp"])
        for k in ["badge", "skin", "bonus"]:
            if ms.has(k):
                reward[k] = ms[k]
    apply_reward(reward)
    _push_toast("levelup", "LEVEL UP!", Loc.t("LEVEL %d") % lv + "  -  " + rank_title(lv), reward_text(reward))
    player_leveled_up.emit(lv)


# ================================================================== rewards
## Pays a reward {coins, xp, badge, skin, bonus}. Everything goes into GameData, which saves it.
func apply_reward(reward: Dictionary) -> void:
    var coins := int(reward.get("coins", 0))
    var xp := int(reward.get("xp", 0))
    if coins != 0:
        GameData.coins = maxi(0, GameData.coins + coins)
    if xp != 0:
        GameData.xp = maxi(0, GameData.xp + xp)
    var badge := str(reward.get("badge", ""))
    if badge != "" and not GameData.badges.has(badge):
        GameData.badges.append(badge)
    var skin := str(reward.get("skin", ""))
    if skin != "":
        _grant_skin(skin)
    var bonus := str(reward.get("bonus", ""))
    if bonus != "" and not (state["bonus"] as Array).has(bonus):
        (state["bonus"] as Array).append(bonus)
    _gd_dirty = true
    _dirty = true


func add_coins(amount: int) -> void:
    apply_reward({"coins": amount})
    _schedule_process()


func add_xp(amount: int) -> void:
    apply_reward({"xp": amount})
    _schedule_process()


func has_bonus(key: String) -> bool:
    return (state["bonus"] as Array).has(key)


func reward_text(reward: Dictionary) -> String:
    var parts: Array = []
    if int(reward.get("coins", 0)) != 0:
        parts.append(Loc.t("+%d coins") % int(reward["coins"]))
    if int(reward.get("xp", 0)) != 0:
        parts.append(Loc.t("+%d XP") % int(reward["xp"]))
    var skin := str(reward.get("skin", ""))
    if skin != "":
        parts.append(Loc.t("Costume: %s") % Loc.t(str(skin_info(skin).get("name", skin))))
    var bonus := str(reward.get("bonus", ""))
    if bonus == "secret_level":
        parts.append(Loc.t("Secret level unlocked"))
    elif bonus != "":
        parts.append(Loc.t("Bonus unlocked"))
    return "   ".join(parts)


func _grant_skin(key: String) -> void:
    if GameData.owned.has(key):
        return
    GameData.owned.append(key)
    _push_toast("reward", "NEW COSTUME", str(skin_info(key).get("name", key)), str(skin_info(key).get("character", "")))


func _push_toast(kind: String, title: String, item_name: String, detail: String = "") -> void:
    if _toast != null:
        (_toast as Object).call("push", kind, title, item_name, detail)


# ================================================================== costumes
## Adds the Phase 13 costumes (data/phase13/skins.json) to the character list at start-up.
func _inject_skins() -> void:
    var characters: Array = Characters.all()
    for s in P13Data.list("skins.json", "skins"):
        var sd: Dictionary = s
        var cid := str(sd.get("character", ""))
        var sid := str(sd.get("id", ""))
        for c in characters:
            var cd: Dictionary = c
            if str(cd.get("id", "")) != cid:
                continue
            var skins: Array = cd.get("skins", [])
            var exists := false
            for existing in skins:
                if str((existing as Dictionary).get("id", "")) == sid:
                    exists = true
            if not exists:
                skins.append({
                    "id": sid,
                    "name": str(sd.get("name", sid)),
                    "body": str(sd.get("body", "#ffffff")),
                    "accent": str(sd.get("accent", "#000000")),
                    "accessory": str(sd.get("accessory", "none")),
                    "unlock": sd.get("unlock", {"type": "coins", "value": 500}),
                    "p13": true,
                })
            var key := "%s:%s" % [cid, sid]
            var unlock: Dictionary = sd.get("unlock", {})
            _skin_meta[key] = {
                "earn": str(sd.get("earn", "")),
                "source": str(sd.get("source", "shop")),
                "price": int(unlock.get("value", 0)),
            }


## {name, character, price, earn, source} of a costume key "character:skin". Works for the old
## costumes too (they have no earn text).
func skin_info(key: String) -> Dictionary:
    var parts := key.split(":")
    if parts.size() != 2:
        return {"name": key}
    var out: Dictionary = {"name": parts[1], "character": "", "price": 0, "earn": "", "source": ""}
    for c in Characters.all():
        var cd: Dictionary = c
        if str(cd.get("id", "")) != parts[0]:
            continue
        out["character"] = str(cd.get("name", ""))
        for s in cd.get("skins", []):
            var sd: Dictionary = s
            if str(sd.get("id", "")) == parts[1]:
                out["name"] = str(sd.get("name", parts[1]))
                var unlock: Dictionary = sd.get("unlock", {})
                out["price"] = int(unlock.get("value", 0))
    if _skin_meta.has(key):
        var meta: Dictionary = _skin_meta[key]
        out["earn"] = meta["earn"]
        out["source"] = meta["source"]
    return out


## Buys a costume with coins (cosmetic only, no gameplay effect). Returns true if bought.
func buy_skin(key: String, price: int) -> bool:
    if GameData.owned.has(key) or GameData.coins < price:
        return false
    GameData.buy(key, price)
    if not GameData.owned.has(key):
        return false
    var st: Dictionary = state["stats"]
    st["shop_purchases"] = int(st["shop_purchases"]) + 1
    _dirty = true
    _schedule_process()
    return true


# ================================================================== achievements
func achievements() -> Array:
    return P13Data.list("achievements.json", "achievements")


func is_unlocked(id: String) -> bool:
    return (state["achievements"] as Dictionary).has(id)


func unlocked_count() -> int:
    return (state["achievements"] as Dictionary).size()


func tier_color(tier: String) -> Color:
    return TIER_COLORS.get(tier, TIER_COLORS["bronze"])


func tier_mark(tier: String) -> String:
    return str(TIER_MARKS.get(tier, "B"))


## Current value of a counter used by the achievement conditions.
func stat(stat_name: String) -> int:
    var st: Dictionary = state["stats"]
    match stat_name:
        "levels_cleared":
            return maxi(maxi((state["cleared"] as Array).size(), GameData.completed_levels.size()), GameData.best_level)
        "best_level":
            return GameData.best_level
        "flawless_levels":
            return (state["flawless"] as Array).size()
        "bosses_defeated":
            var n := 0
            for b in _boss_badges:
                if GameData.badges.has(b):
                    n += 1
            return n
        "secrets":
            return GameData.secrets_found.size()
        "deaths":
            return GameData.total_deaths
        "jumps":
            return GameData.jump_count      # the Phase 12 counters are saved in every backup
        "dashes":
            return GameData.dash_count
        "player_level":
            return level_for_xp(GameData.xp)
        "costumes_owned":
            return GameData.owned.size()
        "endless_best", "boss_rush_best", "speedruns", "speedrun_worlds", "custom_done":
            return _mode_stat(stat_name)
    if stat_name.begins_with("world_clear_"):
        var w := GameData.get_world(int(stat_name.substr(12)))
        if w.is_empty():
            return 0
        return 1 if GameData.best_level >= int(w.get("last_level", 9999)) else 0
    return int(st.get(stat_name, 0))


## Counters of the Phase 14 game modes. The records live in their own file (ModeRecords); the
## script is loaded only when it exists, so Phase 13 also works without Phase 14.
func _mode_stat(stat_name: String) -> int:
    if not ResourceLoader.exists(MODE_RECORDS):
        return 0
    var records: Variant = load(MODE_RECORDS)
    match stat_name:
        "endless_best":
            return int(records.endless_stats().get("best_distance", 0))
        "boss_rush_best":
            return int(records.boss_rush_stats().get("best_cleared", 0))
        "speedruns":
            return int(records.speedrun_level_count()) + int(records.speedrun_world_count())
        "speedrun_worlds":
            return int(records.speedrun_world_count())
        "custom_done":
            return int(records.custom_count())
    return 0


func _cond_met(cond: Dictionary, self_id: String) -> bool:
    if cond.has("all"):
        for sub in cond["all"]:
            if not _cond_met(sub, self_id):
                return false
        return true
    if bool(cond.get("all_others", false)):
        var others := 0
        var got := 0
        for a in achievements():
            var ad: Dictionary = a
            if str(ad.get("id", "")) == self_id:
                continue
            others += 1
            if is_unlocked(str(ad.get("id", ""))):
                got += 1
        return others > 0 and got >= others
    return stat(str(cond.get("stat", ""))) >= int(cond.get("min", 1))


## 0.0 - 1.0 progress of an achievement, for the progress bar.
func progress_ratio(a: Dictionary) -> float:
    if is_unlocked(str(a.get("id", ""))):
        return 1.0
    return _cond_ratio(a.get("cond", {}), str(a.get("id", "")))


func _cond_ratio(cond: Dictionary, self_id: String) -> float:
    if cond.has("all"):
        var total := 0.0
        var count := 0
        for sub in cond["all"]:
            total += _cond_ratio(sub, self_id)
            count += 1
        return total / float(maxi(count, 1))
    if bool(cond.get("all_others", false)):
        var others := 0
        var got := 0
        for a in achievements():
            var ad: Dictionary = a
            if str(ad.get("id", "")) == self_id:
                continue
            others += 1
            if is_unlocked(str(ad.get("id", ""))):
                got += 1
        return float(got) / float(maxi(others, 1))
    return clampf(float(stat(str(cond.get("stat", "")))) / float(maxi(int(cond.get("min", 1)), 1)), 0.0, 1.0)


## "37 / 100" style text, or "" when there is nothing numeric to show.
func progress_text(a: Dictionary) -> String:
    var cond: Dictionary = a.get("cond", {})
    if cond.has("all"):
        var parts: Array = []
        for sub in cond["all"]:
            var sd: Dictionary = sub
            var label := Loc.t(str(STAT_LABELS.get(str(sd.get("stat", "")), "Progress")))
            parts.append("%s %d/%d" % [label, mini(stat(str(sd.get("stat", ""))), int(sd.get("min", 1))), int(sd.get("min", 1))])
        return "   ".join(parts)
    if cond.has("stat"):
        var need := int(cond.get("min", 1))
        return "%d / %d" % [mini(stat(str(cond["stat"])), need), need]
    return ""


func _check_achievements() -> bool:
    _sync_badges()
    var any := false
    for a in achievements():
        var ad: Dictionary = a
        var id := str(ad.get("id", ""))
        if id == "" or is_unlocked(id):
            continue
        if _cond_met(ad.get("cond", {}), id):
            _unlock(ad)
            any = true
    return any


func _unlock(a: Dictionary) -> void:
    var id := str(a["id"])
    (state["achievements"] as Dictionary)[id] = int(Time.get_unix_time_from_system())
    var reward: Dictionary = (a.get("reward", {}) as Dictionary).duplicate()
    reward["badge"] = "ach_" + id
    apply_reward(reward)
    _dirty = true
    _push_toast("achievement", "ACHIEVEMENT UNLOCKED", str(a.get("name", id)), reward_text(reward))
    achievement_unlocked.emit(id)


## Display name of any badge id (boss badges, ranks and achievement badges).
func badge_name(id: String) -> String:
    if id.begins_with("ach_"):
        for a in achievements():
            var ad: Dictionary = a
            if "ach_" + str(ad.get("id", "")) == id:
                return str(ad.get("name", id))
    var names: Dictionary = P13Data.dict("progression.json", "badge_names")
    if names.has(id):
        return str(names[id])
    return id.replace("_", " ").capitalize()


func badge_tier(id: String) -> String:
    if id.begins_with("ach_"):
        for a in achievements():
            var ad: Dictionary = a
            if "ach_" + str(ad.get("id", "")) == id:
                return str(ad.get("tier", "bronze"))
    if id.begins_with("rank_"):
        return "diamond"
    return "gold"


# ================================================================== main loop of the rewards
## Checks everything that can have changed: secrets, player level, achievements. Repeats until
## nothing new happens (a reward can unlock the next one). Safe to call at any time.
func process_progress() -> void:
    _scheduled = false
    if _busy:
        return
    _busy = true
    ensure_challenges()
    var guard := 0
    var changed := true
    while changed and guard < 25:
        changed = false
        guard += 1
        if _check_secret_rewards():
            changed = true
        if _check_player_level():
            changed = true
        if _check_achievements():
            changed = true
    _busy = false
    if _gd_dirty:
        _gd_dirty = false
        GameData.save_data()
    if _dirty:
        _save_state()
        state_changed.emit()


## First time a secret star is found: coins and XP (the game itself only remembers the star).
func _check_secret_rewards() -> bool:
    var paid: Array = state["secrets_paid"]
    var any := false
    var rule: Dictionary = P13Data.dict("progression.json", "rules").get("secret_first", {})
    for k in GameData.secrets_found:
        var n := int(str(k))
        if _has_int(paid, n):
            continue
        paid.append(n)
        any = true
        var reward: Dictionary = {"coins": int(rule.get("coins", 20)), "xp": int(rule.get("xp", 50))}
        apply_reward(reward)
        _push_toast("reward", "SECRET FOUND!", Loc.t("Level %d secret star") % n, reward_text(reward))
        _event_add("secrets", 1)
    return any


# ================================================================== game hooks
func _on_node_added(node: Node) -> void:
    var script: Script = node.get_script() as Script
    if script == null:
        return
    match script.resource_path:
        SCRIPT_RUNNER:
            _level_node = node
            _level_info = {"level": 0, "lives_start": GameData.MAX_LIVES, "best_before": 0.0, "finished": false, "secrets_now": 0}
            node.ready.connect(_on_level_ready.bind(node), CONNECT_ONE_SHOT)
        SCRIPT_EXIT:
            node.connect("reached", _on_exit_reached)
        SCRIPT_SECRET:
            node.connect("collected", _on_secret_collected)
        SCRIPT_MENU:
            node.ready.connect(_attach_menu.bind(node), CONNECT_ONE_SHOT)


func _on_level_ready(node: Node) -> void:
    if not is_instance_valid(node):
        return
    var lv := int(node.get("_level"))
    _level_info["level"] = lv
    _level_info["lives_start"] = GameData.lives_left(lv)
    _level_info["best_before"] = GameData.get_best_time(lv)
    ensure_challenges()


func _in_real_level() -> bool:
    return _level_node != null and is_instance_valid(_level_node)


func _on_secret_collected() -> void:
    if _in_real_level() and not bool(_level_node.get("_replay_mode")):
        _level_info["secrets_now"] = int(_level_info.get("secrets_now", 0)) + 1


func _on_exit_reached() -> void:
    if not _in_real_level() or bool(_level_info.get("finished", false)):
        return
    if bool(_level_node.get("_replay_mode")):      # watching a Phase 15 replay never pays
        return
    _level_info["finished"] = true
    var node := _level_node
    var info := _level_info.duplicate()
    await get_tree().create_timer(FINISH_DELAY).timeout
    if not is_instance_valid(node):
        return
    var lv := int(info.get("level", 0))
    var deaths := int(node.get("_deaths"))
    var lives_start := int(info.get("lives_start", GameData.MAX_LIVES))
    var old_best := float(info.get("best_before", 0.0))
    var new_best := GameData.get_best_time(lv)
    process_finish({
        "level": lv,
        "deaths": deaths,
        "elapsed": float(node.get("_elapsed")),
        "flawless": deaths == 0 and lives_start >= GameData.MAX_LIVES,
        "clutch": lives_start - deaths == 1,
        "record": old_best > 0.0 and new_best > 0.0 and new_best < old_best - 0.001,
        "secrets_now": int(info.get("secrets_now", 0)),
    })


func _attach_menu(menu: Node) -> void:
    if not is_instance_valid(menu) or not (menu is Control):
        return
    if menu.has_node("Phase13Bar"):
        return
    var bar_script: GDScript = load(MENU_BAR_SCRIPT)
    var bar: Control = bar_script.new()
    bar.name = "Phase13Bar"
    menu.add_child(bar)
    bar.call("setup", menu)
    _schedule_process()


# ================================================================== a finished level
## Pays XP / coins for a finished level and updates daily, weekly and event progress.
## fin = {level, deaths, elapsed, flawless, clutch, record, secrets_now}
func process_finish(fin: Dictionary) -> void:
    var lv := int(fin.get("level", 0))
    if lv < 1:
        return
    ensure_challenges()
    var rules: Dictionary = _prog().get("rules", {})
    var st: Dictionary = state["stats"]
    var xp := 0
    var coins := 0
    var notes: Array = []
    st["levels_finished"] = int(st["levels_finished"]) + 1

    var cleared: Array = state["cleared"]
    var first_clear := not _has_int(cleared, lv)
    if first_clear:
        cleared.append(lv)
        var fc: Dictionary = rules.get("first_clear", {})
        xp += int(fc.get("xp_base", 40)) + int(fc.get("xp_per_level", 3)) * mini(lv, GameData.TOTAL_LEVELS)
        coins += int(fc.get("coins", 0))
        notes.append("First clear")
    else:
        var rep: Dictionary = rules.get("repeat", {})
        xp += _repeat_xp(int(rep.get("xp", 8)), int(rep.get("daily_cap", 64)))

    var flawless := bool(fin.get("flawless", false))
    var flawless_list: Array = state["flawless"]
    var fl: Dictionary = rules.get("flawless", {})
    if flawless and lv >= int(fl.get("min_level", 3)) and not _has_int(flawless_list, lv):
        flawless_list.append(lv)
        xp += int(fl.get("xp", 25))
        coins += int(fl.get("coins", 10))
        notes.append("Flawless")

    if bool(fin.get("record", false)):
        var rc: Dictionary = rules.get("record", {})
        xp += int(rc.get("xp", 15))
        coins += int(rc.get("coins", 5))
        st["records_broken"] = int(st["records_broken"]) + 1
        notes.append("New record")

    if bool(fin.get("clutch", false)):
        st["clutch_finishes"] = int(st["clutch_finishes"]) + 1

    if first_clear and lv <= GameData.TOTAL_LEVELS and lv % GameData.LEVELS_PER_WORLD == 0:
        var wc: Dictionary = rules.get("world_clear", {})
        xp += int(wc.get("xp", 150))
        coins += int(wc.get("coins", 100))
        notes.append("World cleared")

    if xp > 0 or coins > 0:
        var reward: Dictionary = {"xp": xp, "coins": coins}
        apply_reward(reward)
        _push_toast("reward", Loc.t("LEVEL %d REWARDS") % lv, reward_text(reward), "   ".join(notes.map(func(n: Variant) -> String: return Loc.t(str(n)))))

    _event_add("finish_levels", 1)
    if flawless:
        _event_add("flawless_levels", 1)
    _check_daily(fin)
    _check_weekly(fin)
    _dirty = true
    _schedule_process()


func _repeat_xp(amount: int, cap: int) -> int:
    var today := P13Clock.day_index()
    var rec: Dictionary = state["repeat_xp"]
    if int(rec.get("day", -1)) != today:
        rec["day"] = today
        rec["xp"] = 0
    var give := clampi(cap - int(rec["xp"]), 0, amount)
    rec["xp"] = int(rec["xp"]) + give
    return give


# ================================================================== daily + weekly + events
func _challenges() -> Dictionary:
    return P13Data.load_file("challenges.json")


## Deterministic number from a day / week number, so every phone picks the same on the same day.
func _mix(n: int) -> int:
    return (n * 2654435761 + 40503) % 1000003


func _pick_level(pool: Array, seed_value: int) -> int:
    var eligible: Array = []
    for n in pool:
        var lv := int(n)
        if SceneManager.level_exists(lv) and GameData.is_level_unlocked(lv):
            eligible.append(lv)
    if eligible.is_empty():
        return 1
    return int(eligible[_mix(seed_value) % eligible.size()])


## Makes sure today's daily challenge and this week's special level are chosen.
func ensure_challenges() -> void:
    var today := P13Clock.day_index()
    var d: Dictionary = state["daily"]
    if int(d.get("day", -1)) != today:
        _roll_daily(today)
    var wk := P13Clock.week_index(today)
    var w: Dictionary = state["weekly"]
    if int(w.get("week", -1)) != wk:
        _roll_weekly(wk)
    var events: Dictionary = state["events"]
    for key in events.keys():
        var parts := str(key).split(":")
        if parts.size() == 2 and int(parts[1]) < wk - 1:
            events.erase(key)
            _dirty = true


func _roll_daily(today: int) -> void:
    var d: Dictionary = state["daily"]
    var cfg: Dictionary = _challenges().get("daily", {})
    var level := _pick_level(cfg.get("pool", []), today)
    var info: Dictionary = LevelCatalog.info(level)
    var weighted: Array = []
    for o in cfg.get("objectives", []):
        var od: Dictionary = o
        if bool(od.get("needs_secret", false)) and int(info.get("secrets", 0)) <= 0:
            continue
        for i in maxi(1, int(od.get("weight", 1))):
            weighted.append(od)
    var obj_id := "finish"
    if not weighted.is_empty():
        var chosen: Dictionary = weighted[_mix(today + 977) % weighted.size()]
        obj_id = str(chosen.get("id", "finish"))
    d["day"] = today
    d["level"] = level
    d["obj"] = obj_id
    d["done"] = false
    _dirty = true


func _roll_weekly(wk: int) -> void:
    var w: Dictionary = state["weekly"]
    var cfg: Dictionary = _challenges().get("weekly", {})
    var skins: Array = cfg.get("skins", [])
    w["week"] = wk
    w["level"] = _pick_level(cfg.get("pool", []), wk + 5000)
    w["done"] = false
    w["skin"] = "" if skins.is_empty() else str(skins[wk % skins.size()])
    _dirty = true


func _daily_objective(id: String) -> Dictionary:
    var cfg: Dictionary = _challenges().get("daily", {})
    for o in cfg.get("objectives", []):
        var od: Dictionary = o
        if str(od.get("id", "")) == id:
            return od
    return {"id": "finish", "text": "Finish the level", "type": "finish", "coins": 40, "xp": 60}


func _weekly_objective() -> Dictionary:
    var cfg: Dictionary = _challenges().get("weekly", {})
    var obj: Dictionary = cfg.get("objective", {})
    if obj.is_empty():
        return {"id": "weekly_finish", "text": "Finish the level", "type": "finish"}
    return obj


func _objective_met(obj: Dictionary, fin: Dictionary) -> bool:
    match str(obj.get("type", "finish")):
        "finish":
            return true
        "max_deaths":
            return int(fin.get("deaths", 0)) <= int(obj.get("value", 0))
        "find_secret":
            return int(fin.get("secrets_now", 0)) > 0
    return false


func _check_daily(fin: Dictionary) -> void:
    var d: Dictionary = state["daily"]
    if bool(d.get("done", false)) or int(d.get("level", 0)) != int(fin.get("level", -1)):
        return
    var obj := _daily_objective(str(d.get("obj", "")))
    if not _objective_met(obj, fin):
        return
    var today := P13Clock.day_index()
    var streak := 1
    if int(d.get("last_done_day", -1)) == today - 1:
        streak = int(d.get("streak", 0)) + 1
    d["done"] = true
    d["streak"] = streak
    d["last_done_day"] = today
    var reward: Dictionary = {"coins": int(obj.get("coins", 0)), "xp": int(obj.get("xp", 0))}
    var bonus: Dictionary = _challenges().get("daily", {}).get("streak", {})
    var every := int(bonus.get("every", 0))
    var detail := Loc.t("Streak: %s") % Loc.days(streak)
    if every > 0 and streak % every == 0:
        reward["coins"] = int(reward["coins"]) + int(bonus.get("coins", 0))
        reward["xp"] = int(reward["xp"]) + int(bonus.get("xp", 0))
        detail += "   " + Loc.t("(streak bonus!)")
    var st: Dictionary = state["stats"]
    st["daily_done"] = int(st["daily_done"]) + 1
    apply_reward(reward)
    _dirty = true
    _push_toast("reward", "DAILY CHALLENGE COMPLETE", reward_text(reward), detail)


func _check_weekly(fin: Dictionary) -> void:
    var w: Dictionary = state["weekly"]
    if bool(w.get("done", false)) or int(w.get("level", 0)) != int(fin.get("level", -1)):
        return
    if not _objective_met(_weekly_objective(), fin):
        return
    var cfg: Dictionary = _challenges().get("weekly", {})
    var reward: Dictionary = {"coins": int(cfg.get("coins", 150)), "xp": int(cfg.get("xp", 220))}
    if str(w.get("skin", "")) != "":
        reward["skin"] = str(w["skin"])
    w["done"] = true
    var st: Dictionary = state["stats"]
    st["weekly_done"] = int(st["weekly_done"]) + 1
    apply_reward(reward)
    _dirty = true
    _push_toast("reward", "WEEKLY SPECIAL COMPLETE", reward_text(reward))


func _events_cfg() -> Array:
    return P13Data.list("challenges.json", "events")


func _event_key(ev: Dictionary, wk: int) -> String:
    return "%s:%d" % [str(ev.get("id", "")), wk]


func _event_active_today(ev: Dictionary) -> bool:
    var wd := P13Clock.weekday(P13Clock.day_index())
    return _has_int(ev.get("weekdays", []), wd)


func _event_add(kind: String, amount: int) -> void:
    var wk := P13Clock.week_index(P13Clock.day_index())
    var events: Dictionary = state["events"]
    for e in _events_cfg():
        var ev: Dictionary = e
        if str(ev.get("type", "")) != kind or not _event_active_today(ev):
            continue
        var key := _event_key(ev, wk)
        var rec: Dictionary = events.get(key, {"progress": 0, "done": false})
        if bool(rec.get("done", false)):
            continue
        rec["progress"] = int(rec.get("progress", 0)) + amount
        if int(rec["progress"]) >= int(ev.get("target", 1)):
            rec["done"] = true
            var reward: Dictionary = {"coins": int(ev.get("coins", 0)), "xp": int(ev.get("xp", 0))}
            var st: Dictionary = state["stats"]
            st["events_done"] = int(st["events_done"]) + 1
            apply_reward(reward)
            _push_toast("reward", "EVENT COMPLETE", str(ev.get("name", "Event")), reward_text(reward))
        events[key] = rec
        _dirty = true


# ---- read-only views for the screens
func daily_info() -> Dictionary:
    ensure_challenges()
    var d: Dictionary = state["daily"]
    var level := int(d.get("level", 1))
    var obj := _daily_objective(str(d.get("obj", "")))
    var cfg: Dictionary = _challenges().get("daily", {})
    var every := int(cfg.get("streak", {}).get("every", 3))
    var streak := int(d.get("streak", 0))
    if int(d.get("last_done_day", -1)) < P13Clock.day_index() - 1:
        streak = 0
    return {
        "level": level,
        "level_name": str(LevelCatalog.info(level).get("name", "")),
        "difficulty": GameData.difficulty_name(level),
        "objective": obj,
        "done": bool(d.get("done", false)),
        "streak": streak,
        "streak_every": every,
        "reset_in": P13Clock.seconds_left_today(),
        "can_play": SceneManager.level_exists(level) and GameData.is_level_unlocked(level),
    }


func weekly_info() -> Dictionary:
    ensure_challenges()
    var w: Dictionary = state["weekly"]
    var cfg: Dictionary = _challenges().get("weekly", {})
    var level := int(w.get("level", 1))
    var skin_key := str(w.get("skin", ""))
    return {
        "level": level,
        "level_name": str(LevelCatalog.info(level).get("name", "")),
        "difficulty": GameData.difficulty_name(level),
        "objective": _weekly_objective(),
        "done": bool(w.get("done", false)),
        "coins": int(cfg.get("coins", 150)),
        "xp": int(cfg.get("xp", 220)),
        "skin": skin_key,
        "skin_info": skin_info(skin_key) if skin_key != "" else {},
        "reset_in": P13Clock.seconds_left_week(P13Clock.day_index()),
        "can_play": SceneManager.level_exists(level) and GameData.is_level_unlocked(level),
    }


func events_info() -> Array:
    var today := P13Clock.day_index()
    var wk := P13Clock.week_index(today)
    var events: Dictionary = state["events"]
    var out: Array = []
    for e in _events_cfg():
        var ev: Dictionary = e
        var rec: Dictionary = events.get(_event_key(ev, wk), {})
        var active := _event_active_today(ev)
        var days: Array = ev.get("weekdays", [])
        var seconds := 0
        if active:
            var k := 0
            while k < 7 and _has_int(days, P13Clock.weekday(today + k + 1)):
                k += 1
            seconds = P13Clock.seconds_left_today() + k * P13Clock.DAY
        else:
            for j in range(1, 8):
                if _has_int(days, P13Clock.weekday(today + j)):
                    seconds = P13Clock.seconds_left_today() + (j - 1) * P13Clock.DAY
                    break
        out.append({
            "id": str(ev.get("id", "")),
            "name": str(ev.get("name", "")),
            "text": str(ev.get("text", "")),
            "target": int(ev.get("target", 1)),
            "progress": mini(int(rec.get("progress", 0)), int(ev.get("target", 1))),
            "done": bool(rec.get("done", false)),
            "active": active,
            "seconds": seconds,
            "coins": int(ev.get("coins", 0)),
            "xp": int(ev.get("xp", 0)),
        })
    return out


# ================================================================== daily login reward
func login_info() -> Dictionary:
    var today := P13Clock.day_index()
    var lg: Dictionary = state["login"]
    var last := int(lg.get("last_claim_day", -1))
    # last > today means the phone clock went back: wait, unless it is clearly a corrected clock
    var can := last < today or last - today > 7
    var streak := int(lg.get("streak", 0))
    var cycle: Array = _prog().get("login_cycle", [])
    var cycle_len := maxi(cycle.size(), 1)
    var next_streak := 1
    if last >= 0 and last == today - 1:
        next_streak = streak + 1
    var shown_streak := next_streak if can else streak
    var pos := posmod(shown_streak - 1, cycle_len)
    var reward: Dictionary = {}
    if not cycle.is_empty():
        reward = cycle[pos]
    return {
        "can_claim": can,
        "streak": streak,
        "next_streak": next_streak,
        "pos": pos,
        "cycle": cycle,
        "reward": reward,
        "reset_in": P13Clock.seconds_left_today(),
    }


func login_can_claim() -> bool:
    return bool(login_info()["can_claim"])


func claim_login() -> Dictionary:
    var info := login_info()
    if not bool(info["can_claim"]):
        return {}
    var lg: Dictionary = state["login"]
    lg["last_claim_day"] = P13Clock.day_index()
    lg["streak"] = int(info["next_streak"])
    var st: Dictionary = state["stats"]
    st["login_days"] = int(st["login_days"]) + 1
    st["login_streak_max"] = maxi(int(st["login_streak_max"]), int(lg["streak"]))
    var reward: Dictionary = info["reward"]
    apply_reward(reward)
    _dirty = true
    _push_toast("reward", "DAILY LOGIN REWARD", reward_text(reward), Loc.t("Day %d in a row") % int(lg["streak"]))
    _schedule_process()
    return reward


## True when something is waiting for the player (used for the "!" mark on the menu button).
func daily_attention() -> bool:
    var info := daily_info()
    return not bool(info["done"]) and bool(info["can_play"])
