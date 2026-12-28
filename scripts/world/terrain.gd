class_name Terrain
extends RefCounted

## Terrain height (metres) at world x, z. Drives the ground mesh and collision.

static var use_old: bool = false

static func height_at(x: float, z: float) -> float:
    if use_old:
        return _height_old(x, z)
    return _height_new(x, z)

## Raw base (no smoothing/slope clamp) shared by _height_new and smoothing passes.
static func height_raw(x: float, z: float) -> float:
    return _raw(x, z)

static func _raw(x: float, z: float) -> float:
    var n1 := 6.0 * (sin(x * 0.0524) * cos(z * 0.0524) + 0.5 * sin(x * 0.0314 + 1.7) * cos(z * 0.0419 - 0.9))
    var n2 := 2.0 * (sin(x * 0.1047 + 2.3) * cos(z * 0.1047 - 1.1))
    var h := n1 + n2

    # S-curve valley floor (shallow).
    var cx := 40.0 * sin(z * 0.012)
    var dx := x - cx
    var valley := _smooth(25.0, 0.0, absf(dx))
    h -= 3.0 * valley

    # Flat pads.
    var pads := [Vector2(0.0, 0.0), Vector2(32.0, 32.0), Vector2(32.0, 60.0), Vector2(32.0, 92.0), Vector2(-200.0, 120.0), Vector2(200.0, -120.0)]
    for p in pads:
        var d := Vector2(x - p.x, z - p.y).length()
        var blend_radius := 20.0
        if p == Vector2(0.0, 0.0):
            blend_radius = 40.0
        var blend := _smooth(blend_radius, 0.0, d)
        h = lerpf(h, 0.0, blend)

    # Walkable corridor along spawn -> +Z: exactly flat, 20 m blend on the edges.
    var cdx := absf(x - 20.0) - 24.0
    var cdz := absf(z - 190.0) - 210.0
    var cout := maxf(cdx, cdz)
    if cout < 20.0:
        h = lerpf(h, 0.0, _smooth(20.0, 0.0, maxf(cout, 0.0)))

    # Mountain ring at Titan's Crown.
    var r := sqrt(x * x + z * z)
    var ring_dist := absf(r - 420.0)
    var ring := _smooth(80.0, 0.0, ring_dist)
    var ridge := absf(sin(x * 0.03 + z * 0.027) * cos(z * 0.04 - x * 0.035))
    ridge = ridge * ridge
    var mtn_h := 90.0 * ring * (0.4 + 0.6 * ridge)
    mtn_h *= _smooth(120.0, 0.0, ring_dist)
    h += mtn_h

    # River basin + lake (away from spawn corridor).
    var river_cx := -120.0 + 25.0 * sin(z * 0.02)
    var river_d := absf(x - river_cx)
    var river := _smooth(18.0, 0.0, river_d)
    h = lerpf(h, -1.0, river * 0.85)
    var lake_d := Vector2(x - 150.0, z - 200.0).length()
    var lake := _smooth(45.0, 0.0, lake_d)
    h = lerpf(h, -1.0, lake * 0.9)

    # Soft terraces every 5 m.
    # Soft terraces: gentle undulation, not hard steps (keeps slopes walkable).
    h = h + 0.3 * sin(h * 0.9)

    # Border cliffs.
    var edge := 512.0 - maxf(absf(x), absf(z))
    if edge < 60.0:
        h += (60.0 - edge) * 2.0

    # Sea shore.
    if x > 300.0:
        h -= 22.0 + (x - 300.0) * 0.22

    return h

static func _height_new(x: float, z: float) -> float:
    # One grid step of 4 m: reused for all three smoothing passes and the slope clamp.
    var h := _raw(x, z)
    var hx1 := _raw(x + 4.0, z)
    var hx2 := _raw(x - 4.0, z)
    var hz1 := _raw(x, z + 4.0)
    var hz2 := _raw(x, z - 4.0)
    var avg := (hx1 + hx2 + hz1 + hz2) * 0.25
    h = h * 0.75 + avg * 0.25
    h = h * 0.85 + avg * 0.15
    h = h * 0.90 + avg * 0.10
    # Slope clamp ~45 deg (1 m per 1 m), checked at 1 m scale.
    var max_slope := 1.0
    var n1 := _raw(x + 1.0, z)
    var n2 := _raw(x - 1.0, z)
    var n3 := _raw(x, z + 1.0)
    var n4 := _raw(x, z - 1.0)
    var lo := maxf(maxf(n1, n2), maxf(n3, n4)) - max_slope
    var hi := minf(minf(n1, n2), minf(n3, n4)) + max_slope
    return clampf(h, lo, hi)

static func _height_old(x: float, z: float) -> float:
    var h := 0.0
    h += 3.0 * sin(x * 0.04) * cos(z * 0.06)
    h += 1.5 * sin(x * 0.11 + 1.3) * sin(z * 0.08)
    var d0 := sqrt(x * x + z * z)
    h += 6.0 * _smooth(90.0, 0.0, d0)
    var ridge_dist := absf((x - z) * 0.7071)
    h += 22.0 * _smooth(60.0, 0.0, ridge_dist) * _smooth(0.0, 200.0, absf(x + z) * 0.5)
    var vdx := x + 120.0
    var vdz := z - 80.0
    var vd := sqrt(vdx * vdx + vdz * vdz)
    h -= 14.0 * _smooth(70.0, 0.0, vd)
    if x > 150.0 and x < 260.0:
        var t := clampf((x - 150.0) / 110.0, 0.0, 1.0)
        h -= 22.0 * (t * t * (3.0 - 2.0 * t))
    if x > 260.0:
        h -= 22.0 + (x - 260.0) * 0.22
    var edge := 512.0 - maxf(absf(x), absf(z))
    if edge < 60.0:
        h += (60.0 - edge) * 2.0
    return h

static func _smooth(a: float, b: float, t: float) -> float:
    if a > b:
        var x2 := clampf((t - b) / (a - b), 0.0, 1.0)
        return 1.0 - (x2 * x2 * (3.0 - 2.0 * x2))
    var x3 := clampf((t - a) / (b - a), 0.0, 1.0)
    return x3 * x3 * (3.0 - 2.0 * x3)

static func is_cliff(x: float, z: float) -> bool:
    return (512.0 - maxf(absf(x), absf(z))) < 60.0