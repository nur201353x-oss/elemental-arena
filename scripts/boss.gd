class_name Boss
extends Node3D
## Aether Warden: three phases at 66% and 33% health.
## Telegraphed close moves (slam, dash, shockwave) and ranged moves
## (fan of orbs, comet rain). From phase 2 it raises a shield and only takes
## damage while its weak core is exposed after every two attacks.

enum BS { INTRO, CHASE, TELEGRAPH, DASH, RING, RECOVER, EXPOSED, TRANSITION, DEAD }

const M_SLAM := 0
const M_FAN := 1
const M_DASH := 2
const M_COMET := 3
const M_SHOCK := 4
const M_NOVA := 5

const MAX_HP := 1400.0
const PHASE2_AT := 0.66
const PHASE3_AT := 0.33

const SLAM_R := 3.9
const SLAM_TELE := 0.95
const SLAM_DMG := 20.0
const SLAM_RECOVER := 0.55

const FAN_TELE := 0.75
const FAN_LEN := 13.0
const FAN_WIDTH := 1.15
const FAN_DMG := 13.0
const FAN_STEP := 0.24
const FAN_COUNTS: Array[int] = [3, 5, 5]
const FAN_SPEEDS: Array[float] = [11.0, 12.0, 13.5]

const DASH_LEN := 9.5
const DASH_WIDTH := 2.7
const DASH_TELE := 0.75
const DASH_SPEED := 25.0
const DASH_DMG := 18.0
const DASH_RECOVER := 0.7

const COMET_TELE := 1.0
const COMET_R := 2.5
const COMET_DMG := 17.0
const COMET_RECOVER := 0.6
const COMET_COUNTS: Array[int] = [0, 4, 6]

const SHOCK_R := 7.2
const SHOCK_TELE := 0.85
const SHOCK_DMG := 16.0
const SHOCK_RECOVER := 0.6
const SHOCK_RING_TIME := 0.55
const SHOCK_BAND := 1.15

const NOVA_R := 6.6
const NOVA_TELE := 1.2
const NOVA_DMG := 24.0

const CORE_TIME: Array[float] = [0.0, 5.2, 4.2]
const ATTACKS_BEFORE_CORE := 2
const MOVE_CD: Array[float] = [1.1, 0.85, 0.65]
const TELE_SCALE: Array[float] = [1.0, 0.9, 0.8]
const PHASE_SPEED: Array[float] = [2.3, 2.8, 3.3]
const DMG_SCALE: Array[float] = [1.0, 1.1, 1.2]
const ARENA_LIMIT := 17.5

const ROT_P1: Array[int] = [M_SLAM, M_FAN, M_DASH, M_SLAM, M_FAN]
const ROT_P2: Array[int] = [M_SLAM, M_SHOCK, M_COMET, M_DASH, M_FAN]
const ROT_P3: Array[int] = [M_COMET, M_SLAM, M_SHOCK, M_FAN, M_DASH, M_COMET]

# --- shared target interface ---
var alive := false
var hp := MAX_HP
var max_hp := MAX_HP
var radius := 1.6
var is_boss := true
var innate := 0
var applied_element := 0
var element_time := 0.0
var innate_gap := 0.0
var def_down_time := 0.0

# --- boss state ---
var game: Node = null
var phase := 1
var shield := false
var state: int = BS.INTRO
var state_t := 0.0
var cooldown := 0.8
var frozen_time := 0.0
var flash := 0.0
var anim_t := 0.0
var yaw := 0.0
var move_idx := 0
var pending_move := 0
var pending_phase := 2
var attacks_since_core := 0
var tele_time := 0.8
var recover_time := 0.5
var attack_dir := Vector3(0.0, 0.0, -1.0)
var slam_center := Vector3.ZERO
var dash_left := 0.0
var hit_hero_done := false
var ring_r := 1.0
var comet_count := 0
var comet_pts: PackedVector3Array = PackedVector3Array()
var fan_dirs: PackedVector3Array = PackedVector3Array()

