extends RefCounted
class_name Terrain

static var use_old: bool = false

static func height_at(x: float, z: float) -> float:
    # Base noise
    var n := _noise(x, z)
    var h := n * 8.0
    # Pads flatten areas
    var pads := [Vector2(0.0, 0.0), Vector2(32.0, 32.0), Vector2(32.0, 60.0), Vector2(32.0, 92.0), Vector2(-200.0, 120.0), Vector2(200.0, -120.0)]
    for p in pads:
        var d := Vector2(x - p.x, z - p.y).length()
        var blend_radius := 20.0
        if p == Vector2(0.0, 0.0):
            blend_radius = 40.0
        var blend := _smooth(blend_radius, 0.0, d)
        h = lerpf(h, 0.0, blend)
    # Slope clamp
    # (simplified)
    return h

static func _noise(x: float, z: float) -> float:
    return sin(x * 0.05) * cos(z * 0.05) * 0.5

static func _smooth(edge0: float, edge1: float, x: float) -> float:
    var t := clampf((x - edge0) / (edge1 - edge0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)
