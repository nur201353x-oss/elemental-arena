class_name Art
extends RefCounted
## Shared toon materials and low-poly meshes. Everything visible reuses these;
## no material or mesh is created per instance or per frame.

const TOON_SHADER := preload("res://shaders/toon.gdshader")
const OUTLINE_SHADER := preload("res://shaders/outline.gdshader")
const GRASS_SHADER := preload("res://shaders/grass.gdshader")

const SHADE_TINT := Color("#A9C0F0")

static var _mats: Dictionary = {}
static var _meshes: Dictionary = {}


static func linear(c: Color) -> Color:
    return c.srgb_to_linear()


## Shared toon material for a colour. Cached by colour + options.
static func toon(color: Color, vertex_mix: float = 0.0, ground_pattern: float = 0.0, rim: float = 0.35, outline: bool = false, outline_color: Color = Color(0, 0, 0, 0), outline_thickness: float = 0.02) -> ShaderMaterial:
    var key := "%s|%.2f|%.2f|%.2f|%s|%s|%.3f" % [color.to_html(true), vertex_mix, ground_pattern, rim, str(outline), outline_color.to_html(true), outline_thickness]
    if _mats.has(key):
        return _mats[key]
    var m := ShaderMaterial.new()
    m.shader = TOON_SHADER
    m.set_shader_parameter("base_color", color)
    m.set_shader_parameter("vertex_color_mix", vertex_mix)
    m.set_shader_parameter("ground_pattern", ground_pattern)
    m.set_shader_parameter("rim_strength", rim)
    m.set_shader_parameter("shade_tint", SHADE_TINT)
    m.set_shader_parameter("light_gain", 0.60)
    if outline:
        var om := ShaderMaterial.new()
        om.shader = OUTLINE_SHADER
        om.set_shader_parameter("outline_color", outline_color if outline_color.a > 0.0 else color.darkened(0.72))
        om.set_shader_parameter("thickness", outline_thickness)
        m.next_pass = om
    _mats[key] = m
    return m


static func grass_material() -> ShaderMaterial:
    if _mats.has("grass"):
        return _mats["grass"]
    var m := ShaderMaterial.new()
    m.shader = GRASS_SHADER
    m.set_shader_parameter("shade_tint", SHADE_TINT)
    _mats["grass"] = m
    return m


static func material_count() -> int:
    return _mats.size()


## Ground mesh for one 64 m chunk (flat, local space centred on 0).
## lod 0 = 4x4 quads (32 tris, vertex colour variation), lod 1 = 1 quad (2 tris).
static func ground_mesh(lod: int = 0) -> ArrayMesh:
    var key := "ground_lod%d" % lod
    if _meshes.has(key):
        return _meshes[key]
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var half := 32.0
    if lod == 0:
        var n := 4
        var step := 64.0 / float(n)
        for iz in n:
            for ix in n:
                var x0 := -half + ix * step
                var z0 := -half + iz * step
                var x1 := x0 + step
                var z1 := z0 + step
                _ground_tri(st, Vector3(x0, 0, z0), Vector3(x1, 0, z0), Vector3(x1, 0, z1))
                _ground_tri(st, Vector3(x0, 0, z0), Vector3(x1, 0, z1), Vector3(x0, 0, z1))
    else:
        _ground_tri(st, Vector3(-half, 0, -half), Vector3(half, 0, -half), Vector3(half, 0, half))
        _ground_tri(st, Vector3(-half, 0, -half), Vector3(half, 0, half), Vector3(-half, 0, half))
    var mesh: ArrayMesh = st.commit()
    mesh.surface_set_material(0, toon(Color.WHITE, 1.0, 1.0, 0.0))
    _meshes[key] = mesh
    return mesh


static func _ground_color(local_x: float, local_z: float) -> Color:
    # Low-frequency meadow tint baked in vertex colours (25 vertices per chunk at LOD0,
    # 4 corners at LOD1 with the same average value, so the LOD change has no seam).
    var a := sin(local_x * 0.0982 + 0.5) * sin(local_z * 0.0982 + 0.7)
    var base := Color("#7BC96F")
    var k := 0.84 + 0.12 * a
    var c := Color(base.r * k, base.g * k, base.b * k)
    return linear(c)


static func _ground_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
    for p in [a, b, c]:
        st.set_normal(Vector3.UP)
        st.set_color(_ground_color(p.x, p.z))
        st.add_vertex(p)