var model: Node3D = null
var _meshes: Array[MeshInstance3D] = []
var _core: MeshInstance3D = null
var _shield: MeshInstance3D = null
var _icon: MeshInstance3D = null
var _icon_elem := -1

func build(shadow: bool) -> void:
	comet_pts.resize(8)
	fan_dirs.resize(5)
	model = Node3D.new()
	add_child(model)
	var body: MeshInstance3D = ArenaArt.mesh_node(ArenaArt.m_box, ArenaArt.boss_body, Vector3(0, 2.0, 0), shadow)
	body.scale = Vector3(4.4, 4.6, 3.6)
	model.add_child(body)
	_meshes.append(body)
	var sh_l: MeshInstance3D = ArenaArt.mesh_node(ArenaArt.m_sphere, ArenaArt.boss_dark, Vector3(-1.65, 3.25, 0), shadow)
	sh_l.scale = Vector3(1.25, 1.25, 1.25)
	model.add_child(sh_l)
	_meshes.append(sh_l)
	var sh_r: MeshInstance3D = ArenaArt.mesh_node(ArenaArt.m_sphere, ArenaArt.boss_dark, Vector3(1.65, 3.25, 0), shadow)
	sh_r.scale = Vector3(1.25, 1.25, 1.25)
	model.add_child(sh_r)
	_meshes.append(sh_r)
	var head: MeshInstance3D = ArenaArt.mesh_node(ArenaArt.m_octa, ArenaArt.boss_dark, Vector3(0, 4.75, 0), shadow)
	head.scale = Vector3(1.5, 1.5, 1.5)
	model.add_child(head)
	_meshes.append(head)
	_core = ArenaArt.mesh_node(ArenaArt.m_orb, ArenaArt.core_dim_mat, Vector3(0, 2.0, -1.08), false)
	_core.scale = Vector3(1.5, 1.5, 1.5)
	model.add_child(_core)
	_shield = ArenaArt.mesh_node(ArenaArt.m_sphere, ArenaArt.shield_mat, Vector3(0, 2.3, 0), false)
	_shield.scale = Vector3(6.4, 6.6, 6.4)
	_shield.visible = false
	model.add_child(_shield)
	_icon = MeshInstance3D.new()
	_icon.mesh = ArenaArt.m_icon_quad
	_icon.scale = Vector3(1.5, 1.5, 1.5)
	_icon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_icon.position = Vector3(0, 6.4, 0)
	_icon.visible = false
	add_child(_icon)

func set_shadow(on: bool) -> void:
	var mode: int = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for m in _meshes:
		m.cast_shadow = mode

func spawn(pos: Vector3) -> void:
	position = Vector3(pos.x, 0.0, pos.z)
	hp = MAX_HP
	max_hp = MAX_HP
	phase = 1
	shield = false
	alive = true
	state = BS.INTRO
	state_t = 0.0
	cooldown = 0.9
	frozen_time = 0.0
	flash = 0.0
	applied_element = Elem.NONE
	element_time = 0.0
	innate_gap = 0.0
	def_down_time = 0.0
	move_idx = 0
	attacks_since_core = 0
	hit_hero_done = false
	yaw = 0.0
	_icon_elem = -1
	_core.material_override = ArenaArt.core_dim_mat
	_core.scale = Vector3(1.5, 1.5, 1.5)
	_shield.visible = false
	visible = true
	model.position = Vector3.ZERO
	model.rotation = Vector3.ZERO
	model.scale = Vector3.ONE

func deactivate() -> void:
	alive = false
	visible = false
	_icon.visible = false
	position = Vector3(0.0, -60.0, 0.0)

func center() -> Vector3:
	return position + Vector3(0.0, 2.2, 0.0)

func refresh_icon() -> void:
	if applied_element != _icon_elem:
		_icon_elem = applied_element
		if applied_element == Elem.NONE:
			_icon.visible = false
		else:
			_icon.material_override = ArenaArt.icon_mats[applied_element]
			_icon.visible = true

