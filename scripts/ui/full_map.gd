class_name FullMap
extends Control
## Full-screen map (Book 2 part 28): whole region, fog over unexplored chunks, zone names,
## waypoint markers, Star Shard counts per zone, hero arrow, zoom slider, drag to pan,
## close button in the top right corner. A tap outside the panel or on the close button closes it.

signal closed()

const WORLD_SPAN := 1024.0
const SEA_START := 380.0

var hero: Hero = null
var zoom: float = 1.0
var pan: Vector2 = Vector2.ZERO
var canvas: MapCanvas
var close_btn: Button
var slider: HSlider
var _panel_rect: Rect2 = Rect2()
var _map_rect: Rect2 = Rect2()
var _drag_idx: int = -1
var _drag_last: Vector2 = Vector2.ZERO
var _pinch_active: bool = false
var _pinch_last: float = 0.0
var _touches: Dictionary = {}


class MapCanvas extends Control:
    var host: FullMap
    func _draw() -> void:
        if host != null:
            host.draw_map(self)


func _ready() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_STOP
    theme = UiTheme.make_theme()
    visible = false
    canvas = MapCanvas.new()
    canvas.name = "MapCanvas"
    canvas.host = self
    canvas.clip_contents = true
    canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(canvas)
    close_btn = UiTheme.button("X", "MapClose", Vector2(56, 56), 26)
    close_btn.pressed.connect(close_map)
    add_child(close_btn)
    slider = HSlider.new()
    slider.name = "MapZoom"
    slider.min_value = 1.0
    slider.max_value = 3.5
    slider.step = 0.05
    slider.value = 1.0
    slider.value_changed.connect(func(v: float):
        zoom = v
        _clamp_pan()
        canvas.queue_redraw()
    )
    add_child(slider)


func open() -> void:
    zoom = 1.0
    pan = Vector2.ZERO
    slider.set_value_no_signal(1.0)
    visible = true
    _layout()
    canvas.queue_redraw()
    Log.info("UI", "full map opened")


func close_map() -> void:
    if not visible:
        return
    visible = false
    _touches.clear()
    Log.info("UI", "full map closed")
    closed.emit()


func _layout() -> void:
    var w := size.x
    var h := size.y
    if w <= 0.0 or h <= 0.0:
        var vs := get_viewport_rect().size
        w = vs.x
        h = vs.y
    var pw := minf(w - 60.0, 1120.0)
    var ph := h - 56.0
    _panel_rect = Rect2((w - pw) * 0.5, (h - ph) * 0.5, pw, ph)
    var side := minf(ph - 150.0, pw - 60.0)
    side = minf(side, 640.0)
    _map_rect = Rect2(_panel_rect.position.x + (pw - side) * 0.5, _panel_rect.position.y + 76.0, side, side)
    if canvas == null or close_btn == null or slider == null:
        return
    canvas.position = _map_rect.position
    canvas.size = _map_rect.size
    close_btn.position = Vector2(_panel_rect.end.x - 56.0 - 16.0, _panel_rect.position.y + 16.0)
    close_btn.size = Vector2(56, 56)
    slider.position = Vector2(_map_rect.position.x, _map_rect.end.y + 16.0)
    slider.size = Vector2(_map_rect.size.x, 32.0)


func _notification(what: int) -> void:
    if what == NOTIFICATION_RESIZED and visible:
        _layout()


func _world_to_map(wx: float, wz: float) -> Vector2:
    var s := canvas.size.x
    var n := Vector2((wx + 512.0) / WORLD_SPAN, (wz + 512.0) / WORLD_SPAN)
    return (n - Vector2(0.5, 0.5)) * s * zoom + Vector2(s, s) * 0.5 + pan


func _clamp_pan() -> void:
    var s := canvas.size.x
    var lim := maxf(0.0, (s * zoom - s) * 0.5)
    pan.x = clampf(pan.x, -lim, lim)
    pan.y = clampf(pan.y, -lim, lim)


func _gui_input(event: InputEvent) -> void:
    if not visible:
        return
    if event is InputEventScreenTouch:
        var pos: Vector2 = event.position
        if event.pressed:
            _touches[event.index] = pos
            if _touches.size() == 2:
                _pinch_active = true
                var ids := _touches.keys()
                _pinch_last = (_touches[ids[0]] as Vector2).distance_to(_touches[ids[1]])
            else:
                _drag_idx = event.index
                _drag_last = pos
                if not _panel_rect.has_point(pos):
                    close_map()
        else:
            _touches.erase(event.index)
            if _touches.size() < 2:
                _pinch_active = false
            if _drag_idx == event.index:
                _drag_idx = -1
        accept_event()
    elif event is InputEventScreenDrag:
        var pos2: Vector2 = event.position
        if _touches.has(event.index):
            _touches[event.index] = pos2
        if _pinch_active and _touches.size() >= 2:
            var ids2 := _touches.keys()
            var d: float = (_touches[ids2[0]] as Vector2).distance_to(_touches[ids2[1]])
            if _pinch_last > 1.0:
                zoom = clampf(zoom * (d / _pinch_last), 1.0, 3.5)
                slider.set_value_no_signal(zoom)
                _clamp_pan()
                canvas.queue_redraw()
            _pinch_last = d
        elif _drag_idx == event.index:
            pan += pos2 - _drag_last
            _drag_last = pos2
            _clamp_pan()
            canvas.queue_redraw()
        accept_event()
    elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
        zoom = clampf(zoom + 0.15, 1.0, 3.5)
        slider.set_value_no_signal(zoom)
        _clamp_pan()
        canvas.queue_redraw()
    elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
        zoom = clampf(zoom - 0.15, 1.0, 3.5)
        slider.set_value_no_signal(zoom)
        _clamp_pan()
        canvas.queue_redraw()


