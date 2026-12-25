extends Node3D
## Elemental Arena - main controller.
## Owns the arena, the hero, the pooled enemies, the boss, waves, combat
## resolution (elements + reactions), camera, quality switch and game state.

const ST_TITLE := 0
const ST_PLAYING := 1
const ST_PAUSED := 2
const ST_WIN := 3
const ST_LOSE := 4

const MAX_ENEMIES := 30          # hard cap (quality HIGH)
const LOW_MAX_ENEMIES := 10      # cap (quality LOW)
const ENEMY_POOL := 30
const PLAYER_START := Vector3(0.0, 0.0, 7.5)
const SPAWN_RADIUS := 15.2
const SPAWN_INTERVAL := 0.34
const INTERMISSION := 1.6
const HEAL_ON_WAVE := 12.0
const ELEM_STICK_TIME := 6.0
const RNG_SEED := 20261225
const WAVE_COUNT := 3
# enemies per wave: [HIGH, LOW]. Both fit under their active cap.
const WAVE_COUNTS: Array = [[6, 9, 12], [4, 6, 8]]
const BOSS_SPAWN := Vector3(0.0, 0.0, -4.0)
const CAM_OFFSET := Vector3(0.0, 12.4, 9.9)
const CAM_LOOK := Vector3(0.0, 0.0, -0.9)
const SURGE_DAMAGE := 1.0

class Stats:
	var hits_landed := 0
	var reaction_total := 0
	var reactions := PackedInt32Array()   # indexed by Elem.RXN_*
	var skills_used := 0
	var bursts_used := 0
	var dodges := 0
	var kills := 0
	var damage_taken := 0.0
	var core_hits := 0
	var max_combo_step := 0
	var max_wave_reached := 0
	var phases_seen := 1
	var boss_defeated := false
	var hero_died := false

	func _init() -> void:
		reactions.resize(8)

# --- game state ---
var state := ST_TITLE
var quality_high := true
var show_fps := false
var run_time := 0.0
var result_rank := "B"
var banner_text := ""
var banner_t := 0.0
var screen_flash := 0.0
var hitstop_t := 0.0
var shake_trauma := 0.0
var anim_t := 0.0
var rng := RandomNumberGenerator.new()
var stats: Stats = Stats.new()

# --- systems ---
var hero: Hero = null
var boss: Boss = null
var boss_active := false
var boss_dead_t := 0.0
var enemies: Array[Enemy] = []
var _free: Array[Enemy] = []
var fx: FxPool = null
var hud: Hud = null
var cam: Camera3D = null
var sun: DirectionalLight3D = null
var cam_pos := Vector3.ZERO
var _cam_focus := Vector3.ZERO

# --- waves ---
var wave_index := 0
var wave_queue: PackedInt32Array = PackedInt32Array()
var wave_head := 0
var spawn_timer := 0.0
var intermission_t := 0.0

# --- input edges ---
var _prev_atk := false
var _prev_dodge := false
var _prev_skill := false
var _prev_burst := false
var _prev_pause := false
var _prev_restart := false
var _prev_fps := false
var _prev_quality := false
var _prev_accept := false
var _e_attack := false
var _e_dodge := false
var _e_skill := false
var _e_burst := false
var _e_pause := false
var _e_restart := false
var _e_fps := false
var _e_quality := false
var _e_accept := false

func _ready() -> void:
	ArenaArt.setup()
	InputSetup.ensure()
	rng.seed = RNG_SEED
	quality_high = not OS.has_feature("mobile")
	_build_world()
	hero = Hero.new()
	hero.name = "Hero"
	add_child(hero)
	hero.game = self
	hero.build(quality_high)
	hero.reset(PLAYER_START)

	for i in ENEMY_POOL:
		var e := Enemy.new()
		e.name = "Enemy%d" % i
		add_child(e)
		e.game = self
		e.build(quality_high)
		e.deactivate()
		_free.append(e)

	boss = Boss.new()
	boss.name = "Boss"
	add_child(boss)
	boss.game = self
	boss.build(quality_high)
	boss.deactivate()

	fx = FxPool.new()
	fx.name = "Fx"
	add_child(fx)
	fx.setup(self)
	fx.clear_all()

	var layer := CanvasLayer.new()
	layer.name = "UiLayer"
	layer.layer = 10
	add_child(layer)
	hud = Hud.new()
	hud.name = "Hud"
	hud.game = self
	layer.add_child(hud)

	set_quality(quality_high)
	_update_camera(0.0, true)