## Shielded, spawning, changing phase or dead: hits do nothing.
func is_immune() -> bool:
	if state == BS.EXPOSED:
		return false
	return (not alive) or shield or state == BS.INTRO or state == BS.TRANSITION or state == BS.DEAD

func apply_damage(amount: float, _heavy: bool, _dir: Vector3) -> float:
	if is_immune():
		return 0.0
	if state == BS.EXPOSED:
		amount *= 2.0
		game.stats.core_hits += 1
	hp -= amount
	flash = 1.0
	if hp <= 0.0:
		hp = 0.0
		alive = false
		state = BS.DEAD
		state_t = 0.0
		shield = false
		_shield.visible = false
		_icon.visible = false
		frozen_time = 0.0
		game.on_boss_killed()
		return amount
	if phase == 1 and hp <= max_hp * PHASE2_AT:
		_begin_transition(2)
	elif phase == 2 and hp <= max_hp * PHASE3_AT:
		_begin_transition(3)
	return amount

func apply_frozen(dur: float) -> void:
	if not alive:
		return
	frozen_time = maxf(frozen_time, dur)
	if state == BS.TELEGRAPH or state == BS.DASH or state == BS.RING:
		# A broken attack still counts as an attack, so the shield always opens the core.
		_after_attack(0.6)

func apply_stagger(_dur: float) -> void:
	pass

func apply_knock(_dir: Vector3, _force: float) -> void:
	pass

func _begin_transition(new_phase: int) -> void:
	pending_phase = new_phase
	pending_move = M_NOVA
	shield = true
	state = BS.TRANSITION
	state_t = 0.0
	tele_time = NOVA_TELE
	hit_hero_done = false
	_core.material_override = ArenaArt.core_dim_mat
	game.fx.circle(position, NOVA_R, NOVA_TELE, Color(1.0, 0.7, 0.2, 0.95))
	game.on_boss_transition(new_phase)

func _pick_move() -> int:
	match phase:
		1:
			return ROT_P1[move_idx % ROT_P1.size()]
		2:
			return ROT_P2[move_idx % ROT_P2.size()]
		_:
			return ROT_P3[move_idx % ROT_P3.size()]

func _begin_telegraph(m: int) -> void:
	state = BS.TELEGRAPH
	state_t = 0.0
	pending_move = m
	hit_hero_done = false
	var hero: Hero = game.hero
	var to_hero := hero.position - position
	to_hero.y = 0.0
	var dist := to_hero.length()
	var dir_h := to_hero / dist if dist > 0.001 else Vector3(0.0, 0.0, -1.0)
	var red := Color(1.0, 0.22, 0.16, 0.95)
	var ts: float = TELE_SCALE[phase - 1]
	match m:
		M_SLAM:
			slam_center = Vector3(hero.position.x, 0.0, hero.position.z)
			tele_time = SLAM_TELE * ts
			game.fx.circle(slam_center, SLAM_R, tele_time, red)
		M_FAN:
			var n: int = FAN_COUNTS[phase - 1]
			tele_time = FAN_TELE * ts
			attack_dir = dir_h
			var base_yaw := atan2(dir_h.x, dir_h.z)
			for i in n:
				var a: float = base_yaw + (float(i) - float(n - 1) * 0.5) * FAN_STEP
				var d := Vector3(sin(a), 0.0, cos(a))
				fan_dirs[i] = d
				game.fx.line(position, d, FAN_LEN, FAN_WIDTH, tele_time, red)
		M_DASH:
			tele_time = DASH_TELE * ts
			attack_dir = dir_h
			game.fx.line(position, dir_h, DASH_LEN, DASH_WIDTH, tele_time, red)
		M_COMET:
			var c: int = COMET_COUNTS[phase - 1]
			tele_time = COMET_TELE * ts
			comet_count = c
			comet_pts[0] = Vector3(hero.position.x, 0.0, hero.position.z)
			var base_a: float = game.rng.randf() * TAU
			for i in range(1, c):
				var a2: float = base_a + TAU * float(i - 1) / float(c - 1)
				comet_pts[i] = Vector3(clampf(hero.position.x + cos(a2) * 3.3, -16.5, 16.5), 0.0, clampf(hero.position.z + sin(a2) * 3.3, -16.5, 16.5))
			for i in c:
				game.fx.circle(comet_pts[i], COMET_R, tele_time, Color(1.0, 0.55, 0.15, 0.95))
		M_SHOCK:
			tele_time = SHOCK_TELE * ts
			game.fx.circle(position, SHOCK_R, tele_time, Color(0.85, 0.35, 1.0, 0.95))

