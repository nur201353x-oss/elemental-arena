class_name Hud
extends Control
## In-play HUD (Book 2 parts 21 and 28), custom-drawn on one Control:
## top left health bar, stamina ring, element icon; top right round minimap (tap opens the full map),
## fps, quality and pause buttons beside it; center top quest tracker and waypoint distance;
## bottom left thumb stick (radius 90 px, 12 % dead zone); bottom right ATK, DODGE, SKILL, BURST,
## JUMP and the element cycle ring.

signal minimap_tapped()
signal pause_pressed()
signal quality_pressed()
signal fps_pressed()
signal camera_drag(rel: Vector2)

const STICK_RADIUS := 90.0
const MINIMAP_RADIUS := 60.0
const DEAD_ZONE := 0.12
const MAP_SPAN := 60.0

var hero: Hero = null
var camera_rig: CameraRig = null
var active: bool = true
var fps_text: String = "60 FPS"
var _fps_t: float = 0.0
var _stick_touch: int = -1
var _stick_origin: Vector2 = Vector2.ZERO
var _stick_vec: Vector2 = Vector2.ZERO
var _cam_touch: int = -1
var _button_touches: Dictionary = {}
var _pressed: Dictionary = {}
var _t: float = 0.0
var _stick_was_full: bool = false
var _full_t: float = 0.0
const STICK_MAX := 1.0


func _ready() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_STOP
    focus_mode = Control.FOCUS_NONE
    set_process(true)
    _sync_size()


func _sync_size() -> void:
    var vs := get_viewport_rect().size
    if size != vs:
        size = vs


func set_active(v: bool) -> void:
    active = v
    mouse_filter = Control.MOUSE_FILTER_STOP if v else Control.MOUSE_FILTER_IGNORE
    if not v:
        _release_all()


func _release_all() -> void:
    _stick_touch = -1
    _stick_vec = Vector2.ZERO
    _cam_touch = -1
    _button_touches.clear()
    _pressed.clear()
    if hero != null and is_instance_valid(hero):
        hero.set_touch_move(Vector2.ZERO, false)


func _process(delta: float) -> void:
    _t += delta
    _fps_t += delta
    if _fps_t >= 0.25:
        _fps_t = 0.0
        fps_text = "%d FPS" % int(round(Engine.get_frames_per_second()))
    # full-stick sprint: hold the stick past 95 % for 0.15 s
    if _stick_touch >= 0 and _stick_vec.length() >= 0.95:
        _full_t += delta
        _stick_was_full = _full_t >= 0.15
    else:
        _full_t = 0.0
        _stick_was_full = false
    if hero != null and is_instance_valid(hero) and active and _stick_touch >= 0:
        hero.set_touch_move(_stick_vec, _stick_was_full)
    _sync_size()
    queue_redraw()


# ------------------------------------------------------------------ layout

func stick_radius() -> float:
    var s := float(Settings.get_value("controls/stick_size"))
    return STICK_RADIUS * clampf(s, 0.7, 1.4) * minf(1.0, size.y / 720.0 + 0.15)


func button_scale() -> float:
    return clampf(float(Settings.get_value("controls/button_size")), 0.7, 1.4)


func left_handed() -> bool:
    return bool(Settings.get_value("controls/left_handed"))


func stick_center() -> Vector2:
    var c := Vector2(40 + stick_radius() + 24, size.y - 40 - stick_radius() - 24)
    if left_handed():
        c.x = size.x - c.x
    return c


func minimap_center() -> Vector2:
    return Vector2(size.x - 84.0, 86.0)


func minimap_rect() -> Rect2:
    return Rect2(minimap_center() - Vector2(MINIMAP_RADIUS, MINIMAP_RADIUS), Vector2(MINIMAP_RADIUS * 2, MINIMAP_RADIUS * 2))


func _mirror(p: Vector2) -> Vector2:
    if left_handed():
        return Vector2(size.x - p.x, p.y)
    return p