## Test/driver helper: a real tap at screen position `pos`.
func tap(pos: Vector2) -> void:
    if close_btn.get_global_rect().has_point(pos):
        close_btn.pressed.emit()
        return
    var t := InputEventScreenTouch.new()
    t.index = 0
    t.pressed = true
    t.position = pos
    _gui_input(t)
    var r := InputEventScreenTouch.new()
    r.index = 0
    r.pressed = false
    r.position = pos
    _gui_input(r)


func close_button_center() -> Vector2:
    return close_btn.get_global_rect().get_center()


# ------------------------------------------------------------------ drawing

func _draw() -> void:
    if not visible:
        return
    var font := UiTheme.font()
    draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.04, 0.09, 0.8))
    var sb := UiTheme.panel_style(UiTheme.PANEL, 20)
    draw_style_box(sb, _panel_rect)
    var title := "Map of Aeloria"
    draw_string_outline(font, _panel_rect.position + Vector2(28, 46), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, 6, Color("#0A1226"))
    draw_string(font, _panel_rect.position + Vector2(28, 46), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, UiTheme.GOLD)
    var hint := "Drag to pan  ·  pinch or slider to zoom  ·  X closes"
    draw_string(font, Vector2(_panel_rect.position.x + 30, _panel_rect.end.y - 16), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, UiTheme.MUTED)


