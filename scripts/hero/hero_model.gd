class_name HeroModel
extends Node3D
## Aelin, the Fourfold: anime youth, 1.7 m, flowing coat and scarf, teal hair.
## M1 model is built from shared low-poly primitives with toon + outline + rim.
## M2 replaces it with a rigged CC0 mesh with the 22 animation clips.

const COAT := Color("#2B4A8C")
const COAT_DARK := Color("#1D2F5C")
const ACCENT := Color("#FFE07A")
const SKIN := Color("#FFE0C2")
const HAIR := Color("#24B7A8")
const SCARF := Color("#F6EFE2")
const BOOTS := Color("#3B2B2E")
const EYE := Color("#1A2238")

var body: Node3D
var leg_l: MeshInstance3D
var leg_r: MeshInstance3D
var arm_l: MeshInstance3D
var arm_r: MeshInstance3D
var torso: MeshInstance3D
var hair_back: MeshInstance3D
var chains: Array[SpringChain] = []
var cloth_nodes: int = 0
var _bob_t: float = 0.0
var _attack_t: float = 0.0
var _attack_side: float = 1.0


func _ready() -> void:
    _build()


func _part(mesh: Mesh, mat: Material, pos: Vector3, basis: Basis = Basis.IDENTITY, parent: Node3D = null) -> MeshInstance3D:
    var mi := MeshInstance3D.new()
    mi.mesh = mesh
    mi.material_override = mat
    mi.transform = Transform3D(basis, pos)
    (parent if parent != null else body).add_child(mi)
    return mi


func _capsule(r: float, h: float) -> CapsuleMesh:
    var m := CapsuleMesh.new()
    m.radius = r
    m.height = h
    m.radial_segments = 8
    m.rings = 3
    return m


func _sphere(r: float, segs: int = 10, rings: int = 6) -> SphereMesh:
    var m := SphereMesh.new()
    m.radius = r
    m.height = r * 2.0
    m.radial_segments = segs
    m.rings = rings
    return m


func _cyl(rt: float, rb: float, h: float, segs: int = 8) -> CylinderMesh:
    var m := CylinderMesh.new()
    m.top_radius = rt
    m.bottom_radius = rb
    m.height = h
    m.radial_segments = segs
    m.rings = 1
    return m


func _box(sx: float, sy: float, sz: float) -> BoxMesh:
    var m := BoxMesh.new()
    m.size = Vector3(sx, sy, sz)
    return m


func _build() -> void:
    body = Node3D.new()
    body.name = "Body"
    add_child(body)
    var m_coat := Art.toon(COAT, 0.0, 0.0, 0.4, true, COAT.darkened(0.65), 0.018)
    var m_coat_dark := Art.toon(COAT_DARK, 0.0, 0.0, 0.3, true, COAT_DARK.darkened(0.6), 0.018)
    var m_accent := Art.toon(ACCENT, 0.0, 0.0, 0.35, true, ACCENT.darkened(0.65), 0.015)
    var m_skin := Art.toon(SKIN, 0.0, 0.0, 0.25, true, Color("#8A5A4A"), 0.014)
    var m_hair := Art.toon(HAIR, 0.0, 0.0, 0.45, true, HAIR.darkened(0.6), 0.016)
    var m_boots := Art.toon(BOOTS, 0.0, 0.0, 0.2, true, BOOTS.darkened(0.5), 0.016)
    var m_eye := Art.toon(EYE, 0.0, 0.0, 0.0, false)

    # Legs and boots
    leg_l = _part(_capsule(0.105, 0.74), m_coat_dark, Vector3(-0.115, 0.46, 0))
    leg_r = _part(_capsule(0.105, 0.74), m_coat_dark, Vector3(0.115, 0.46, 0))
    _part(_box(0.17, 0.13, 0.27), m_boots, Vector3(-0.115, 0.065, 0.035), Basis.IDENTITY)
    _part(_box(0.17, 0.13, 0.27), m_boots, Vector3(0.115, 0.065, 0.035), Basis.IDENTITY)

    # Flared coat skirt, belt and torso
    _part(_cyl(0.205, 0.37, 0.6, 10), m_coat, Vector3(0, 0.86, 0))
    _part(_cyl(0.225, 0.225, 0.075, 10), m_accent, Vector3(0, 1.14, 0))
    torso = _part(_capsule(0.185, 0.6), m_coat, Vector3(0, 1.38, 0))
    _part(_box(0.11, 0.11, 0.05), m_accent, Vector3(0, 1.42, 0.165), Basis(Vector3(0, 0, 1), deg_to_rad(45)))
    _part(_cyl(0.09, 0.17, 0.12, 8), m_accent, Vector3(0, 1.66, 0))

    # Arms (slightly out, A-pose like rest)
    var arm_basis_l := Basis(Vector3(0, 0, 1), deg_to_rad(-13.0))
    var arm_basis_r := Basis(Vector3(0, 0, 1), deg_to_rad(13.0))
    arm_l = _part(_capsule(0.07, 0.56), m_coat, Vector3(-0.285, 1.36, 0), arm_basis_l)
    arm_r = _part(_capsule(0.07, 0.56), m_coat, Vector3(0.285, 1.36, 0), arm_basis_r)
    _part(_sphere(0.062, 8, 4), m_skin, Vector3(-0.345, 1.09, 0.02))
    _part(_sphere(0.062, 8, 4), m_skin, Vector3(0.345, 1.09, 0.02))
    _part(_sphere(0.085, 8, 4), m_accent, Vector3(-0.265, 1.55, 0))
    _part(_sphere(0.085, 8, 4), m_accent, Vector3(0.265, 1.55, 0))

    # Head (big anime head) and face
    _part(_sphere(0.19, 12, 7), m_skin, Vector3(0, 1.87, 0.01), Basis.from_scale(Vector3(1.0, 1.04, 0.97)))
    _part(_sphere(0.032, 6, 3), m_eye, Vector3(-0.072, 1.885, 0.178), Basis.from_scale(Vector3(0.8, 1.25, 0.45)))
    _part(_sphere(0.032, 6, 3), m_eye, Vector3(0.072, 1.885, 0.178), Basis.from_scale(Vector3(0.8, 1.25, 0.45)))
    _part(_sphere(0.018, 6, 3), m_accent, Vector3(-0.066, 1.9, 0.195))
    _part(_sphere(0.018, 6, 3), m_accent, Vector3(0.066, 1.9, 0.195))

    # Teal hair: cap, fringe, side locks, back tuft
    _part(_sphere(0.208, 12, 7), m_hair, Vector3(0, 1.925, -0.025), Basis.from_scale(Vector3(1.02, 0.96, 1.02)))
    _part(_sphere(0.085, 8, 4), m_hair, Vector3(-0.105, 2.0, 0.145), Basis.from_scale(Vector3(0.9, 1.15, 0.55)))
    _part(_sphere(0.09, 8, 4), m_hair, Vector3(0.02, 2.03, 0.16), Basis.from_scale(Vector3(0.95, 1.15, 0.55)))
    _part(_sphere(0.08, 8, 4), m_hair, Vector3(0.13, 2.0, 0.14), Basis.from_scale(Vector3(0.85, 1.1, 0.55)))
    _part(_capsule(0.055, 0.34), m_hair, Vector3(-0.2, 1.82, 0.05), Basis(Vector3(0, 0, 1), deg_to_rad(8)))
    _part(_capsule(0.055, 0.34), m_hair, Vector3(0.2, 1.82, 0.05), Basis(Vector3(0, 0, 1), deg_to_rad(-8)))
    hair_back = _part(_sphere(0.13, 8, 5), m_hair, Vector3(0, 1.86, -0.17), Basis.from_scale(Vector3(1.0, 1.25, 0.7)))

    # Scarf knot and flowing chains (spring bones)
    var m_scarf := Art.toon(SCARF, 0.0, 0.0, 0.3, true, SCARF.darkened(0.65), 0.014)
    _part(_sphere(0.09, 8, 4), m_scarf, Vector3(0.1, 1.62, 0.14))
    _build_chains(m_coat)

    cloth_nodes = 0
    for c in chains:
        cloth_nodes += c.segments


