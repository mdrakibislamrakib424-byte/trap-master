extends Area2D
## Level exit door (Phase 6). Origin: bottom-centre of the door.
## It glows gold, so it can be told apart from the fake doors and exits.

const Art = preload("res://scripts/art/art.gd")

signal reached

var _t := 0.0
var _done := false


func _ready() -> void:
    monitorable = false
    var cs := CollisionShape2D.new()
    var shape := RectangleShape2D.new()
    shape.size = Vector2(52.0, 104.0)
    cs.shape = shape
    cs.position = Vector2(0.0, -52.0)
    add_child(cs)
    body_entered.connect(_on_body_entered)
    if GameData.high_quality and Art.tex("glow") != null:
        var light := Art.glow(Color(1.0, 0.75, 0.25, 0.55), 120.0)
        light.position = Vector2(0.0, -54.0)
        add_child(light)


func _on_body_entered(body: Node2D) -> void:
    if _done or not body.is_in_group("player"):
        return
    _done = true
    reached.emit()


func _process(delta: float) -> void:
    _t += delta
    queue_redraw()


func _draw() -> void:
    var pulse := 0.5 + 0.5 * sin(_t * 3.0)
    for i in 4:
        draw_circle(Vector2(0.0, -52.0), 90.0 - i * 16.0, Color(1.0, 0.8, 0.25, 0.04 + 0.02 * i + 0.03 * pulse))
    if Art.put(self, "door", Rect2(-32.0, -108.0, 64.0, 108.0)):
        draw_string(ThemeDB.fallback_font, Vector2(-40.0, -118.0), "EXIT", HORIZONTAL_ALIGNMENT_CENTER, 80.0, 20, Color("ffd966"))
        return
    draw_rect(Rect2(-32.0, -108.0, 64.0, 108.0), Color("3a2a10"))
    draw_rect(Rect2(-26.0, -102.0, 52.0, 102.0), Color("c98a1a"))
    draw_rect(Rect2(-26.0, -102.0, 52.0, 102.0), Color("ffd966"), false, 3.0)
    draw_rect(Rect2(-18.0, -92.0, 36.0, 40.0), Color(1.0, 0.95, 0.7, 0.35 + 0.25 * pulse))
    draw_circle(Vector2(14.0, -46.0), 4.0, Color("fff3c4"))
    draw_string(ThemeDB.fallback_font, Vector2(-40.0, -118.0), "EXIT", HORIZONTAL_ALIGNMENT_CENTER, 80.0, 20, Color("ffd966"))