# ------------------------------------------------------------------ world

func _build_world() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.10, 0.11, 0.34)
	sky_mat.sky_horizon_color = Color(0.95, 0.55, 0.42)
	sky_mat.sky_curve = 0.14
	sky_mat.ground_bottom_color = Color(0.06, 0.06, 0.13)
	sky_mat.ground_horizon_color = Color(0.9, 0.5, 0.4)
	sky_mat.sun_angle_max = 26.0
	sky_mat.sun_curve = 0.12
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 1.0
	env.ambient_light_energy = 0.62
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.95
	env.tonemap_white = 1.2
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.05
	env.adjustment_saturation = 1.1
	we.environment = env
	add_child(we)

	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-50.0, -38.0, 0.0)
	sun.light_color = Color(1.0, 0.9, 0.78)
	sun.light_energy = 1.1
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 52.0
	sun.directional_shadow_fade_start = 0.9
	sun.shadow_bias = 0.06
	sun.shadow_normal_bias = 1.6
	sun.shadow_blur = 1.0
	sun.light_angular_distance = 0.0
	add_child(sun)

	var world := Node3D.new()
	world.name = "Arena"
	add_child(world)

	var outer: MeshInstance3D = ArenaArt.mesh_node(ArenaArt.m_outer, ArenaArt.outer_mat, Vector3(0, -1.3, 0), false)
	world.add_child(outer)
	var floor_disc: MeshInstance3D = ArenaArt.mesh_node(ArenaArt.m_disc, ArenaArt.ground_mat, Vector3(0, -0.5, 0), false)
	world.add_child(floor_disc)
	var ring: MeshInstance3D = ArenaArt.mesh_node(ArenaArt.m_ring, ArenaArt.ground_ring_mat, Vector3(0, 0.02, 0), false)
	world.add_child(ring)
	# 10 low-poly pillars with element-coloured caps mark the arena edge.
	for i in 10:
		var a: float = TAU * float(i) / 10.0
		var px: float = cos(a) * 22.8
		var pz: float = sin(a) * 22.8
		var pillar: MeshInstance3D = ArenaArt.mesh_node(ArenaArt.m_pillar, ArenaArt.pillar_mat, Vector3(px, 2.2, pz), false)
		world.add_child(pillar)
		var cap: MeshInstance3D = ArenaArt.mesh_node(ArenaArt.m_pillar_cap, ArenaArt.pillar_cap_mats[(i % 4) + 1], Vector3(px, 5.75, pz), false)
		world.add_child(cap)

	cam = Camera3D.new()
	cam.name = "Camera"
	cam.fov = 52.0
	cam.near = 0.5
	cam.far = 130.0
	add_child(cam)
	cam.current = true
	cam_pos = PLAYER_START + CAM_OFFSET
	cam.position = cam_pos
	cam.look_at(PLAYER_START + CAM_LOOK, Vector3.UP)

func set_quality(high: bool) -> void:
	quality_high = high
	if sun != null:
		sun.shadow_enabled = high
	if hero != null:
		hero.set_shadow(high)
	if boss != null:
		boss.set_shadow(high)
	for e in _free:
		e.set_shadow(high)
	for e in enemies:
		e.set_shadow(high)

func enemy_cap() -> int:
	return MAX_ENEMIES if quality_high else LOW_MAX_ENEMIES

func wave_total(i: int) -> int:
	return WAVE_COUNTS[0][i] if quality_high else WAVE_COUNTS[1][i]

func enemies_left() -> int:
	var n: int = wave_queue.size() - wave_head
	for e in enemies:
		if e.alive:
			n += 1
	return n

# ------------------------------------------------------------------ run flow

func start_run() -> void:
	stats = Stats.new()
	run_time = 0.0
	banner_text = ""
	banner_t = 0.0
	screen_flash = 0.0
	hitstop_t = 0.0
	shake_trauma = 0.0
	Engine.time_scale = 1.0
	_clear_combat()
	hero.reset(PLAYER_START)
	fx.clear_all()
	hud.release_stick()
	cam_pos = PLAYER_START + CAM_OFFSET
	_update_camera(0.0, true)
	state = ST_PLAYING
	_begin_wave(0)
	banner("WAVE 1", 1.5)

