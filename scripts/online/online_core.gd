extends Node
## Phase 17 core (autoload "Online"): account, cloud save, scores with a check, leaderboards,
## online levels. The server is Supabase (see supabase/schema.sql and supabase/SETUP_bn.md).
##
## Rules of this file:
##  * The game always works without it. No internet, no account, or no server set up: everything
##    else in the game behaves as before. Scores that cannot be sent wait in a queue
##    (user://trap_master_online.json) and are sent later.
##  * It listens to the game like Phase 13 does (a level starts, the exit is reached, the menu opens);
##    no older script had to be changed for that.
##  * Every function that talks to the server takes a callback `cb(result: Dictionary)`. A screen that
##    was closed in the meantime is simply skipped (a Callable of a freed screen is not valid).
##    result = {"ok": bool, "error": code, "message": text, "data": Variant, ...}

const Util = preload("res://scripts/online/online_util.gd")
const OnlineUI = preload("res://scripts/online/online_ui.gd")
const P13Toast = preload("res://scripts/phase13/p13_toast.gd")
const P13Clock = preload("res://scripts/phase13/p13_clock.gd")
const ReplayStore = preload("res://scripts/replay/replay_store.gd")

signal state_changed                    # signed in / out, profile changed
signal queue_changed                    # the list of scores that wait to be sent changed
signal cloud_conflict(info: Dictionary) # this phone and the cloud both changed
signal cloud_restored                   # a cloud save was loaded: screens must be built again

const CONFIG_PATH := "res://data/online_config.json"
const STATE_PATH := "user://trap_master_online.json"
const STATE_VERSION := 1
const HTTP_TIMEOUT := 15.0
const QUEUE_MAX := 150
const QUEUE_MAX_AGE := 7 * 86400
const SEND_GAP := 2.3                   # the server accepts one score every 2 seconds
const UPLOAD_DELAY := 45.0              # seconds after a change of the progress until it is uploaded
const MENU_SYNC_EVERY := 600            # seconds between two automatic cloud checks
const FINISH_DELAY := 0.7               # lets Phase 13 and the replay finish first

const SCRIPT_RUNNER := "res://scripts/levels/level_runner.gd"
const SCRIPT_EXIT := "res://scripts/levels/exit_door.gd"
const SCRIPT_MENU := "res://scripts/main_menu.gd"
const SCENE_LEADERBOARD := "res://scenes/online/leaderboard.tscn"
const SCENE_ACCOUNT := "res://scenes/online/account.tscn"
const SCENE_LEVELS := "res://scenes/online/online_levels.tscn"

# errors that only mean "try again later": the score stays in the queue
const RETRY_LATER := ["offline", "timeout", "server", "not_signed_in", "not_configured", "rate_limited", "auth"]

var configured := false
var session: Dictionary = {"access": "", "refresh": "", "expires": 0, "user_id": "", "email": "", "meta_name": ""}
var profile: Dictionary = {}
var queue: Array = []                   # scores that wait for the server
var sync: Dictionary = {"base_sig": 0, "base_stamp": 0, "last": 0, "conflict": false, "backfilled": false}
var return_scene := SceneManager.MAIN_MENU    # where BACK of the online screens goes

var _url := ""
var _key := ""
var _toast: CanvasLayer = null
var _refresh_busy := false
var _refresh_ok := false
var _queue_busy := false
var _sync_busy := false
var _upload_due := 0.0                  # unix time; 0 = nothing to upload
var _last_menu_sync := 0
var _last_profile_push := 0
var _level_node: Node = null
var _menu_node: Node = null
var _state_dirty := false

signal _refresh_done


# ================================================================== start up
func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    _load_config()
    _load_state()
    _toast = P13Toast.new()
    add_child(_toast)
    get_tree().node_added.connect(_on_node_added)
    GameData.data_changed.connect(_on_data_changed)
    var timer := Timer.new()
    timer.wait_time = 10.0
    timer.autostart = true
    timer.timeout.connect(_on_timer)
    add_child(timer)


