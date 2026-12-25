class_name Enemy
extends Node3D
## One pooled enemy. Three kinds, each with one clearly telegraphed attack:
##   0 SLIME (water): hops and slams a circle around itself.
##   1 WISP  (ice):   fires a shard along a telegraphed line.
##   2 IMP   (lightning): dashes along a telegraphed line.
## Every enemy carries its innate element, shown as an icon above its head.

enum ES { SPAWN, CHASE, TELEGRAPH, ATTACK, RECOVER }

const SLIME := 0
const WISP := 1
const IMP := 2

const KIND_NAMES: Array[String] = ["Hydro Slime", "Cryo Wisp", "Volt Imp"]
const KIND_ELEM: Array[int] = [Elem.WATER, Elem.ICE, Elem.LIGHTNING]
const KIND_HP: Array[float] = [52.0, 40.0, 48.0]
const KIND_SPEED: Array[float] = [2.7, 2.2, 3.7]
const KIND_RADIUS: Array[float] = [0.7, 0.55, 0.5]
const KIND_DMG: Array[float] = [10.0, 8.0, 12.0]
const KIND_TELE: Array[float] = [0.72, 0.80, 0.62]
const KIND_RECOVER: Array[float] = [0.95, 1.30, 0.85]
const KIND_ICON_Y: Array[float] = [1.55, 2.15, 2.05]

const SLIME_AOE := 2.9
const SLIME_TRIGGER := 2.5
const SLIME_HOP_TIME := 0.34
const WISP_SHARD_SPEED := 13.0
const WISP_SHARD_LEN := 13.5
const WISP_SHARD_WIDTH := 1.5
const WISP_LIFE := 2.4
const IMP_DASH_LEN := 6.0
const IMP_DASH_WIDTH := 1.9
const IMP_DASH_SPEED := 19.0
const IMP_DASH_TIME := 0.33
const SPAWN_TIME := 0.55
const STICK_TIME := 6.0
const INNATE_GAP := 1.6
const ARENA_LIMIT := 19.0

# --- interface shared with Boss (duck-typed by game.gd) ---
var alive := false
var hp := 50.0
var max_hp := 50.0
var radius := 0.6
var is_boss := false
var innate := 0
var applied_element := 0
var element_time := 0.0
var innate_gap := 0.0
var def_down_time := 0.0

# --- enemy state ---
var game: Node = null
var kind := 0
var element := 0
var state: int = ES.CHASE
var state_t := 0.0
var cooldown := 0.5
var frozen_time := 0.0
var stagger_time := 0.0
var flash := 0.0
var dying := 0.0
var anim_t := 0.0
var yaw := 0.0
var knock := Vector3.ZERO
var attack_dir := Vector3(0.0, 0.0, -1.0)
var dash_left := 0.0
var hit_hero_done := false
var strafe_sign := 1.0

var model: Node3D = null
var _meshes: Array[MeshInstance3D] = []
var _icon: MeshInstance3D = null
var _icon_elem := -1

func build(shadow: bool) -> void:
	model = Node3D.new()
	add_child(model)
	# Three small child groups exist so the pool can switch kinds without new nodes.
	# Slime parts (0), Wisp parts (1), Imp parts (2).
	var slime: MeshInstance3D = ArenaArt.mesh_node(ArenaArt.m_sphere, ArenaArt.elem_mats[Elem.WATER], Vector3(0, 0.62, 0), shadow)
	slime.name = "Slime"
	slime.scale = Vector3(1.2, 0.86, 1.2)
	model.add_child(slime)
	_meshes.append(slime)

	var wisp: MeshInstance3D = ArenaArt.mesh_node(ArenaArt.m_octa, ArenaArt.elem_mats[Elem.ICE], Vector3(0, 1.35, 0), shadow)
	wisp.name = "Wisp"
	model.add_child(wisp)
	_meshes.append(wisp)
	var tail: MeshInstance3D = ArenaArt.mesh_node(ArenaArt.m_cone, ArenaArt.elem_mats[Elem.ICE], Vector3(0, 0.82, 0), shadow)
	tail.rotation.x = PI
	tail.scale = Vector3(0.6, 0.9, 0.6)
	model.add_child(tail)
	_meshes.append(tail)

	var imp: MeshInstance3D = ArenaArt.mesh_node(ArenaArt.m_capsule, ArenaArt.elem_mats[Elem.LIGHTNING], Vector3(0, 0.82, 0), shadow)
	imp.name = "Imp"
	imp.scale = Vector3(0.85, 0.85, 0.85)
	model.add_child(imp)
	_meshes.append(imp)
	var horn: MeshInstance3D = ArenaArt.mesh_node(ArenaArt.m_cone, ArenaArt.elem_mats[Elem.LIGHTNING], Vector3(0, 1.55, 0), shadow)
	horn.scale = Vector3(0.85, 0.95, 0.85)
	model.add_child(horn)
	_meshes.append(horn)

	_icon = MeshInstance3D.new()
	_icon.mesh = ArenaArt.m_icon_quad
	_icon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_icon.visible = false
	add_child(_icon)

