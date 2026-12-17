extends Control
## Phase 16.1: the drawing area of the Level Editor: the grid, the level, the selection and all touch input.
##
## One finger works with the chosen active_tool (see "active_tool"); two fingers always pan and zoom. The mouse works too
## (left button = one finger, wheel = zoom). Nothing here changes the level directly: every change goes
## through the functions of editor_model.gd, so undo and redo see it.

const Catalog = preload("res://scripts/editor/editor_catalog.gd")
const Model = preload("res://scripts/editor/editor_model.gd")
const CustomLevels = preload("res://scripts/modes/custom_levels.gd")

signal message(text: String)
signal object_added(kind: String, index: int)
signal single_placed(kind: String)
signal cursor_moved(world: Vector2)

const TOUCH_TOLERANCE := 26.0
const HANDLE_HIT := 36.0
const HANDLE_DRAW := 10.0
const DRAG_THRESHOLD := 10.0
const MIN_ZOOM := 0.12
const MAX_ZOOM := 2.5
const MOUSE_INDEX := 100
const EMULATED_DEVICE := -1     # a mouse event made from a touch: the touch event is used instead
const CAM_LIMIT := 150000.0
const BLOCK_TAP_SIZE := Vector2(240.0, 120.0)
const SPIKE_TAP_COUNT := 2
const MAGNET_PX := 14.0
const MINI_SIZE := Vector2(300.0, 90.0)

var model: Model = null
var active_tool: String = "select"
var item_id: String = ""
var grid: float = 20.0
var snap: bool = true
var show_grid: bool = true
var input_enabled: bool = true:
    set(value):
        input_enabled = value
        if not value:
            reset_input()
var show_jump_guide: bool = false
var show_minimap: bool = true
var markers: Array = []             # world points drawn as red rings (problems of the level)

var cam: Vector2 = Vector2(-200.0, 200.0)     # world position of the top-left corner
var zoom: float = 0.6

var _pointers: Dictionary = {}
var _primary: int = -1
var _gesture: String = ""
var _g_start_screen: Vector2 = Vector2.ZERO
var _g_last_screen: Vector2 = Vector2.ZERO
var _g_moved: bool = false
var _g_sel: Dictionary = {}
var _g_handle: String = ""
var _g_offset: Vector2 = Vector2.ZERO
var _g_anchor: Vector2 = Vector2.ZERO
var _g_count: int = 1
var _g_rect: Rect2 = Rect2()
var _preview: Dictionary = {}
var _pinch_dist: float = 0.0
var _pinch_center: Vector2 = Vector2.ZERO
var _flash_pos: Vector2 = Vector2.ZERO
var _flash_time: float = 0.0
var _font: Font = null
var _mini_bounds: Rect2 = Rect2()


func _ready() -> void:
    clip_contents = true
    mouse_filter = Control.MOUSE_FILTER_PASS
    focus_mode = Control.FOCUS_NONE
    _font = Loc.ui_font()
    resized.connect(queue_redraw)


func _notification(what: int) -> void:
    if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_VISIBILITY_CHANGED:
        reset_input()


## Forgets all fingers (a window opened, the game lost focus ...), so no touch stays "pressed" for ever.
func reset_input() -> void:
    _pointers.clear()
    _primary = -1
    _gesture = ""
    _preview = {}
    if model != null:
        model.end_gesture()
    queue_redraw()


func _process(delta: float) -> void:
    if _flash_time > 0.0:
        _flash_time = maxf(_flash_time - delta, 0.0)
        queue_redraw()


# ------------------------------------------------------------------ camera
func to_world(screen: Vector2) -> Vector2:
    return cam + screen / zoom


func to_screen(world: Vector2) -> Vector2:
    return (world - cam) * zoom


func _clamp_cam() -> void:
    cam.x = clampf(cam.x, -CAM_LIMIT, CAM_LIMIT)
    cam.y = clampf(cam.y, -CAM_LIMIT, CAM_LIMIT)


func zoom_about(screen: Vector2, new_zoom: float) -> void:
    var world := to_world(screen)
    zoom = clampf(new_zoom, MIN_ZOOM, MAX_ZOOM)
    cam = world - screen / zoom
    _clamp_cam()
    queue_redraw()


func zoom_by(factor: float) -> void:
    zoom_about(size * 0.5, zoom * factor)


func center_on(world: Vector2, new_zoom: float = -1.0) -> void:
    if new_zoom > 0.0:
        zoom = clampf(new_zoom, MIN_ZOOM, MAX_ZOOM)
    cam = world - size / zoom * 0.5
    _clamp_cam()
    queue_redraw()


func fit_content() -> void:
    if model == null:
        return
    var r := model.content_rect().grow(120.0)
    if r.size.x <= 0.0 or r.size.y <= 0.0 or size.x <= 1.0 or size.y <= 1.0:
        return
    zoom = clampf(minf(size.x / r.size.x, size.y / r.size.y), MIN_ZOOM, 1.0)
    center_on(r.get_center())


func get_view() -> Dictionary:
    return {"x": cam.x, "y": cam.y, "zoom": zoom}