func _notification(what: int) -> void:
    if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
        _flush()
        if what == NOTIFICATION_APPLICATION_PAUSED and is_signed_in() and _upload_due > 0.0:
            _auto_sync(false, Callable())


func _load_config() -> void:
    configured = false
    if not FileAccess.file_exists(CONFIG_PATH):
        return
    var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CONFIG_PATH))
    if not (parsed is Dictionary):
        push_warning("online_config.json is not valid")
        return
    var cfg: Dictionary = parsed
    _url = str(cfg.get("url", "")).strip_edges().rstrip("/")
    _key = str(cfg.get("anon_key", "")).strip_edges()
    if _url == "" or _key == "":
        return
    if not _url.begins_with("https://"):
        push_warning("online_config.json: url must start with https://")
        return
    if key_role(_key) == "service_role":
        push_error("online_config.json holds a service_role key. Never put it in the game. Online is switched off.")
        return
    configured = true


## "anon", "service_role" or "" read from the middle part of a Supabase key (a JWT).
static func key_role(key: String) -> String:
    var parts := key.split(".")
    if parts.size() != 3:
        return ""
    var b64 := str(parts[1]).replace("-", "+").replace("_", "/")
    while b64.length() % 4 != 0:
        b64 += "="
    var raw := Marshalls.base64_to_raw(b64)
    if raw.is_empty():
        return ""
    var parsed: Variant = JSON.parse_string(raw.get_string_from_utf8())
    if parsed is Dictionary:
        return str((parsed as Dictionary).get("role", ""))
    return ""


# ================================================================== local state file
func _load_state() -> void:
    if not FileAccess.file_exists(STATE_PATH):
        return
    var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(STATE_PATH))
    if not (parsed is Dictionary):
        return
    var d: Dictionary = parsed
    var s := Util.clean_dict(d.get("session", {}))
    for key in session.keys():
        if s.has(key):
            session[key] = s[key]
    session["expires"] = int(session["expires"])
    for e in Util.clean_array(d.get("queue", [])):
        if e is Dictionary and queue.size() < QUEUE_MAX:
            queue.append(e)
    var sy := Util.clean_dict(d.get("sync", {}))
    for key in sync.keys():
        if sy.has(key):
            sync[key] = sy[key]
    profile = Util.clean_dict(d.get("profile", {}))


func _save_state() -> void:
    _state_dirty = false
    var data := {"version": STATE_VERSION, "session": session, "queue": queue, "sync": sync, "profile": profile}
    var tmp := STATE_PATH + ".tmp"
    var f := FileAccess.open(tmp, FileAccess.WRITE)
    if f == null:
        return
    f.store_string(JSON.stringify(data))
    f.close()
    if DirAccess.rename_absolute(tmp, STATE_PATH) != OK:
        DirAccess.remove_absolute(STATE_PATH)
        DirAccess.rename_absolute(tmp, STATE_PATH)


func _flush() -> void:
    if _state_dirty:
        _save_state()


# ================================================================== state
func is_configured() -> bool:
    return configured


func is_signed_in() -> bool:
    return configured and str(session["refresh"]) != ""


func has_profile() -> bool:
    return not profile.is_empty()


func player_name() -> String:
    return str(profile.get("name", ""))


func friend_code() -> String:
    return str(profile.get("friend_code", ""))


func pending_count() -> int:
    return queue.size()


func _now() -> int:
    return int(Time.get_unix_time_from_system())


