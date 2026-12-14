extends Node2D
## Death location markers (Phase 15.4). A small skull is drawn where the player died in earlier
## runs. The more deaths happened on one spot, the bigger and stronger the skull gets, and
## from two deaths on it shows the number. Together they form a heat map of the level.
## A new death makes a ring grow around its skull.

const MAX_DRAWN := 60              # only the deadliest spots are drawn (the data may hold more)
const PULSE_TIME := 0.9

var _spots: Array = []             # [{"pos": Vector2, "count": int}], deadliest first
var _max := 1
var _pulse_pos := Vector2.ZERO
var _pulse_t := -1.0


func _ready() -> void:
    set_process(false)
    visible = GameData.death_marks


func set_spots(spots: Array) -> void:
    _spots = spots.slice(0, MAX_DRAWN)
    _max = 1
    for s in _spots:
        _max = maxi(_max, int((s as Dictionary)["count"]))
    queue_redraw()


## Switches the markers on or off (Settings and pause menu).
func apply_setting() -> void:
    visible = GameData.death_marks


## A new death: a ring grows around the place.
func pulse(at: Vector2) -> void:
    _pulse_pos = at
    _pulse_t = 0.0
    set_process(true)
    queue_redraw()


func _process(delta: float) -> void:
    _pulse_t += delta
    if _pulse_t >= PULSE_TIME:
        _pulse_t = -1.0
        set_process(false)
    queue_redraw()


func _draw() -> void:
    var font := ThemeDB.fallback_font
    for s in _spots:
        var count := int((s as Dictionary)["count"])
        var heat := sqrt(float(count) / float(_max))
        var radius := 9.0 + 9.0 * heat
        var alpha := 0.35 + 0.4 * heat
        var p: Vector2 = (s as Dictionary)["pos"] + Vector2(0.0, -radius - 6.0)
        var body := GameData.danger_color(Color(1.0, 0.45, 0.5, alpha))
        var dark := Color(0.1, 0.02, 0.05, minf(alpha + 0.3, 1.0))
        draw_circle(p, radius, body)                                   # skull
        draw_rect(Rect2(p + Vector2(-radius * 0.5, radius * 0.6), Vector2(radius, radius * 0.6)), body)   # jaw
        draw_circle(p + Vector2(-radius * 0.38, -radius * 0.1), radius * 0.26, dark)                       # eyes
        draw_circle(p + Vector2(radius * 0.38, -radius * 0.1), radius * 0.26, dark)
        draw_rect(Rect2(p + Vector2(-radius * 0.08, radius * 0.25), Vector2(radius * 0.16, radius * 0.2)), dark)   # nose
        if count >= 2:
            var text := "x%d" % count
            var at := p + Vector2(radius + 3.0, -radius * 0.2)
            draw_string(font, at + Vector2(1.5, 1.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 16, Color(0, 0, 0, 0.8))
            draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 16, Color(1, 1, 1, minf(alpha + 0.3, 1.0)))
    if _pulse_t >= 0.0:
        var k := _pulse_t / PULSE_TIME
        var ring := GameData.danger_color(Color(1.0, 0.3, 0.35, 1.0 - k))
        draw_arc(_pulse_pos + Vector2(0.0, -20.0), 14.0 + 70.0 * k, 0.0, TAU, 40, ring, 4.0)