func set_view(v: Dictionary) -> void:
    if v.is_empty():
        return
    cam = Vector2(float(v.get("x", cam.x)), float(v.get("y", cam.y)))
    zoom = clampf(float(v.get("zoom", zoom)), MIN_ZOOM, MAX_ZOOM)
    _clamp_cam()
    queue_redraw()


## Moves the view to a world point and flashes a ring there (used by "go to problem").
func flash_at(world: Vector2) -> void:
    center_on(world, maxf(zoom, 0.45))
    _flash_pos = world
    _flash_time = 2.2
    queue_redraw()


func grid_size() -> float:
    return grid if snap else 1.0


# ------------------------------------------------------------------ input
func _inside(local: Vector2) -> bool:
    return Rect2(Vector2.ZERO, size).has_point(local)


func _input(event: InputEvent) -> void:
    if not input_enabled or model == null or not is_visible_in_tree():
        return
    if event is InputEventScreenTouch:
        var t := event as InputEventScreenTouch
        var local := t.position - global_position
        if t.pressed:
            if _inside(local):
                pointer_down(t.index, local)
        elif _pointers.has(t.index):
            pointer_up(t.index, local)
    elif event is InputEventScreenDrag:
        var d := event as InputEventScreenDrag
        if _pointers.has(d.index):
            pointer_move(d.index, d.position - global_position)
    elif event is InputEventMouseButton:
        var mb := event as InputEventMouseButton
        if mb.device == EMULATED_DEVICE:
            return
        var local_m := mb.position - global_position
        if mb.button_index == MOUSE_BUTTON_LEFT:
            if mb.pressed:
                if _inside(local_m):
                    pointer_down(MOUSE_INDEX, local_m)
            elif _pointers.has(MOUSE_INDEX):
                pointer_up(MOUSE_INDEX, local_m)
        elif mb.pressed and _inside(local_m):
            if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
                zoom_about(local_m, zoom * 1.15)
            elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
                zoom_about(local_m, zoom / 1.15)
    elif event is InputEventMouseMotion:
        var mm := event as InputEventMouseMotion
        if mm.device == EMULATED_DEVICE:
            return
        var local_p := mm.position - global_position
        if _pointers.has(MOUSE_INDEX):
            pointer_move(MOUSE_INDEX, local_p)
        elif _inside(local_p):
            cursor_moved.emit(to_world(local_p))


func pointer_down(index: int, pos: Vector2) -> void:
    _pointers[index] = pos
    if _pointers.size() >= 2:
        _begin_pinch()
        return
    _primary = index
    _g_start_screen = pos
    _g_last_screen = pos
    _g_moved = false
    _g_handle = ""
    _g_sel = {}
    _preview = {}
    _gesture = ""
    if show_minimap and _mini_rect().has_point(pos):
        _gesture = "mini"
        _mini_bounds = _mini_world_bounds()
        _mini_goto(pos)
        queue_redraw()
        return
    var world := to_world(pos)
    cursor_moved.emit(world)
    match active_tool:
        "pan":
            _gesture = "pan"
        "select":
            _down_select(world, pos)
        "erase":
            _gesture = "erase"
            model.begin_gesture()
            _erase_at(world)
        "block":
            _gesture = "block"
            var a := _magnet(_snap_plain(world))
            _g_anchor = a
            _g_rect = Rect2(a, Vector2.ZERO)
        "spike":
            _gesture = "spike"
            _g_anchor = model.snap_position("spike", "", world, grid_size())
            _g_count = SPIKE_TAP_COUNT
        _:
            _gesture = "place"
            _update_preview(world)
    queue_redraw()


func pointer_move(index: int, pos: Vector2) -> void:
    if not _pointers.has(index):
        return
    _pointers[index] = pos
    if _gesture == "pinch":
        _update_pinch()
        return
    if index != _primary:
        return
    if _gesture == "mini":
        _mini_goto(pos)
        return
    var world := to_world(pos)
    cursor_moved.emit(world)
    if not _g_moved and pos.distance_to(_g_start_screen) > DRAG_THRESHOLD:
        _g_moved = true
    match _gesture:
        "pan":
            cam -= (pos - _g_last_screen) / zoom
            _clamp_cam()
        "move":
            if _g_moved:
                _do_move(world)
        "handle":
            if _g_moved:
                if str(_g_sel.get("kind", "")) == "block":
                    var gp := _magnet(_snap_plain(world), int(_g_sel.get("index", -1)))
                    model.drag_handle(_g_sel, _g_handle, gp, 1.0)
                else:
                    model.drag_handle(_g_sel, _g_handle, world, grid_size())
        "erase":
            _erase_at(world)
        "block":
            var p := _magnet(_snap_plain(world))
            _g_rect = Rect2(_g_anchor, Vector2.ZERO).expand(p)
        "spike":
            _g_count = clampi(1 + int(maxf(world.x - _g_anchor.x, 0.0) / Catalog.SPIKE_W), 1, 50)
        "place":
            _update_preview(world)
    _g_last_screen = pos
    queue_redraw()


func pointer_up(index: int, pos: Vector2) -> void:
    if not _pointers.has(index):
        return
    _pointers.erase(index)
    if _gesture == "pinch" or _gesture == "wait":
        _gesture = "wait" if not _pointers.is_empty() else ""
        _primary = -1
        queue_redraw()
        return
    if index != _primary:
        return
    var world := to_world(pos)
    match _gesture:
        "mini":
            pass
        "pan":
            if not _g_moved and active_tool == "select":
                model.clear_selection()
        "block":
            _finish_block()
        "spike":
            _finish_spike()
        "place":
            _finish_place(world)
    model.end_gesture()
    _gesture = ""
    _primary = -1
    _preview = {}
    queue_redraw()