func _clear_combat() -> void:
	for i in range(enemies.size() - 1, -1, -1):
		var e: Enemy = enemies[i]
		e.deactivate()
		_free.append(e)
	enemies.clear()
	boss.deactivate()
	boss_active = false
	boss_dead_t = 0.0
	wave_queue.clear()
	wave_head = 0
	spawn_timer = 0.0
	intermission_t = 0.0
	wave_index = 0

func _begin_wave(i: int) -> void:
	wave_index = i
	wave_queue.clear()
	var n: int = wave_total(i)
	for k in n:
		var r: float = rng.randf()
		var kind: int = Enemy.SLIME
		if i == 0:
			kind = Enemy.SLIME if r < 0.55 else Enemy.WISP
		elif i == 1:
			kind = Enemy.SLIME if r < 0.4 else (Enemy.WISP if r < 0.7 else Enemy.IMP)
		else:
			kind = Enemy.SLIME if r < 0.35 else (Enemy.WISP if r < 0.65 else Enemy.IMP)
		wave_queue.append(kind)
	wave_head = 0
	spawn_timer = 0.25
	stats.max_wave_reached = maxi(stats.max_wave_reached, i + 1)

func _spawn_boss() -> void:
	boss_active = true
	boss.spawn(BOSS_SPAWN)
	stats.phases_seen = 1
	banner("AETHER WARDEN", 2.0)
	fx.pulse(BOSS_SPAWN, 7.0, Color(1.0, 0.75, 0.35), 0.55)
	add_shake(0.5)

func _spawn_enemy(kind: int) -> void:
	if _free.is_empty():
		return
	var e: Enemy = _free.pop_back()
	var a: float = rng.randf() * TAU
	var rad: float = SPAWN_RADIUS + rng.randf() * 2.2
	var pos := Vector3(cos(a) * rad, 0.0, sin(a) * rad)
	var dx: float = pos.x - hero.position.x
	var dz: float = pos.z - hero.position.z
	if dx * dx + dz * dz < 42.0:
		pos = Vector3(-pos.x, 0.0, -pos.z)
	e.activate(kind, pos, 1.0, rng)
	e.set_shadow(quality_high)
	enemies.append(e)
	fx.pulse(pos, 1.8, Elem.COLORS[e.innate], 0.35)

func banner(text: String, t: float) -> void:
	banner_text = text
	banner_t = t

func time_text() -> String:
	var s: int = int(run_time)
	return "%d:%02d" % [s / 60, s % 60]

func _finish_run(won: bool) -> void:
	if won:
		stats.boss_defeated = true
		result_rank = "S" if run_time < 120.0 else ("A" if run_time < 180.0 else "B")
		state = ST_WIN
	else:
		stats.hero_died = true
		state = ST_LOSE
	hitstop_t = 0.0
	Engine.time_scale = 1.0
	hud.release_stick()

# ------------------------------------------------------------------ input

func _poll_edges() -> void:
	var atk: bool = Input.is_action_pressed(&"attack")
	var dodge: bool = Input.is_action_pressed(&"dodge")
	var skill: bool = Input.is_action_pressed(&"skill")
	var burst: bool = Input.is_action_pressed(&"burst")
	var pause: bool = Input.is_action_pressed(&"pause") or Input.is_action_pressed(&"ui_cancel")
	var restart: bool = Input.is_action_pressed(&"restart")
	var fps: bool = Input.is_action_pressed(&"toggle_fps")
	var quality: bool = Input.is_action_pressed(&"toggle_quality")
	var accept: bool = Input.is_action_pressed(&"ui_accept")
	_e_attack = (atk and not _prev_atk) or hud.touch_attack
	_e_dodge = (dodge and not _prev_dodge) or hud.touch_dodge
	_e_skill = (skill and not _prev_skill) or hud.touch_skill
	_e_burst = (burst and not _prev_burst) or hud.touch_burst
	_e_pause = (pause and not _prev_pause) or hud.touch_pause
	_e_restart = (restart and not _prev_restart) or hud.touch_restart
	_e_fps = (fps and not _prev_fps) or hud.touch_fps
	_e_quality = (quality and not _prev_quality) or hud.touch_quality
	_e_accept = (accept and not _prev_accept) or hud.touch_start
	hud.clear_flags()
	_prev_atk = atk
	_prev_dodge = dodge
	_prev_skill = skill
	_prev_burst = burst
	_prev_pause = pause
	_prev_restart = restart
	_prev_fps = fps
	_prev_quality = quality
	_prev_accept = accept

