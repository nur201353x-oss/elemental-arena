class_name Hud
extends Control
## One custom-drawn Control: HUD bars, boss bar, damage numbers, menus and
## the touch controls (left stick + ATK / DODGE / SKILL / BURST buttons).
## Touch and mouse presses are turned into one-shot flags that game.gd reads.

const ST_TITLE := 0
const ST_PLAYING := 1
const ST_PAUSED := 2
const ST_WIN := 3
const ST_LOSE := 4
const WAVE_COUNT := 3

const C_PANEL := Color(0.05, 0.07, 0.13, 0.62)
const C_BACK := Color(0.11, 0.13, 0.2, 0.9)
const C_HP := Color(0.92, 0.28, 0.32)
const C_STAM := Color(0.96, 0.8, 0.3)
const C_GOLD := Color(1.0, 0.84, 0.35)
const C_WHITE := Color(0.96, 0.97, 1.0)
const C_DIM := Color(0.72, 0.76, 0.86)

# one-shot flags (game.gd clears them after reading)
var touch_attack := false
var touch_dodge := false
var touch_skill := false
var touch_burst := false
var touch_pause := false
var touch_restart := false
var touch_fps := false
var touch_quality := false
var touch_start := false

# analog stick
var move_vec := Vector2.ZERO
var stick_active := false
var sprint_touch := false

var game: Node = null
var _font: Font = null
var _stick_index := -2
var _stick_knob := Vector2.ZERO
var _fps_text := ""
var _fps_timer := 0.0
var _t := 0.0

# layout
var _joy_center := Vector2.ZERO
var _btn_atk := Vector2.ZERO
var _btn_dodge := Vector2.ZERO
var _btn_skill := Vector2.ZERO
var _btn_burst := Vector2.ZERO
var _rect_fps := Rect2()
var _rect_quality := Rect2()
var _rect_pause := Rect2()

func _ready() -> void:
	_font = ThemeDB.fallback_font
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_layout()
	resized.connect(_layout)

func _layout() -> void:
	var w: float = size.x
	var h: float = size.y
	_joy_center = Vector2(136.0, h - 132.0)
	_btn_atk = Vector2(w - 96.0, h - 100.0)
	_btn_dodge = Vector2(w - 224.0, h - 76.0)
	_btn_skill = Vector2(w - 100.0, h - 226.0)
	_btn_burst = Vector2(w - 226.0, h - 184.0)
	_rect_pause = Rect2(w - 92.0, 12.0, 80.0, 36.0)
	_rect_quality = Rect2(w - 234.0, 12.0, 134.0, 36.0)
	_rect_fps = Rect2(w - 322.0, 12.0, 80.0, 36.0)

func clear_flags() -> void:
	touch_attack = false
	touch_dodge = false
	touch_skill = false
	touch_burst = false
	touch_pause = false
	touch_restart = false
	touch_fps = false
	touch_quality = false
	touch_start = false

func release_stick() -> void:
	_stick_index = -2
	_stick_knob = Vector2.ZERO
	move_vec = Vector2.ZERO
	stick_active = false
	sprint_touch = false