func _begin_pinch() -> void:
    model.end_gesture()
    _gesture = "pinch"
    _primary = -1
    _preview = {}
    var pts: Array = _pointers.values()
    var a: Vector2 = pts[0]
    var b: Vector2 = pts[1]
    _pinch_dist = a.distance_to(b)
    _pinch_center = (a + b) * 0.5
    queue_redraw()


func _update_pinch() -> void:
    var pts: Array = _pointers.values()
    if pts.size() < 2:
        return
    var a: Vector2 = pts[0]
    var b: Vector2 = pts[1]
    var dist := a.distance_to(b)
    var center := (a + b) * 0.5
    if _pinch_dist > 1.0 and dist > 1.0:
        zoom_about(center, zoom * dist / _pinch_dist)
        cam -= (center - _pinch_center) / zoom
        _clamp_cam()
    _pinch_dist = dist
    _pinch_center = center
    queue_redraw()


# ------------------------------------------------------------------ the tools
func _snap_plain(world: Vector2) -> Vector2:
    var g := grid_size()
    return Vector2(snappedf(world.x, g), snappedf(world.y, g))


## Pulls a point onto the edge of a nearby block (so blocks can be put exactly side by side).
func _magnet(p: Vector2, exclude: int = -1) -> Vector2:
    if not snap or model == null:
        return p
    var tol := MAGNET_PX / zoom
    var best := p
    var best_dx := tol
    var best_dy := tol
    var blocks: Array = model.level["blocks"]
    for i in blocks.size():
        if i == exclude:
            continue
        var b: Array = blocks[i]
        var xs: Array = [float(b[0]), float(b[0]) + float(b[2])]
        var ys: Array = [float(b[1]), float(b[1]) + float(b[3])]
        for xv in xs:
            var dx := absf(p.x - float(xv))
            if dx < best_dx:
                best_dx = dx
                best.x = float(xv)
        for yv in ys:
            var dy := absf(p.y - float(yv))
            if dy < best_dy:
                best_dy = dy
                best.y = float(yv)
    return best


func _down_select(world: Vector2, pos: Vector2) -> void:
    if model.has_selection():
        var h := _handle_at(pos)
        if h != "":
            _gesture = "handle"
            _g_handle = h
            _g_sel = model.selection.duplicate()
            model.begin_gesture()
            return
    var hit := model.hit_test(world, TOUCH_TOLERANCE / zoom)
    if hit.is_empty():
        _gesture = "pan"
        return
    model.select(str(hit["kind"]), int(hit["index"]))
    _g_sel = model.selection.duplicate()
    _g_offset = model.get_pos(_g_sel) - world
    _gesture = "move"
    model.begin_gesture()


func _do_move(world: Vector2) -> void:
    var kind := str(_g_sel.get("kind", ""))
    var p := model.snap_position(kind, model.type_of(_g_sel), world + _g_offset, grid_size())
    model.set_pos(_g_sel, p)
    _g_sel = model.selection.duplicate()


func _handle_at(pos: Vector2) -> String:
    var best := ""
    var best_dist := HANDLE_HIT
    for h in model.handles(model.selection):
        var hd: Dictionary = h
        var d := to_screen(hd["pos"] as Vector2).distance_to(pos)
        if d <= best_dist:
            best_dist = d
            best = str(hd["id"])
    return best


func _erase_at(world: Vector2) -> void:
    var hit := model.hit_test(world, TOUCH_TOLERANCE / zoom)
    if hit.is_empty():
        return
    if not model.can_delete(hit):
        message.emit(Loc.t("The start and the exit cannot be erased. Move them instead."))
        return
    model.delete_object(hit)


func _update_preview(world: Vector2) -> void:
    var kind := _place_kind()
    var id := item_id if (active_tool == "trap" or active_tool == "enemy") else ""
    _preview = {"kind": kind, "id": id, "pos": model.snap_position(kind, id, world, grid_size())}


## The kind of object the current active_tool places.
func _place_kind() -> String:
    match active_tool:
        "spawn", "exit", "checkpoint", "secret", "sign", "trap", "enemy":
            return active_tool
    return ""


func _finish_block() -> void:
    var r := _g_rect
    var g := grid_size()
    if not _g_moved or r.size.x < g or r.size.y < g:
        r = Rect2(_g_anchor, BLOCK_TAP_SIZE)
    var reason := model.can_add("block")
    if reason != "":
        message.emit(reason)
        return
    var index := model.add_block(r)
    if index >= 0:
        object_added.emit("block", index)


func _finish_spike() -> void:
    var reason := model.can_add("spike")
    if reason != "":
        message.emit(reason)
        return
    var count := _g_count if _g_moved else SPIKE_TAP_COUNT
    var index := model.add_spike(_g_anchor, count)
    if index >= 0:
        object_added.emit("spike", index)


