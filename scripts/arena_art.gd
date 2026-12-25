class_name ArenaArt
## Shared art resources: one cel-shading material per element, shared low-poly
## meshes, and the pixel-art element icons drawn above enemies and in the HUD.
## Everything is created once (ArenaArt.setup) and reused by every instance.

static var _done := false

static var _toon: Shader = preload("res://shaders/toon.gdshader")
static var _danger_circle: Shader = preload("res://shaders/danger_circle.gdshader")
static var _danger_rect: Shader = preload("res://shaders/danger_rect.gdshader")
static var _pulse: Shader = preload("res://shaders/pulse.gdshader")

# One shared material per element (index = Elem id).
static var elem_mats: Array[ShaderMaterial] = []
static var icon_tex: Array[ImageTexture] = []
static var icon_mats: Array[StandardMaterial3D] = []

# Neutral shared materials.
static var hero_body: ShaderMaterial
static var hero_head: ShaderMaterial
static var hero_blade: ShaderMaterial
static var hero_scarf: ShaderMaterial
static var ground_mat: ShaderMaterial
static var ground_ring_mat: ShaderMaterial
static var outer_mat: ShaderMaterial
static var pillar_mat: ShaderMaterial
static var pillar_cap_mats: Array[ShaderMaterial] = []
static var boss_body: ShaderMaterial
static var boss_dark: ShaderMaterial
static var danger_circle_mat: ShaderMaterial
static var danger_rect_mat: ShaderMaterial
static var pulse_mat: ShaderMaterial
static var core_mat: StandardMaterial3D
static var core_dim_mat: StandardMaterial3D
static var shield_mat: StandardMaterial3D

# Shared meshes (created once, attached to many MeshInstance3D nodes).
static var m_sphere: SphereMesh
static var m_octa: SphereMesh
static var m_capsule: CapsuleMesh
static var m_cone: CylinderMesh
static var m_box: BoxMesh
static var m_icon_quad: QuadMesh
static var m_plane: PlaneMesh
static var m_disc: CylinderMesh
static var m_ring: CylinderMesh
static var m_pillar: BoxMesh
static var m_pillar_cap: SphereMesh
static var m_outer: PlaneMesh
static var m_sword: BoxMesh
static var m_orb: SphereMesh

# 16x16 pixel icons: '.' transparent, 'A' main, 'B' highlight.
const _ICON_FIRE: Array[String] = [
	"................",
	".......A........",
	"......AA........",
	"......AAA.......",
	".....AAABA......",
	".....AABBBA.....",
	"....AAABBBA.....",
	"....AABBBBBA....",
	"...AAABBBBBBA...",
	"...AABBBBBBBBA..",
	"..AAABBBBBBBBAA.",
	"..AABBBBBBBBBBA.",
	"...AABBBBBBBBA..",
	"....AABBBBAA....",
	".....AAAAAA.....",
	"................",
]
const _ICON_WATER: Array[String] = [
	"................",
	".......A........",
	".......AA.......",
	"......AAA.......",
	"......ABBA......",
	".....AABBA......",
	".....AABBBA.....",
	"....AAABBBAA....",
	"....AABBBBBAA...",
	"...AAABBBBBBBA..",
	"...AABBBBBBBBA..",
	"...AABBBBBBBBA..",
	"...AABBBBBBBBA..",
	"....ABBBBBBBA...",
	".....AAAAAAA....",
	"................",
]
const _ICON_ICE: Array[String] = [
	"................",
	".......A........",
	"...A...A...A....",
	"....A..B..A.....",
	".....A.B.A......",
	"......ABA.......",
	"...A...A...A....",
	"AAABBBBBBBBBAAAA",
	"...A...A...A....",
	"......ABA.......",
	".....A.B.A......",
	"....A..B..A.....",
	"...A...A...A....",
	".......A........",
	"................",
	"................",
]
const _ICON_LIGHTNING: Array[String] = [
	"................",
	".........AAAAA..",
	"........AAABBA..",
	".......AAABBA...",
	"......AAABBA....",
	".....AAABBA.....",
	"....AAABBA......",
	"...AAABBBAAAA...",
	"...AAAAAAAAA....",
	".......ABBA.....",
	"......ABBA......",
	".....ABBA.......",
	"....ABBA........",
	"...ABBA.........",
	"...AA...........",
	"................",
]