func _execute_telegraph() -> void:
	var hero: Hero = game.hero
	var ds: float = DMG_SCALE[phase - 1]
	state_t = 0.0
	match pending_move:
		M_SLAM:
			var dx: float = hero.position.x - slam_center.x
			var dz: float = hero.position.z - slam_center.z
			if dx * dx + dz * dz <= SLAM_R * SLAM_R:
				hero.take_damage(SLAM_DMG * ds, slam_center)
			game.fx.pulse(slam_center, SLAM_R, Color(1.0, 0.4, 0.25), 0.32)
			game.add_shake(0.45)
			_after_attack(SLAM_RECOVER)
		M_FAN:
			var n: int = FAN_COUNTS[phase - 1]
			var spd: float = FAN_SPEEDS[phase - 1]
			for i in n:
				game.fx.projectile(position + attack_dir * 1.6, fan_dirs[i], spd, FAN_DMG * ds, Elem.FIRE, 0.6, 3.0)
			_after_attack(0.45)
		M_DASH:
			state = BS.DASH
			dash_left = DASH_LEN
			hit_hero_done = false
		M_COMET:
			var c: int = comet_count
			for i in c:
				var p: Vector3 = comet_pts[i]
				var dx2: float = hero.position.x - p.x
				var dz2: float = hero.position.z - p.z
				game.fx.pulse(p, COMET_R, Color(1.0, 0.55, 0.2), 0.32)
				if dx2 * dx2 + dz2 * dz2 <= COMET_R * COMET_R and not hit_hero_done:
					if hero.take_damage(COMET_DMG * ds, p):
						hit_hero_done = true
			game.add_shake(0.35)
			_after_attack(COMET_RECOVER)
		M_SHOCK:
			state = BS.RING
			ring_r = SHOCK_R * 0.08
			hit_hero_done = false
			game.fx.pulse(position, SHOCK_R, Color(0.8, 0.45, 1.0), SHOCK_RING_TIME)
			game.add_shake(0.3)

func _after_attack(rec: float) -> void:
	state = BS.RECOVER
	state_t = 0.0
	recover_time = rec
	if shield:
		attacks_since_core += 1

func _enter_exposed() -> void:
	state = BS.EXPOSED
	state_t = 0.0
	_core.material_override = ArenaArt.core_mat
	_shield.visible = false
	game.on_core_exposed()
	game.fx.pulse(position, 4.0, Color(1.0, 0.8, 0.3), 0.4)