func _finish_place(world: Vector2) -> void:
    var kind := _place_kind()
    if kind == "":
        return
    var id := item_id if (active_tool == "trap" or active_tool == "enemy") else ""
    var p := model.snap_position(kind, id, world, grid_size())
    if kind == "spawn" or kind == "exit":
        model.set_pos({"kind": kind, "index": 0}, p)
        single_placed.emit(kind)
        return
    var reason := model.can_add(kind)
    if reason != "":
        message.emit(reason)
        return
    var index := -1
    match kind:
        "checkpoint":
            index = model.add_checkpoint(p)
        "secret":
            index = model.add_secret(p)
        "sign":
            index = model.add_sign(p, Loc.t("Sign"))
        "trap":
            index = model.add_trap(id, p)
        "enemy":
            index = model.add_enemy(id, p)
    if index >= 0:
        object_added.emit(kind, index)


# ------------------------------------------------------------------ drawing
func _world_colors() -> Dictionary:
    var out := {"bg_top": Color("0d1020"), "bg_bottom": Color("1d2440"), "fill": Color("26304f"), "top": Color("6f8cff")}
    if model == null:
        return out
    var w := int(model.level.get("world", 1))
    if w < 1 or w > GameData.worlds.size():
        return out
    var wd: Dictionary = GameData.worlds[w - 1]
    var th: Variant = wd.get("theme", {})
    if th is Dictionary:
        var t: Dictionary = th
        out["bg_top"] = Color(str(t.get("bg_top", "#0d1020")))
        out["bg_bottom"] = Color(str(t.get("bg_bottom", "#1d2440")))
        out["fill"] = Color(str(t.get("block_fill", "#26304f")))
        out["top"] = Color(str(t.get("block_top", "#6f8cff")))
    return out


func _sr(r: Rect2) -> Rect2:
    return Rect2(to_screen(r.position), r.size * zoom)


func _text(pos: Vector2, text: String, fs: int, color: Color) -> void:
    if _font == null:
        return
    draw_string(_font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)


func _draw() -> void:
    var colors := _world_colors()
    var vs := size
    var bg := PackedColorArray([colors["bg_top"], colors["bg_top"], colors["bg_bottom"], colors["bg_bottom"]])
    draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(vs.x, 0), vs, Vector2(0, vs.y)]), bg)
    if model == null:
        return
    if show_grid:
        _draw_grid(vs)
    _draw_ruler(vs)
    _draw_kill_line(vs)
    var view := Rect2(cam, vs / zoom).grow(200.0)
    var blocks: Array = model.level["blocks"]
    for b in blocks:
        var ba: Array = b
        var wr := Rect2(float(ba[0]), float(ba[1]), float(ba[2]), float(ba[3]))
        if not wr.intersects(view):
            continue
        var r := _sr(wr)
        var top_h := minf(maxf(6.0 * zoom, 3.0), r.size.y)
        draw_rect(r, colors["fill"])
        if r.size.y > top_h:
            draw_rect(Rect2(r.position + Vector2(0.0, top_h), Vector2(r.size.x, r.size.y - top_h)), Color(0, 0, 0, 0.14))
        draw_rect(Rect2(r.position, Vector2(r.size.x, top_h)), colors["top"])
        draw_line(r.position + Vector2(0.0, 0.5), r.position + Vector2(r.size.x, 0.5), Color(1, 1, 1, 0.3), 1.0)
        draw_rect(r, Color(0, 0, 0, 0.5), false, 1.0)
    _draw_spikes(view)
    for kind in ["trap", "enemy"]:
        for i in model.count_of(kind):
            var sel := {"kind": kind, "index": i}
            if model.sel_rect(sel).grow(1200.0).intersects(view):
                _draw_actor(sel)
    _draw_markers_and_signs(view)
    _draw_jump_guide()
    _draw_selection()
    _draw_preview()
    for m in markers:
        _draw_problem_ring(m as Vector2, 1.0)
    if _flash_time > 0.0:
        _draw_problem_ring(_flash_pos, 0.5 + 0.5 * sin(_flash_time * 9.0))
    if show_minimap:
        _draw_minimap()
    draw_rect(Rect2(Vector2.ZERO, vs), Color(1, 1, 1, 0.14), false, 2.0)


func _draw_grid(vs: Vector2) -> void:
    var step := maxf(grid, 4.0)
    while step * zoom < 12.0:
        step *= 2.0
    var top_left := cam
    var bottom_right := to_world(vs)
    var x := floorf(top_left.x / step) * step
    var count := 0
    while x <= bottom_right.x and count < 400:
        var major := int(roundf(x / step)) % 5 == 0
        var sx := to_screen(Vector2(x, 0.0)).x
        draw_line(Vector2(sx, 0), Vector2(sx, vs.y), Color(1, 1, 1, 0.11 if major else 0.05), 1.0)
        x += step
        count += 1
    var y := floorf(top_left.y / step) * step
    count = 0
    while y <= bottom_right.y and count < 400:
        var majory := int(roundf(y / step)) % 5 == 0
        var sy := to_screen(Vector2(0.0, y)).y
        draw_line(Vector2(0, sy), Vector2(vs.x, sy), Color(1, 1, 1, 0.11 if majory else 0.05), 1.0)
        y += step
        count += 1