## Low-poly tree: surface 0 trunk, surface 1 canopy (3 blobs).
static func tree_mesh() -> ArrayMesh:
    if _meshes.has("tree"):
        return _meshes["tree"]
    var trunk := CylinderMesh.new()
    trunk.top_radius = 0.16
    trunk.bottom_radius = 0.30
    trunk.height = 2.6
    trunk.radial_segments = 6
    trunk.rings = 1
    var sphere := SphereMesh.new()
    sphere.radius = 1.0
    sphere.height = 2.0
    sphere.radial_segments = 7
    sphere.rings = 4
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    st.append_from(trunk, 0, Transform3D(Basis.IDENTITY, Vector3(0, 1.3, 0)))
    var mesh: ArrayMesh = st.commit()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    st.append_from(sphere, 0, Transform3D(Basis.from_scale(Vector3(1.55, 1.25, 1.55)), Vector3(0, 3.35, 0)))
    st.append_from(sphere, 0, Transform3D(Basis.from_scale(Vector3(1.05, 0.9, 1.05)), Vector3(0.75, 4.35, 0.25)))
    st.append_from(sphere, 0, Transform3D(Basis.from_scale(Vector3(0.95, 0.85, 0.95)), Vector3(-0.7, 4.1, -0.3)))
    mesh = st.commit(mesh)
    mesh.surface_set_material(0, toon(Color("#7A5236"), 0.0, 0.0, 0.15))
    mesh.surface_set_material(1, toon(Color("#4FA85F"), 0.0, 0.0, 0.4))
    _meshes["tree"] = mesh
    return mesh


## Low-poly rock blob.
static func rock_mesh() -> ArrayMesh:
    if _meshes.has("rock"):
        return _meshes["rock"]
    var sphere := SphereMesh.new()
    sphere.radius = 1.0
    sphere.height = 2.0
    sphere.radial_segments = 6
    sphere.rings = 3
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    st.append_from(sphere, 0, Transform3D(Basis.from_euler(Vector3(0.2, 0.6, 0.1)).scaled(Vector3(1.0, 0.62, 0.85)), Vector3.ZERO))
    var mesh: ArrayMesh = st.commit()
    mesh.surface_set_material(0, toon(Color("#8792A8"), 0.0, 0.0, 0.35))
    _meshes["rock"] = mesh
    return mesh


## Grass tuft: 7 bent blades. Vertex colour R = bend weight, G = per-blade variation.
static func grass_mesh() -> ArrayMesh:
    if _meshes.has("grass"):
        return _meshes["grass"]
    var st := SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    var rng := RandomNumberGenerator.new()
    rng.seed = 77123
    for i in 7:
        var ang := TAU * float(i) / 7.0 + rng.randf_range(-0.3, 0.3)
        var dir := Vector3(cos(ang), 0.0, sin(ang))
        var side := Vector3(-dir.z, 0.0, dir.x)
        var base := dir * rng.randf_range(0.02, 0.14)
        var h := rng.randf_range(0.26, 0.46)
        var w := rng.randf_range(0.035, 0.06)
        var lean := dir * rng.randf_range(0.10, 0.24)
        var variation := rng.randf()
        var p0 := base - side * w
        var p1 := base + side * w
        var pm0 := base + dir * lean * 0.35 + Vector3(0, h * 0.55, 0) - side * w * 0.75
        var pm1 := base + dir * lean * 0.35 + Vector3(0, h * 0.55, 0) + side * w * 0.75
        var pt := base + dir * lean + Vector3(0, h, 0)
        _blade_tri(st, p0, p1, pm1, 0.0, 0.55, 0.55, variation)
        _blade_tri(st, p0, pm1, pm0, 0.0, 0.55, 0.55, variation)
        _blade_tri(st, pm0, pm1, pt, 0.55, 0.55, 1.0, variation)
    var mesh: ArrayMesh = st.commit()
    mesh.surface_set_material(0, grass_material())
    _meshes["grass"] = mesh
    return mesh


static func _blade_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, wa: float, wb: float, wc: float, variation: float) -> void:
    var n := Vector3(0.1, 1.0, 0.1).normalized()
    st.set_normal(n)
    st.set_color(Color(wa, variation, 0.0, 1.0))
    st.add_vertex(a)
    st.set_color(Color(wb, variation, 0.0, 1.0))
    st.add_vertex(b)
    st.set_color(Color(wc, variation, 0.0, 1.0))
    st.add_vertex(c)


static func mesh_count() -> int:
    return _meshes.size()