static func setup() -> void:
	if _done:
		return
	_done = true

	# --- shared meshes -----------------------------------------------------
	m_sphere = SphereMesh.new()
	m_sphere.radius = 0.55
	m_sphere.height = 1.05
	m_sphere.radial_segments = 10
	m_sphere.rings = 5

	# A 4-sided, 2-ring sphere is a cheap octahedron (diamond) shape.
	m_octa = SphereMesh.new()
	m_octa.radius = 0.5
	m_octa.height = 1.1
	m_octa.radial_segments = 4
	m_octa.rings = 2

	m_capsule = CapsuleMesh.new()
	m_capsule.radius = 0.34
	m_capsule.height = 1.15
	m_capsule.radial_segments = 8
	m_capsule.rings = 2

	m_cone = CylinderMesh.new()
	m_cone.top_radius = 0.0
	m_cone.bottom_radius = 0.34
	m_cone.height = 0.55
	m_cone.radial_segments = 6
	m_cone.rings = 1

	m_box = BoxMesh.new()
	m_box.size = Vector3(0.5, 0.5, 0.5)

	m_sword = BoxMesh.new()
	m_sword.size = Vector3(0.11, 1.05, 0.16)

	m_orb = SphereMesh.new()
	m_orb.radius = 0.34
	m_orb.height = 0.68
	m_orb.radial_segments = 8
	m_orb.rings = 4

	m_icon_quad = QuadMesh.new()
	m_icon_quad.size = Vector2(0.78, 0.78)

	m_plane = PlaneMesh.new()
	m_plane.size = Vector2(1.0, 1.0)
	m_plane.orientation = PlaneMesh.FACE_Y

	m_disc = CylinderMesh.new()
	m_disc.top_radius = 20.0
	m_disc.bottom_radius = 20.8
	m_disc.height = 1.0
	m_disc.radial_segments = 22
	m_disc.rings = 1

	m_ring = CylinderMesh.new()
	m_ring.top_radius = 11.5
	m_ring.bottom_radius = 11.5
	m_ring.height = 0.04
	m_ring.radial_segments = 22
	m_ring.rings = 1

	m_pillar = BoxMesh.new()
	m_pillar.size = Vector3(1.3, 5.2, 1.3)

	m_pillar_cap = SphereMesh.new()
	m_pillar_cap.radius = 0.75
	m_pillar_cap.height = 1.7
	m_pillar_cap.radial_segments = 4
	m_pillar_cap.rings = 2

	m_outer = PlaneMesh.new()
	m_outer.size = Vector2(140.0, 140.0)
	m_outer.orientation = PlaneMesh.FACE_Y

	# --- materials: one per element ---------------------------------------
	elem_mats.resize(5)
	for i in 5:
		elem_mats[i] = _make_toon(Elem.COLORS[i])
	# Enemy body colours lean on the element colour but stay readable.
	elem_mats[Elem.FIRE].set_shader_parameter("base_color", Color(1.0, 0.38, 0.1))
	elem_mats[Elem.WATER].set_shader_parameter("base_color", Color(0.1, 0.42, 0.95))
	elem_mats[Elem.ICE].set_shader_parameter("base_color", Color(0.48, 0.82, 1.0))
	elem_mats[Elem.LIGHTNING].set_shader_parameter("base_color", Color(0.56, 0.3, 0.95))
	elem_mats[Elem.NONE].set_shader_parameter("base_color", Color(0.85, 0.85, 0.9))

	hero_body = _make_toon(Color(0.16, 0.3, 0.8))
	hero_head = _make_toon(Color(0.88, 0.68, 0.52))
	hero_blade = _make_toon(Color(0.82, 0.88, 1.0))
	hero_scarf = _make_toon(Color(0.95, 0.22, 0.2))
	ground_mat = _make_toon(Color(0.15, 0.18, 0.3))
	ground_ring_mat = _make_toon(Color(0.22, 0.26, 0.42))
	outer_mat = _make_toon(Color(0.06, 0.07, 0.14))
	pillar_mat = _make_toon(Color(0.22, 0.24, 0.38))
	boss_body = _make_toon(Color(0.28, 0.18, 0.52))
	boss_dark = _make_toon(Color(0.13, 0.1, 0.26))

	pillar_cap_mats.resize(5)
	for i in 5:
		pillar_cap_mats[i] = _make_toon(Elem.COLORS[(i % 4) + 1])

	danger_circle_mat = _make_effect_mat(_danger_circle)
	danger_rect_mat = _make_effect_mat(_danger_rect)
	pulse_mat = _make_effect_mat(_pulse)

	core_mat = StandardMaterial3D.new()
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_mat.albedo_color = Color(1.0, 0.78, 0.25)
	core_dim_mat = StandardMaterial3D.new()
	core_dim_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_dim_mat.albedo_color = Color(0.25, 0.2, 0.35)

	shield_mat = StandardMaterial3D.new()
	shield_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shield_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shield_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	shield_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	shield_mat.albedo_color = Color(0.22, 0.5, 1.0, 0.32)
	shield_mat.disable_receive_shadows = true

	# --- element icons ------------------------------------------------------
	icon_tex.resize(5)
	icon_mats.resize(5)
	icon_tex[Elem.FIRE] = _make_icon(_ICON_FIRE, Color(1.0, 0.48, 0.14), Color(1.0, 0.88, 0.45))
	icon_tex[Elem.WATER] = _make_icon(_ICON_WATER, Color(0.18, 0.5, 1.0), Color(0.62, 0.86, 1.0))
	icon_tex[Elem.ICE] = _make_icon(_ICON_ICE, Color(0.55, 0.9, 1.0), Color(0.92, 1.0, 1.0))
	icon_tex[Elem.LIGHTNING] = _make_icon(_ICON_LIGHTNING, Color(0.62, 0.36, 1.0), Color(1.0, 0.9, 0.4))
	for i in range(1, 5):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.5
		m.albedo_texture = icon_tex[i]
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		m.billboard_keep_scale = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.disable_receive_shadows = true
		icon_mats[i] = m

static func _make_toon(c: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = _toon
	m.set_shader_parameter("base_color", c)
	return m

static func _make_effect_mat(sh: Shader) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = sh
	m.render_priority = 2
	return m

static func _make_icon(rows: Array[String], main: Color, hi: Color) -> ImageTexture:
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in 16:
		var row: String = rows[y]
		for x in 16:
			var ch := row.unicode_at(x)
			if ch == 65:      # 'A'
				img.set_pixel(x, y, main)
			elif ch == 66:    # 'B'
				img.set_pixel(x, y, hi)
	return ImageTexture.create_from_image(img)

## Small helper: MeshInstance3D with a shared mesh + shared material.
static func mesh_node(mesh: Mesh, mat: Material, pos: Vector3, shadow: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi
