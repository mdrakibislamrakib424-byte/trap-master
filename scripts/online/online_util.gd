extends RefCounted
## Phase 17: small helpers without any network code (so they are easy to test).

const DEATH_FACTOR := 10000000      # "deaths:<level>" boards: value = deaths * DEATH_FACTOR + time in ms
const MAX_PROOF_STEP := 100000

## Error codes (from the server or made by the game) -> text for the player.
const ERROR_TEXT := {
    "offline": "No internet connection.",
    "timeout": "The server did not answer in time. Try again later.",
    "server": "The server has a problem. Try again later.",
    "not_configured": "Online is not set up in this version of the game.",
    "not_signed_in": "Please sign in first.",
    "auth": "Your sign-in is not valid any more. Please sign in again.",
    "invalid_credentials": "Wrong e-mail or password.",
    "user_already_exists": "There is already an account with this e-mail.",
    "weak_password": "This password is too weak. Use at least 8 characters.",
    "email_not_confirmed": "Please open the e-mail we sent you and confirm your address first.",
    "rate_limited": "Too many tries. Wait a moment and try again.",
    "bad_email": "This e-mail address does not look right.",
    "bad_password": "The password needs at least 8 characters.",
    "bad_name": "The name needs 3 to 16 letters, numbers or _ (no spaces).",
    "name_taken": "This name is already taken. Try another one.",
    "no_profile": "Choose a player name first.",
    "no_such_friend": "No player has this friend code.",
    "self_friend": "That is your own friend code.",
    "too_many_friends": "You cannot follow more than 100 friends.",
    "too_fast": "Please wait a moment.",
    "too_many": "Too many scores today. Try again tomorrow.",
    "impossible_time": "This time is not possible, so it was not accepted.",
    "bad_proof": "The record of this run does not fit, so it was not accepted.",
    "banned": "This account cannot use online features.",
    "no_cloud_save": "There is no cloud save yet.",
    "bad_save": "The cloud save is damaged or too big.",
    "level_not_found": "This level is not available any more.",
    "too_many_uploads": "You shared many levels today. Try again tomorrow.",
    "level_limit": "You cannot share more than 30 levels. Delete one first.",
    "bad_level_name": "The level name needs 1 to 40 letters.",
    "bad_level_code": "This level cannot be shared.",
    "bad_board": "The server refused this. Try again later.",
    "bad_deaths": "The server refused this. Try again later.",
    "bad_level": "The server refused this. Try again later.",
    "bad_scope": "The server refused this. Try again later.",
    "bad_time": "The server refused this. Try again later.",
    "below_minimum": "You need at least 110 USD to withdraw.",
    "bad_method": "Choose a payment method.",
    "bad_account": "The account number does not look right.",
    "request_pending": "You already have a request that is waiting.",
    "server_message": "The server refused this. Try again later.",
}


static func make_fail(code: String, status: int = 0, message: String = "") -> Dictionary:
    return {"ok": false, "status": status, "data": null, "error": code, "message": message}


static func error_text(result: Dictionary) -> String:
    var code := str(result.get("error", ""))
    if ERROR_TEXT.has(code):
        return Loc.t(str(ERROR_TEXT[code]))
    return Loc.t(str(ERROR_TEXT["server_message"]))


## Turns a failed answer of the server into {"ok": false, "error": code, ...}.
## PostgREST (functions) answers {"message": "name_taken"}; GoTrue (sign in) answers {"error_code": ..., "msg": ...}.
static func classify(status: int, parsed: Variant) -> Dictionary:
    var message := ""
    var gotrue_code := ""
    if parsed is Dictionary:
        var d: Dictionary = parsed
        gotrue_code = str(d.get("error_code", ""))
        for key in ["message", "msg", "error_description", "error"]:
            if d.has(key) and str(d[key]) != "":
                message = str(d[key])
                break
    var code := ""
    if ERROR_TEXT.has(message):
        code = message                                  # a code raised by one of our functions
    elif ERROR_TEXT.has(gotrue_code):
        code = gotrue_code
    elif gotrue_code == "user_already_exists" or message.to_lower().find("already registered") >= 0:
        code = "user_already_exists"
    elif gotrue_code == "over_request_rate_limit" or gotrue_code == "over_email_send_rate_limit" or status == 429:
        code = "rate_limited"
    elif gotrue_code == "validation_failed" and message.to_lower().find("email") >= 0:
        code = "bad_email"
    elif message.to_lower().find("invalid login") >= 0:
        code = "invalid_credentials"
    elif message.to_lower().find("password") >= 0 and message.to_lower().find("least") >= 0:
        code = "weak_password"
    elif status == 401 or status == 403:
        code = "auth"
    elif status >= 500:
        code = "server"
    else:
        code = "server_message"
    return {"ok": false, "status": status, "data": parsed, "error": code, "message": message}


static func valid_email(text: String) -> bool:
    var t := text.strip_edges()
    if t.length() < 5 or t.length() > 120 or t.find(" ") >= 0:
        return false
    var at := t.find("@")
    return at > 0 and t.rfind(".") > at + 1 and t.rfind(".") < t.length() - 1 and t.count("@") == 1


static func valid_name(text: String) -> bool:
    var t := text.strip_edges()
    if t.length() < 3 or t.length() > 16:
        return false
    for i in t.length():
        var c := t.unicode_at(i)
        var ok := (c >= 48 and c <= 57) or (c >= 65 and c <= 90) or (c >= 97 and c <= 122) or c == 95
        if not ok:
            return false
    return true


## What the server needs to check a run: the number of samples, the length, where the run ended and the
## biggest jump between two samples. d is a ReplayData (replay_data.gd).
static func proof_from_replay(d: Variant) -> Dictionary:
    if d == null:
        return {}
    var n: int = d.count()
    if n < 2:
        return {}
    var step := 0.0
    for i in range(1, n):
        var dx := float(int(d.xs[i]) - int(d.xs[i - 1]))
        var dy := float(int(d.ys[i]) - int(d.ys[i - 1]))
        step = maxf(step, sqrt(dx * dx + dy * dy))
    return {
        "n": n,
        "dur": roundi(float(d.end_time()) * 1000.0),
        "ex": int(d.xs[n - 1]),
        "ey": int(d.ys[n - 1]),
        "step": mini(roundi(step), MAX_PROOF_STEP),
    }


## Text of a leaderboard value. board = "time:3", "deaths:3", "daily:20800", "week:2970" or "overall".
static func value_text(board: String, value: int, extra: int) -> String:
    if board.begins_with("time:") or board.begins_with("daily:"):
        return GameData.format_time(float(value) / 1000.0)
    if board.begins_with("deaths:"):
        var deaths := floori(float(value) / float(DEATH_FACTOR))
        var ms := value % DEATH_FACTOR
        return (Loc.t("%d deaths") % deaths) + "  -  " + GameData.format_time(float(ms) / 1000.0)
    if board.begins_with("week:"):
        return Loc.t("%d points") % value
    return Loc.t("%d levels") % value + "  -  " + GameData.format_time(float(extra) / 1000.0)


static func week_of_day(day: int) -> int:
    return floori((day + 3) / 7.0)


static func clean_dict(v: Variant) -> Dictionary:
    if v is Dictionary:
        return v as Dictionary
    return {}


static func clean_array(v: Variant) -> Array:
    if v is Array:
        return v as Array
    return []