func _process(delta: float) -> void:
	var ts: float = maxf(Engine.time_scale, 0.001)
	var real_dt: float = delta / ts
	anim_t += real_dt
	if shake_trauma > 0.0:
		shake_trauma = maxf(0.0, shake_trauma - real_dt * 1.8)
	if screen_flash > 0.0:
		screen_flash = maxf(0.0, screen_flash - real_dt * 4.0)
	if banner_t > 0.0:
		banner_t -= real_dt
	_poll_edges()

	if _e_fps:
		show_fps = not show_fps
	if _e_quality:
		set_quality(not quality_high)

	if hitstop_t > 0.0:
		hitstop_t -= real_dt
		if hitstop_t <= 0.0 or state != ST_PLAYING:
			Engine.time_scale = 1.0

	match state:
		ST_TITLE:
			hero.update(delta, Vector2.ZERO, false, false, false, false, false)
			_update_camera(real_dt, false)
			if _e_attack or _e_accept or _e_restart:
				start_run()
		ST_PLAYING:
			if _e_pause:
				state = ST_PAUSED
				hitstop_t = 0.0
				Engine.time_scale = 1.0
				hud.release_stick()
				return
			_tick_play(delta, real_dt)
		ST_PAUSED:
			_update_camera(0.0, false)
			if _e_pause:
				state = ST_PLAYING
			elif _e_restart:
				start_run()
		ST_WIN, ST_LOSE:
			hero.update(delta, Vector2.ZERO, false, false, false, false, false)
			if boss_active:
				boss.update(delta)
			_update_camera(real_dt, false)
			if _e_restart or _e_accept:
				start_run()

func _tick_play(delta: float, real_dt: float) -> void:
	run_time += delta

	# --- hero input ---
	# y: up key = -Z (away from camera), down key = +Z
	var move := Vector2(Input.get_axis(&"move_left", &"move_right"), Input.get_axis(&"move_up", &"move_down"))
	var sprint: bool = Input.is_action_pressed(&"sprint") or hud.sprint_touch
	if hud.move_vec.length_squared() > 0.003:
		move = hud.move_vec
	hero.update(delta, move, sprint, _e_attack, _e_dodge, _e_skill, _e_burst)
	if state != ST_PLAYING:
		return

	fx.update(delta)

	# --- enemies ---
	for i in range(enemies.size() - 1, -1, -1):
		var e: Enemy = enemies[i]
		e.update(delta)
		if not e.alive and e.dying <= 0.0:
			e.deactivate()
			_free.append(e)
			enemies.remove_at(i)

	# --- boss ---
	if boss_active:
		boss.update(delta)
		if not boss.alive:
			boss_dead_t -= delta
			if boss_dead_t <= 0.0:
				_finish_run(true)
				return

	# --- waves ---
	if not boss_active:
		_tick_waves(delta)

	_update_camera(real_dt, false)

func _tick_waves(delta: float) -> void:
	if intermission_t > 0.0:
		intermission_t -= delta
		if intermission_t <= 0.0:
			if wave_index + 1 < WAVE_COUNT:
				_begin_wave(wave_index + 1)
				banner("WAVE %d" % (wave_index + 1), 1.5)
			else:
				_spawn_boss()
		return
	spawn_timer -= delta
	if wave_head < wave_queue.size():
		var alive_n: int = 0
		for e in enemies:
			if e.alive:
				alive_n += 1
		if spawn_timer <= 0.0 and alive_n < enemy_cap():
			_spawn_enemy(wave_queue[wave_head])
			wave_head += 1
			spawn_timer = SPAWN_INTERVAL
	elif enemies.is_empty():
		# Wave cleared: small heal, short break, then the next wave or the boss.
		hero.hp = minf(hero.max_hp, hero.hp + HEAL_ON_WAVE)
		fx.pulse(hero.position, 2.4, Color(0.4, 1.0, 0.55), 0.4)
		intermission_t = INTERMISSION

# ------------------------------------------------------------------ camera