func button_layout() -> Dictionary:
    var bs := button_scale()
    var w := size.x
    var h := size.y
    var out := {
        "atk": {"pos": Vector2(w - 122, h - 122), "r": 48.0 * bs},
        "dodge": {"pos": Vector2(w - 240, h - 104), "r": 36.0 * bs},
        "skill": {"pos": Vector2(w - 122, h - 242), "r": 36.0 * bs},
        "burst": {"pos": Vector2(w - 240, h - 222), "r": 36.0 * bs},
        "jump": {"pos": Vector2(w - 122, h - 336), "r": 28.0 * bs},
        "element": {"pos": Vector2(w - 330, h - 190), "r": 24.0 * bs},
    }
    if left_handed():
        for k in out.keys():
            out[k]["pos"] = Vector2(w - out[k]["pos"].x, out[k]["pos"].y)
    return out


func top_buttons() -> Dictionary:
    var cy := 44.0
    return {
        "pause": {"rect": Rect2(size.x - 176 - 26, cy - 26, 52, 52), "text": "II"},
        "quality": {"rect": Rect2(size.x - 264, cy - 22, 80, 44), "text": str(Settings.get_quality()["label"]).to_upper()},
        "fps": {"rect": Rect2(size.x - 322, cy - 22, 52, 44), "text": "FPS"},
    }


# ------------------------------------------------------------------ input

func _gui_input(event: InputEvent) -> void:
    if not active:
        return
    if event is InputEventScreenTouch or event is InputEventMouseButton:
        var pos: Vector2 = event.position
        var idx: int = event.index if event is InputEventScreenTouch else 0
        if event.pressed:
            _press(pos, idx)
        else:
            _release(idx)
        accept_event()
    elif event is InputEventScreenDrag or event is InputEventMouseMotion:
        var pos2: Vector2 = event.position
        var rel: Vector2 = event.relative
        var idx2: int = event.index if event is InputEventScreenDrag else 0
        if idx2 == _stick_touch:
            _drag_stick(pos2)
        elif idx2 == _cam_touch:
            camera_drag.emit(rel)
        accept_event()


func _press(pos: Vector2, idx: int) -> void:
    # 1. top-right buttons
    var tb := top_buttons()
    for k in tb.keys():
        if (tb[k]["rect"] as Rect2).has_point(pos):
            _flash(k)
            _button_touches[idx] = k
            match k:
                "pause":
                    pause_pressed.emit()
                "quality":
                    quality_pressed.emit()
                "fps":
                    fps_pressed.emit()
            return
    # 2. minimap (only a tap on the minimap opens the map)
    if Settings.get_value("game/show_minimap") and pos.distance_to(minimap_center()) <= MINIMAP_RADIUS:
        _button_touches[idx] = "minimap"
        minimap_tapped.emit()
        return
    # 3. action buttons
    var bl := button_layout()
    for k in bl.keys():
        if pos.distance_to(bl[k]["pos"]) <= float(bl[k]["r"]) + 10.0:
            _flash(k)
            _button_touches[idx] = k
            _trigger(k, true)
            return
    # 4. stick zone: lower left (or right when left handed) part of the screen
    var sc := stick_center()
    var zone_x_ok := pos.x <= size.x * 0.45 if not left_handed() else pos.x >= size.x * 0.55
    if zone_x_ok and pos.y >= size.y * 0.45:
        _stick_touch = idx
        _stick_origin = pos
        _stick_vec = Vector2.ZERO
        _drag_stick(pos)
        return
    # 5. anything else drags the camera
    _cam_touch = idx


func _release(idx: int) -> void:
    if idx == _stick_touch:
        _stick_touch = -1
        _stick_vec = Vector2.ZERO
        _full_t = 0.0
        _stick_was_full = false
        if hero != null and is_instance_valid(hero):
            hero.set_touch_move(Vector2.ZERO, false)
    if idx == _cam_touch:
        _cam_touch = -1
    if _button_touches.has(idx):
        var k: String = _button_touches[idx]
        _button_touches.erase(idx)
        if bl_has(k):
            _trigger(k, false)