func _draw_kill_line(vs: Vector2) -> void:
    var ky := to_screen(Vector2(0.0, float(model.level.get("kill_y", 1000)))).y
    if ky < -4.0 or ky > vs.y + 4.0:
        return
    draw_line(Vector2(0, ky), Vector2(vs.x, ky), Color(1.0, 0.25, 0.3, 0.8), 2.0)
    _text(Vector2(8.0, ky - 6.0), Loc.t("FALLING HERE KILLS"), 13, Color(1.0, 0.45, 0.5, 0.9))


func _draw_spikes(view: Rect2) -> void:
    var spikes: Array = model.level["spikes"]
    for s in spikes:
        var sa: Array = s
        var count := int(sa[2])
        var x0 := float(sa[0])
        var y0 := float(sa[1])
        if not Rect2(x0, y0 - Catalog.SPIKE_H, count * Catalog.SPIKE_W, Catalog.SPIKE_H).intersects(view):
            continue
        _spike_row(Vector2(x0, y0), count, Color("d8dbe8"), 1.0)


func _spike_row(pos: Vector2, count: int, color: Color, alpha: float) -> void:
    var c := Color(color, alpha)
    for i in count:
        var bx := pos.x + float(i) * Catalog.SPIKE_W
        draw_colored_polygon(PackedVector2Array([
            to_screen(Vector2(bx, pos.y)),
            to_screen(Vector2(bx + Catalog.SPIKE_W * 0.5, pos.y - Catalog.SPIKE_H)),
            to_screen(Vector2(bx + Catalog.SPIKE_W, pos.y)),
        ]), c)


func _draw_actor(sel: Dictionary) -> void:
    var kind := str(sel["kind"])
    var o: Dictionary = model.level[Model.LIST_KEY[kind]][int(sel["index"])]
    var id := str(o.get("type", ""))
    var pos := model.get_pos(sel)
    var params: Dictionary = {}
    if o.get("params", null) is Dictionary:
        params = o["params"]
    var merged: Dictionary = Catalog.merged(kind, id, params)
    var col := Catalog.color_of(kind, id)
    var body := model.sel_rect(sel)
    var origin := to_screen(pos)
    # zones and trigger areas
    for key in Catalog.RECT_KEYS:
        if not Catalog.has_param(kind, id, str(key)):
            continue
        var zr := Catalog.rect_param(kind, id, pos, params, str(key))
        if zr.size.x <= 0.0:
            continue
        if str(key) == "zone":
            draw_rect(_sr(zr), Color(col, 0.2))
            draw_rect(_sr(zr), Color(col, 0.85), false, 2.0)
        else:
            draw_rect(_sr(zr), Color(1.0, 0.85, 0.2, 0.9), false, 2.0)
            _text(to_screen(zr.position) + Vector2(4.0, 14.0), Loc.t("TRIGGER"), 12, Color(1.0, 0.85, 0.2, 0.95))
    # tracks: where the thing moves to
    for key in Catalog.VECTOR_KEYS:
        if not (merged.has(key) and merged[key] is Array):
            continue
        var v := Catalog.vector_param(kind, id, params, str(key))
        var end_world := pos + v
        draw_line(origin, to_screen(end_world), Color(col, 0.9), 2.0)
        draw_rect(_sr(Rect2(body.position + v, body.size)), Color(col, 0.18))
        draw_rect(_sr(Rect2(body.position + v, body.size)), Color(col, 0.6), false, 1.0)
    if kind == "trap" and id in Catalog.BEAM_TRAPS:
        var dir := Catalog.beam_direction(merged)
        draw_line(origin, to_screen(pos + dir * float(merged.get("length", 250))), Color(col, 0.85), maxf(3.0, 5.0 * zoom))
    if kind == "enemy":
        if merged.has("range"):
            var half := float(merged["range"]) * 0.5
            draw_line(to_screen(pos + Vector2(-half, -6.0)), to_screen(pos + Vector2(half, -6.0)), Color(col, 0.9), 2.0)
        if merged.has("altitude"):
            draw_line(origin, to_screen(pos + Vector2(0.0, -float(merged["altitude"]))), Color(col, 0.5), 1.0)
        for rkey in ["trigger_range", "trigger"]:
            if merged.has(rkey):
                draw_arc(origin, float(merged[rkey]) * zoom, 0.0, TAU, 48, Color(col, 0.55), 1.5)
    if kind == "trap":
        for rkey in ["trigger_radius", "blast_radius"]:
            if merged.has(rkey):
                draw_arc(origin, float(merged[rkey]) * zoom, 0.0, TAU, 48, Color(col, 0.4), 1.0)
    # the body
    var sr := _sr(body)
    if kind == "trap" and id in Catalog.SPIKE_ROW_TRAPS:
        var hidden := id == "hidden_spike" or id == "invisible_trap" or id == "sudden_spike"
        _spike_row(pos, int(maxf(float(merged.get("count", 3)), 1.0)), col, 0.45 if hidden else 0.95)
        draw_rect(sr, Color(col, 0.7), false, 1.5)
    elif kind == "trap" and id in Catalog.ROUND_TRAPS:
        var c := sr.get_center()
        var rr := maxf(sr.size.x * 0.5, 3.0)
        draw_circle(c, rr, Color(col, 0.6))
        if id == "moving_saw" or id == "surprise_saw":
            _saw_teeth(c, rr, col)
        draw_arc(c, rr, 0.0, TAU, 32, Color(1, 1, 1, 0.85), 1.5)
    else:
        draw_rect(sr, Color(col, 0.55))
        draw_rect(sr, Color(1, 1, 1, 0.8), false, 1.5)
        if kind == "enemy" and sr.size.x > 14.0:
            var ey := sr.position.y + sr.size.y * 0.35
            var er := maxf(sr.size.x * 0.09, 2.5)
            for fx in [0.32, 0.68]:
                var ec := Vector2(sr.position.x + sr.size.x * float(fx), ey)
                draw_circle(ec, er, Color(1, 1, 1, 0.95))
                draw_circle(ec + Vector2(er * 0.25, 0.0), er * 0.45, Color(0.1, 0.05, 0.1))
        elif kind == "trap" and (id == "fake_door" or id == "fake_exit" or id == "secret_wall"):
            draw_circle(Vector2(sr.end.x - sr.size.x * 0.2, sr.position.y + sr.size.y * 0.55), maxf(sr.size.x * 0.05, 2.0), Color(1, 0.85, 0.3))
    if zoom >= 0.25:
        var label := Catalog.display_name(kind, id)
        _text(sr.position + Vector2(3.0, minf(sr.size.y - 3.0, 16.0)), label, clampi(int(13.0 * maxf(zoom, 0.8)), 11, 18), Color(1, 1, 1, 0.95))
    # the point that "pos" really is
    draw_circle(origin, 3.5, Color(1, 1, 1, 0.95))