# ================================================================== http
func _http(method: int, path: String, body: Variant, token: String) -> Dictionary:
    var req := HTTPRequest.new()
    req.timeout = HTTP_TIMEOUT
    req.process_mode = Node.PROCESS_MODE_ALWAYS
    add_child(req)
    var headers := PackedStringArray([
        "apikey: " + _key,
        "Content-Type: application/json",
        "Accept: application/json",
        "Authorization: Bearer " + (token if token != "" else _key),
    ])
    var payload := ""
    if body != null:
        payload = JSON.stringify(body)
    var err := req.request(_url + path, headers, method, payload)
    if err != OK:
        req.queue_free()
        return Util.make_fail("offline", 0, "request error %d" % err)
    var res: Array = await req.request_completed
    req.queue_free()
    var result := int(res[0])
    var code := int(res[1])
    var raw: PackedByteArray = res[3]
    if result != HTTPRequest.RESULT_SUCCESS:
        return Util.make_fail("timeout" if result == HTTPRequest.RESULT_TIMEOUT else "offline", 0, "http result %d" % result)
    var text := raw.get_string_from_utf8()
    var parsed: Variant = null
    if text.strip_edges() != "":
        parsed = JSON.parse_string(text)
    if code >= 200 and code < 300:
        return {"ok": true, "status": code, "data": parsed, "error": "", "message": ""}
    return Util.classify(code, parsed)


## Calls a server function (POST /rest/v1/rpc/<fn>). A signed-in player always sends the token, so the
## server knows who is asking (the leaderboard marks "you"). With auth = true a signed-in player is required.
func call_api(fn: String, args: Dictionary, auth: bool = true) -> Dictionary:
    if not configured:
        return Util.make_fail("not_configured")
    var token := ""
    if is_signed_in():
        if await _ensure_token():
            token = str(session["access"])
        elif auth:
            return Util.make_fail("offline" if str(session["refresh"]) != "" else "not_signed_in")
    elif auth:
        return Util.make_fail("not_signed_in")
    var path := "/rest/v1/rpc/" + fn
    var r := await _http(HTTPClient.METHOD_POST, path, args, token)
    if not bool(r["ok"]) and int(r["status"]) == 401 and token != "":
        if await _refresh_session():
            r = await _http(HTTPClient.METHOD_POST, path, args, str(session["access"]))
    return r


func _ensure_token() -> bool:
    if str(session["refresh"]) == "":
        return false
    if str(session["access"]) != "" and int(session["expires"]) - _now() > 60:
        return true
    return await _refresh_session()


func _refresh_session() -> bool:
    if _refresh_busy:
        await _refresh_done
        return _refresh_ok
    _refresh_busy = true
    _refresh_ok = false
    if str(session["refresh"]) != "":
        var r := await _http(HTTPClient.METHOD_POST, "/auth/v1/token?grant_type=refresh_token", {"refresh_token": session["refresh"]}, "")
        if bool(r["ok"]) and _apply_session(Util.clean_dict(r["data"])):
            _refresh_ok = true
        elif int(r["status"]) == 400 or int(r["status"]) == 401 or int(r["status"]) == 403:
            _clear_session()             # the refresh key is not valid any more (another phone signed out, account deleted ...)
    _refresh_busy = false
    _refresh_done.emit()
    return _refresh_ok


func _apply_session(d: Dictionary) -> bool:
    var token := str(d.get("access_token", ""))
    if token == "":
        return false
    session["access"] = token
    session["refresh"] = str(d.get("refresh_token", session["refresh"]))
    session["expires"] = _now() + int(d.get("expires_in", 3600))
    var user := Util.clean_dict(d.get("user", {}))
    if not user.is_empty():
        session["user_id"] = str(user.get("id", session["user_id"]))
        session["email"] = str(user.get("email", session["email"]))
        var meta := Util.clean_dict(user.get("user_metadata", {}))
        session["meta_name"] = str(meta.get("name", session["meta_name"]))
    _save_state()
    return true


func _clear_session() -> void:
    session = {"access": "", "refresh": "", "expires": 0, "user_id": "", "email": "", "meta_name": ""}
    profile = {}
    sync["base_sig"] = 0
    sync["base_stamp"] = 0
    sync["conflict"] = false
    _save_state()
    state_changed.emit()


func _reply(cb: Callable, result: Dictionary) -> void:
    if cb.is_valid():
        cb.call(result)


# ================================================================== account
func sign_up(email: String, password: String, player_name_text: String, cb: Callable) -> void:
    _sign_up(email, password, player_name_text, cb)


