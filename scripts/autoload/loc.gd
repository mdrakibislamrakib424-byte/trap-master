extends Node
## Language support (Phase 12): English and Bangla.
##
## The English text of the game is the key. data/lang/bn.json maps an English text to its Bangla
## text. Labels and buttons translate themselves when their text is a key (Godot does that for
## every Control), so most screens need no code. Texts that are built with a number, for example
## "Level %d", are translated first and filled in afterwards:  Loc.t("Level %d") % number
##
## Bangla needs a font with Bengali letters. The game's built-in font has none, so the UI theme
## gets a fallback list: assets/fonts/bangla.ttf if it exists, otherwise the Bengali font that
## every Android phone ships with (Noto Sans Bengali).

signal language_changed

const LANGUAGES := {"en": "English", "bn": "বাংলা"}
const BN_PATH := "res://data/lang/bn.json"
const BUNDLED_FONT := "res://assets/fonts/bangla.ttf"

var _loaded := false
var _font: Font = null


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    _load_bangla()
    apply(GameData.language, false)


func _load_bangla() -> void:
    if _loaded:
        return
    _loaded = true
    var f := FileAccess.open(BN_PATH, FileAccess.READ)
    if f == null:
        push_warning("Bangla translation file not found: %s" % BN_PATH)
        return
    var parsed: Variant = JSON.parse_string(f.get_as_text())
    f.close()
    if typeof(parsed) != TYPE_DICTIONARY:
        push_warning("Bangla translation file is invalid")
        return
    var tr_bn := Translation.new()
    tr_bn.locale = "bn"
    var table: Dictionary = parsed
    for key in table:
        var value := str(table[key])
        if value != "":
            tr_bn.add_message(StringName(str(key)), StringName(value))
    TranslationServer.add_translation(tr_bn)


## Switches the language. Screens that are already open keep their old text until they are built
## again, so callers reload the scene (the settings screen does).
func apply(code: String, announce: bool = true) -> void:
    if not LANGUAGES.has(code):
        code = "en"
    GameData.language = code
    TranslationServer.set_locale(code)
    if announce:
        language_changed.emit()


func current() -> String:
    return GameData.language


func is_bangla() -> bool:
    return GameData.language == "bn"


## Translates a text that is not shown directly by a Label or Button (for example one that is
## built with %).
func t(text: String) -> String:
    return String(TranslationServer.translate(StringName(text)))


## "1 day" / "5 days" in the current language.
func days(n: int) -> String:
    return (t("%d day") if n == 1 else t("%d days")) % n


## Font for the UI theme: the normal font, then Bangla fallbacks.
func ui_font() -> Font:
    if _font != null:
        return _font
    var variation := FontVariation.new()
    variation.base_font = ThemeDB.fallback_font
    var fallbacks: Array[Font] = []
    if ResourceLoader.exists(BUNDLED_FONT):
        var bundled: Variant = load(BUNDLED_FONT)
        if bundled is Font:
            fallbacks.append(bundled)
    var system := SystemFont.new()
    system.font_names = PackedStringArray(["Noto Sans Bengali", "Noto Sans Bengali UI", "Hind Siliguri", "Nirmala UI", "Vrinda", "sans-serif"])
    fallbacks.append(system)
    variation.fallbacks = fallbacks
    _font = variation
    return _font
