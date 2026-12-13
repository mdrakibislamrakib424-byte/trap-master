extends Node2D
## Padlock drawn on a locked exit door. Origin: bottom-centre of the door.


func _draw() -> void:
    var dark := Color("2a2030")
    draw_rect(Rect2(-30.0, -106.0, 60.0, 106.0), Color(0.0, 0.0, 0.0, 0.4))
    draw_arc(Vector2(0.0, -58.0), 11.0, PI, TAU, 16, dark, 6.0)
    draw_rect(Rect2(-18.0, -58.0, 36.0, 28.0), dark)
    draw_rect(Rect2(-14.0, -54.0, 28.0, 20.0), Color("c9c9d6"))
    draw_rect(Rect2(-3.0, -50.0, 6.0, 11.0), dark)