func _sign_up(email: String, password: String, player_name_text: String, cb: Callable) -> void:
    if not configured:
        _reply(cb, Util.make_fail("not_configured"))
        return
    if not Util.valid_email(email):
        _reply(cb, Util.make_fail("bad_email"))
        return
    if password.length() < 8:
        _reply(cb, Util.make_fail("bad_password"))
        return
    if not Util.valid_name(player_name_text):
        _reply(cb, Util.make_fail("bad_name"))
        return
    var body := {"email": email.strip_edges(), "password": password, "data": {"name": player_name_text.strip_edges()}}
    var r := await _http(HTTPClient.METHOD_POST, "/auth/v1/signup", body, "")
    if bool(r["ok"]):
        var d := Util.clean_dict(r["data"])
        if _apply_session(d):
            session["meta_name"] = player_name_text.strip_edges()
            var after := await _after_login()
            r["need_confirm"] = false
            r["need_name"] = bool(after.get("need_name", false))
            r["name_error"] = str(after.get("name_error", ""))
        else:
            r["need_confirm"] = true             # the server wants the e-mail address confirmed first
    _reply(cb, r)


func sign_in(email: String, password: String, cb: Callable) -> void:
    _sign_in(email, password, cb)


func _sign_in(email: String, password: String, cb: Callable) -> void:
    if not configured:
        _reply(cb, Util.make_fail("not_configured"))
        return
    if not Util.valid_email(email):
        _reply(cb, Util.make_fail("bad_email"))
        return
    if password == "":
        _reply(cb, Util.make_fail("bad_password"))
        return
    var r := await _http(HTTPClient.METHOD_POST, "/auth/v1/token?grant_type=password", {"email": email.strip_edges(), "password": password}, "")
    if bool(r["ok"]):
        if _apply_session(Util.clean_dict(r["data"])):
            var after := await _after_login()
            r["need_name"] = bool(after.get("need_name", false))
            r["name_error"] = str(after.get("name_error", ""))
        else:
            r = Util.make_fail("server", int(r["status"]), "no session in the answer")
    _reply(cb, r)


func request_reset(email: String, cb: Callable) -> void:
    _request_reset(email, cb)


func _request_reset(email: String, cb: Callable) -> void:
    if not configured:
        _reply(cb, Util.make_fail("not_configured"))
        return
    if not Util.valid_email(email):
        _reply(cb, Util.make_fail("bad_email"))
        return
    var r := await _http(HTTPClient.METHOD_POST, "/auth/v1/recover", {"email": email.strip_edges()}, "")
    _reply(cb, r)


func sign_out(cb: Callable = Callable()) -> void:
    _sign_out(cb)


func _sign_out(cb: Callable) -> void:
    if str(session["access"]) != "" and configured:
        await _http(HTTPClient.METHOD_POST, "/auth/v1/logout", null, str(session["access"]))      # best effort
    _clear_session()
    _reply(cb, {"ok": true, "error": "", "data": null})


func delete_account(cb: Callable) -> void:
    _delete_account(cb)


func _delete_account(cb: Callable) -> void:
    var r := await call_api("delete_account", {}, true)
    if bool(r["ok"]):
        queue.clear()
        sync["backfilled"] = false
        _clear_session()
        queue_changed.emit()
    _reply(cb, r)


## After a sign in: load the profile (or make it from the name chosen at sign up), then catch up.
func _after_login() -> Dictionary:
    var out := {"need_name": false, "name_error": ""}
    var r := await call_api("get_profile", {}, true)
    if bool(r["ok"]):
        profile = Util.clean_dict(r["data"])
    if profile.is_empty():
        var wanted := str(session["meta_name"])
        if Util.valid_name(wanted):
            var r2 := await call_api("ensure_profile", {"p_name": wanted, "p_character": GameData.selected_character, "p_level": _player_level()}, true)
            if bool(r2["ok"]):
                profile = Util.clean_dict(r2["data"])
            else:
                out["name_error"] = str(r2["error"])
        if profile.is_empty():
            out["need_name"] = true
    _save_state()
    state_changed.emit()
    if not profile.is_empty():
        _after_profile.call_deferred()
    return out