func _update_camera(dt: float, snap: bool) -> void:
	if cam == null or hero == null:
		return
	var desired: Vector3 = hero.position + CAM_OFFSET
	if snap or dt <= 0.0:
		cam_pos = desired
	else:
		cam_pos = cam_pos.lerp(desired, 1.0 - exp(-6.5 * dt))
	var sh: float = shake_trauma * shake_trauma
	var ox: float = sin(anim_t * 61.0) * 0.5 * sh
	var oy: float = sin(anim_t * 53.0 + 1.7) * 0.4 * sh
	var oz: float = sin(anim_t * 47.0 + 0.6) * 0.3 * sh
	cam.position = cam_pos + Vector3(ox, oy, oz)
	# Look at the ground slightly ahead of the hero (not at the camera's own height).
	_cam_focus = Vector3(cam_pos.x + CAM_LOOK.x, CAM_LOOK.y, cam_pos.z - CAM_OFFSET.z + CAM_LOOK.z)
	cam.look_at(_cam_focus, Vector3.UP)

func add_shake(v: float) -> void:
	shake_trauma = minf(1.0, shake_trauma + v)

func add_hitstop(d: float) -> void:
	if state != ST_PLAYING:
		return
	hitstop_t = maxf(hitstop_t, d)
	Engine.time_scale = 0.05

# ------------------------------------------------------------------ callbacks

func on_hero_dodge() -> void:
	stats.dodges += 1

func on_skill_used(_elem: int) -> void:
	stats.skills_used += 1
	add_hitstop(0.035)
	add_shake(0.22)

func on_burst_start() -> void:
	stats.bursts_used += 1
	hero.flash = 1.0

func on_hero_hurt(amount: float) -> void:
	stats.damage_taken += amount
	add_shake(0.5)
	add_hitstop(0.05)

func on_hero_dead() -> void:
	fx.pulse(hero.position, 4.0, Color(1.0, 0.3, 0.3), 0.5)
	_finish_run(false)

func on_enemy_killed(e: Enemy) -> void:
	stats.kills += 1
	e.begin_death()
	fx.pulse(e.position, 2.0, Elem.COLORS[e.innate], 0.3)

func on_boss_killed() -> void:
	boss_dead_t = 1.6
	add_shake(1.0)
	add_hitstop(0.12)
	screen_flash = 1.0
	fx.pulse(boss.position, 9.0, Color(1.0, 0.8, 0.35), 0.6)
	fx.pulse(boss.position, 6.0, Color(1.0, 0.45, 0.75), 0.5)
	banner("WARDEN DOWN", 1.6)

func on_boss_transition(new_phase: int) -> void:
	stats.phases_seen = maxi(stats.phases_seen, new_phase)
	banner("PHASE %d" % new_phase, 1.3)
	add_shake(0.55)

func on_core_exposed() -> void:
	fx.popup_text(boss.center() + Vector3(0, 2.6, 0), "CORE OPEN", Color(1.0, 0.85, 0.35))

# ------------------------------------------------------------------ targeting

func find_nearest_target(pos: Vector3, max_dist: float) -> Node:
	var best: Node = null
	var best_d := max_dist * max_dist
	for e in enemies:
		if not e.alive:
			continue
		var dx: float = e.position.x - pos.x
		var dz: float = e.position.z - pos.z
		var d2: float = dx * dx + dz * dz
		if d2 < best_d:
			best_d = d2
			best = e
	if boss_active and boss.alive:
		var bx: float = boss.position.x - pos.x
		var bz: float = boss.position.z - pos.z
		var bd: float = max_dist + 1.6
		if bx * bx + bz * bz < bd * bd and (best == null or bx * bx + bz * bz < best_d):
			best = boss
	return best

## Hero swing (light combo or elemental skill): hits every target in a cone.
func hero_melee(origin: Vector3, facing: Vector3, rng_m: float, half: float, dmg: float, elem: int, heavy: bool, finisher: bool, burst_gain: float) -> void:
	var fx_: float = facing.x
	var fz_: float = facing.z
	var cos_half: float = cos(half)
	var hits := 0
	for i in enemies.size():
		var e: Enemy = enemies[i]
		if e.alive and _arc_hit(origin, fx_, fz_, cos_half, rng_m, e, dmg, elem, heavy, burst_gain):
			hits += 1
	if boss_active and boss.alive:
		if _arc_hit(origin, fx_, fz_, cos_half, rng_m, boss, dmg, elem, heavy, burst_gain):
			hits += 1
	if hits == 0:
		return
	if elem == Elem.NONE:
		stats.max_combo_step = maxi(stats.max_combo_step, hero.combo_step)
	if finisher:
		add_hitstop(0.075)
		add_shake(0.32)
	elif heavy:
		add_hitstop(0.05)
		add_shake(0.2)
	else:
		add_hitstop(0.028)
		add_shake(0.09)

