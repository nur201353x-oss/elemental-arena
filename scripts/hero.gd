class_name Hero
extends Node3D
## The player hero: movement, 4-hit light combo, dodge roll with i-frames,
## stamina (dodge + sprint), cycling elemental skill, burst charged by hits.

enum HS { IDLE, ATTACK, DODGE, SKILL, BURST, DEAD }

const MAX_HP := 120.0
const STAMINA_MAX := 100.0
const STAMINA_REGEN := 30.0
const MOVE_SPEED := 6.2
const SPRINT_SPEED := 8.8
const ARENA_RADIUS := 18.0

const ATTACK_DMG: Array[float] = [11.0, 11.0, 15.0, 28.0]
const ATTACK_HIT_T: Array[float] = [0.12, 0.12, 0.14, 0.21]
const ATTACK_TOTAL: Array[float] = [0.36, 0.36, 0.40, 0.66]
const ATTACK_RANGE: Array[float] = [2.4, 2.4, 2.5, 3.0]
const ATTACK_HALF: Array[float] = [1.15, 1.15, 1.2, 1.35]
const COMBO_WINDOW := 0.5

const DODGE_COST := 22.0
const DODGE_TIME := 0.40
const DODGE_SPEED := 14.0
const DODGE_IFRAMES := 0.34
const SPRINT_COST := 14.0
const STAMINA_DELAY := 0.45

const SKILL_CD := 4.0
const SKILL_DMG := 24.0
const SKILL_HIT_T := 0.15
const SKILL_TIME := 0.48
const SKILL_RANGE := 3.9
const SKILL_HALF := 1.25

const BURST_COST := 100.0
const BURST_DMG := 56.0
const BURST_RADIUS := 8.0
const BURST_HIT_T := 0.32
const BURST_TIME := 0.95

const BURST_PER_HIT := 3.0
const BURST_PER_HEAVY := 6.0
const BURST_PER_SKILL := 5.0
const BURST_PER_REACTION := 6.0

var game: Node = null
var hp := MAX_HP
var max_hp := MAX_HP
var stamina := STAMINA_MAX
var stamina_delay := 0.0
var state: int = HS.IDLE
var state_t := 0.0
var combo_step := 0
var combo_window := 0.0
var buffer_attack := 0.0
var buffer_dodge := 0.0
var buffer_skill := 0.0
var buffer_burst := 0.0
var hit_done := false
var facing := Vector3(0.0, 0.0, -1.0)
var yaw := 0.0
var skill_cd := 0.0
var skill_elem: int = Elem.FIRE
var burst := 0.0
var invinci := 0.0
var hit_mercy := 0.0
var hurt_flash := 0.0
var flash := 0.0
var dodge_dir := Vector3(0.0, 0.0, -1.0)
var knock := Vector3.ZERO
var anim_t := 0.0

# visual nodes
var model: Node3D = null
var pivot: Node3D = null
var _body: MeshInstance3D = null
var _head: MeshInstance3D = null
var _scarf: MeshInstance3D = null
var _vis: Array[MeshInstance3D] = []

func set_shadow(on: bool) -> void:
	var mode: int = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for m in _vis:
		m.cast_shadow = mode

func build(shadow: bool) -> void:
	model = Node3D.new()
	add_child(model)
	_body = ArenaArt.mesh_node(ArenaArt.m_capsule, ArenaArt.hero_body, Vector3(0, 1.05, 0), shadow)
	_body.scale = Vector3(1.12, 1.05, 1.12)
	model.add_child(_body)
	_head = ArenaArt.mesh_node(ArenaArt.m_sphere, ArenaArt.hero_head, Vector3(0, 1.78, -0.04), shadow)
	_head.scale = Vector3(0.5, 0.5, 0.5)
	model.add_child(_head)
	_scarf = ArenaArt.mesh_node(ArenaArt.m_box, ArenaArt.hero_scarf, Vector3(0, 1.42, 0.2), shadow)
	_scarf.scale = Vector3(0.62, 0.22, 0.55)
	model.add_child(_scarf)
	pivot = Node3D.new()
	pivot.position = Vector3(0.42, 1.3, 0.0)
	model.add_child(pivot)
	var sword: MeshInstance3D = ArenaArt.mesh_node(ArenaArt.m_sword, ArenaArt.hero_blade, Vector3(0, 0.1, -0.72), shadow)
	sword.rotation.x = -PI * 0.5
	pivot.add_child(sword)
	# Small guard block at the hilt makes the blade read from the top-down camera.
	var guard: MeshInstance3D = ArenaArt.mesh_node(ArenaArt.m_box, ArenaArt.hero_scarf, Vector3(0, 0.0, -0.14), false)
	guard.scale = Vector3(0.3, 0.32, 0.16)
	pivot.add_child(guard)
	pivot.rotation.y = 0.7
	_vis.append(sword)
	_vis.append(guard)
	_vis.append(_body)
	_vis.append(_head)
	_vis.append(_scarf)

func reset(pos: Vector3) -> void:
	position = pos
	hp = MAX_HP
	max_hp = MAX_HP
	stamina = STAMINA_MAX
	stamina_delay = 0.0
	state = HS.IDLE
	state_t = 0.0
	combo_step = 0
	combo_window = 0.0
	buffer_attack = 0.0
	buffer_dodge = 0.0
	buffer_skill = 0.0
	buffer_burst = 0.0
	hit_done = false
	facing = Vector3(0.0, 0.0, -1.0)
	yaw = 0.0
	skill_cd = 0.0
	skill_elem = Elem.FIRE
	burst = 0.0
	invinci = 0.0
	hit_mercy = 0.0
	hurt_flash = 0.0
	flash = 0.0
	knock = Vector3.ZERO
	visible = true
	if model != null:
		model.rotation = Vector3(0.0, yaw, 0.0)
		model.position = Vector3.ZERO

func center() -> Vector3:
	return position + Vector3(0.0, 1.0, 0.0)

func is_alive() -> bool:
	return state != HS.DEAD

func add_burst(v: float) -> void:
	burst = minf(BURST_COST, burst + v)

## Main per-frame update. `move_in` is x = right, y = down (stick / keys).
func update(delta: float, move_in: Vector2, sprint_held: bool, press_attack: bool, press_dodge: bool, press_skill: bool, press_burst: bool) -> void:
	anim_t += delta
	if skill_cd > 0.0:
		skill_cd = maxf(0.0, skill_cd - delta)
	if invinci > 0.0:
		invinci -= delta
	if hit_mercy > 0.0:
		hit_mercy -= delta
	if hurt_flash > 0.0:
		hurt_flash = maxf(0.0, hurt_flash - delta * 2.2)
	if flash > 0.0:
		flash = maxf(0.0, flash - delta * 9.0)
	if stamina_delay > 0.0:
		stamina_delay -= delta
	else:
		stamina = minf(STAMINA_MAX, stamina + STAMINA_REGEN * delta)
	if combo_window > 0.0:
		combo_window -= delta
		if combo_window <= 0.0:
			combo_step = 0
	if buffer_attack > 0.0:
		buffer_attack -= delta
	if buffer_dodge > 0.0:
		buffer_dodge -= delta
	if buffer_skill > 0.0:
		buffer_skill -= delta
	if buffer_burst > 0.0:
		buffer_burst -= delta
	# Buffered inputs: a press during a combo is kept for a short moment.
	if press_attack:
		buffer_attack = 0.40
	if press_dodge:
		buffer_dodge = 0.22
	if press_skill:
		buffer_skill = 0.35
	if press_burst:
		buffer_burst = 0.35

	if knock.length_squared() > 0.01:
		position += knock * delta
		knock = knock.lerp(Vector3.ZERO, minf(1.0, delta * 10.0))

	if state == HS.DEAD:
		_apply_visual(delta)
		return

	var mv := Vector3(move_in.x, 0.0, move_in.y)
	if mv.length_squared() > 0.01:
		mv = mv.normalized()
	state_t += delta
	var moved := false

	match state:
		HS.IDLE:
			if buffer_dodge > 0.0 and _try_dodge(mv):
				pass
			elif buffer_burst > 0.0 and burst >= BURST_COST:
				_start_burst()
			elif buffer_skill > 0.0 and skill_cd <= 0.0:
				_start_skill(mv, facing)
			elif buffer_attack > 0.0:
				_start_attack(mv)
			else:
				if mv.length_squared() > 0.001:
					var sprinting := sprint_held and stamina > 1.0
					var spd := SPRINT_SPEED if sprinting else MOVE_SPEED
					if sprinting:
						stamina -= SPRINT_COST * delta
						stamina_delay = 0.35
						if stamina <= 0.0:
							stamina = 0.0
					position += mv * spd * delta
					yaw = atan2(-mv.x, -mv.z)
					facing = mv
					moved = true
		HS.ATTACK:
			var hit_t: float = ATTACK_HIT_T[combo_step]
			var total: float = ATTACK_TOTAL[combo_step]
			if state_t < hit_t:
				position += facing * 2.4 * delta
			if not hit_done and state_t >= hit_t:
				hit_done = true
				_do_attack_hit(combo_step)
			if hit_done:
				if buffer_dodge > 0.0 and state_t > hit_t + 0.03:
					_try_dodge(mv)
				elif buffer_burst > 0.0 and burst >= BURST_COST and state_t > hit_t + 0.05:
					_start_burst()
				elif buffer_skill > 0.0 and skill_cd <= 0.0 and state_t > hit_t + 0.06:
					_start_skill(mv, facing)
				elif buffer_attack > 0.0 and state_t > hit_t + 0.07:
					buffer_attack = 0.0
					combo_step = (combo_step + 1) % 4
					_start_attack(mv)
				elif state_t >= total:
					if combo_step < 3:
						combo_step += 1
						combo_window = COMBO_WINDOW
					else:
						combo_step = 0
						combo_window = COMBO_WINDOW
					state = HS.IDLE
					state_t = 0.0
		HS.DODGE:
			var k: float = state_t / DODGE_TIME
			position += dodge_dir * DODGE_SPEED * (1.0 - 0.55 * k) * delta
			moved = true
			if state_t >= DODGE_TIME:
				state = HS.IDLE
				state_t = 0.0
		HS.SKILL:
			if not hit_done and state_t >= SKILL_HIT_T:
				hit_done = true
				_do_skill_hit()
			if hit_done and buffer_dodge > 0.0 and state_t > SKILL_HIT_T + 0.05:
				_try_dodge(mv)
			elif hit_done and buffer_attack > 0.0 and state_t > SKILL_HIT_T + 0.12:
				buffer_attack = 0.0
				combo_step = 0
				_start_attack(mv)
			elif state_t >= SKILL_TIME:
				state = HS.IDLE
				state_t = 0.0
		HS.BURST:
			if not hit_done and state_t >= BURST_HIT_T:
				hit_done = true
				_do_burst_hit()
			if state_t >= BURST_TIME:
				state = HS.IDLE
				state_t = 0.0

	if moved or knock.length_squared() > 0.01:
		var r2: float = position.x * position.x + position.z * position.z
		if r2 > ARENA_RADIUS * ARENA_RADIUS:
			var s: float = ARENA_RADIUS / sqrt(r2)
			position.x *= s
			position.z *= s
	_apply_visual(delta)

