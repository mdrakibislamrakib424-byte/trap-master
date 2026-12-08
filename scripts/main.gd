extends Control
# Phase 0: khali screen test. Phase 1 e eta Main Menu hobe.

func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color("1a1a2e")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 24)
	add_child(box)

	var title := Label.new()
	title.text = "TRAP MASTER"
	title.add_theme_font_size_override("font_size", 72)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	var sub := Label.new()
	sub.text = "Hard to Beat. Impossible to Forget."
	sub.add_theme_font_size_override("font_size", 28)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub)

	var btn := Button.new()
	btn.text = "PLAY"
	btn.custom_minimum_size = Vector2(300, 90)
	btn.add_theme_font_size_override("font_size", 36)
	btn.pressed.connect(func(): sub.text = "Phase 0 OK! Build kaj korche.")
	box.add_child(btn)