func _after_profile() -> void:
    _push_profile_info()
    _backfill_once()
    _process_queue()
    _auto_sync(false, Callable())


func choose_name(player_name_text: String, cb: Callable) -> void:
    _choose_name(player_name_text, cb)


func _choose_name(player_name_text: String, cb: Callable) -> void:
    if not Util.valid_name(player_name_text):
        _reply(cb, Util.make_fail("bad_name"))
        return
    var r := await call_api("ensure_profile", {"p_name": player_name_text.strip_edges(), "p_character": GameData.selected_character, "p_level": _player_level()}, true)
    if bool(r["ok"]):
        profile = Util.clean_dict(r["data"])
        _save_state()
        state_changed.emit()
        _after_profile.call_deferred()
    _reply(cb, r)


func rename(player_name_text: String, cb: Callable) -> void:
    _rename(player_name_text, cb)


func _rename(player_name_text: String, cb: Callable) -> void:
    if not Util.valid_name(player_name_text):
        _reply(cb, Util.make_fail("bad_name"))
        return
    var r := await call_api("update_profile", {"p_name": player_name_text.strip_edges()}, true)
    if bool(r["ok"]):
        profile = Util.clean_dict(r["data"])
        _save_state()
        state_changed.emit()
    _reply(cb, r)


func _player_level() -> int:
    var p: Dictionary = Phase13.level_progress()
    return clampi(int(p.get("level", 1)), 1, 1000)


## Tells the server the player level and the character (shown in friend lists). Not more than every 10 minutes.
func _push_profile_info() -> void:
    _push_profile_info_async()


func _push_profile_info_async() -> void:
    if not is_signed_in() or profile.is_empty() or _now() - _last_profile_push < 600:
        return
    _last_profile_push = _now()
    var r := await call_api("update_profile", {"p_character": GameData.selected_character, "p_level": _player_level()}, true)
    if bool(r["ok"]):
        profile = Util.clean_dict(r["data"])
        _state_dirty = true


# ================================================================== generic server function
func call_server(fn: String, args: Dictionary, cb: Callable, auth: bool = true) -> void:
    _call_server(fn, args, cb, auth)


func _call_server(fn: String, args: Dictionary, cb: Callable, auth: bool) -> void:
    var r := await call_api(fn, args, auth)
    _reply(cb, r)


# ================================================================== cloud save (17.3)
func local_signature() -> int:
    var done_sum := 0
    for l in GameData.completed_levels:
        done_sum += int(l)
    var text := "%d|%d|%d|%d|%d|%d|%d|%d|%d|%d|%d" % [
        GameData.completed_levels.size(), done_sum, GameData.coins, GameData.xp, GameData.best_level,
        GameData.total_deaths, GameData.best_times.size(), GameData.badges.size(), GameData.owned.size(),
        GameData.secrets_found.size(), Phase13.unlocked_count()]
    return text.hash()


func local_progress() -> int:
    return GameData.completed_levels.size() * 1000000 + mini(GameData.xp, 999999)


func local_is_empty() -> bool:
    return GameData.completed_levels.is_empty() and GameData.coins == 0 and GameData.xp == 0 \
            and GameData.best_level == 0 and GameData.total_deaths == 0


func local_summary() -> Dictionary:
    return {"levels": GameData.completed_levels.size(), "coins": GameData.coins,
            "play_seconds": snappedf(GameData.play_seconds, 1.0), "saved_unix": _now()}


func cloud_upload(cb: Callable) -> void:
    _cloud_upload_cb(cb)


func _cloud_upload_cb(cb: Callable) -> void:
    var r := await _cloud_upload_r()
    _reply(cb, r)