func bl_has(k: String) -> bool:
    return k == "atk" or k == "dodge" or k == "skill" or k == "burst" or k == "jump" or k == "element"


func _drag_stick(pos: Vector2) -> void:
    var r := stick_radius()
    var d := pos - _stick_origin
    var l := d.length()
    if l < 0.001:
        _stick_vec = Vector2.ZERO
        return
    var n := clampf(l / r, 0.0, 1.0)
    if n < DEAD_ZONE:
        _stick_vec = Vector2.ZERO
        return
    var curved := pow((n - DEAD_ZONE) / (1.0 - DEAD_ZONE), 1.25)
    _stick_vec = d / l * curved
    if _full_t == 0.0 and n >= 0.95:
        _full_t = 0.001


func _trigger(k: String, down: bool) -> void:
    if hero == null or not is_instance_valid(hero):
        return
    match k:
        "atk":
            if down:
                hero.press_attack()
        "dodge":
            if down:
                hero.press_dodge()
        "skill":
            if down:
                hero.press_skill()
        "burst":
            if down:
                hero.press_burst()
        "jump":
            if down:
                hero.press_jump()
            else:
                hero.release_jump()
        "element":
            if down:
                hero.press_skill()


func _flash(k: String) -> void:
    _pressed[k] = 0.14


## Test/driver helper: the same path a real finger takes.
func sim_touch(pos: Vector2, index: int = 0) -> void:
    _press(pos, index)
    _release(index)


func sim_hold(pos: Vector2, index: int = 0) -> void:
    _press(pos, index)


func sim_move(pos: Vector2, index: int = 0) -> void:
    if index == _stick_touch:
        _drag_stick(pos)
    elif index == _cam_touch:
        camera_drag.emit(pos)


func sim_release(index: int = 0) -> void:
    _release(index)


# ------------------------------------------------------------------ drawing

func _draw() -> void:
    var font := UiTheme.font()
    if font == null:
        return
    var op := clampf(float(Settings.get_value("controls/button_opacity")), 0.4, 1.0)
    _draw_topleft(font)
    if Settings.get_value("game/show_minimap"):
        _draw_minimap(font)
    _draw_top_buttons(font)
    _draw_quest(font)
    _draw_stick(op)
    _draw_buttons(font, op)


func _round_rect(rect: Rect2, color: Color, radius: float = 12.0) -> void:
    var sb := StyleBoxFlat.new()
    sb.bg_color = color
    sb.set_corner_radius_all(int(radius))
    draw_style_box(sb, rect)


func _text(font: Font, pos: Vector2, text: String, fsize: int, color: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0, outline: int = 4) -> void:
    if outline > 0:
        draw_string_outline(font, pos, text, align, width, fsize, outline, Color(0.04, 0.07, 0.14, 0.85))
    draw_string(font, pos, text, align, width, fsize, color)


