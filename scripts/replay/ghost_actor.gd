extends Node2D
## A ghost (Phase 15.2): a see-through copy of an earlier run that plays next to the player.
## It has no collision and touches nothing. The director tells it which second of the run to show.
## Origin = the feet, like the player.

const ReplayData = preload("res://scripts/replay/replay_data.gd")
const CharacterArt = preload("res://scripts/characters/character_art.gd")
const Characters = preload("res://scripts/characters/characters.gd")

const FADE_TIME := 1.2            # a ghost that has reached the end of its run fades out
const NAME_OFFSET := Vector2(0.0, -96.0)

var data = null                   # ReplayData
var tag := ""                     # text above the ghost
var colour := Color(1.0, 1.0, 1.0, 0.5)
var enabled := true               # the director switches a ghost off (Settings: ghost mode)

var _skin: Dictionary = {}
var _time := 0.0
var _pose: Dictionary = {}


func setup(run, label: String, tint: Color) -> void:
    data = run
    tag = label
    colour = tint
    var character_id: String = run.character if run.character != "" else GameData.selected_character
    var skin_id: String = run.skin if run.skin != "" else GameData.selected_skin(character_id)
    _skin = Characters.get_skin(character_id, skin_id)
    _pose = data.pose_at(0.0)


func _ready() -> void:
    set_time(0.0)


## Shows the moment `t` seconds after the start of the run.
func set_time(t: float) -> void:
    _time = t
    _pose = data.pose_at(t)
    global_position = _pose["pos"]
    var over: float = t - data.end_time()
    var alpha := colour.a
    if over > 0.0:
        alpha *= clampf(1.0 - over / FADE_TIME, 0.0, 1.0)
    modulate = Color(colour.r, colour.g, colour.b, alpha)
    visible = enabled and alpha > 0.01
    queue_redraw()


func _draw() -> void:
    if data == null or _pose.is_empty():
        return
    var anim_code: int = int(_pose["anim"])
    var anim: String = str(ReplayData.ANIM_NAMES[clampi(anim_code, 0, ReplayData.ANIM_NAMES.size() - 1)])
    var frame := int(_time * 2.0)
    var over: float = _time - data.end_time()
    if over > 0.0:      # the run is over: cheer at the exit, or fall apart where it died
        if data.result == ReplayData.RESULT_FINISHED:
            anim = "victory"
            frame = int(over * 7.0)
        else:
            anim = "death"
            frame = mini(int(over * 14.0), 3)
    elif anim == "run":
        frame = int(_time * 14.0)
    CharacterArt.draw(self, _skin, int(_pose["facing"]), bool(_pose["flipped"]), Color.TRANSPARENT, anim, frame)
    if tag != "":
        draw_string(ThemeDB.fallback_font, NAME_OFFSET + Vector2(-60.0, 0.0), tag, HORIZONTAL_ALIGNMENT_CENTER, 120.0, 15, Color(1, 1, 1, 0.9))
