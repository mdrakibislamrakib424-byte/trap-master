extends CanvasLayer
## Scene switching with a short fade, plus Android back-button signal.

signal back_requested

const MAIN_MENU := "res://scenes/main_menu.tscn"
const LEVEL_SELECT := "res://scenes/level_select.tscn"
const GAME := "res://scenes/game_placeholder.tscn"
const TEST_ROOM := "res://scenes/test_room.tscn"
const TRAP_ROOM := "res://scenes/trap_room.tscn"
const BOSS_ROOM := "res://scenes/boss_room.tscn"
const CHARACTERS := "res://scenes/characters.tscn"
const LEVEL := "res://scenes/level.tscn"
const LEVEL_DATA := "res://data/levels/level_%02d.json"
const CONTROLS_EDITOR := "res://scenes/controls_editor.tscn"
const TUTORIAL := "res://scenes/tutorial.tscn"

const FADE_TIME := 0.18

var _fade: ColorRect
var _busy := false


func _ready() -> void:
    layer = 100
    process_mode = Node.PROCESS_MODE_ALWAYS
    _fade = ColorRect.new()
    _fade.color = Color.BLACK
    _fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _fade.modulate.a = 0.0
    add_child(_fade)


func change_scene(path: String) -> void:
    if _busy:
        return
    _busy = true
    _fade.mouse_filter = Control.MOUSE_FILTER_STOP
    var out_tween := create_tween()
    out_tween.tween_property(_fade, "modulate:a", 1.0, FADE_TIME)
    await out_tween.finished
    get_tree().change_scene_to_file(path)
    await get_tree().process_frame
    await get_tree().process_frame
    var in_tween := create_tween()
    in_tween.tween_property(_fade, "modulate:a", 0.0, FADE_TIME)
    await in_tween.finished
    _fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _busy = false


func level_data_path(number: int) -> String:
    return LEVEL_DATA % number


func level_exists(number: int) -> bool:
    return FileAccess.file_exists(level_data_path(number))


## Opens a real level. Levels that are not built yet open the "coming soon" screen.
func play_level(number: int) -> void:
    if GameData.ad_lock_level == number and AdManager.enabled:
        AdManager.ask_rewarded(Loc.t("LEVEL LOCKED"), Loc.t("You died 5 times. Watch a short ad to play this level again."), func(ok: bool) -> void:
            if ok:
                GameData.set_ad_lock(0)
                play_level(number)
        )
        return
    GameData.selected_level = number
    if level_exists(number):
        change_scene(LEVEL)
    else:
        change_scene(GAME)


func _notification(what: int) -> void:
    if what == NOTIFICATION_WM_GO_BACK_REQUEST:
        back_requested.emit()