func _arc_hit(origin: Vector3, fx_: float, fz_: float, cos_half: float, rng_m: float, t: Node, dmg: float, elem: int, heavy: bool, burst_gain: float) -> bool:
	var dx: float = t.position.x - origin.x
	var dz: float = t.position.z - origin.z
	var d2: float = dx * dx + dz * dz
	var d: float = sqrt(d2) - t.radius
	if d > rng_m:
		return false
	if d > 0.3 and d2 > 0.0001:
		if (dx * fx_ + dz * fz_) / sqrt(d2) < cos_half:
			return false
	hit_target(t, dmg, elem, heavy, origin, burst_gain)
	return true

## Burst: hits every target around the hero with the current element.
func hero_burst(origin: Vector3, radius: float, dmg: float, elem: int) -> void:
	fx.pulse(origin, radius, Elem.COLORS[elem], 0.5)
	fx.pulse(origin, radius * 0.62, Color(1.0, 0.95, 0.85), 0.36)
	screen_flash = 1.0
	add_shake(0.85)
	add_hitstop(0.09)
	for i in enemies.size():
		var e: Enemy = enemies[i]
		if not e.alive:
			continue
		var dx: float = e.position.x - origin.x
		var dz: float = e.position.z - origin.z
		var rr: float = radius + e.radius
		if dx * dx + dz * dz <= rr * rr:
			hit_target(e, dmg, elem, true, origin, 0.0)
	if boss_active and boss.alive:
		var bx: float = boss.position.x - origin.x
		var bz: float = boss.position.z - origin.z
		var br: float = radius + boss.radius
		if bx * bx + bz * bz <= br * br:
			hit_target(boss, dmg, elem, true, origin, 0.0)

## Central damage + element application + reaction resolver.
## `t` is an Enemy or the Boss (same fields/methods).
func hit_target(t: Node, base: float, elem: int, heavy: bool, src_pos: Vector3, burst_gain: float) -> void:
	if not t.alive:
		return
	if t.is_boss and t.is_immune():
		if t.state != Boss.BS.DEAD and t.state != Boss.BS.INTRO:
			fx.popup_text(t.center() + Vector3(0.0, 1.7, 0.0), "IMMUNE", Color(0.65, 0.78, 0.95))
		return
	stats.hits_landed += 1
	var mult := 1.0
	var rxn := 0
	var rx_code := 0
	if elem != Elem.NONE:
		if t.applied_element != Elem.NONE and t.element_time > 0.0:
			if t.applied_element == elem:
				t.element_time = ELEM_STICK_TIME
			else:
				rx_code = Elem.react(t.applied_element, elem)
				if rx_code > 0:
					rxn = rx_code / 100
					mult = float(rx_code % 100) / 10.0
					t.applied_element = Elem.NONE
					t.element_time = 0.0
					if not t.is_boss:
						t.innate_gap = Enemy.INNATE_GAP
					if t.has_method("refresh_icon"):
						t.refresh_icon()
				else:
					t.applied_element = elem
					t.element_time = ELEM_STICK_TIME
		else:
			t.applied_element = elem
			t.element_time = ELEM_STICK_TIME
	if t.def_down_time > 0.0:
		mult *= 1.3
	var dmg: float = base * mult
	var dir := Vector3(t.position.x - src_pos.x, 0.0, t.position.z - src_pos.z)
	if dir.length_squared() > 0.0001:
		dir = dir.normalized()
	else:
		dir = Vector3(0.0, 0.0, -1.0)
	var dealt: float = t.apply_damage(dmg, heavy, dir)
	if dealt <= 0.0:
		return
	hero.add_burst(burst_gain)
	var c: Vector3 = t.center()
	if rxn != 0:
		stats.reactions[rxn] += 1
		stats.reaction_total += 1
		_apply_reaction(t, rxn, base, c)
		var rcol: Color = Elem.RXN_COLORS[rxn]
		fx.damage_number(c + Vector3(0.0, 0.9, 0.0), dealt, rcol, true)
		fx.popup_text(c + Vector3(0.0, 2.1, 0.0), Elem.reaction_label(rx_code), rcol)
		screen_flash = maxf(screen_flash, 0.45)
		add_shake(0.28)
	else:
		var col: Color = Elem.COLORS[elem] if elem != Elem.NONE else Color(1.0, 0.98, 0.95)
		fx.damage_number(c + Vector3(0.0, 0.9, 0.0), dealt, col, heavy)