func set_shadow(on: bool) -> void:
	var mode: int = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for m in _meshes:
		m.cast_shadow = mode

func activate(k: int, pos: Vector3, hp_scale: float, rng: RandomNumberGenerator) -> void:
	kind = k
	element = KIND_ELEM[k]
	innate = element
	applied_element = element
	element_time = STICK_TIME
	innate_gap = 0.0
	def_down_time = 0.0
	max_hp = KIND_HP[k] * hp_scale
	hp = max_hp
	radius = KIND_RADIUS[k]
	alive = true
	dying = 0.0
	position = Vector3(pos.x, 0.0, pos.z)
	state = ES.SPAWN
	state_t = 0.0
	cooldown = 0.3 + rng.randf() * 0.6
	frozen_time = 0.0
	stagger_time = 0.0
	flash = 0.0
	knock = Vector3.ZERO
	hit_hero_done = false
	strafe_sign = 1.0 if rng.randf() > 0.5 else -1.0

	anim_t = rng.randf() * 6.0
	yaw = 0.0
	_icon_elem = -1
	_icon.position = Vector3(0.0, KIND_ICON_Y[k], 0.0)
	model.rotation = Vector3.ZERO
	model.scale = Vector3(0.55, 0.55, 0.55) if true else Vector3.ONE
	model.position = Vector3.ZERO
	for i in _meshes.size():
		_meshes[i].visible = (k == SLIME and i == 0) or (k == WISP and (i == 1 or i == 2)) or (k == IMP and (i == 3 or i == 4))
	visible = true
	_refresh_icon()

func deactivate() -> void:
	alive = false
	dying = 0.0
	visible = false
	_icon.visible = false
	position = Vector3(0.0, -50.0, 0.0)

func center() -> Vector3:
	return position + Vector3(0.0, 1.0, 0.0)

## Called by game when HP reaches 0.
func begin_death() -> void:
	alive = false
	dying = 0.28
	_icon.visible = false
	frozen_time = 0.0
	stagger_time = 0.0

func _refresh_icon() -> void:
	if applied_element != _icon_elem:
		_icon_elem = applied_element
		if applied_element == Elem.NONE:
			_icon.visible = false
		else:
			_icon.material_override = ArenaArt.icon_mats[applied_element]
			_icon.visible = true

# ------------------------------------------------------------ damage hooks

func apply_damage(amount: float, heavy: bool, dir: Vector3) -> float:
	if not alive:
		return 0.0
	hp -= amount
	flash = 1.0
	if heavy:
		knock += dir * 7.5
	if hp <= 0.0:
		hp = 0.0
		game.on_enemy_killed(self)
	return amount

func apply_frozen(dur: float) -> void:
	if not alive:
		return
	frozen_time = maxf(frozen_time, dur)
	if state == ES.TELEGRAPH or state == ES.ATTACK:
		state = ES.CHASE
		state_t = 0.0
		cooldown = 0.5

func apply_stagger(dur: float) -> void:
	if not alive:
		return
	stagger_time = maxf(stagger_time, dur)
	if state == ES.TELEGRAPH:
		state = ES.CHASE
		state_t = 0.0
		cooldown = 0.5