func _saw_teeth(center: Vector2, radius: float, color: Color) -> void:
    var teeth := 10
    for i in teeth:
        var a := TAU * float(i) / float(teeth)
        var pts := PackedVector2Array([
            center + Vector2(cos(a - 0.17), sin(a - 0.17)) * radius,
            center + Vector2(cos(a), sin(a)) * radius * 1.28,
            center + Vector2(cos(a + 0.17), sin(a + 0.17)) * radius,
        ])
        draw_colored_polygon(pts, Color(color, 0.9))


func _draw_markers_and_signs(view: Rect2) -> void:
    var signs: Array = model.level["signs"]
    for si in signs.size():
        var sd: Dictionary = signs[si]
        var pa: Array = sd["pos"]
        var fs := clampi(int(float(sd.get("size", 24)) * zoom), 9, 40)
        var p := to_screen(Vector2(float(pa[0]), float(pa[1])))
        var wr := model.sel_rect({"kind": "sign", "index": si})
        draw_rect(_sr(wr), Color(0.95, 0.9, 0.6, 0.12))
        _text(p + Vector2(0.0, float(fs)), str(sd.get("text", "")), fs, Color(1.0, 0.96, 0.75, 0.95))
    for c in model.level["checkpoints"]:
        var ca: Array = c
        var cp := Vector2(float(ca[0]), float(ca[1]))
        if not Rect2(cp.x - 40.0, cp.y - 80.0, 80.0, 90.0).intersects(view):
            continue
        var base := to_screen(cp)
        draw_line(base, base + Vector2(0.0, -64.0 * zoom), Color("e6e6f0"), maxf(2.0, 3.0 * zoom))
        draw_colored_polygon(PackedVector2Array([
            base + Vector2(0.0, -64.0 * zoom), base + Vector2(30.0 * zoom, -52.0 * zoom), base + Vector2(0.0, -40.0 * zoom)]), Color("2e9e5b"))
    for sc in model.level["secrets"]:
        var sa: Array = sc
        _draw_star(to_screen(Vector2(float(sa[0]), float(sa[1]) - 17.0)), maxf(14.0 * zoom, 7.0))
    var sr := _sr(model.sel_rect({"kind": "spawn", "index": 0}))
    draw_rect(sr, Color(0.25, 0.6, 1.0, 0.75))
    draw_rect(sr, Color(1, 1, 1, 0.9), false, 1.5)
    _text(sr.position + Vector2(2.0, -4.0), Loc.t("START"), 13, Color(0.7, 0.9, 1.0))
    var er := _sr(model.sel_rect({"kind": "exit", "index": 0}))
    draw_rect(er, Color(1.0, 0.78, 0.34, 0.75))
    draw_rect(er, Color(1, 1, 1, 0.9), false, 1.5)
    _text(er.position + Vector2(2.0, -4.0), Loc.t("EXIT"), 13, Color(1.0, 0.9, 0.55))


func _draw_star(center: Vector2, radius: float) -> void:
    var pts := PackedVector2Array()
    for i in 10:
        var r := radius if i % 2 == 0 else radius * 0.45
        var a := -PI * 0.5 + float(i) * PI / 5.0
        pts.append(center + Vector2(cos(a), sin(a)) * r)
    draw_colored_polygon(pts, Color("ffc857"))