func update(delta: float) -> void:
	anim_t += delta
	if flash > 0.0:
		flash = maxf(0.0, flash - delta * 9.0)
	if def_down_time > 0.0:
		def_down_time -= delta
	if applied_element != Elem.NONE:
		element_time -= delta
		if element_time <= 0.0:
			applied_element = Elem.NONE
			refresh_icon()
	if frozen_time > 0.0:
		frozen_time -= delta

	if state == BS.DEAD:
		state_t += delta
		model.position.y = -0.5 * state_t
		model.rotation.x = minf(1.2, state_t * 1.3)
		model.scale = Vector3.ONE * maxf(0.7, 1.0 - state_t * 0.2)
		_apply_materials()
		return

	state_t += delta
	var hero: Hero = game.hero
	var to_hero := hero.position - position
	to_hero.y = 0.0
	var dist := to_hero.length()
	var dir_h := to_hero / dist if dist > 0.001 else Vector3(0.0, 0.0, -1.0)

	match state:
		BS.INTRO:
			model.position.y = -3.0 * (1.0 - clampf(state_t / 1.0, 0.0, 1.0))
			if state_t >= 1.1:
				model.position.y = 0.0
				state = BS.CHASE
				state_t = 0.0
				cooldown = 0.6
		BS.CHASE:
			yaw = atan2(-dir_h.x, -dir_h.z)
			if frozen_time <= 0.0:
				if dist > 3.8:
					position += dir_h * PHASE_SPEED[phase - 1] * delta
					_clamp_arena()
				cooldown -= delta
				if cooldown <= 0.0:
					if shield and attacks_since_core >= ATTACKS_BEFORE_CORE:
						_enter_exposed()
					else:
						_begin_telegraph(_pick_move())
						move_idx += 1
		BS.TELEGRAPH:
			if state_t >= tele_time:
				_execute_telegraph()
		BS.DASH:
			var step: float = DASH_SPEED * delta
			if step > dash_left:
				step = dash_left
			position += attack_dir * step
			dash_left -= step
			_clamp_arena()
			if not hit_hero_done:
				var ex: float = hero.position.x - position.x
				var ez: float = hero.position.z - position.z
				if ex * ex + ez * ez <= 2.1 * 2.1:
					if hero.take_damage(DASH_DMG * DMG_SCALE[phase - 1], position):
						hit_hero_done = true
			if dash_left <= 0.0001 or state_t > 1.0:
				_after_attack(DASH_RECOVER)
		BS.RING:
			var k: float = clampf(state_t / SHOCK_RING_TIME, 0.0, 1.0)
			ring_r = SHOCK_R * (0.08 + 0.92 * k)
			if not hit_hero_done:
				var d: float = absf(dist - ring_r)
				if d <= SHOCK_BAND and dist > 0.6:
					if hero.take_damage(SHOCK_DMG * DMG_SCALE[phase - 1], position):
						hit_hero_done = true
			if k >= 1.0:
				_after_attack(SHOCK_RECOVER)
		BS.RECOVER:
			if state_t >= recover_time:
				if shield and attacks_since_core >= ATTACKS_BEFORE_CORE:
					_enter_exposed()
				else:
					state = BS.CHASE
					state_t = 0.0
					cooldown = MOVE_CD[phase - 1]
		BS.EXPOSED:
			if frozen_time <= 0.0:
				var k2: float = state_t / CORE_TIME[phase - 1]
				if k2 >= 1.0:
					state = BS.RECOVER
					state_t = 0.0
					recover_time = 0.45
					shield = true
					attacks_since_core = 0
					_core.material_override = ArenaArt.core_dim_mat
					_shield.visible = true
		BS.TRANSITION:
			if state_t >= tele_time and not hit_hero_done:
				hit_hero_done = true
				var dx3: float = hero.position.x - position.x
				var dz3: float = hero.position.z - position.z
				if dx3 * dx3 + dz3 * dz3 <= NOVA_R * NOVA_R:
					hero.take_damage(NOVA_DMG, position)
				game.fx.pulse(position, NOVA_R, Color(1.0, 0.7, 0.25), 0.42)
				game.add_shake(0.7)
				phase = pending_phase
				shield = true
				attacks_since_core = 0
				state = BS.RECOVER
				state_t = 0.0
				recover_time = 0.5

	model.rotation.y = lerp_angle(model.rotation.y, yaw, minf(1.0, delta * 6.0))
	_apply_materials()
	refresh_icon()

func _apply_materials() -> void:
	var f: float = flash
	for m in _meshes:
		m.set_instance_shader_parameter("flash", f)
	if state == BS.EXPOSED:
		var p: float = 1.7 + 0.35 * sin(anim_t * 12.0)
		_core.scale = Vector3(p, p, p)
	_shield.visible = shield and alive and state != BS.DEAD and state != BS.TRANSITION and state != BS.EXPOSED

func _clamp_arena() -> void:
	var r2: float = position.x * position.x + position.z * position.z
	if r2 > ARENA_LIMIT * ARENA_LIMIT:
		var s: float = ARENA_LIMIT / sqrt(r2)
		position.x *= s
		position.z *= s