func apply_knock(dir: Vector3, force: float) -> void:
	knock += dir * force

# ------------------------------------------------------------ per frame

func update(delta: float) -> void:
	if not alive:
		if dying > 0.0:
			dying -= delta
			var k: float = clampf(dying / 0.28, 0.0, 1.0)
			model.scale = Vector3(k, k * 0.6, k)
			model.rotation.x = (1.0 - k) * 1.2
			return
	anim_t += delta
	if flash > 0.0:
		flash = maxf(0.0, flash - delta * 10.0)
	if def_down_time > 0.0:
		def_down_time -= delta
	if applied_element != Elem.NONE:
		element_time -= delta
		if element_time <= 0.0:
			applied_element = Elem.NONE
			innate_gap = 0.0
	if innate != Elem.NONE and applied_element == Elem.NONE:
		innate_gap -= delta
		if innate_gap <= 0.0:
			applied_element = innate
			element_time = STICK_TIME
	_refresh_icon()

	if knock.length_squared() > 0.01:
		position += knock * delta
		knock = knock.lerp(Vector3.ZERO, minf(1.0, delta * 9.0))
		_clamp_arena()

	if stagger_time > 0.0:
		stagger_time -= delta
		_visual(delta, false)
		return
	if state == ES.SPAWN:
		state_t += delta
		var k2: float = clampf(state_t / SPAWN_TIME, 0.0, 1.0)
		model.scale = Vector3(k2, k2, k2)
		_visual(delta, false)
		if k2 >= 1.0:
			state = ES.CHASE
			state_t = 0.0
			model.scale = Vector3.ONE
		return
	if frozen_time > 0.0:
		frozen_time -= delta
		_visual(delta, false)
		return

	state_t += delta
	var hero: Hero = game.hero
	var to_hero := hero.position - position
	to_hero.y = 0.0
	var dist := to_hero.length()
	var dir_h := to_hero / dist if dist > 0.001 else Vector3(0.0, 0.0, -1.0)
	var moving := false

	match state:
		ES.CHASE:
			cooldown -= delta
			yaw = atan2(-dir_h.x, -dir_h.z)
			match kind:
				SLIME:
					if dist <= SLIME_TRIGGER and cooldown <= 0.0:
						_start_telegraph(dir_h)
					elif dist > SLIME_TRIGGER * 0.8:
						position += dir_h * KIND_SPEED[SLIME] * delta
						moving = true
				WISP:
					if cooldown <= 0.0 and dist < 12.5:
						_start_telegraph(dir_h)
					elif dist < 5.5:
						position -= dir_h * KIND_SPEED[WISP] * delta
						moving = true
					elif dist > 9.5:
						position += dir_h * KIND_SPEED[WISP] * delta
						moving = true
					else:
						var side := Vector3(-dir_h.z, 0.0, dir_h.x) * strafe_sign
						position += side * KIND_SPEED[WISP] * 0.6 * delta
						moving = true
				IMP:
					if dist <= 6.2 and cooldown <= 0.0:
						_start_telegraph(dir_h)
					elif dist > 2.0:
						position += dir_h * KIND_SPEED[IMP] * delta
						moving = true
			if moving:
				_clamp_arena()
		ES.TELEGRAPH:
			if state_t >= KIND_TELE[kind]:
				state_t = 0.0
				hit_hero_done = false
				match kind:
					SLIME:
						state = ES.ATTACK
					WISP:
						game.fx.projectile(position + attack_dir * 0.8, attack_dir, WISP_SHARD_SPEED, KIND_DMG[WISP], Elem.ICE, 0.5, WISP_LIFE)
						state = ES.RECOVER
						cooldown = KIND_RECOVER[WISP]
					IMP:
						state = ES.ATTACK
						dash_left = IMP_DASH_LEN
		ES.ATTACK:
			match kind:
				SLIME:
					if not hit_hero_done and state_t >= SLIME_HOP_TIME:
						hit_hero_done = true
						var dx: float = hero.position.x - position.x
						var dz: float = hero.position.z - position.z
						if dx * dx + dz * dz <= SLIME_AOE * SLIME_AOE:
							hero.take_damage(KIND_DMG[SLIME], position)
						game.fx.pulse(position, SLIME_AOE, Color(0.25, 0.6, 1.0), 0.3)
						game.fx.pulse(position, SLIME_AOE * 0.6, Color(0.7, 0.9, 1.0), 0.25)
					if state_t >= SLIME_HOP_TIME + 0.22:
						state = ES.RECOVER
						state_t = 0.0
						cooldown = KIND_RECOVER[SLIME]
				IMP:
					var step: float = IMP_DASH_SPEED * delta
					if step > dash_left:
						step = dash_left
					position += attack_dir * step
					dash_left -= step
					_clamp_arena()
					if not hit_hero_done:
						var ex: float = hero.position.x - position.x
						var ez: float = hero.position.z - position.z
						if ex * ex + ez * ez <= 1.3 * 1.3:
							if hero.take_damage(KIND_DMG[IMP], position):
								hit_hero_done = true
					if dash_left <= 0.0001 or state_t >= IMP_DASH_TIME:
						state = ES.RECOVER
						state_t = 0.0
						cooldown = KIND_RECOVER[IMP]
		ES.RECOVER:
			if state_t >= cooldown:
				state = ES.CHASE
				state_t = 0.0
				cooldown = 0.35

	_visual(delta, moving)