func _cloud_upload_r() -> Dictionary:
    if not is_signed_in():
        return Util.make_fail("not_signed_in")
    var sig := local_signature()
    var code := GameData.make_backup_code()
    var r := await call_api("cloud_put", {"p_data": code, "p_summary": local_summary(),
            "p_progress": local_progress(), "p_saved_unix": _now()}, true)
    if bool(r["ok"]):
        sync["base_sig"] = sig
        sync["base_stamp"] = int(Util.clean_dict(r["data"]).get("stamp", 0))
        sync["last"] = _now()
        sync["conflict"] = false
        _upload_due = 0.0
        _save_state()
    return r


func cloud_download(cb: Callable) -> void:
    _cloud_download_cb(cb)


func _cloud_download_cb(cb: Callable) -> void:
    var r := await _cloud_download_r()
    _reply(cb, r)


func _cloud_download_r() -> Dictionary:
    var r := await call_api("cloud_get", {}, true)
    if not bool(r["ok"]):
        return r
    var d := Util.clean_dict(r["data"])
    if not bool(d.get("exists", false)):
        return Util.make_fail("no_cloud_save")
    var code := str(d.get("data", ""))
    var check := GameData.restore_from_code(code, false)
    if not bool(check.get("ok", false)):
        return Util.make_fail("bad_save")
    GameData.restore_from_code(code, true)       # keeps a safety copy of this phone first (GameData does that)
    sync["base_sig"] = local_signature()
    sync["base_stamp"] = int(d.get("stamp", 0))
    sync["last"] = _now()
    sync["conflict"] = false
    _upload_due = 0.0
    _save_state()
    cloud_restored.emit()
    r["applied"] = true
    return r


## Looks at the cloud save and does what is needed:
##   nothing changed -> nothing;  only this phone changed -> upload;  only the cloud changed -> load it;
##   both changed -> cloud_conflict signal (the player chooses).
## result["action"]: none, uploaded, downloaded, conflict.   `interactive` shows the answer in a toast.
func auto_sync(interactive: bool, cb: Callable) -> void:
    _auto_sync(interactive, cb)


func _auto_sync(interactive: bool, cb: Callable) -> void:
    if _sync_busy or not is_signed_in() or profile.is_empty():
        _reply(cb, {"ok": false, "error": "busy", "message": "", "action": "none"})
        return
    _sync_busy = true
    var out := await _auto_sync_r()
    _sync_busy = false
    if interactive and bool(out["ok"]):
        match str(out["action"]):
            "uploaded":
                _toast_push("CLOUD SAVE", "Progress saved to the cloud")
            "downloaded":
                _toast_push("CLOUD SAVE", "Progress loaded from the cloud")
    _reply(cb, out)


func _auto_sync_r() -> Dictionary:
    var r := await call_api("cloud_info", {}, true)
    if not bool(r["ok"]):
        r["action"] = "none"
        return r
    var info := Util.clean_dict(r["data"])
    var out := {"ok": true, "error": "", "message": "", "action": "none", "data": null}
    var sig := local_signature()
    var local_changed := sig != int(sync["base_sig"])
    var has_base := int(sync["base_stamp"]) > 0
    if not bool(info.get("exists", false)):
        if not local_is_empty():
            var up := await _cloud_upload_r()
            if bool(up["ok"]):
                out["action"] = "uploaded"
            else:
                return up
        return out
    var stamp := int(info.get("stamp", 0))
    var cloud_changed := stamp != int(sync["base_stamp"])
    if not has_base:
        if local_is_empty():
            var dl := await _cloud_download_r()
            if not bool(dl["ok"]):
                return dl
            out["action"] = "downloaded"
        elif int(info.get("progress", 0)) == local_progress():
            sync["base_sig"] = sig                    # same progress on both sides: they are in sync already
            sync["base_stamp"] = stamp
            _save_state()
        else:
            return _raise_conflict(info, out)
    elif cloud_changed and local_changed:
        return _raise_conflict(info, out)
    elif cloud_changed:
        var dl2 := await _cloud_download_r()
        if not bool(dl2["ok"]):
            return dl2
        out["action"] = "downloaded"
    elif local_changed:
        var up2 := await _cloud_upload_r()
        if not bool(up2["ok"]):
            return up2
        out["action"] = "uploaded"
    else:
        _upload_due = 0.0
    return out