func _draw_topleft(font: Font) -> void:
    var x := 26.0
    var y := 24.0
    var bw := 320.0
    # name
    _text(font, Vector2(x + 2, y + 2), GameState.HERO_TITLE, 19, UiTheme.CREAM)
    # hp bar
    var hp_rect := Rect2(x, y + 12, bw, 24)
    _round_rect(hp_rect.grow(4), Color(0.05, 0.08, 0.16, 0.72), 14)
    var frac := clampf(GameState.hp / GameState.MAX_HP, 0.0, 1.0)
    if frac > 0.0:
        _round_rect(Rect2(hp_rect.position, Vector2(maxf(hp_rect.size.x * frac, 10.0), hp_rect.size.y)), Color("#7BD98A"), 12)
        _round_rect(Rect2(hp_rect.position + Vector2(4, 3), Vector2(maxf(hp_rect.size.x * frac - 8.0, 0.0), 6)), Color(1, 1, 1, 0.25), 4)
    _text(font, Vector2(x + bw * 0.5 - 44, y + 31), "%d / %d" % [int(GameState.hp), int(GameState.MAX_HP)], 15, UiTheme.CREAM, HORIZONTAL_ALIGNMENT_CENTER, 88, 3)
    # stamina bar
    var st_rect := Rect2(x, y + 46, 220, 10)
    _round_rect(st_rect.grow(3), Color(0.05, 0.08, 0.16, 0.72), 8)
    var sf := clampf(GameState.stamina / GameState.MAX_STAMINA, 0.0, 1.0)
    if sf > 0.0:
        _round_rect(Rect2(st_rect.position, Vector2(maxf(st_rect.size.x * sf, 6.0), st_rect.size.y)), UiTheme.GOLD, 5)
    _text(font, Vector2(x + 232, y + 58), "Stamina", 14, UiTheme.MUTED, HORIZONTAL_ALIGNMENT_LEFT, -1, 3)
    # element icon
    var ec := Vector2(x + 40, y + 96)
    var col := Elements.color_of(GameState.element)
    draw_circle(ec, 26.0, Color(0.05, 0.08, 0.16, 0.78))
    draw_arc(ec, 26.0, 0.0, TAU, 32, col, 3.0, true)
    _draw_element_icon(ec, GameState.element, col, 1.0)
    _text(font, Vector2(ec.x + 36, ec.y + 7), Elements.name_of(GameState.element), 20, col)


func _draw_element_icon(c: Vector2, e: int, col: Color, s: float) -> void:
    match e:
        Elements.FIRE:
            var pts := PackedVector2Array([c + Vector2(0, -13 * s), c + Vector2(9 * s, 4 * s), c + Vector2(5 * s, 12 * s), c + Vector2(-5 * s, 12 * s), c + Vector2(-9 * s, 4 * s)])
            draw_colored_polygon(pts, col)
            draw_colored_polygon(PackedVector2Array([c + Vector2(0, -2 * s), c + Vector2(4 * s, 7 * s), c + Vector2(0, 11 * s), c + Vector2(-4 * s, 7 * s)]), Color(1, 0.95, 0.7))
        Elements.WATER:
            draw_circle(c + Vector2(0, 4 * s), 8.5 * s, col)
            draw_colored_polygon(PackedVector2Array([c + Vector2(0, -13 * s), c + Vector2(7.5 * s, 1 * s), c + Vector2(-7.5 * s, 1 * s)]), col)
            draw_circle(c + Vector2(-3 * s, 4 * s), 2.2 * s, Color(1, 1, 1, 0.8))
        Elements.ICE:
            for i in 3:
                var a := PI * float(i) / 3.0
                var d := Vector2(cos(a), sin(a)) * 12.0 * s
                draw_line(c - d, c + d, col, 2.4 * s, true)
            for i in 6:
                var a2 := TAU * float(i) / 6.0 + PI / 6.0
                var p := c + Vector2(cos(a2), sin(a2)) * 8.5 * s
                draw_line(p, p + Vector2(cos(a2), sin(a2)) * 3.5 * s, col, 2.0 * s, true)
        _:
            var bolt := PackedVector2Array([c + Vector2(3 * s, -13 * s), c + Vector2(-8 * s, 2 * s), c + Vector2(-1 * s, 2 * s), c + Vector2(-4 * s, 13 * s), c + Vector2(8 * s, -3 * s), c + Vector2(1 * s, -3 * s)])
            draw_colored_polygon(bolt, col)