func _draw_selection() -> void:
    if not model.has_selection():
        return
    var sel := model.selection
    var r := _sr(model.sel_rect(sel)).grow(4.0)
    var arm := minf(minf(r.size.x, r.size.y) * 0.4, 16.0)
    draw_rect(r, Color(1, 1, 1, 0.35), false, 1.0)
    var gold := Color("ffc857")
    var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
    var dirs := [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]
    for i in 4:
        var c: Vector2 = corners[i]
        var d: Vector2 = dirs[i]
        draw_line(c, c + Vector2(d.x * arm, 0.0), gold, 3.0)
        draw_line(c, c + Vector2(0.0, d.y * arm), gold, 3.0)
    for h in model.handles(sel):
        var hd: Dictionary = h
        var p := to_screen(hd["pos"] as Vector2)
        draw_circle(p, HANDLE_DRAW + 3.0, Color(0, 0, 0, 0.75))
        draw_circle(p, HANDLE_DRAW + 1.0, Color(1, 1, 1, 0.95))
        draw_circle(p, HANDLE_DRAW - 2.0, gold)


func _draw_preview() -> void:
    if _gesture == "block":
        var r := _g_rect
        if not _g_moved or r.size == Vector2.ZERO:
            r = Rect2(_g_anchor, BLOCK_TAP_SIZE)
        draw_rect(_sr(r), Color(1, 1, 1, 0.22))
        draw_rect(_sr(r), Color(1, 1, 1, 0.9), false, 2.0)
        return
    if _gesture == "spike":
        _spike_row(_g_anchor, _g_count if _g_moved else SPIKE_TAP_COUNT, Color("ffffff"), 0.6)
        return
    if _preview.is_empty():
        return
    var kind := str(_preview["kind"])
    var id := str(_preview["id"])
    var pos: Vector2 = _preview["pos"]
    var p := to_screen(pos)
    if kind == "trap" or kind == "enemy":
        var br := _sr(Catalog.body_rect(kind, id, pos, {}))
        draw_rect(br, Color(1, 1, 1, 0.25))
        draw_rect(br, Color(1, 1, 1, 0.9), false, 2.0)
    else:
        draw_rect(Rect2(p - Vector2(14.0, 40.0), Vector2(28.0, 40.0)), Color(1, 1, 1, 0.25))
    draw_line(p + Vector2(-12.0, 0.0), p + Vector2(12.0, 0.0), Color(1, 1, 1, 0.95), 2.0)
    draw_line(p + Vector2(0.0, -12.0), p + Vector2(0.0, 12.0), Color(1, 1, 1, 0.95), 2.0)


func _draw_problem_ring(world: Vector2, alpha: float) -> void:
    var p := to_screen(world)
    draw_arc(p, 30.0, 0.0, TAU, 40, Color(1.0, 0.2, 0.25, alpha), 4.0)
    draw_circle(p, 5.0, Color(1.0, 0.2, 0.25, alpha))


# ------------------------------------------------------------------ ruler, jump guide, minimap
func _draw_ruler(vs: Vector2) -> void:
    var step := 100.0
    for candidate in [100.0, 200.0, 500.0, 1000.0, 2000.0, 5000.0, 10000.0]:
        step = float(candidate)
        if step * zoom >= 90.0:
            break
    var x := ceilf(cam.x / step) * step
    var right := to_world(vs).x
    var count := 0
    while x <= right and count < 80:
        var sx := to_screen(Vector2(x, 0.0)).x
        draw_line(Vector2(sx, 0.0), Vector2(sx, 9.0), Color(1, 1, 1, 0.5), 1.0)
        _text(Vector2(sx + 4.0, 20.0), str(int(x)), 12, Color(1, 1, 1, 0.5))
        x += step
        count += 1


## Draws how far the player can jump from the selected block, flag, start or exit:
## green = one jump, blue = a double jump (only when the level allows it). Same numbers as the playability check.
func _draw_jump_guide() -> void:
    if not show_jump_guide or not model.has_selection():
        return
    var sel := model.selection
    var kind := str(sel["kind"])
    var starts: Array = []
    if kind == "block":
        var r := model.sel_rect(sel)
        starts = [[r.position, -1.0], [Vector2(r.end.x, r.position.y), 1.0]]
    elif kind in ["spawn", "exit", "checkpoint", "secret", "enemy"]:
        var p := model.get_pos(sel)
        starts = [[p, -1.0], [p, 1.0]]
    else:
        return
    var double_jump := int(model.level.get("max_tier", 1)) >= 2
    for st in starts:
        var origin: Vector2 = (st as Array)[0]
        var dir := float((st as Array)[1])
        var first := _jump_arc(origin, dir, 0.0, 0.0, CustomLevels.JUMP_SPEED)
        _draw_arc_points(first["points"] as PackedVector2Array, Color(0.35, 1.0, 0.55, 0.85))
        if first.has("land"):
            draw_circle(to_screen(first["land"] as Vector2), 5.0, Color(0.35, 1.0, 0.55, 0.9))
        if double_jump:
            var apex: Vector2 = first["apex_raw"]
            var second := _jump_arc(origin, dir, apex.x - origin.x, apex.y - origin.y, CustomLevels.DOUBLE_JUMP_SPEED)
            _draw_arc_points(second["points"] as PackedVector2Array, Color(0.45, 0.8, 1.0, 0.8))
            if second.has("land"):
                draw_circle(to_screen(second["land"] as Vector2), 5.0, Color(0.45, 0.8, 1.0, 0.9))