func _apply_reaction(t: Node, rxn: int, base: float, c: Vector3) -> void:
	var ground := Vector3(t.position.x, 0.0, t.position.z)
	if not t.is_boss:
		t.apply_stagger(0.32)
	match rxn:
		Elem.RXN_FREEZE:
			t.apply_frozen(1.4 if t.is_boss else 2.6)
			fx.pulse(ground, 2.8, Color(0.62, 0.95, 1.0), 0.35)
		Elem.RXN_SUPERCONDUCT:
			t.def_down_time = 5.0
			fx.pulse(ground, 3.0, Color(0.72, 0.55, 1.0), 0.35)
			_splash(t, ground, 2.8, base * 0.5, 0.0, false)
		Elem.RXN_OVERLOAD:
			fx.pulse(ground, 3.4, Color(1.0, 0.35, 0.55), 0.4)
			fx.pulse(ground, 1.8, Color(1.0, 0.8, 0.4), 0.3)
			_splash(t, ground, 3.4, base * 1.0, 6.0, true)
			add_hitstop(0.04)
		Elem.RXN_SHOCK:
			fx.pulse(ground, 4.4, Color(0.45, 0.7, 1.0), 0.35)
			_chain(t, ground, 4.6, base * 0.6, 2)
		_:
			# MELT and VAPORIZE: the multiplier in the main hit is the reward.
			fx.pulse(ground, 2.4, Elem.RXN_COLORS[rxn], 0.32)

## Extra damage around a reaction centre (no element applied, no burst gain).
func _splash(src: Node, center: Vector3, radius: float, amount: float, knock_force: float, knock: bool) -> void:
	for i in enemies.size():
		var e: Enemy = enemies[i]
		if not e.alive or e == src:
			continue
		var dx: float = e.position.x - center.x
		var dz: float = e.position.z - center.z
		if dx * dx + dz * dz > radius * radius:
			continue
		var dir := Vector3(dx, 0.0, dz)
		dir = dir.normalized() if dir.length_squared() > 0.0001 else Vector3(0.0, 0.0, -1.0)
		var dealt: float = e.apply_damage(amount, knock, dir)
		if dealt > 0.0:
			fx.damage_number(e.center() + Vector3(0.0, 0.9, 0.0), dealt, Color(1.0, 0.72, 0.55), false)
	if boss_active and boss.alive and boss != src and not boss.is_immune():
		var bx: float = boss.position.x - center.x
		var bz: float = boss.position.z - center.z
		if bx * bx + bz * bz <= (radius + boss.radius) * (radius + boss.radius):
			var dealt2: float = boss.apply_damage(amount, false, Vector3.ZERO)
			if dealt2 > 0.0:
				fx.damage_number(boss.center() + Vector3(0.0, 0.9, 0.0), dealt2, Color(1.0, 0.72, 0.55), false)

## Shock: arcs to up to `max_n` nearby enemies.
func _chain(src: Node, center: Vector3, radius: float, amount: float, max_n: int) -> void:
	var picked: Array[Enemy] = []
	for _pass in max_n:
		var best: Enemy = null
		var best_d := radius * radius
		for i in enemies.size():
			var e: Enemy = enemies[i]
			if not e.alive or e == src or picked.has(e):
				continue
			var dx: float = e.position.x - center.x
			var dz: float = e.position.z - center.z
			var d2: float = dx * dx + dz * dz
			if d2 < best_d:
				best_d = d2
				best = e
		if best == null:
			break
		picked.append(best)
		var dir := Vector3(best.position.x - center.x, 0.0, best.position.z - center.z)
		dir = dir.normalized() if dir.length_squared() > 0.0001 else Vector3(0.0, 0.0, -1.0)
		var dealt: float = best.apply_damage(amount, false, dir)
		if dealt > 0.0:
			fx.damage_number(best.center() + Vector3(0.0, 0.9, 0.0), dealt, Color(0.55, 0.8, 1.0), false)