func draw_map(c: Control) -> void:
    var font := UiTheme.font()
    var s := c.size.x
    if s <= 1.0:
        return
    # sea base
    c.draw_rect(Rect2(0, 0, s, s), Color("#1F5FA8"))
    # land square
    var land := Rect2(_world_to_map(-512, -512), _world_to_map(512, 512) - _world_to_map(-512, -512))
    c.draw_rect(land, Color("#7BC96F").darkened(0.12))
    # zones
    var tables = preload("res://scripts/data/data_tables.gd")
    for zid in ["cindralis", "mareth_basin", "vaelspire", "keraun_steppe"]:
        var z: Dictionary = tables.ZONES[zid]
        var cen: Vector2 = z["center"]
        var pal: Dictionary = World.PALETTES[str(z["palette"])]
        var p := _world_to_map(cen.x, cen.y)
        var r := float(z["radius"]) / WORLD_SPAN * s * zoom
        c.draw_circle(p, r, Color(pal["main"], 0.92))
        c.draw_arc(p, r, 0.0, TAU, 48, Color(pal["accent"], 0.9), 2.5, true)
    var sol: Dictionary = tables.ZONES["solmere"]
    var sp := _world_to_map(0, 0)
    var sr := float(sol["radius"]) / WORLD_SPAN * s * zoom
    c.draw_circle(sp, sr, Color("#8FD982", 0.96))
    c.draw_arc(sp, sr, 0.0, TAU, 48, Color("#FFE07A", 0.95), 3.0, true)
    # the Silverreach: sea band on the east side
    var sea_a := _world_to_map(SEA_START, -512)
    var sea_b := _world_to_map(512, 512)
    c.draw_rect(Rect2(sea_a, sea_b - sea_a), Color("#2E86DE", 0.88))
    for i in 5:
        var yy := sea_a.y + (sea_b.y - sea_a.y) * (float(i) + 0.5) / 5.0
        c.draw_line(Vector2(sea_a.x + 10, yy), Vector2(sea_b.x - 10, yy), Color(0.75, 0.93, 1.0, 0.35), 2.0, true)
    # the Titan's Crown: mountains along the north, west and south edges
    var m_col := Color("#5B6B8C")
    c.draw_rect(Rect2(land.position, Vector2(land.size.x, 26)), m_col)
    c.draw_rect(Rect2(land.position, Vector2(26, land.size.y)), m_col)
    c.draw_rect(Rect2(Vector2(land.position.x, land.end.y - 26), Vector2(land.size.x, 26)), m_col)
    for i in 16:
        var mx := land.position.x + land.size.x * (float(i) + 0.5) / 16.0
        c.draw_colored_polygon(PackedVector2Array([Vector2(mx, land.position.y + 22), Vector2(mx - 12, land.position.y + 4), Vector2(mx + 12, land.position.y + 4)]), Color("#DCE9FF", 0.55))
    # chunk grid and fog over unexplored chunks
    var cell := WORLD_SPAN / 16.0
    for cz in 16:
        for cx in 16:
            var a := _world_to_map(cx * cell - 512.0, cz * cell - 512.0)
            var b := _world_to_map((cx + 1) * cell - 512.0, (cz + 1) * cell - 512.0)
            var rc := Rect2(a, b - a)
            if not GameState.explored_chunks.has(Vector2i(cx, cz)):
                c.draw_rect(rc, Color(0.03, 0.05, 0.12, 0.72))
            c.draw_rect(rc, Color(1, 1, 1, 0.06), false, 1.0)
    # waypoint and hero
    c.draw_circle(sp, 7.0, UiTheme.GOLD)
    c.draw_arc(sp, 12.0, 0.0, TAU, 20, UiTheme.GOLD, 2.5, true)
    c.draw_string_outline(font, Vector2(sp.x - 80, sp.y + 30), "Starwell Fountain", HORIZONTAL_ALIGNMENT_CENTER, 160, 14, 4, Color("#0A1226"))
    c.draw_string(font, Vector2(sp.x - 80, sp.y + 30), "Starwell Fountain", HORIZONTAL_ALIGNMENT_CENTER, 160, 14, UiTheme.CREAM)
    if hero != null and is_instance_valid(hero):
        var hp := _world_to_map(hero.global_position.x, hero.global_position.z)
        var f := Vector2(sin(hero.facing_yaw), cos(hero.facing_yaw))
        var side := Vector2(-f.y, f.x)
        c.draw_colored_polygon(PackedVector2Array([hp + f * 14.0, hp - f * 9.0 + side * 9.0, hp - f * 3.0, hp - f * 9.0 - side * 9.0]), UiTheme.CREAM)
        c.draw_arc(hp, 18.0, 0.0, TAU, 20, Color(1, 1, 1, 0.5), 2.0, true)
    # zone names
    var labels := {"solmere": "Solmere", "cindralis": "Cindralis", "mareth_basin": "Mareth Basin", "vaelspire": "Vaelspire", "keraun_steppe": "Keraun Steppe"}
    for zid2 in labels.keys():
        var cen2: Vector2 = tables.ZONES[zid2]["center"]
        var tp := _world_to_map(cen2.x, cen2.y)
        if zid2 == "solmere":
            tp.y -= 30.0
        _map_text(c, font, tp, str(labels[zid2]), 21, UiTheme.CREAM)
    _map_text(c, font, Vector2(land.position.x + land.size.x * 0.5, land.position.y + 19), "the Titan's Crown", 15, Color("#E8F0FF"))
    var sea_tp := Vector2((sea_a.x + sea_b.x) * 0.5, sea_a.y + 150.0)
    _map_text(c, font, sea_tp, "the\nSilverreach", 13, Color("#E8F6FF"))
    # Star Shard counts per zone (Book 28): small legend box in the map corner
    var lg := Rect2(sea_b.x - 196.0, sea_b.y - 112.0, 186.0, 104.0)
    var lsb := StyleBoxFlat.new()
    lsb.bg_color = Color(0.04, 0.07, 0.15, 0.72)
    lsb.set_corner_radius_all(10)
    c.draw_style_box(lsb, lg)
    c.draw_string(font, lg.position + Vector2(12, 22), "Star Shards", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UiTheme.GOLD)
    for i in 4:
        var zid3: String = ["cindralis", "mareth_basin", "vaelspire", "keraun_steppe"][i]
        var n := int(GameState.star_shards.get(zid3, 0))
        var p3 := lg.position + Vector2(16, 42 + i * 17)
        c.draw_circle(p3, 3.0, UiTheme.GOLD)
        c.draw_string(font, p3 + Vector2(10, 5), "%s %d/12" % [str(labels[zid3]), n], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, UiTheme.CREAM)
    # frame
    c.draw_rect(Rect2(0, 0, s, s), Color(1, 1, 1, 0.18), false, 2.0)


func _map_text(c: Control, font: Font, pos: Vector2, text: String, fsize: int, col: Color) -> void:
    var w := 240.0
    var x := pos.x - w * 0.5
    var lines := text.split("\n")
    var y := pos.y + fsize * 0.35
    for ln in lines:
        c.draw_string_outline(font, Vector2(x, y), ln, HORIZONTAL_ALIGNMENT_CENTER, w, fsize, 5, Color(0.04, 0.07, 0.14, 0.9))
        c.draw_string(font, Vector2(x, y), ln, HORIZONTAL_ALIGNMENT_CENTER, w, fsize, col)
        y += fsize * 1.15