func _draw_minimap(font: Font) -> void:
    var c := minimap_center()
    var r := MINIMAP_RADIUS
    var pal: Dictionary = World.PALETTES["town"]
    draw_circle(c, r + 3.0, Color(0.05, 0.08, 0.16, 0.85))
    # terrain fill clipped to a circle
    draw_circle(c, r, Color(pal["main"]).darkened(0.05))
    # faint chunk grid inside the circle
    var span := MAP_SPAN
    var px_per_m := r / span
    var hero_pos := Vector3.ZERO
    var facing := 0.0
    if hero != null and is_instance_valid(hero):
        hero_pos = hero.global_position
        facing = hero.facing_yaw
    for i in range(-2, 3):
        var gx := fposmod(hero_pos.x, 64.0) + float(i) * 64.0
        var p1 := c + Vector2(gx * px_per_m, -r)
        var p2 := c + Vector2(gx * px_per_m, r)
        _clip_line_circle(p1, p2, c, r - 1.0, Color(1, 1, 1, 0.10))
        var gz := fposmod(hero_pos.z, 64.0) + float(i) * 64.0
        var q1 := c + Vector2(-r, gz * px_per_m)
        var q2 := c + Vector2(r, gz * px_per_m)
        _clip_line_circle(q1, q2, c, r - 1.0, Color(1, 1, 1, 0.10))
    # waypoint (Starwell Fountain at world 0,0)
    var wp := c + Vector2(-hero_pos.x, -hero_pos.z) * px_per_m
    if wp.distance_to(c) < r - 8.0:
        draw_circle(wp, 5.0, UiTheme.GOLD)
        draw_arc(wp, 8.0, 0.0, TAU, 16, UiTheme.GOLD, 2.0, true)
    else:
        var dir := (wp - c).normalized()
        var edge := c + dir * (r - 10.0)
        draw_colored_polygon(PackedVector2Array([edge + dir * 8.0, edge + dir.rotated(2.5) * 7.0, edge + dir.rotated(-2.5) * 7.0]), UiTheme.GOLD)
    # hero arrow (points the way Aelin faces)
    var f := Vector2(sin(facing), cos(facing))
    var side := Vector2(-f.y, f.x)
    draw_colored_polygon(PackedVector2Array([c + f * 11.0, c - f * 7.0 + side * 7.0, c - f * 2.0, c - f * 7.0 - side * 7.0]), UiTheme.CREAM)
    draw_arc(c, r + 2.0, 0.0, TAU, 48, UiTheme.CREAM, 3.0, true)
    _text(font, c + Vector2(-21, -r - 4), "N", 15, UiTheme.CREAM, HORIZONTAL_ALIGNMENT_CENTER, 42, 3)
    _text(font, Vector2(c.x - 60, c.y + r + 22), "Tap map", 13, UiTheme.CREAM, HORIZONTAL_ALIGNMENT_CENTER, 120, 3)


func _clip_line_circle(a: Vector2, b: Vector2, c: Vector2, r: float, col: Color) -> void:
    var d := b - a
    var f := a - c
    var qa := d.dot(d)
    if qa < 0.0001:
        return
    var qb := 2.0 * f.dot(d)
    var qc := f.dot(f) - r * r
    var disc := qb * qb - 4.0 * qa * qc
    if disc <= 0.0:
        return
    var s := sqrt(disc)
    var t1 := (-qb - s) / (2.0 * qa)
    var t2 := (-qb + s) / (2.0 * qa)
    if t2 < 0.0 or t1 > 1.0:
        return
    draw_line(a + d * clampf(t1, 0.0, 1.0), a + d * clampf(t2, 0.0, 1.0), col, 1.0, true)


func _draw_top_buttons(font: Font) -> void:
    var tb := top_buttons()
    for k in tb.keys():
        var rc: Rect2 = tb[k]["rect"]
        var col := Color(0.08, 0.13, 0.25, 0.82)
        if k == "quality":
            _round_rect(rc, col, 14)
            _text(font, Vector2(rc.position.x, rc.position.y + 29), tb[k]["text"], 16, UiTheme.ACCENT, HORIZONTAL_ALIGNMENT_CENTER, rc.size.x, 3)
        else:
            draw_circle(rc.get_center(), rc.size.x * 0.5, col)
            if k == "pause":
                draw_rect(Rect2(rc.position.x + 17, rc.position.y + 14, 5, 24), UiTheme.CREAM)
                draw_rect(Rect2(rc.position.x + 29, rc.position.y + 14, 5, 24), UiTheme.CREAM)
            else:
                var on: bool = bool(Settings.get_value("graphics/fps_counter"))
                _text(font, Vector2(rc.position.x, rc.position.y + 28), "FPS", 15, UiTheme.ACCENT if on else UiTheme.MUTED, HORIZONTAL_ALIGNMENT_CENTER, rc.size.x, 3)
    if bool(Settings.get_value("graphics/fps_counter")):
        _text(font, Vector2(tb["fps"]["rect"].position.x - 96, 52), fps_text, 17, UiTheme.GOLD, HORIZONTAL_ALIGNMENT_RIGHT, 86, 3)