func _add_chain(anchor_local: Vector3, segs: int, length: float, width: float, color: Color, rest: Vector3) -> void:
    var a := Node3D.new()
    a.name = "ClothAnchor"
    a.position = anchor_local
    body.add_child(a)
    var c := SpringChain.new()
    c.name = "Chain"
    add_child(c)
    c.setup(a, segs, length, width, color, rest, true)
    chains.append(c)


func _build_chains(m_coat: Material) -> void:
    # Long scarf tail: 6 bones
    _add_chain(Vector3(0.1, 1.62, -0.1), 6, 0.17, 0.15, SCARF, Vector3(0, -0.25, -1))
    # Two coat tails: 4 bones each
    _add_chain(Vector3(-0.14, 0.86, -0.24), 4, 0.17, 0.17, COAT.darkened(0.08), Vector3(0, -0.7, -0.6))
    _add_chain(Vector3(0.14, 0.86, -0.24), 4, 0.17, 0.17, COAT.darkened(0.08), Vector3(0, -0.7, -0.6))


## Procedural body motion for M1 (no rig yet): bob, lean, arm swing, attack lunge.
func animate(delta: float, speed: float, state: String) -> void:
    _bob_t += delta * (2.0 + speed * 1.3)
    var bob := 0.0
    var lean := 0.0
    var arm_swing := 0.0
    if state == "walk" or state == "sprint":
        bob = absf(sin(_bob_t)) * 0.045
        lean = 0.10 if state == "sprint" else 0.05
        arm_swing = sin(_bob_t) * 0.55
    elif state == "jump" or state == "fall" or state == "glide":
        lean = -0.06
        arm_swing = 0.9 if state == "glide" else 0.35
    elif state == "dodge":
        lean = 0.5
    body.position.y = bob
    body.rotation.x = lerp_angle(body.rotation.x, lean, clampf(delta * 12.0, 0.0, 1.0))
    if arm_l != null and arm_r != null:
        arm_l.rotation.x = lerp_angle(arm_l.rotation.x, arm_swing, clampf(delta * 14.0, 0.0, 1.0))
        arm_r.rotation.x = lerp_angle(arm_r.rotation.x, -arm_swing, clampf(delta * 14.0, 0.0, 1.0))
    if leg_l != null and leg_r != null:
        leg_l.rotation.x = lerp_angle(leg_l.rotation.x, -arm_swing * 0.8, clampf(delta * 14.0, 0.0, 1.0))
        leg_r.rotation.x = lerp_angle(leg_r.rotation.x, arm_swing * 0.8, clampf(delta * 14.0, 0.0, 1.0))
    if _attack_t > 0.0:
        _attack_t -= delta
        body.rotation.y = sin(_attack_t * 22.0) * _attack_side * 0.55
        arm_r.rotation.x = -1.4
    else:
        body.rotation.y = lerp_angle(body.rotation.y, 0.0, clampf(delta * 14.0, 0.0, 1.0))


func play_attack() -> void:
    _attack_t = 0.3
    _attack_side = -_attack_side
    if arm_r != null:
        arm_r.rotation.x = -1.4


func update_cloth(delta: float, wind: Vector3) -> void:
    for c in chains:
        c.simulate(delta, wind)


func chain_count() -> int:
    return chains.size()