func _try_dodge(mv: Vector3) -> bool:
	if state == HS.DODGE or state == HS.BURST or state == HS.DEAD:
		return false
	if stamina < DODGE_COST:
		return false
	buffer_dodge = 0.0
	stamina -= DODGE_COST
	stamina_delay = STAMINA_DELAY
	if mv.length_squared() > 0.01:
		dodge_dir = mv
		yaw = atan2(-mv.x, -mv.z)
	else:
		dodge_dir = facing
	invinci = DODGE_IFRAMES
	state = HS.DODGE
	state_t = 0.0
	hit_done = true
	combo_step = 0
	combo_window = 0.0
	game.on_hero_dodge()
	return true

func _aim_at(mv: Vector3) -> void:
	var t: Node = game.find_nearest_target(position, 5.0)
	if t != null:
		var d: Vector3 = t.center() - center()
		d.y = 0.0
		if d.length_squared() > 0.01:
			facing = d.normalized()
			yaw = atan2(-facing.x, -facing.z)
			return
	if mv.length_squared() > 0.01:
		facing = mv
		yaw = atan2(-facing.x, -facing.z)

func _start_attack(mv: Vector3) -> void:
	_aim_at(mv)
	state = HS.ATTACK
	state_t = 0.0
	hit_done = false
	combo_window = 0.0

