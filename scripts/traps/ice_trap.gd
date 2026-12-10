extends "res://scripts/traps/trap_base.gd"
## Origin: bottom-left of the ice strip ("zone" is relative to origin, normally [0, -30, w, 30]).
## While the player is inside, ground grip drops, so starting and stopping takes much longer.

const GRIP := 0.12

var _zone := Rect2(0.0, -30.0, 420.0, 30.0)


func _build() -> void:
    _zone = p_rect("zone", _zone)
    add_zone(_zone, _enter, _exit)


func _enter(body: Node2D) -> void:
    body.set_grip(GRIP)


func _exit(body: Node2D) -> void:
    body.set_grip(1.0)


func _draw() -> void:
    draw_rect(Rect2(_zone.position.x, -6.0, _zone.size.x, 6.0), Color(0.55, 0.85, 1.0, 0.85))
    draw_rect(_zone, Color(0.55, 0.85, 1.0, 0.10))
    for i in int(_zone.size.x / 60.0):
        var x := _zone.position.x + 14.0 + i * 60.0
        draw_line(Vector2(x, -5.0), Vector2(x + 18.0, -1.0), Color(1, 1, 1, 0.8), 2.0)
