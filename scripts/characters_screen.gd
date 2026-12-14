extends Control
## Character collection (Phase 9): pick a character and a skin, with a live preview.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const AnimatedBackground = preload("res://scripts/ui/animated_background.gd")
const Characters = preload("res://scripts/characters/characters.gd")
const CharacterArt = preload("res://scripts/characters/character_art.gd")
const PREVIEW_SCALE := 3.5

var _viewed := "red"        # character being looked at
var _preview_skin := "classic"
var _anchor: Control = null
var _figure: Node2D = null
var _tween: Tween = null
var _name_label: Label = null
var _title_label: Label = null
var _info_label: Label = null
var _coins_label: Label = null
var _character_grid: GridContainer = null
var _skin_box: VBoxContainer = null
var _buy_armed := ""
var _anim_time := 0.0


func _ready() -> void:
    theme = UIKit.get_theme()
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    AudioManager.play_music(AudioManager.MUSIC_MENU)
    add_child(AnimatedBackground.new())
    _viewed = GameData.selected_character
    _preview_skin = GameData.selected_skin(_viewed)
    _build()
    _refresh()
    SceneManager.back_requested.connect(_on_back)


func _build() -> void:
    var margin := MarginContainer.new()
    margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    for side in ["left", "right"]:
        margin.add_theme_constant_override("margin_" + side, 56)
    for side in ["top", "bottom"]:
        margin.add_theme_constant_override("margin_" + side, 24)
    add_child(margin)

    var col := VBoxContainer.new()
    col.add_theme_constant_override("separation", 14)
    margin.add_child(col)

    var top := HBoxContainer.new()
    var back := UIKit.button("BACK", "", Vector2(160, 60), 24)
    back.pressed.connect(_on_back)
    top.add_child(back)
    var title := UIKit.label("CHARACTERS", 44, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
    title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    top.add_child(title)
    _coins_label = UIKit.label("", 26, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
    _coins_label.custom_minimum_size = Vector2(160, 0)
    top.add_child(_coins_label)
    col.add_child(top)

    var body := HBoxContainer.new()
    body.size_flags_vertical = Control.SIZE_EXPAND_FILL
    body.add_theme_constant_override("separation", 24)
    col.add_child(body)

    var card := PanelContainer.new()
    card.custom_minimum_size = Vector2(380, 0)
    body.add_child(card)
    var left := VBoxContainer.new()
    card.add_child(left)
    _name_label = UIKit.label("", 38, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
    left.add_child(_name_label)
    _title_label = UIKit.label("", 20, UIKit.C_MUTED, HORIZONTAL_ALIGNMENT_CENTER)
    left.add_child(_title_label)
    _anchor = Control.new()
    _anchor.size_flags_vertical = Control.SIZE_EXPAND_FILL
    left.add_child(_anchor)
    _figure = Node2D.new()
    _figure.draw.connect(_draw_figure)
    var holder := Node2D.new()      # scaled holder, so animations can change the figure freely
    holder.scale = Vector2(PREVIEW_SCALE, PREVIEW_SCALE)
    holder.add_child(_figure)
    _anchor.add_child(holder)
    _anchor.resized.connect(func() -> void: holder.position = Vector2(_anchor.size.x / 2.0, _anchor.size.y - 12.0))
    var cheer := UIKit.button("VICTORY DANCE", "", Vector2(0, 56), 20)
    cheer.pressed.connect(_on_cheer)
    left.add_child(cheer)

    var right := VBoxContainer.new()
    right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    right.add_theme_constant_override("separation", 12)
    body.add_child(right)
    _character_grid = GridContainer.new()
    _character_grid.columns = 5
    _character_grid.add_theme_constant_override("h_separation", 10)
    _character_grid.add_theme_constant_override("v_separation", 10)
    right.add_child(_character_grid)
    right.add_child(UIKit.label("SKINS", 20, UIKit.C_MUTED))
    _skin_box = VBoxContainer.new()
    _skin_box.add_theme_constant_override("separation", 10)
    right.add_child(_skin_box)
    _info_label = UIKit.label("All characters run and jump the same. Only the looks differ.", 20, UIKit.C_MUTED)
    _info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    right.add_child(_info_label)


func _draw_figure() -> void:
    var dancing := _tween != null and _tween.is_valid() and _tween.is_running()
    CharacterArt.draw(_figure, Characters.get_skin(_viewed, _preview_skin), 1, false, Color.TRANSPARENT,
            "victory" if dancing else "idle", int(_anim_time * (7.0 if dancing else 2.0)))


func _process(delta: float) -> void:
    _anim_time += delta
    _figure.queue_redraw()


func _refresh() -> void:
    var character := Characters.get_character(_viewed)
    _name_label.text = str(character.get("name", ""))
    _title_label.text = str(character.get("title", ""))
    _coins_label.text = Loc.t("COINS") + "  %d" % GameData.coins
    _figure.queue_redraw()

    for child in _character_grid.get_children():
        _character_grid.remove_child(child)
        child.queue_free()
    for c in Characters.all():
        var id := str(c["id"])
        var open := GameData.is_unlocked(id, c.get("unlock", {}))
        var text := str(c["name"]) if open else "%s (%s)" % [str(c["name"]), Loc.t("LOCKED")]
        var button := UIKit.button(text, "PrimaryButton" if id == _viewed else "", Vector2(0, 64), 22)
        button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        button.pressed.connect(_on_character.bind(id))
        _character_grid.add_child(button)

    for child in _skin_box.get_children():
        _skin_box.remove_child(child)
        child.queue_free()
    var character_open := GameData.is_unlocked(_viewed, character.get("unlock", {}))
    for s in character.get("skins", []):
        var skin_id := str(s["id"])
        var key := "%s:%s" % [_viewed, skin_id]
        var rule: Dictionary = s.get("unlock", {})
        var open := character_open and GameData.is_unlocked(key, rule)
        var text := str(s["name"])
        if open and GameData.selected_character == _viewed and GameData.selected_skin(_viewed) == skin_id:
            text += "   -   IN USE"
        elif not open:
            text += "   -   " + _requirement(rule)
            if _buy_armed == key:
                text = Loc.t("TAP AGAIN TO BUY") + "  %s" % str(s["name"])
        var button := UIKit.button(text, "LevelDoneButton" if open else "", Vector2(0, 58), 22)
        button.pressed.connect(_on_skin.bind(skin_id))
        _skin_box.add_child(button)


func _requirement(rule: Dictionary) -> String:
    match str(rule.get("type", "free")):
        "level":
            return Loc.t("Finish level %d") % int(rule.get("value", 0))
        "boss":
            return "Defeat the World 1 boss"
        "stars":
            return Loc.t("Find %d secret stars") % int(rule.get("value", 0))
        "coins":
            return Loc.t("%d coins") % int(rule.get("value", 0))
    return "Locked"


func _on_character(id: String) -> void:
    _viewed = id
    _buy_armed = ""
    _preview_skin = GameData.selected_skin(id)
    if GameData.is_unlocked(id, Characters.get_character(id).get("unlock", {})):
        GameData.select_look(id, _preview_skin)
    _reset_figure()
    _refresh()


func _on_skin(skin_id: String) -> void:
    _preview_skin = skin_id       # locked skins can still be previewed
    var key := "%s:%s" % [_viewed, skin_id]
    var rule: Dictionary = Characters.get_skin(_viewed, skin_id).get("unlock", {})
    if not GameData.is_unlocked(_viewed, Characters.get_character(_viewed).get("unlock", {})):
        _buy_armed = ""
    elif GameData.is_unlocked(key, rule):
        GameData.select_look(_viewed, skin_id)
        _buy_armed = ""
    elif str(rule.get("type", "")) == "coins" and GameData.coins >= int(rule.get("value", 0)):
        if _buy_armed == key:
            GameData.buy(key, int(rule.get("value", 0)))
            GameData.select_look(_viewed, skin_id)
            _buy_armed = ""
        else:
            _buy_armed = key
    else:
        _buy_armed = ""
    _refresh()


func _reset_figure() -> void:
    if _tween != null and _tween.is_valid():
        _tween.kill()
    _figure.position = Vector2.ZERO
    _figure.rotation = 0.0
    _figure.scale = Vector2.ONE


func _on_cheer() -> void:
    _reset_figure()
    _tween = CharacterArt.play_victory(_figure, str(Characters.get_character(_viewed).get("victory", "jump")))


func _on_back() -> void:
    SceneManager.change_scene(SceneManager.MAIN_MENU)