func _start_skill(mv: Vector3, _unused: Vector3) -> void:
	_aim_at(mv)
	buffer_skill = 0.0
	buffer_attack = 0.0
	state = HS.SKILL
	state_t = 0.0
	hit_done = false
	skill_cd = SKILL_CD
	combo_step = 0
	combo_window = 0.0

func _start_burst() -> void:
	buffer_burst = 0.0
	buffer_attack = 0.0
	state = HS.BURST
	state_t = 0.0
	hit_done = false
	burst = 0.0
	invinci = BURST_TIME
	combo_step = 0
	combo_window = 0.0
	game.on_burst_start()

func _do_attack_hit(step: int) -> void:
	var dmg: float = ATTACK_DMG[step]
	var rng: float = ATTACK_RANGE[step]
	var half: float = ATTACK_HALF[step]
	var heavy := step == 2 or step == 3
	game.hero_melee(position, facing, rng, half, dmg, Elem.NONE, heavy, step == 3, BURST_PER_HIT if step < 3 else BURST_PER_HEAVY)

func _do_skill_hit() -> void:
	var used: int = skill_elem
	skill_elem = Elem.next_element(skill_elem)
	game.hero_melee(position, facing, SKILL_RANGE, SKILL_HALF, SKILL_DMG, used, true, false, BURST_PER_SKILL)
	game.fx.pulse(position + facing * 1.2, SKILL_RANGE, Elem.COLORS[used], 0.38)
	game.on_skill_used(used)

func _do_burst_hit() -> void:
	game.hero_burst(position, BURST_RADIUS, BURST_DMG, skill_elem)

func take_damage(amount: float, src_pos: Vector3) -> bool:
	if state == HS.DEAD or invinci > 0.0 or hit_mercy > 0.0:
		return false
	hp -= amount
	hit_mercy = 0.35
	hurt_flash = 1.0
	flash = 1.0
	var d := position - src_pos
	d.y = 0.0
	if d.length_squared() > 0.001:
		knock = d.normalized() * 7.0
	game.on_hero_hurt(amount)
	if hp <= 0.0:
		hp = 0.0
		state = HS.DEAD
		state_t = 0.0
		game.on_hero_dead()
	return true

func _apply_visual(delta: float) -> void:
	if model == null:
		return
	var target_rot_x := 0.0
	var target_y := 0.0
	match state:
		HS.IDLE:
			target_y = 0.04 * sin(anim_t * 5.0)
			target_rot_x = 0.06 if facing.length_squared() > 0.0 else 0.0
			pivot.rotation.y = lerpf(pivot.rotation.y, 0.7, minf(1.0, delta * 12.0))
			pivot.rotation.x = lerpf(pivot.rotation.x, 0.0, minf(1.0, delta * 12.0))
		HS.ATTACK:
			var hit_t: float = ATTACK_HIT_T[combo_step]
			var k: float = clampf((state_t - (hit_t - 0.09)) / 0.24, 0.0, 1.0)
			var e: float = 1.0 - (1.0 - k) * (1.0 - k)
			pivot.rotation.y = lerpf(1.7, -1.9, e)
			pivot.rotation.x = 0.0
			if combo_step == 3:
				target_y = 0.25 * sin(k * PI)
		HS.DODGE:
			var k2: float = clampf(state_t / DODGE_TIME, 0.0, 1.0)
			target_rot_x = -TAU * k2
			target_y = 0.45 * sin(k2 * PI)
		HS.SKILL:
			pivot.rotation.y += TAU * delta / 0.3
			target_y = 0.2 * sin(clampf(state_t / SKILL_TIME, 0.0, 1.0) * PI)
			target_rot_x = -0.25
		HS.BURST:
			var k3: float = clampf(state_t / BURST_TIME, 0.0, 1.0)
			target_y = 1.1 * sin(k3 * PI)
			pivot.rotation.y += TAU * delta * 2.2
		HS.DEAD:
			target_rot_x = -1.45
			target_y = -0.35
			if state_t > 1.2:
				visible = false
	model.position.y = target_y
	model.rotation.x = target_rot_x
	model.rotation.y = lerp_angle(model.rotation.y, yaw, minf(1.0, delta * 22.0))
	var f: float = flash
	_body.set_instance_shader_parameter("flash", f)
	_head.set_instance_shader_parameter("flash", f)
	_scarf.set_instance_shader_parameter("flash", f)