# ------------------------------------------------------------------ input

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_on_press(event.index, event.position)
		else:
			_on_release(event.index)
	elif event is InputEventScreenDrag:
		_on_drag(event.index, event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_on_press(-1, event.position)
		else:
			_on_release(-1)
	elif event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		_on_drag(-1, event.position)

func _on_press(idx: int, pos: Vector2) -> void:
	if _rect_pause.has_point(pos):
		touch_pause = true
		return
	if _rect_quality.has_point(pos):
		touch_quality = true
		return
	if _rect_fps.has_point(pos):
		touch_fps = true
		return
	var st: int = game.state
	if st == ST_TITLE:
		touch_start = true
		return
	if st == ST_PAUSED:
		var a: int = _menu_action_at(pos)
		if a == 0:
			touch_pause = true
		elif a == 1:
			touch_restart = true
		return
	if st == ST_WIN or st == ST_LOSE:
		if _menu_action_at(pos) == 1:
			touch_restart = true
		return
	# --- in play ---
	if _stick_index == -2 and pos.x < size.x * 0.45:
		_stick_index = idx
		stick_active = true
		_on_drag(idx, pos)
		return
	if pos.distance_to(_btn_atk) <= 62.0:
		touch_attack = true
	elif pos.distance_to(_btn_dodge) <= 52.0:
		touch_dodge = true
	elif pos.distance_to(_btn_skill) <= 54.0:
		touch_skill = true
	elif pos.distance_to(_btn_burst) <= 54.0:
		touch_burst = true

func _on_drag(idx: int, pos: Vector2) -> void:
	if idx != _stick_index:
		return
	var d: Vector2 = pos - _joy_center
	var l: float = d.length()
	if l > 70.0:
		d = d * (70.0 / l)
	_stick_knob = d
	var m: float = d.length() / 70.0
	if m < 0.16:
		move_vec = Vector2.ZERO
	else:
		move_vec = d.normalized() * minf(1.0, m)
	sprint_touch = m > 0.95

func _on_release(idx: int) -> void:
	if idx == _stick_index:
		release_stick()

func _menu_action_at(pos: Vector2) -> int:
	var st: int = game.state
	var w: float = size.x
	var h: float = size.y
	if st == ST_PAUSED:
		for i in 2:
			if Rect2(w * 0.5 - 150.0, h * 0.5 - 26.0 + i * 74.0, 300.0, 56.0).has_point(pos):
				return i
	elif st == ST_WIN or st == ST_LOSE:
		if Rect2(w * 0.5 - 150.0, h * 0.5 + 84.0, 300.0, 56.0).has_point(pos):
			return 1
	return -1

# ------------------------------------------------------------------ frame

func _process(delta: float) -> void:
	# The HUD is one full-screen Control: keep it on the viewport rect.
	var vr: Vector2 = get_viewport_rect().size
	if absf(size.x - vr.x) > 1.0 or absf(size.y - vr.y) > 1.0:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_t += delta
	_fps_timer -= delta
	if _fps_timer <= 0.0:
		_fps_timer = 0.25
		_fps_text = "%d FPS" % int(Engine.get_frames_per_second())
	queue_redraw()

func _draw() -> void:
	if game == null:
		return
	var w: float = size.x
	var h: float = size.y
	var st: int = game.state
	if st == ST_PLAYING or st == ST_PAUSED:
		_draw_play_hud(w, h)
		_draw_damage_numbers()
	if st == ST_TITLE:
		_draw_title(w, h)
	elif st == ST_PAUSED:
		_draw_pause(w, h)
	elif st == ST_WIN or st == ST_LOSE:
		_draw_result(w, h, st == ST_WIN)
	_draw_top_buttons(w)

# ------------------------------------------------------------------ pieces

func _txt(pos: Vector2, s: String, fs: int, col: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0) -> void:
	draw_string(_font, pos, s, align, width, fs, col)

func _txt_shadow(pos: Vector2, s: String, fs: int, col: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT, width: float = -1.0) -> void:
	draw_string(_font, pos + Vector2(2, 2), s, align, width, fs, Color(0, 0, 0, 0.55))
	draw_string(_font, pos, s, align, width, fs, col)

func _draw_top_buttons(w: float) -> void:
	var hover_quality: String = "HIGH" if game.quality_high else "LOW"
	_button(_rect_fps, "FPS: " + ("ON" if game.show_fps else "OFF"), 14)
	_button(_rect_quality, "QUALITY: " + hover_quality, 14)
	_button(_rect_pause, "PAUSE" if game.state == ST_PLAYING or game.state == ST_PAUSED else "II", 14)
	if game.show_fps:
		var f: int = int(Engine.get_frames_per_second())
		var col := Color(0.5, 0.95, 0.5)
		if f < 30:
			col = Color(1.0, 0.4, 0.35)
		elif f < 55:
			col = Color(1.0, 0.85, 0.35)
		_txt_shadow(Vector2(w - 16.0 - 120.0, 70.0), _fps_text, 18, col, HORIZONTAL_ALIGNMENT_RIGHT, 120.0)

func _button(r: Rect2, label: String, fs: int) -> void:
	draw_rect(r, Color(0.08, 0.1, 0.18, 0.72))
	draw_rect(r, Color(0.55, 0.65, 0.9, 0.55), false, 1.5)
	_txt(Vector2(r.position.x, r.position.y + r.size.y * 0.5 + fs * 0.36), label, fs, C_WHITE, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)

func _draw_play_hud(w: float, h: float) -> void:
	var hero: Hero = game.hero
	# --- hero panel (top left) ---
	draw_rect(Rect2(12, 10, 336, 78), C_PANEL)
	_txt(Vector2(22, 30), "HP  %d / %d" % [int(ceil(hero.hp)), int(hero.max_hp)], 16, C_WHITE)
	var hp_r: float = clampf(hero.hp / hero.max_hp, 0.0, 1.0)
	draw_rect(Rect2(22, 37, 316, 14), C_BACK)
	draw_rect(Rect2(22, 37, 316 * hp_r, 14), C_HP)
	draw_rect(Rect2(22, 37, 316, 14), Color(1, 1, 1, 0.22), false, 1.0)
	_txt(Vector2(22, 74), "STAMINA", 12, C_STAM)
	var st_r: float = clampf(hero.stamina / Hero.STAMINA_MAX, 0.0, 1.0)
	draw_rect(Rect2(92, 63, 246, 9), C_BACK)
	draw_rect(Rect2(92, 63, 246 * st_r, 9), C_STAM)

	# --- wave / boss (top center) ---
	if game.boss_active:
		var boss: Boss = game.boss
		_txt_shadow(Vector2(w * 0.5 - 300.0, 32.0), "AETHER WARDEN", 24, C_WHITE, HORIZONTAL_ALIGNMENT_CENTER, 600.0)
		_txt(Vector2(w * 0.5 - 300.0, 52.0), "PHASE %d / 3" % boss.phase, 15, C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, 600.0)
		var bx: float = w * 0.5 - 270.0
		var br: float = clampf(boss.hp / boss.max_hp, 0.0, 1.0)
		draw_rect(Rect2(bx - 3.0, 57.0, 546.0, 26.0), C_PANEL)
		draw_rect(Rect2(bx, 60.0, 540.0, 20.0), C_BACK)
		draw_rect(Rect2(bx, 60.0, 540.0 * br, 20.0), Color(0.86, 0.3, 0.72))
		# phase threshold ticks at 66% and 33%
		draw_rect(Rect2(bx + 540.0 * Boss.PHASE2_AT - 1.0, 58.0, 2.0, 24.0), Color(1, 1, 1, 0.8))
		draw_rect(Rect2(bx + 540.0 * Boss.PHASE3_AT - 1.0, 58.0, 2.0, 24.0), Color(1, 1, 1, 0.8))
		var status := "CLOSE IN AND ATTACK"
		var scol := C_DIM
		if boss.state == Boss.BS.EXPOSED:
			status = "CORE EXPOSED! DOUBLE DAMAGE!"
			scol = C_GOLD
		elif boss.is_immune() and boss.alive:
			status = "SHIELDED - WAIT FOR THE CORE TO OPEN"
			scol = Color(0.6, 0.8, 1.0)
		_txt_shadow(Vector2(w * 0.5 - 300.0, 104.0), status, 16, scol, HORIZONTAL_ALIGNMENT_CENTER, 600.0)
	else:
		_txt_shadow(Vector2(w * 0.5 - 200.0, 38.0), "WAVE %d / %d" % [game.wave_index + 1, WAVE_COUNT], 28, C_WHITE, HORIZONTAL_ALIGNMENT_CENTER, 400.0)
		_txt(Vector2(w * 0.5 - 200.0, 60.0), "Enemies left: %d" % game.enemies_left(), 15, C_DIM, HORIZONTAL_ALIGNMENT_CENTER, 400.0)

	# --- banner ---
	if game.banner_t > 0.0 and game.banner_text != "":
		var a: float = clampf(game.banner_t * 2.2, 0.0, 1.0)
		var col := Color(1.0, 0.9, 0.55, a)
		draw_string(_font, Vector2(2, h * 0.28 + 2), game.banner_text, HORIZONTAL_ALIGNMENT_CENTER, w, 56, Color(0, 0, 0, a * 0.55))
		draw_string(_font, Vector2(0, h * 0.28), game.banner_text, HORIZONTAL_ALIGNMENT_CENTER, w, 56, col)

	# --- touch controls ---
	_draw_joystick()
	_draw_action_buttons()

	# --- screen feedback ---
	if game.screen_flash > 0.0:
		draw_rect(Rect2(0, 0, w, h), Color(1, 1, 0.9, minf(0.45, game.screen_flash * 0.45)))
	if hero.hurt_flash > 0.0:
		draw_rect(Rect2(0, 0, w, h), Color(0.9, 0.08, 0.08, clampf(hero.hurt_flash * 0.25, 0.0, 0.25)))

func _draw_joystick() -> void:
	draw_circle(_joy_center, 82.0, Color(1, 1, 1, 0.07))
	draw_arc(_joy_center, 82.0, 0.0, TAU, 32, Color(1, 1, 1, 0.32), 2.0, true)
	var kb: Vector2 = _joy_center + _stick_knob
	draw_circle(kb, 36.0, Color(0.7, 0.82, 1.0, 0.38 if stick_active else 0.2))
	draw_arc(kb, 36.0, 0.0, TAU, 24, Color(0.85, 0.92, 1.0, 0.7), 2.0, true)
	_txt(Vector2(_joy_center.x - 60.0, _joy_center.y + 106.0), "MOVE", 13, Color(1, 1, 1, 0.5), HORIZONTAL_ALIGNMENT_CENTER, 120.0)

func _action_button(center: Vector2, radius: float, fill: Color, ring: Color, label: String, hint: String, sub: String = "") -> void:
	draw_circle(center, radius, fill)
	draw_arc(center, radius, 0.0, TAU, 36, ring, 3.0, true)
	var fs: int = 18 if radius > 50.0 else 14
	_txt(Vector2(center.x - radius, center.y + 4.0), label, fs, C_WHITE, HORIZONTAL_ALIGNMENT_CENTER, radius * 2.0)
	if sub != "":
		_txt(Vector2(center.x - radius, center.y + 16.0), sub, 12, C_DIM, HORIZONTAL_ALIGNMENT_CENTER, radius * 2.0)
	_txt(Vector2(center.x - radius, center.y + radius + 16.0), hint, 12, Color(1, 1, 1, 0.55), HORIZONTAL_ALIGNMENT_CENTER, radius * 2.0)

func _draw_action_buttons() -> void:
	var hero: Hero = game.hero
	# ATTACK
	_action_button(_btn_atk, 56.0, Color(0.95, 0.42, 0.24, 0.42), Color(1.0, 0.62, 0.4, 0.95), "ATK", "J", "4-HIT")
	# DODGE
	var can_dodge: bool = hero.stamina >= Hero.DODGE_COST
	var dcol := Color(0.95, 0.82, 0.3, 0.42) if can_dodge else Color(0.4, 0.4, 0.45, 0.3)
	var dring := Color(1.0, 0.9, 0.45, 0.95) if can_dodge else Color(0.6, 0.6, 0.65, 0.5)
	_action_button(_btn_dodge, 42.0, dcol, dring, "DODGE", "K")
	# SKILL (element + cooldown)
	var el: int = hero.skill_elem
	var ecol: Color = Elem.COLORS[el]
	var sfill := Color(ecol.r, ecol.g, ecol.b, 0.36)
	_action_button(_btn_skill, 44.0, sfill, ecol, "", "L", "SKILL")
	draw_texture_rect(ArenaArt.icon_tex[el], Rect2(_btn_skill.x - 20.0, _btn_skill.y - 30.0, 40.0, 40.0), false)
	if hero.skill_cd > 0.0:
		var k: float = clampf(hero.skill_cd / Hero.SKILL_CD, 0.0, 1.0)
		draw_arc(_btn_skill, 44.0, -PI * 0.5, -PI * 0.5 + TAU * k, 32, Color(0, 0, 0, 0.65), 7.0, true)
		_txt(Vector2(_btn_skill.x - 44.0, _btn_skill.y + 22.0), "%.1f" % hero.skill_cd, 14, C_WHITE, HORIZONTAL_ALIGNMENT_CENTER, 88.0)
	# BURST (meter + icon)
	var full: bool = hero.burst >= Hero.BURST_COST
	var bcol := Color(ecol.r, ecol.g, ecol.b, 0.55 if full else 0.22)
	_action_button(_btn_burst, 44.0, bcol, Color(1.0, 0.5, 0.1, 0.5), "", "U", "BURST")
	draw_texture_rect(ArenaArt.icon_tex[el], Rect2(_btn_burst.x - 18.0, _btn_burst.y - 27.0, 36.0, 36.0), false)
	draw_arc(_btn_burst, 44.0, 0.0, TAU, 32, Color(0, 0, 0, 0.5), 5.0, true)
	draw_arc(_btn_burst, 44.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(hero.burst / Hero.BURST_COST, 0.0, 1.0), 32, C_GOLD, 5.0, true)
	if full:
		var pulse: float = 0.5 + 0.5 * sin(_t * 10.0)
		draw_arc(_btn_burst, 48.0 + pulse * 3.0, 0.0, TAU, 32, Color(1.0, 0.9, 0.4, 0.35 + 0.4 * pulse), 3.0, true)

func _draw_damage_numbers() -> void:
	var fx: FxPool = game.fx
	var cam: Camera3D = game.cam
	if fx == null or cam == null:
		return
	for i in fx.MAX_DMG:
		if fx.dn_on[i] == 0:
			continue
		var k: float = clampf(fx.dn_t[i] / fx.dn_dur[i], 0.0, 1.0)
		var wp: Vector3 = fx.dn_pos[i]
		wp.y += 1.3 * k
		if cam.is_position_behind(wp):
			continue
		var sp: Vector2 = cam.unproject_position(wp)
		var col: Color = fx.dn_color[i]
		col.a = 1.0 - k * k
		var fs: int = 34 if fx.dn_big[i] == 1 else 22
		var txt: String = fx.dn_text[i]
		var off: Vector2 = Vector2(-txt.length() * fs * 0.28 - 1.5, -1.5)
		draw_string(_font, sp + off + Vector2(2, 2), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, col.a * 0.6))
		draw_string(_font, sp + off, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

func _draw_title(w: float, h: float) -> void:
	draw_rect(Rect2(0, 0, w, h), Color(0.03, 0.04, 0.1, 0.66))
	_txt_shadow(Vector2(0, h * 0.27), "ELEMENTAL ARENA", 76, C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, w)
	_txt(Vector2(0, h * 0.27 + 44.0), "One hero. Four elements. Waves of enemies. One boss.", 20, C_WHITE, HORIZONTAL_ALIGNMENT_CENTER, w)
	var pulse: float = 0.65 + 0.35 * sin(_t * 4.0)
	_txt_shadow(Vector2(0, h * 0.27 + 112.0), "TAP TO START", 40, Color(1.0, 1.0, 1.0, pulse), HORIZONTAL_ALIGNMENT_CENTER, w)
	# element icons row
	var ix: float = w * 0.5 - 96.0
	for e in range(1, 5):
		draw_texture_rect(ArenaArt.icon_tex[e], Rect2(ix + (e - 1) * 52.0, h * 0.27 + 138.0, 40.0, 40.0), false)
	var y: float = h * 0.62
	_txt(Vector2(0, y), "MOVE: left stick / WASD      ATTACK: ATK / J (4-hit combo)      DODGE: DODGE / K (roll, no damage)", 17, C_DIM, HORIZONTAL_ALIGNMENT_CENTER, w)
	_txt(Vector2(0, y + 28.0), "SKILL: SKILL / L (cycles Fire, Water, Ice, Lightning)      BURST: BURST / U (when the ring is full)", 17, C_DIM, HORIZONTAL_ALIGNMENT_CENTER, w)
	_txt(Vector2(0, y + 56.0), "SPRINT: push the stick fully / hold Shift.  Element icons above enemies show what sticks to them. Hit with another element for a reaction!", 15, Color(0.6, 0.8, 1.0), HORIZONTAL_ALIGNMENT_CENTER, w)
	_txt(Vector2(0, h - 20.0), "Pause: PAUSE / Esc      FPS counter: F1      Quality: top-right button", 14, Color(1, 1, 1, 0.45), HORIZONTAL_ALIGNMENT_CENTER, w)

func _draw_pause(w: float, h: float) -> void:
	draw_rect(Rect2(0, 0, w, h), Color(0.02, 0.03, 0.08, 0.72))
	_txt_shadow(Vector2(0, h * 0.5 - 70.0), "PAUSED", 58, C_WHITE, HORIZONTAL_ALIGNMENT_CENTER, w)
	var y0: float = h * 0.5 - 26.0
	_menu_button(Rect2(w * 0.5 - 150.0, y0, 300.0, 56.0), "RESUME")
	_menu_button(Rect2(w * 0.5 - 150.0, y0 + 74.0, 300.0, 56.0), "RESTART")
	_txt(Vector2(0, y0 + 170.0), "Quality HIGH: shadows on, up to 30 enemies.  LOW: no shadows, fewer enemies.", 15, C_DIM, HORIZONTAL_ALIGNMENT_CENTER, w)
	_txt(Vector2(0, y0 + 194.0), "Esc / P resume  -  R restart  -  F1 fps counter", 15, Color(1, 1, 1, 0.45), HORIZONTAL_ALIGNMENT_CENTER, w)

func _draw_result(w: float, h: float, win: bool) -> void:
	draw_rect(Rect2(0, 0, w, h), Color(0.02, 0.03, 0.08, 0.7))
	if win:
		_txt_shadow(Vector2(0, h * 0.5 - 60.0), "VICTORY!", 72, C_GOLD, HORIZONTAL_ALIGNMENT_CENTER, w)
		_txt_shadow(Vector2(0, h * 0.5 + 0.0), "Clear time %s      Rank %s" % [game.time_text(), game.result_rank], 28, C_WHITE, HORIZONTAL_ALIGNMENT_CENTER, w)
		_txt(Vector2(0, h * 0.5 + 32.0), "Reactions triggered: %d      Best combo hit: %d" % [game.stats.reaction_total, game.stats.max_combo_step + 1], 17, C_DIM, HORIZONTAL_ALIGNMENT_CENTER, w)
		_txt(Vector2(0, h * 0.5 + 58.0), "Rank S: under 2:00    Rank A: under 3:00    Rank B: slower", 15, Color(1, 1, 1, 0.5), HORIZONTAL_ALIGNMENT_CENTER, w)
	else:
		_txt_shadow(Vector2(0, h * 0.5 - 60.0), "DEFEATED", 72, Color(1.0, 0.42, 0.38), HORIZONTAL_ALIGNMENT_CENTER, w)
		_txt_shadow(Vector2(0, h * 0.5 + 0.0), "Waves cleared: %d / %d      Time %s" % [game.wave_index, WAVE_COUNT, game.time_text()], 26, C_WHITE, HORIZONTAL_ALIGNMENT_CENTER, w)
		_txt(Vector2(0, h * 0.5 + 34.0), "Dodge through red areas. Match elements for big reactions.", 17, C_DIM, HORIZONTAL_ALIGNMENT_CENTER, w)
	_menu_button(Rect2(w * 0.5 - 150.0, h * 0.5 + 84.0, 300.0, 56.0), "PLAY AGAIN")

func _menu_button(r: Rect2, label: String) -> void:
	draw_rect(r, Color(0.16, 0.22, 0.42, 0.92))
	draw_rect(r, Color(0.65, 0.78, 1.0, 0.85), false, 2.0)
	_txt(Vector2(r.position.x, r.position.y + 37.0), label, 24, C_WHITE, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)