func _raise_conflict(info: Dictionary, out: Dictionary) -> Dictionary:
    out["action"] = "conflict"
    out["data"] = info
    if not bool(sync["conflict"]):
        sync["conflict"] = true
        _save_state()
    var detail := {"cloud": Util.clean_dict(info.get("summary", {})), "local": local_summary()}
    cloud_conflict.emit(detail)
    return out


## The player decided. use_cloud = true loads the cloud save (this phone gets a safety copy first),
## false puts this phone's progress in the cloud.
func resolve_conflict(use_cloud: bool, cb: Callable) -> void:
    if use_cloud:
        _cloud_download_cb(cb)
    else:
        _cloud_upload_cb(cb)


# ================================================================== scores (17.5 / 17.6 / 17.7)
## entry = {"level", "time_ms", "deaths", "daily_day", "proof", "t", "quiet"}
func queue_run(entry: Dictionary) -> void:
    entry["t"] = _now()
    queue.append(entry)
    while queue.size() > QUEUE_MAX:
        queue.pop_front()
    _save_state()
    queue_changed.emit()
    _process_queue()


func send_now() -> void:
    _process_queue()


func _process_queue() -> void:
    _process_queue_async()


func _process_queue_async() -> void:
    if _queue_busy or queue.is_empty() or not is_signed_in() or profile.is_empty():
        return
    _queue_busy = true
    var retries := 0
    while not queue.is_empty():
        var e: Dictionary = queue[0]
        if _now() - int(e.get("t", 0)) > QUEUE_MAX_AGE:
            queue.pop_front()
            continue
        var args := {"p_level": int(e.get("level", 0)), "p_time_ms": int(e.get("time_ms", 0)),
                "p_deaths": int(e.get("deaths", 0)), "p_proof": e.get("proof", null)}
        var dd := int(e.get("daily_day", -1))
        args["p_daily_day"] = dd if dd >= 0 else null
        var r := await call_api("submit_run", args, true)
        if bool(r["ok"]):
            queue.pop_front()
            _announce_result(e, Util.clean_dict(r["data"]))
            _save_state()
            queue_changed.emit()
            await get_tree().create_timer(SEND_GAP).timeout
            continue
        var code := str(r["error"])
        if code == "too_fast" and retries < 5:
            retries += 1
            await get_tree().create_timer(SEND_GAP + 1.0).timeout
            continue
        if RETRY_LATER.has(code) or code == "too_fast":
            break                                   # stays in the queue, tried again later
        queue.pop_front()                           # the server refused this score for good
        if not bool(e.get("quiet", false)):
            _toast_push("SCORE NOT ACCEPTED", Util.error_text(r))
        _save_state()
        queue_changed.emit()
    _queue_busy = false
    _save_state()
    queue_changed.emit()


func _announce_result(e: Dictionary, d: Dictionary) -> void:
    if bool(e.get("quiet", false)):
        return
    var status := str(d.get("status", ""))
    if status == "flagged":
        _toast_push("SCORE IS BEING CHECKED", "It shows up after it was checked.")
    elif status == "ok":
        var rank := int(d.get("rank", 0))
        if rank > 0:
            _toast_push(Loc.t("LEVEL %d RANKING") % int(e.get("level", 0)), Loc.t("You are number %d in the world") % rank)


func _toast_push(title: String, text: String) -> void:
    if _toast != null:
        (_toast as Object).call("push", "reward", Loc.t(title), Loc.t(text), "")


