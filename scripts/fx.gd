class_name FxPool
extends Node3D
## Pooled, allocation-free combat effects: danger indicators, pulse rings,
## enemy projectiles and floating damage numbers. Nodes are created once.

const MAX_CIRCLE := 18
const MAX_RECT := 14
const MAX_PULSE := 16
const MAX_PROJ := 20
const MAX_DMG := 36

var game: Node = null

var _circle_nodes: Array[MeshInstance3D] = []
var _circle_t: PackedFloat32Array = PackedFloat32Array()
var _circle_dur: PackedFloat32Array = PackedFloat32Array()
var _circle_on: PackedByteArray = PackedByteArray()

var _rect_nodes: Array[MeshInstance3D] = []
var _rect_t: PackedFloat32Array = PackedFloat32Array()
var _rect_dur: PackedFloat32Array = PackedFloat32Array()
var _rect_on: PackedByteArray = PackedByteArray()

var _pulse_nodes: Array[MeshInstance3D] = []
var _pulse_t: PackedFloat32Array = PackedFloat32Array()
var _pulse_dur: PackedFloat32Array = PackedFloat32Array()
var _pulse_on: PackedByteArray = PackedByteArray()

var _proj_nodes: Array[MeshInstance3D] = []
var _proj_pos: PackedVector3Array = PackedVector3Array()
var _proj_vel: PackedVector3Array = PackedVector3Array()
var _proj_life: PackedFloat32Array = PackedFloat32Array()
var _proj_dmg: PackedFloat32Array = PackedFloat32Array()
var _proj_rad: PackedFloat32Array = PackedFloat32Array()
var _proj_on: PackedByteArray = PackedByteArray()

# Floating damage numbers (drawn by the HUD, stored here in flat arrays).
var dn_on: PackedByteArray = PackedByteArray()
var dn_pos: PackedVector3Array = PackedVector3Array()
var dn_t: PackedFloat32Array = PackedFloat32Array()
var dn_dur: PackedFloat32Array = PackedFloat32Array()
var dn_text: Array[String] = []
var dn_color: Array[Color] = []
var dn_big: PackedByteArray = PackedByteArray()

var _rr := 0  # round-robin cursor for damage numbers

func setup(g: Node) -> void:
	game = g
	_circle_t.resize(MAX_CIRCLE)
	_circle_dur.resize(MAX_CIRCLE)
	_circle_on.resize(MAX_CIRCLE)
	for i in MAX_CIRCLE:
		var n: MeshInstance3D = ArenaArt.mesh_node(ArenaArt.m_plane, ArenaArt.danger_circle_mat, Vector3(0, 0.06, 0), false)
		n.visible = false
		add_child(n)
		_circle_nodes.append(n)

	_rect_t.resize(MAX_RECT)
	_rect_dur.resize(MAX_RECT)
	_rect_on.resize(MAX_RECT)
	for i in MAX_RECT:
		var n: MeshInstance3D = ArenaArt.mesh_node(ArenaArt.m_plane, ArenaArt.danger_rect_mat, Vector3(0, 0.065, 0), false)
		n.visible = false
		add_child(n)
		_rect_nodes.append(n)

	_pulse_t.resize(MAX_PULSE)
	_pulse_dur.resize(MAX_PULSE)
	_pulse_on.resize(MAX_PULSE)
	for i in MAX_PULSE:
		var n: MeshInstance3D = ArenaArt.mesh_node(ArenaArt.m_plane, ArenaArt.pulse_mat, Vector3(0, 0.09, 0), false)
		n.visible = false
		add_child(n)
		_pulse_nodes.append(n)

	_proj_pos.resize(MAX_PROJ)
	_proj_vel.resize(MAX_PROJ)
	_proj_life.resize(MAX_PROJ)
	_proj_dmg.resize(MAX_PROJ)
	_proj_rad.resize(MAX_PROJ)
	_proj_on.resize(MAX_PROJ)
	for i in MAX_PROJ:
		var n: MeshInstance3D = ArenaArt.mesh_node(ArenaArt.m_orb, ArenaArt.elem_mats[Elem.ICE], Vector3(0, 1.0, 0), false)
		n.scale = Vector3(0.8, 0.8, 0.8)
		n.visible = false
		add_child(n)
		_proj_nodes.append(n)

	dn_on.resize(MAX_DMG)
	dn_pos.resize(MAX_DMG)
	dn_t.resize(MAX_DMG)
	dn_dur.resize(MAX_DMG)
	dn_big.resize(MAX_DMG)
	dn_text.resize(MAX_DMG)
	dn_color.resize(MAX_DMG)
	for i in MAX_DMG:
		dn_text[i] = ""
		dn_color[i] = Color.WHITE

