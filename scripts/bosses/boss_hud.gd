extends CanvasLayer
## Boss health bar (Phase 8). Top centre: name, one segment per hit point and a
## row of phase pips. Slides in on the intro, flashes when the boss is hit and
## fades out when the boss is defeated. The boss creates it as its own child.

var _ctl: Control = null
var _name: String = "BOSS"
var _hp_max: int = 3
var _hp: int = 3
var _phase: int = 1
var _phases: int = 1
var _slide: float = 0.0
var _alpha: float = 0.0
var _shown: bool = false
var _flash: float = 0.0
var _flash_seg: int = -1


func _ready() -> void:
    layer = 6
    _ctl = Control.new()
    _ctl.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _ctl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _ctl.draw.connect(_draw_bar)
    add_child(_ctl)


func setup(boss_name: String, hp_max: int, phases: int) -> void:
    _name = boss_name.to_upper()
    _hp_max = hp_max
    _hp = hp_max
    _phases = maxi(phases, 1)


func show_boss() -> void:
    _shown = true


func hide_boss() -> void:
    _shown = false


func set_hp(hp: int) -> void:
    _hp = hp
    _flash = 0.0


func hit(hp: int) -> void:
    _flash_seg = hp
    _hp = hp
    _flash = 1.0


func set_phase(index: int) -> void:
    _phase = index


func _process(delta: float) -> void:
    var target_slide: float = 1.0 if _shown else 0.0
    _slide = move_toward(_slide, target_slide, delta * 2.5)
    _alpha = move_toward(_alpha, target_slide, delta * (2.5 if _shown else 1.2))
    _flash = maxf(_flash - delta * 2.5, 0.0)
    if _ctl != null and (_alpha > 0.0 or _slide > 0.0):
        _ctl.queue_redraw()


func _draw_bar() -> void:
    if _alpha <= 0.01:
        return
    var vw: float = get_viewport().get_visible_rect().size.x
    var bar_w: float = 460.0
    var x: float = (vw - bar_w) * 0.5
    var y: float = 44.0 - (1.0 - _slide) * 70.0
    var font: Font = ThemeDB.fallback_font
    var a: float = _alpha
    _ctl.draw_string_outline(font, Vector2(x, y - 8.0), _name, HORIZONTAL_ALIGNMENT_CENTER, bar_w, 24, 6, Color(0.0, 0.0, 0.0, a))
    _ctl.draw_string(font, Vector2(x, y - 8.0), _name, HORIZONTAL_ALIGNMENT_CENTER, bar_w, 24, Color(1.0, 0.9, 0.55, a))
    _ctl.draw_rect(Rect2(x - 6.0, y - 2.0, bar_w + 12.0, 34.0), Color(0.05, 0.03, 0.08, 0.8 * a))
    var gap: float = 6.0
    var seg_w: float = (bar_w - gap * float(_hp_max - 1)) / float(_hp_max)
    for i in _hp_max:
        var sx: float = x + i * (seg_w + gap)
        var r := Rect2(sx, y + 2.0, seg_w, 22.0)
        _ctl.draw_rect(r, Color(0.2, 0.1, 0.12, a))
        if i < _hp:
            _ctl.draw_rect(r, Color(0.9, 0.18, 0.25, a))
            _ctl.draw_rect(Rect2(sx, y + 2.0, seg_w, 7.0), Color(1.0, 0.5, 0.55, a))
        elif i == _flash_seg and _flash > 0.0:
            _ctl.draw_rect(r, Color(1.0, 1.0, 1.0, _flash * a))
    var pip_x: float = x + bar_w * 0.5 - float(_phases - 1) * 9.0
    for i in _phases:
        var col := Color(1.0, 0.85, 0.3, a) if i < _phase else Color(0.4, 0.35, 0.3, a)
        _ctl.draw_circle(Vector2(pip_x + i * 18.0, y + 29.0), 4.0, col)