## Puts the best runs that are already on this phone in the queue (once, after the first sign in).
func _backfill_once() -> void:
    if bool(sync["backfilled"]):
        return
    sync["backfilled"] = true
    var added := 0
    var keys: Array = GameData.best_times.keys()
    keys.sort_custom(func(a: Variant, b: Variant) -> bool: return int(str(a)) < int(str(b)))
    for k in keys:
        var lv := int(str(k))
        if lv < 1 or lv > GameData.TOTAL_LEVELS or added >= 100:
            continue
        var run: Variant = ReplayStore.load_run(lv, ReplayStore.KIND_BEST)
        if run == null or int(run.result) != 0 or float(run.time) <= 0.0:
            continue
        queue.append({"level": lv, "time_ms": roundi(float(run.time) * 1000.0), "deaths": int(run.deaths),
                "daily_day": -1, "proof": Util.proof_from_replay(run), "t": _now(), "quiet": true})
        added += 1
    _save_state()
    if added > 0:
        queue_changed.emit()


# ================================================================== game hooks
func _on_node_added(node: Node) -> void:
    var script: Script = node.get_script() as Script
    if script == null:
        return
    match script.resource_path:
        SCRIPT_RUNNER:
            _level_node = node
        SCRIPT_EXIT:
            node.connect("reached", _on_exit_reached)
        SCRIPT_MENU:
            node.ready.connect(_on_menu_ready.bind(node), CONNECT_ONE_SHOT)


func _on_exit_reached() -> void:
    if _level_node == null or not is_instance_valid(_level_node):
        return
    var node := _level_node
    if bool(node.get("_replay_mode")):
        return
    var level := int(node.get("_level"))
    if level < 1 or level > GameData.TOTAL_LEVELS:
        return
    if bool(node.get_meta("online_sent", false)):
        return
    node.set_meta("online_sent", true)
    var elapsed := float(node.get("_elapsed"))
    var deaths := int(node.get("_deaths"))
    if not is_signed_in():
        return                                      # the best runs are sent after the first sign in
    await get_tree().create_timer(FINISH_DELAY).timeout
    var time_ms := roundi(elapsed * 1000.0)
    var proof: Dictionary = {}
    var run: Variant = ReplayStore.load_run(level, ReplayStore.KIND_LAST)
    if run != null and int(run.result) == 0:
        proof = Util.proof_from_replay(run)
        if float(run.time) > 0.0:
            time_ms = roundi(float(run.time) * 1000.0)
    var daily_day := -1
    var daily: Dictionary = Util.clean_dict(Phase13.state.get("daily", {}))
    var today := P13Clock.day_index()
    if bool(daily.get("done", false)) and int(daily.get("level", -1)) == level and int(daily.get("day", -2)) == today:
        daily_day = today
    queue_run({"level": level, "time_ms": time_ms, "deaths": deaths, "daily_day": daily_day,
            "proof": proof if not proof.is_empty() else null, "quiet": false})


func _on_menu_ready(menu: Node) -> void:
    if not is_instance_valid(menu):
        return
    _menu_node = menu
    if is_signed_in():
        var now := _now()
        if now - _last_menu_sync > MENU_SYNC_EVERY:
            _last_menu_sync = now
            _push_profile_info()
            _process_queue()
            _auto_sync(false, _on_menu_sync.bind(menu))


func _on_menu_sync(result: Dictionary, menu: Node) -> void:
    if not bool(result.get("ok", false)):
        return
    match str(result.get("action", "")):
        "downloaded":
            if is_instance_valid(menu) and menu.is_inside_tree():
                _toast_push("CLOUD SAVE", "Progress loaded from the cloud")
                get_tree().reload_current_scene()
        "conflict":
            if is_instance_valid(menu) and menu.is_inside_tree() and menu is Control:
                OnlineUI.show_conflict(menu as Control, Util.clean_dict(result.get("data", {})))


# ================================================================== timers
func _on_data_changed() -> void:
    if is_signed_in() and _upload_due <= 0.0:
        _upload_due = float(_now()) + UPLOAD_DELAY


func _on_timer() -> void:
    _flush()
    if not is_signed_in() or profile.is_empty():
        return
    if not queue.is_empty():
        _process_queue()
    if _upload_due > 0.0 and float(_now()) >= _upload_due and not bool(sync["conflict"]):
        _upload_due = 0.0
        if local_signature() != int(sync["base_sig"]):
            _auto_sync(false, Callable())
