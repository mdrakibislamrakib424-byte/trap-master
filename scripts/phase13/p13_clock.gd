extends RefCounted
## Date helpers for the daily / weekly systems (Phase 13). Everything uses the phone's local date.
## Day numbers count days since 1970-01-01, so they are easy to compare and to save.

const DAY := 86400


static func local_seconds() -> int:
    var tz: Dictionary = Time.get_time_zone_from_system()
    return int(Time.get_unix_time_from_system()) + int(tz.get("bias", 0)) * 60


static func day_index() -> int:
    return floori(local_seconds() / float(DAY))


## 0 = Sunday ... 6 = Saturday (1970-01-01 was a Thursday).
static func weekday(day: int) -> int:
    return posmod(day + 4, 7)


## Weeks start on Monday.
static func week_index(day: int) -> int:
    return floori((day + 3) / 7.0)


static func seconds_left_today() -> int:
    return DAY - posmod(local_seconds(), DAY)


## Seconds until the next Monday 00:00 (the weekly reset).
static func seconds_left_week(day: int) -> int:
    var since_monday := posmod(weekday(day) + 6, 7)
    return seconds_left_today() + (6 - since_monday) * DAY


static func date_text(day: int) -> String:
    return Time.get_date_string_from_unix_time(day * DAY)


## "05:12:09" for short times, "2d 05h" for long ones.
static func duration_text(seconds: int) -> String:
    var s := maxi(seconds, 0)
    var days := floori(s / float(DAY))
    var hours := floori(posmod(s, DAY) / 3600.0)
    var minutes := floori(posmod(s, 3600) / 60.0)
    var secs := posmod(s, 60)
    if days > 0:
        return "%dd %02dh" % [days, hours]
    return "%02d:%02d:%02d" % [hours, minutes, secs]
