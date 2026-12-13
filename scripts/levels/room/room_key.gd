extends "res://scripts/traps/trap_base.gd"
## The key of a locked door. Origin: centre of the key. A respawn puts it back.

signal taken_changed(taken: bool)

var _taken := false


func _build() -> void:
    add_trigger(Rect2(-20.0, -20.0, 40.0, 40.0))


func _activate() -> void:
    _taken = true
    visible = false
    AudioManager.play_sfx("secret")
    taken_changed.emit(true)


func _tick(_delta: float) -> void:
    queue_redraw()


func _on_reset() -> void:
    _taken = false
    taken_changed.emit(false)


func _draw() -> void:
    var bob := Vector2(0.0, sin(_time * 4.0) * 4.0)
    var gold := Color("ffd43b")
    var dark := Color("7a5200")
    draw_circle(bob + Vector2(-8.0, 0.0), 13.0, dark)
    draw_circle(bob + Vector2(-8.0, 0.0), 10.0, gold)
    draw_circle(bob + Vector2(-8.0, 0.0), 4.0, dark)
    draw_rect(Rect2(bob + Vector2(-1.0, -5.0), Vector2(24.0, 10.0)), dark)
    draw_rect(Rect2(bob + Vector2(0.0, -3.0), Vector2(21.0, 6.0)), gold)
    draw_rect(Rect2(bob + Vector2(11.0, 3.0), Vector2(5.0, 8.0)), gold)
    draw_rect(Rect2(bob + Vector2(18.0, 3.0), Vector2(5.0, 6.0)), gold)