func _start_telegraph(dir_h: Vector3) -> void:
	state = ES.TELEGRAPH
	state_t = 0.0
	var red := Color(1.0, 0.25, 0.18, 0.9)
	match kind:
		SLIME:
			game.fx.circle(position, SLIME_AOE, KIND_TELE[SLIME], red)
		WISP:
			attack_dir = dir_h
			game.fx.line(position, dir_h, WISP_SHARD_LEN, WISP_SHARD_WIDTH, KIND_TELE[WISP], red)
		IMP:
			attack_dir = dir_h
			game.fx.line(position, dir_h, IMP_DASH_LEN, IMP_DASH_WIDTH, KIND_TELE[IMP], red)

func _clamp_arena() -> void:
	var r2: float = position.x * position.x + position.z * position.z
	if r2 > ARENA_LIMIT * ARENA_LIMIT:
		var s: float = ARENA_LIMIT / sqrt(r2)
		position.x *= s
		position.z *= s

func _visual(delta: float, moving: bool) -> void:
	var f: float = flash
	for m in _meshes:
		if m.visible:
			m.set_instance_shader_parameter("flash", f)
	model.rotation.y = lerp_angle(model.rotation.y, yaw, minf(1.0, delta * 12.0))
	if state == ES.CHASE and kind == WISP:
		model.position.y = 0.18 * sin(anim_t * 3.0)
	elif state == ES.CHASE and kind == IMP and moving:
		model.position.y = absf(sin(anim_t * 11.0)) * 0.12
	elif kind == SLIME:
		model.position.y = 0.0
		if state == ES.TELEGRAPH:
			# Squash before the hop.
			var k: float = clampf(state_t / KIND_TELE[SLIME], 0.0, 1.0)
			model.scale = Vector3(1.0 + 0.2 * k, 1.0 - 0.3 * k, 1.0 + 0.2 * k)
		elif state == ES.ATTACK:
			var k2: float = clampf(state_t / SLIME_HOP_TIME, 0.0, 1.0)
			model.position.y = sin(k2 * PI) * 1.5
			model.scale = Vector3(0.92, 1.18, 0.92)
		else:
			model.scale = model.scale.lerp(Vector3.ONE, minf(1.0, delta * 10.0))
	else:
		model.position.y = lerpf(model.position.y, 0.0, minf(1.0, delta * 10.0))
	if frozen_time > 0.0:
		model.rotation.y = sin(anim_t * 30.0) * 0.03
		model.position.y = 0.0
	if stagger_time > 0.0:
		model.rotation.x = -0.3
	elif not (kind == SLIME and (state == ES.TELEGRAPH or state == ES.ATTACK)):
		model.rotation.x = lerpf(model.rotation.x, 0.0, minf(1.0, delta * 10.0))
