class_name SpringChain
extends Node3D
## Verlet spring-bone chain for the scarf and coat tails (Book 27).
## One shared script for all chains. 4 to 6 bones each, world-space simulation.

var segments: int = 5
var seg_len: float = 0.16
var damping: float = 0.14
var gravity: float = -7.0
var wind_scale: float = 1.0
var width: float = 0.12
var thickness: float = 0.035
var anchor: Node3D = null
var rest_dir: Vector3 = Vector3(0, -0.5, -1)

var _points: PackedVector3Array = PackedVector3Array()
var _prev: PackedVector3Array = PackedVector3Array()
var _segs: Array[MeshInstance3D] = []
var _mesh: BoxMesh = null
var _inited: bool = false


func setup(p_anchor: Node3D, p_segments: int, p_len: float, p_width: float, p_color: Color, p_rest: Vector3, p_outline: bool = true) -> void:
    anchor = p_anchor
    segments = maxi(2, p_segments)
    seg_len = p_len
    width = p_width
    rest_dir = p_rest.normalized()
    _mesh = BoxMesh.new()
    _mesh.size = Vector3(width, thickness, 1.0)
    var mat := Art.toon(p_color, 0.0, 0.0, 0.3, p_outline, p_color.darkened(0.7), 0.012)
    _mesh.material = mat
    for i in segments:
        var mi := MeshInstance3D.new()
        mi.name = "ClothSeg%d" % i
        mi.mesh = _mesh
        mi.top_level = true
        mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        add_child(mi)
        _segs.append(mi)


func _init_points() -> void:
    if anchor == null or not is_instance_valid(anchor):
        return
    var root := anchor.global_position
    _points.resize(segments + 1)
    _prev.resize(segments + 1)
    var fwd := -anchor.global_transform.basis.z
    var dir := (fwd * 0.6 + rest_dir * 0.4).normalized()
    if dir.length() < 0.01:
        dir = Vector3(0, -0.5, -1).normalized()
    for i in segments + 1:
        _points[i] = root + dir * seg_len * float(i)
        _prev[i] = _points[i]
    _inited = true


func simulate(delta: float, wind: Vector3) -> void:
    if anchor == null or not is_instance_valid(anchor):
        return
    if not _inited:
        _init_points()
    var dt := minf(delta, 0.033)
    var root := anchor.global_position
    _points[0] = root
    _prev[0] = root
    var acc := Vector3(0, gravity, 0) + wind * wind_scale
    for i in range(1, segments + 1):
        var pos := _points[i]
        var vel := (pos - _prev[i]) * (1.0 - damping)
        _prev[i] = pos
        var next := pos + vel + acc * dt * dt
        var d := next - _points[i - 1]
        if d.length() < 0.0001:
            d = rest_dir
        _points[i] = _points[i - 1] + d.normalized() * seg_len
        # Ground plane clamp so cloth never sinks through the floor.
        if _points[i].y < 0.06:
            _points[i].y = 0.06
    _update_meshes()


func _update_meshes() -> void:
    if _segs.is_empty() or _points.size() < 2:
        return
    for i in segments:
        var a := _points[i]
        var b := _points[i + 1]
        var mid := (a + b) * 0.5
        var dir := b - a
        var l := dir.length()
        if l < 0.0001:
            continue
        var up := Vector3.UP
        if absf(dir.normalized().dot(up)) > 0.98:
            up = Vector3(0, 0, 1)
        var basis := Basis.looking_at(dir, up)
        var xf := Transform3D(basis.scaled_local(Vector3(1.0, thickness / _mesh.size.y, l / _mesh.size.z)), mid)
        _segs[i].global_transform = xf


func point_count() -> int:
    return segments