func _draw_quest(font: Font) -> void:
    var text := GameState.quest_text()
    var dist := "0 m"
    if hero != null and is_instance_valid(hero):
        dist = "%d m" % int(round(GameState.waypoint_distance(hero.global_position)))
    var cx := size.x * 0.5
    _text(font, Vector2(cx - 300, 36), text, 20, UiTheme.CREAM, HORIZONTAL_ALIGNMENT_CENTER, 600)
    _text(font, Vector2(cx - 300, 60), "Starwell Fountain  ·  %s" % dist, 16, UiTheme.GOLD, HORIZONTAL_ALIGNMENT_CENTER, 600, 3)


func _draw_stick(op: float) -> void:
    var c := stick_center()
    var r := stick_radius()
    draw_circle(c, r, Color(0.06, 0.10, 0.20, 0.42 * op))
    draw_arc(c, r, 0.0, TAU, 48, Color(1, 1, 1, 0.35 * op), 2.5, true)
    draw_arc(c, r * DEAD_ZONE, 0.0, TAU, 24, Color(1, 1, 1, 0.12 * op), 1.5, true)
    var k := _stick_vec
    var kp := c + Vector2(k.x, k.y) * r
    draw_circle(kp, 34.0, Color(0.9, 0.95, 1.0, 0.55 * op))
    draw_arc(kp, 34.0, 0.0, TAU, 32, Color(1, 1, 1, 0.8 * op), 2.5, true)


func _draw_buttons(font: Font, op: float) -> void:
    var bl := button_layout()
    var labels := {"atk": "ATK", "dodge": "DODGE", "skill": "SKILL", "burst": "BURST", "jump": "JUMP", "element": ""}
    for k in ["dodge", "burst", "skill", "atk", "jump", "element"]:
        var c: Vector2 = bl[k]["pos"]
        var r: float = bl[k]["r"]
        var flash := float(_pressed.get(k, 0.0))
        if flash > 0.0:
            _pressed[k] = maxf(0.0, flash - 0.016)
        var base := Color(0.08, 0.14, 0.27, 0.66 * op)
        if flash > 0.0:
            base = base.lightened(0.35)
        if k == "atk":
            base = Color(0.16, 0.30, 0.55, 0.78 * op)
        draw_circle(c, r, base)
        var ring := UiTheme.ACCENT if k == "atk" else Color(1, 1, 1, 0.45 * op)
        if k == "element":
            ring = Elements.color_of(GameState.element)
        draw_arc(c, r, 0.0, TAU, 40, ring, 3.0, true)
        if k == "element":
            _draw_element_icon(c, GameState.element, Elements.color_of(GameState.element), 1.0)
        else:
            var fsize := 22 if k == "atk" else 17
            if k == "jump":
                fsize = 14
            _text(font, Vector2(c.x - r, c.y + fsize * 0.36), labels[k], fsize, UiTheme.CREAM, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, 3)
    # element switch ring around the skill button: 4 dots, the active one is bigger
    var sc: Vector2 = bl["skill"]["pos"]
    var sr: float = bl["skill"]["r"]
    for i in 4:
        var a := -PI * 0.5 + (float(i) - 1.5) * 0.42
        var p := sc + Vector2(cos(a), sin(a)) * (sr + 14.0)
        var eid: int = Elements.IDS[i]
        var col := Elements.color_of(eid)
        draw_circle(p, 6.0 if eid == GameState.element else 4.0, col)
        if eid == GameState.element:
            draw_arc(p, 8.5, 0.0, TAU, 16, UiTheme.CREAM, 1.5, true)