## One jump arc: starts at origin + (offset_x, offset_y) going up with speed v, with the same gravity and the
## same safety factor as the playability check. Returns {"points", "apex_raw", "land" (where it is level with the start again)}.
func _jump_arc(origin: Vector2, dir: float, offset_x: float, offset_y: float, speed: float) -> Dictionary:
    var safe := CustomLevels.SAFETY
    var g_up := CustomLevels.GRAVITY_UP
    var g_down := CustomLevels.GRAVITY_DOWN
    var run := CustomLevels.RUN_SPEED
    var rise_time := speed / g_up
    var height := speed * speed / (2.0 * g_up)
    var points := PackedVector2Array()
    var out := {}
    var t := 0.0
    var x_at_apex := offset_x + dir * run * rise_time
    while t < rise_time:
        var y := offset_y - (speed * t - 0.5 * g_up * t * t)
        points.append(origin + Vector2(offset_x + dir * run * t, y))
        t += 0.03
    var apex_y := offset_y - height
    out["apex_raw"] = origin + Vector2(x_at_apex, apex_y)
    var fall := 0.0
    var landed := false
    while fall < 1.6:
        var yy := apex_y + 0.5 * g_down * fall * fall
        var p := origin + Vector2(x_at_apex + dir * run * fall, yy)
        points.append(p)
        if not landed and yy >= 0.0:
            landed = true
            out["land"] = p
        if yy > 90.0:
            break
        fall += 0.03
    # the safety factor shortens the distances (the same as in the check)
    var scaled := PackedVector2Array()
    for pt in points:
        scaled.append(origin + (pt - origin) * safe)
    out["points"] = scaled
    if out.has("land"):
        out["land"] = origin + ((out["land"] as Vector2) - origin) * safe
    return out


func _draw_arc_points(points: PackedVector2Array, color: Color) -> void:
    if points.size() < 2:
        return
    var screen := PackedVector2Array()
    for p in points:
        screen.append(to_screen(p))
    draw_polyline(screen, color, 2.5, true)


func _mini_rect() -> Rect2:
    return Rect2(Vector2(10.0, size.y - MINI_SIZE.y - 10.0), MINI_SIZE)


## The part of the world that the map shows: the whole level with some room around it.
func _mini_world_bounds() -> Rect2:
    var r := model.content_rect()
    if r.size.x <= 0.0 or r.size.y <= 0.0:
        r = Rect2(cam, size / zoom)
    r = r.grow(160.0)
    var aspect := MINI_SIZE.x / MINI_SIZE.y
    if r.size.x / r.size.y < aspect:
        var w := r.size.y * aspect
        r = Rect2(r.position.x - (w - r.size.x) * 0.5, r.position.y, w, r.size.y)
    else:
        var h := r.size.x / aspect
        r = Rect2(r.position.x, r.position.y - (h - r.size.y) * 0.5, r.size.x, h)
    return r


func _mini_goto(screen: Vector2) -> void:
    var m := _mini_rect()
    var b := _mini_bounds
    var local := (screen - m.position) / MINI_SIZE
    center_on(b.position + Vector2(clampf(local.x, 0.0, 1.0), clampf(local.y, 0.0, 1.0)) * b.size)


func _draw_minimap() -> void:
    var m := _mini_rect()
    var b := _mini_world_bounds() if _gesture != "mini" else _mini_bounds
    var s := MINI_SIZE.x / b.size.x
    draw_rect(m, Color(0, 0, 0, 0.62))
    var colors := _world_colors()
    for blk in model.level["blocks"]:
        var ba: Array = blk
        var br := Rect2(m.position + (Vector2(float(ba[0]), float(ba[1])) - b.position) * s,
                Vector2(float(ba[2]), float(ba[3])) * s)
        br = br.intersection(m)
        if br.size.x > 0.0 and br.size.y > 0.0:
            draw_rect(Rect2(br.position, Vector2(maxf(br.size.x, 1.0), maxf(br.size.y, 1.0))), colors["top"])
    for kind in ["trap", "enemy"]:
        for i in model.count_of(kind):
            var sel := {"kind": kind, "index": i}
            var mp := m.position + (model.get_pos(sel) - b.position) * s
            if m.has_point(mp):
                draw_rect(Rect2(mp - Vector2(1.5, 1.5), Vector2(3, 3)), Catalog.color_of(kind, model.type_of(sel)))
    for c in model.level["checkpoints"]:
        var cp := m.position + (Vector2(float(c[0]), float(c[1])) - b.position) * s
        if m.has_point(cp):
            draw_rect(Rect2(cp - Vector2(1.5, 5.0), Vector2(3, 6)), Color("2e9e5b"))
    var sp := m.position + (model.get_pos({"kind": "spawn", "index": 0}) - b.position) * s
    var ep := m.position + (model.get_pos({"kind": "exit", "index": 0}) - b.position) * s
    if m.has_point(sp):
        draw_circle(sp, 3.5, Color(0.3, 0.65, 1.0))
    if m.has_point(ep):
        draw_circle(ep, 3.5, Color(1.0, 0.8, 0.35))
    var view := Rect2(m.position + (cam - b.position) * s, size / zoom * s).intersection(m)
    draw_rect(view, Color(1, 1, 1, 0.18))
    draw_rect(view, Color(1, 1, 1, 0.95), false, 1.5)
    draw_rect(m, Color(1, 1, 1, 0.5), false, 1.5)