func clear_all() -> void:
	for i in MAX_CIRCLE:
		_circle_on[i] = 0
		_circle_nodes[i].visible = false
	for i in MAX_RECT:
		_rect_on[i] = 0
		_rect_nodes[i].visible = false
	for i in MAX_PULSE:
		_pulse_on[i] = 0
		_pulse_nodes[i].visible = false
	for i in MAX_PROJ:
		_proj_on[i] = 0
		_proj_nodes[i].visible = false
	for i in MAX_DMG:
		dn_on[i] = 0

# ---------------------------------------------------------------- indicators

func circle(pos: Vector3, radius: float, dur: float, col: Color) -> void:
	var slot := -1
	for i in MAX_CIRCLE:
		if _circle_on[i] == 0:
			slot = i
			break
	if slot < 0:
		slot = 0
	_circle_on[slot] = 1
	_circle_t[slot] = 0.0
	_circle_dur[slot] = dur
	var n: MeshInstance3D = _circle_nodes[slot]
	n.position = Vector3(pos.x, 0.06 + slot * 0.0008, pos.z)
	n.scale = Vector3(radius * 2.0, 1.0, radius * 2.0)
	n.set_instance_shader_parameter("tint", col)
	n.set_instance_shader_parameter("progress", 0.0)
	n.visible = true

## Line telegraph from `start` along `dir` (unit XZ vector) for `length` meters.
func line(start: Vector3, dir: Vector3, length: float, width: float, dur: float, col: Color) -> void:
	var slot := -1
	for i in MAX_RECT:
		if _rect_on[i] == 0:
			slot = i
			break
	if slot < 0:
		slot = 0
	_rect_on[slot] = 1
	_rect_t[slot] = 0.0
	_rect_dur[slot] = dur
	var n: MeshInstance3D = _rect_nodes[slot]
	n.position = Vector3(start.x + dir.x * length * 0.5, 0.065 + slot * 0.0008, start.z + dir.z * length * 0.5)
	n.rotation = Vector3(0.0, atan2(dir.x, dir.z), 0.0)
	n.scale = Vector3(width, 1.0, length)
	n.set_instance_shader_parameter("tint", col)
	n.set_instance_shader_parameter("progress", 0.0)
	n.visible = true

func pulse(pos: Vector3, radius: float, col: Color, dur: float) -> void:
	var slot := -1
	for i in MAX_PULSE:
		if _pulse_on[i] == 0:
			slot = i
			break
	if slot < 0:
		slot = 0
	_pulse_on[slot] = 1
	_pulse_t[slot] = 0.0
	_pulse_dur[slot] = dur
	var n: MeshInstance3D = _pulse_nodes[slot]
	n.position = Vector3(pos.x, 0.09 + slot * 0.0008, pos.z)
	n.scale = Vector3(radius * 2.0, 1.0, radius * 2.0)
	n.set_instance_shader_parameter("tint", col)
	n.set_instance_shader_parameter("ring", 0.08)
	n.set_instance_shader_parameter("fade", 1.0)
	n.visible = true

# ---------------------------------------------------------------- projectiles

