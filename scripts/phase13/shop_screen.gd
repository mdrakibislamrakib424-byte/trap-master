extends Control
## Costume shop (Phase 13.2): coins buy costumes only. Nothing here changes how the game plays.
## Costumes with an "earn free" text can also be won through achievements, levels or weekly levels.

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const P13UI = preload("res://scripts/phase13/p13_ui.gd")
const AnimatedBackground = preload("res://scripts/ui/animated_background.gd")
const Characters = preload("res://scripts/characters/characters.gd")
const CharacterArt = preload("res://scripts/characters/character_art.gd")

var _filter := ""             # character id, "" = all
var _view_char := "red"
var _view_skin := "classic"
var _buy_armed := ""
var _coins: Label = null
var _tabs: HBoxContainer = null
var _list: VBoxContainer = null
var _figure: Node2D = null
var _name_label: Label = null
var _sub_label: Label = null
var _anim := 0.0


func _ready() -> void:
    theme = UIKit.get_theme()
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    AudioManager.play_music(AudioManager.MUSIC_MENU)
    add_child(AnimatedBackground.new())
    _view_char = GameData.selected_character
    _view_skin = GameData.selected_skin(_view_char)

    var col := P13UI.page(self)
    _coins = P13UI.header(col, "COSTUME SHOP", _on_back)
    var body := HBoxContainer.new()
    body.size_flags_vertical = Control.SIZE_EXPAND_FILL
    body.add_theme_constant_override("separation", 22)
    col.add_child(body)

    var card := PanelContainer.new()
    card.custom_minimum_size = Vector2(340, 0)
    body.add_child(card)
    var left := VBoxContainer.new()
    card.add_child(left)
    _name_label = UIKit.label("", 32, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
    left.add_child(_name_label)
    _sub_label = P13UI.wrapped("", 20)
    _sub_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    left.add_child(_sub_label)
    var anchor := Control.new()
    anchor.size_flags_vertical = Control.SIZE_EXPAND_FILL
    left.add_child(anchor)
    _figure = Node2D.new()
    _figure.draw.connect(_draw_figure)
    var holder := Node2D.new()
    holder.scale = Vector2(3.2, 3.2)
    holder.add_child(_figure)
    anchor.add_child(holder)
    anchor.resized.connect(func() -> void: holder.position = Vector2(anchor.size.x / 2.0, anchor.size.y - 10.0))
    left.add_child(P13UI.wrapped("Costumes are only for looks. Every character plays the same.", 18))

    var right := VBoxContainer.new()
    right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    right.add_theme_constant_override("separation", 10)
    body.add_child(right)
    _tabs = HBoxContainer.new()
    _tabs.add_theme_constant_override("separation", 8)
    right.add_child(_tabs)
    _list = P13UI.scroll_area(right)

    SceneManager.back_requested.connect(_on_back)
    _refresh()


func _process(delta: float) -> void:
    _anim += delta
    _figure.queue_redraw()


func _draw_figure() -> void:
    CharacterArt.draw(_figure, Characters.get_skin(_view_char, _view_skin), 1, false, Color.TRANSPARENT, "idle", int(_anim * 2.0))


## All costumes that cost coins (the Phase 9 ones and the Phase 13 ones).
func _items() -> Array:
    var out: Array = []
    for c in Characters.all():
        var cd: Dictionary = c
        for s in cd.get("skins", []):
            var sd: Dictionary = s
            var rule: Dictionary = sd.get("unlock", {})
            if str(rule.get("type", "")) != "coins":
                continue
            if _filter != "" and _filter != str(cd["id"]):
                continue
            out.append({"char": str(cd["id"]), "char_name": str(cd.get("name", "")), "skin": str(sd["id"]),
                    "skin_name": str(sd.get("name", "")), "price": int(rule.get("value", 0))})
    return out


func _refresh() -> void:
    _coins.text = Loc.t("COINS") + "  %d" % GameData.coins
    P13UI.clear(_tabs)
    var all_btn := UIKit.button("ALL", "PrimaryButton" if _filter == "" else "", Vector2(90, 52), 20)
    all_btn.pressed.connect(_set_filter.bind(""))
    _tabs.add_child(all_btn)
    for c in Characters.all():
        var cd: Dictionary = c
        var b := UIKit.button(str(cd.get("name", "")), "PrimaryButton" if _filter == str(cd["id"]) else "", Vector2(0, 52), 18)
        b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        b.pressed.connect(_set_filter.bind(str(cd["id"])))
        _tabs.add_child(b)

    P13UI.clear(_list)
    for it in _items():
        _list.add_child(_row(it))

    var info: Dictionary = Phase13.skin_info("%s:%s" % [_view_char, _view_skin])
    _name_label.text = str(info.get("name", ""))
    _sub_label.text = str(info.get("character", ""))
    _figure.queue_redraw()


func _row(it: Dictionary) -> PanelContainer:
    var key := "%s:%s" % [it["char"], it["skin"]]
    var owned: bool = GameData.owned.has(key)
    var price := int(it["price"])
    var card := PanelContainer.new()
    card.mouse_filter = Control.MOUSE_FILTER_PASS
    var h := HBoxContainer.new()
    h.mouse_filter = Control.MOUSE_FILTER_PASS
    h.add_theme_constant_override("separation", 14)
    card.add_child(h)

    var mid := VBoxContainer.new()
    mid.mouse_filter = Control.MOUSE_FILTER_PASS
    mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    mid.add_theme_constant_override("separation", 0)
    h.add_child(mid)
    var look := UIKit.button("%s  -  %s" % [Loc.t(str(it["char_name"])), Loc.t(str(it["skin_name"]))], "", Vector2(0, 50), 22)
    look.alignment = HORIZONTAL_ALIGNMENT_LEFT
    look.pressed.connect(_on_preview.bind(str(it["char"]), str(it["skin"])))
    mid.add_child(look)
    var meta: Dictionary = Phase13.skin_info(key)
    var earn := str(meta.get("earn", ""))
    if earn != "" and str(meta.get("source", "shop")) != "shop" and not owned:
        mid.add_child(UIKit.label(Loc.t(earn) + "  " + Loc.t("(or buy it)"), 17, GameData.safe_color(UIKit.C_GREEN)))

    var equipped: bool = GameData.selected_character == str(it["char"]) and GameData.selected_skin(str(it["char"])) == str(it["skin"])
    var action: Button = null
    if owned:
        action = UIKit.button("IN USE" if equipped else "EQUIP", "LevelDoneButton" if equipped else "", Vector2(190, 56), 22)
        action.disabled = equipped
        action.pressed.connect(_on_equip.bind(str(it["char"]), str(it["skin"])))
    else:
        var text := Loc.t("BUY") + "  %d" % price
        if _buy_armed == key:
            text = Loc.t("TAP AGAIN") + "  %d" % price
        elif GameData.coins < price:
            text = Loc.t("NEED") + " %d" % (price - GameData.coins)
        action = UIKit.button(text, "PrimaryButton" if GameData.coins >= price else "", Vector2(190, 56), 22)
        action.disabled = GameData.coins < price
        action.pressed.connect(_on_buy.bind(key, price, str(it["char"]), str(it["skin"])))
    h.add_child(action)
    return card


func _set_filter(id: String) -> void:
    _filter = id
    _buy_armed = ""
    _refresh()


func _on_preview(character: String, skin: String) -> void:
    _view_char = character
    _view_skin = skin
    _refresh()


func _on_equip(character: String, skin: String) -> void:
    GameData.select_look(character, skin)
    _on_preview(character, skin)


func _on_buy(key: String, price: int, character: String, skin: String) -> void:
    _view_char = character
    _view_skin = skin
    if _buy_armed != key:
        _buy_armed = key
        _refresh()
        return
    _buy_armed = ""
    if Phase13.buy_skin(key, price):
        GameData.select_look(character, skin)
        AudioManager.play_sfx("checkpoint")
    _refresh()


func _on_back() -> void:
    SceneManager.change_scene(SceneManager.MAIN_MENU)
