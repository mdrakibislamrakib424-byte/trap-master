extends Control
## Added to the main menu by Phase 13 (nothing in main_menu.gd is edited):
##  - a strip at the top with player level + XP bar, coins and the SHOP button
##  - the ACHIEVEMENTS and DAILY CHALLENGE buttons open the real screens instead of "coming soon"
##  - the daily login reward pop-up (once per app start)

const UIKit = preload("res://scripts/ui/ui_kit.gd")
const P13UI = preload("res://scripts/phase13/p13_ui.gd")

const SCENE_SHOP := "res://scenes/phase13/shop.tscn"
const SCENE_ACHIEVEMENTS := "res://scenes/phase13/achievements.tscn"
const SCENE_CHALLENGES := "res://scenes/phase13/challenges.tscn"
const SCENE_PROFILE := "res://scenes/phase13/profile.tscn"

static var _popup_shown := false

var _menu: Control = null
var _chip: Button = null
var _xp_bar: ProgressBar = null
var _coins: Label = null
var _popup: Control = null
var _daily_button: Button = null


func setup(menu: Control) -> void:
    _menu = menu
    set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
    offset_bottom = 64.0
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    _build_bar()
    _rewire("ACHIEVEMENTS", _open_scene.bind(SCENE_ACHIEVEMENTS))
    _daily_button = _rewire("DAILY CHALLENGE", _open_scene.bind(SCENE_CHALLENGES))
    if _daily_button != null and Phase13.daily_attention():
        _daily_button.text = "DAILY CHALLENGE  !"
    GameData.data_changed.connect(_refresh)
    _refresh()
    if Phase13.login_can_claim() and not _popup_shown:
        _popup_shown = true
        _open_login_popup.call_deferred()


func _build_bar() -> void:
    var margin := MarginContainer.new()
    margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
    margin.add_theme_constant_override("margin_left", 64)
    margin.add_theme_constant_override("margin_right", 64)
    margin.add_theme_constant_override("margin_top", 8)
    add_child(margin)

    var row := HBoxContainer.new()
    row.mouse_filter = Control.MOUSE_FILTER_IGNORE
    row.alignment = BoxContainer.ALIGNMENT_END
    row.add_theme_constant_override("separation", 12)
    margin.add_child(row)

    _chip = UIKit.button("", "", Vector2(340, 52), 20)
    _chip.pressed.connect(_open_scene.bind(SCENE_PROFILE))
    _xp_bar = P13UI.bar(0.0, Color("6fd8ff"), 8.0)
    _xp_bar.anchor_left = 0.0
    _xp_bar.anchor_right = 1.0
    _xp_bar.anchor_top = 1.0
    _xp_bar.anchor_bottom = 1.0
    _xp_bar.offset_left = 14.0
    _xp_bar.offset_right = -14.0
    _xp_bar.offset_top = -13.0
    _xp_bar.offset_bottom = -5.0
    _chip.add_child(_xp_bar)
    row.add_child(_chip)

    var coin_panel := PanelContainer.new()
    coin_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _coins = UIKit.label("", 22, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
    _coins.size_flags_vertical = Control.SIZE_SHRINK_CENTER
    coin_panel.add_child(_coins)
    row.add_child(coin_panel)

    var shop := UIKit.button("SHOP", "PrimaryButton", Vector2(140, 52), 22)
    shop.pressed.connect(_open_scene.bind(SCENE_SHOP))
    row.add_child(shop)


func _refresh() -> void:
    if _chip == null:
        return
    var p: Dictionary = Phase13.level_progress()
    var lv := int(p["level"])
    _chip.text = Loc.t("LV %d") % lv + "  " + Phase13.rank_title(lv)
    _xp_bar.value = float(p["ratio"])
    _coins.text = Loc.t("COINS") + "  %d" % GameData.coins


## Finds a menu button by its text and replaces what it does. Only the connections made by the
## menu itself are removed, so the click sound stays.
func _rewire(prefix: String, target: Callable) -> Button:
    var btn := _find_button(_menu, prefix)
    if btn == null:
        push_warning("Phase 13: menu button '%s' not found (use the top bar instead)" % prefix)
        return null
    for conn in btn.pressed.get_connections():
        var c: Callable = conn["callable"]
        if c.get_object() == _menu:
            btn.pressed.disconnect(c)
    btn.pressed.connect(target)
    return btn


func _find_button(root: Node, prefix: String) -> Button:
    for child in root.get_children():
        if child == self:
            continue
        if child is Button and (child as Button).text.begins_with(prefix):
            return child as Button
        var found: Button = _find_button(child, prefix)
        if found != null:
            return found
    return null


func _open_scene(path: String) -> void:
    SceneManager.change_scene(path)


# ------------------------------------------------------------------ login pop-up
func _open_login_popup() -> void:
    if not is_instance_valid(_menu):
        return
    var d: Dictionary = UIKit.make_modal(_menu, "DAILY REWARD", 680.0, "LATER", _close_popup)
    _popup = d["root"]
    var c: VBoxContainer = d["content"]
    var info: Dictionary = Phase13.login_info()
    c.add_child(UIKit.label(Loc.t("Day %d in a row") % int(info["next_streak"]), 30, UIKit.C_TEXT, HORIZONTAL_ALIGNMENT_CENTER))
    c.add_child(UIKit.label(Phase13.reward_text(info["reward"]), 34, UIKit.C_GOLD, HORIZONTAL_ALIGNMENT_CENTER))
    var claim := UIKit.button("CLAIM", "PrimaryButton", Vector2(0, 76), 32)
    claim.pressed.connect(_on_claim.bind(claim))
    c.add_child(claim)


func _on_claim(btn: Button) -> void:
    Phase13.claim_login()
    btn.text = "CLAIMED!"
    btn.disabled = true
    get_tree().create_timer(0.9).timeout.connect(_close_popup)


func _close_popup() -> void:
    if _popup != null and is_instance_valid(_popup):
        _popup.queue_free()
    _popup = null