func projectile(pos: Vector3, dir: Vector3, speed: float, dmg: float, elem: int, radius: float, life: float) -> void:
	for i in MAX_PROJ:
		if _proj_on[i] == 0:
			_proj_on[i] = 1
			_proj_pos[i] = Vector3(pos.x, 1.05, pos.z)
			_proj_vel[i] = Vector3(dir.x, 0.0, dir.z) * speed
			_proj_life[i] = life
			_proj_dmg[i] = dmg
			_proj_rad[i] = radius
			var n: MeshInstance3D = _proj_nodes[i]
			n.material_override = ArenaArt.elem_mats[elem]
			n.position = _proj_pos[i]
			n.visible = true
			return

# ---------------------------------------------------------------- numbers

func damage_number(world_pos: Vector3, amount: float, col: Color, big: bool) -> void:
	var i := _find_dn()
	_start_dn(i, world_pos, str(int(round(amount))), col, big)

func popup_text(world_pos: Vector3, text: String, col: Color) -> void:
	var i := _find_dn()
	_start_dn(i, world_pos, text, col, true)

func _find_dn() -> int:
	for k in MAX_DMG:
		var i := (_rr + k) % MAX_DMG
		if dn_on[i] == 0:
			_rr = (i + 1) % MAX_DMG
			return i
	var j := _rr
	_rr = (_rr + 1) % MAX_DMG
	return j

func _start_dn(i: int, world_pos: Vector3, text: String, col: Color, big: bool) -> void:
	dn_on[i] = 1
	dn_pos[i] = world_pos
	dn_t[i] = 0.0
	dn_dur[i] = 0.85 if big else 0.6
	dn_text[i] = text
	dn_color[i] = col
	dn_big[i] = 1 if big else 0

# ---------------------------------------------------------------- per frame

func update(delta: float) -> void:
	for i in MAX_CIRCLE:
		if _circle_on[i] == 1:
			_circle_t[i] += delta
			var k: float = _circle_t[i] / _circle_dur[i]
			if k >= 1.0:
				_circle_on[i] = 0
				_circle_nodes[i].visible = false
			else:
				_circle_nodes[i].set_instance_shader_parameter("progress", k)
	for i in MAX_RECT:
		if _rect_on[i] == 1:
			_rect_t[i] += delta
			var k: float = _rect_t[i] / _rect_dur[i]
			if k >= 1.0:
				_rect_on[i] = 0
				_rect_nodes[i].visible = false
			else:
				_rect_nodes[i].set_instance_shader_parameter("progress", k)
	for i in MAX_PULSE:
		if _pulse_on[i] == 1:
			_pulse_t[i] += delta
			var k: float = _pulse_t[i] / _pulse_dur[i]
			if k >= 1.0:
				_pulse_on[i] = 0
				_pulse_nodes[i].visible = false
			else:
				_pulse_nodes[i].set_instance_shader_parameter("ring", 0.08 + 0.92 * k)
				_pulse_nodes[i].set_instance_shader_parameter("fade", 1.0 - k)
	var hero: Hero = game.hero
	for i in MAX_PROJ:
		if _proj_on[i] == 1:
			_proj_life[i] -= delta
			var p: Vector3 = _proj_pos[i] + _proj_vel[i] * delta
			_proj_pos[i] = p
			if _proj_life[i] <= 0.0 or p.x * p.x + p.z * p.z > 529.0:
				_proj_on[i] = 0
				_proj_nodes[i].visible = false
				continue
			_proj_nodes[i].position = p
			var dx: float = p.x - hero.position.x
			var dz: float = p.z - hero.position.z
			var rr: float = _proj_rad[i] + 0.45
			if dx * dx + dz * dz < rr * rr:
				if hero.take_damage(_proj_dmg[i], p):
					pulse(p, 1.6, ArenaArt.elem_mats[Elem.ICE].get_shader_parameter("base_color"), 0.25)
					_proj_on[i] = 0
					_proj_nodes[i].visible = false
	for i in MAX_DMG:
		if dn_on[i] == 1:
			dn_t[i] += delta
			if dn_t[i] >= dn_dur[i]:
				dn_on[i] = 0
