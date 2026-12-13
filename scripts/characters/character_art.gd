extends RefCounted
## Draws a character (code art; Phase 10 replaces it with sprites). Origin: the feet.
## Used by the player and by the character screen, so the preview matches the game.

const Art = preload("res://scripts/art/art.gd")

const SIZE := Vector2(36.0, 56.0)

## Sprite sheet layout (see tools/make_art.py): animation -> [first frame, frame count].
const ANIMS := {
    "idle": [0, 2], "run": [2, 6], "jump": [8, 1], "fall": [9, 1], "land": [10, 1], "dash": [11, 1],
    "wall": [12, 1], "death": [13, 4], "victory": [17, 4],
}
const SHEET_FRAMES := 21


static func draw(canvas: CanvasItem, skin: Dictionary, facing: int, flipped: bool, tint: Color = Color.TRANSPARENT, anim: String = "idle", frame: int = 0) -> void:
    if Art.tex(str(skin.get("sheet", ""))) != null:
        var info: Array = ANIMS.get(anim, ANIMS["idle"])
        var index := int(info[0]) + posmod(frame, int(info[1]))
        var mod := Color.WHITE.lerp(Color(tint, 1.0), tint.a * 0.6) if tint.a > 0.0 else Color.WHITE
        var mirror := Vector2(float(facing), -1.0 if flipped else 1.0)
        canvas.draw_set_transform(Vector2(0.0, -SIZE.y if flipped else 0.0), 0.0, mirror)
        Art.put_frame(canvas, str(skin["sheet"]), index, SHEET_FRAMES, Rect2(-32.0, -78.0, 64.0, 80.0), mod)
        canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
        return
    var body := Color.html(str(skin.get("body", "#e63946")))
    var accent := Color.html(str(skin.get("accent", "#b02a35")))
    var item := str(skin.get("accessory", "none"))
    if tint.a > 0.0:
        body = body.lerp(Color(tint, 1.0), tint.a)
    if flipped:   # upside down during reversed gravity, around the middle of the body
        canvas.draw_set_transform(Vector2(0.0, -SIZE.y), 0.0, Vector2(1.0, -1.0))
    var f := float(facing)
    var top := -SIZE.y

    if item == "cape":   # behind the body
        canvas.draw_colored_polygon(PackedVector2Array([Vector2(-12.0 * f, top + 22.0), Vector2(-34.0 * f, -6.0), Vector2(-14.0 * f, -4.0)]), accent)
    var r := Rect2(-SIZE.x / 2.0, top, SIZE.x, SIZE.y)
    canvas.draw_rect(r, body)
    canvas.draw_rect(r, Color(0, 0, 0, 0.6), false, 3.0)

    var fx := 4.0 * f
    var pupil := 5.0 if facing > 0 else 1.0
    for ex in [-12.0, 3.0]:
        canvas.draw_rect(Rect2(ex + fx, top + 12.0, 11.0, 13.0), Color.WHITE)
        canvas.draw_rect(Rect2(ex + fx + pupil, top + 15.0, 5.0, 8.0), Color(0.08, 0.08, 0.14))

    match item:
        "cap":
            canvas.draw_rect(Rect2(-19.0, top - 6.0, 38.0, 11.0), accent)
            canvas.draw_rect(Rect2(10.0 if facing > 0 else -28.0, top + 1.0, 18.0, 5.0), accent)
        "headband":
            canvas.draw_rect(Rect2(-18.0, top + 5.0, 36.0, 6.0), accent)
            canvas.draw_line(Vector2(-18.0 * f, top + 8.0), Vector2(-33.0 * f, top + 17.0), accent, 4.0)
        "hood":
            canvas.draw_colored_polygon(PackedVector2Array([Vector2(-20.0, top + 9.0), Vector2(-4.0 * f, top - 14.0), Vector2(20.0, top + 9.0)]), body.darkened(0.25))
            canvas.draw_rect(Rect2(-18.0, top + 29.0, 36.0, 4.0), accent)
        "crown":
            canvas.draw_colored_polygon(PackedVector2Array([Vector2(-16.0, top), Vector2(-16.0, top - 14.0), Vector2(-8.0, top - 6.0), Vector2(0.0, top - 17.0),
                Vector2(8.0, top - 6.0), Vector2(16.0, top - 14.0), Vector2(16.0, top)]), Color("ffd43b"))
        "horns":
            for sx in [-1.0, 1.0]:
                canvas.draw_colored_polygon(PackedVector2Array([Vector2(sx * 17.0, top + 2.0), Vector2(sx * 20.0, top - 15.0), Vector2(sx * 6.0, top + 2.0)]), accent)
        "scarf":
            canvas.draw_rect(Rect2(-19.0, top + 28.0, 38.0, 8.0), accent)
            canvas.draw_rect(Rect2(-19.0 if facing > 0 else 9.0, top + 34.0, 10.0, 12.0), accent)
        "halo":
            canvas.draw_arc(Vector2(0.0, top - 11.0), 13.0, 0.0, TAU, 24, accent, 4.0)
    if flipped:
        canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Victory animation on the node that draws the character. kind: jump, flip, spin, grow or wave.
static func play_victory(node: Node2D, kind: String) -> Tween:
    var tw := node.create_tween()
    var home := node.position
    match kind:
        "flip":
            # turn around the middle of the body, not the feet
            var turn := func(angle: float) -> void:
                var middle := Vector2(0.0, -SIZE.y / 2.0)
                node.rotation = angle
                node.position = home + middle - middle.rotated(angle) + Vector2(0.0, -70.0 * sin(angle / 2.0))
            tw.tween_method(turn, 0.0, TAU, 0.7)
        "spin":
            for i in 3:
                tw.tween_property(node, "scale:x", -1.0, 0.12)
                tw.tween_property(node, "scale:x", 1.0, 0.12)
        "grow":
            tw.tween_property(node, "scale", Vector2(1.7, 1.7), 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
            tw.tween_interval(0.25)
            tw.tween_property(node, "scale", Vector2.ONE, 0.2)
        "wave":
            for i in 2:
                tw.tween_property(node, "rotation", 0.35, 0.16)
                tw.tween_property(node, "rotation", -0.35, 0.16)
            tw.tween_property(node, "rotation", 0.0, 0.12)
        _:
            for i in 2:
                tw.tween_property(node, "position:y", home.y - 55.0, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
                tw.tween_property(node, "position:y", home.y, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
    return tw
