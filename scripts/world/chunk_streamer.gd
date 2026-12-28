class_name ChunkStreamer
extends Node3D

static func _is_excluded(wx: float, wz: float, town_center: Vector2, town_radius: float, spawn_pos: Vector2) -> bool:
    if Vector2(wx, wz).distance_to(town_center) < town_radius:
        return true
    if Vector2(wx, wz).distance_to(spawn_pos) < 15.0:
        return true
    var h := Terrain.height_at(wx, wz)
    if h < 0.5:
        return true
    if h < 2.0:
        return true
    if wx > 250.0:
        return true
    var h1 := Terrain.height_at(wx + 1.0, wz)
    var h2 := Terrain.height_at(wx, wz + 1.0)
    var slope := maxf(absf(h1 - h), absf(h2 - h))
    if slope > 2.5:
        return true
    if absf(wx) > 490.0 or absf(wz) > 490.0:
        return true
    return false

## 64 m chunk streaming for the 1024 x 1024 m world (16 x 16 chunks).
## Update 8: noise-based forest placement, 6 tree kinds, bushes, flowers, rocks, grass.

const CHUNK := 32.0
const GRID := 32
const HALF_WORLD := 512.0
const MAX_TASKS := 4
const BUILD_BUDGET_MS := 4.0
const FAR_LOD_DIST := 2
const NEAR_GRASS_DIST := 1

var hero: Node3D = null
var load_r := 3
var keep_r := 4
var unload_r := 5
var grass_base := 260
var trees_base := 40
var rocks_base := 8
var bushes_base := 2
var flowers_base := 4
var grass_enabled := true
var use_threads := true
var frozen := false

var chunks: Dictionary = {}
var queue: Array[Vector2i] = []
var in_flight: Dictionary = {}
var task_results: Dictionary = {}
var builds_last_frame := 0
var max_build_ms := 0.0
var built_total := 0
var unloaded_total := 0
var _last_center := Vector2i(-999, -999)
var _shape: ConcavePolygonShape3D = null
var _debug_draw := false
var _debug_mesh: MeshInstance3D = null
var _debug_dirty := true
var _dbg_t := 0.0
var _started := false

# Counters for reporting
var tree_count_by_kind: Dictionary = {0:0,1:0,2:0,3:0,4:0,5:0}
var total_trees_loaded := 0
var total_bushes_loaded := 0
var total_flowers_loaded := 0


func _ready() -> void:
    use_threads = (not OS.has_feature("web")) and (not OS.has_feature("mobile")) and (not OS.has_feature("android")) and OS.get_environment("EA_NO_THREADS") != "1"
    var q := Settings.get_quality()
    apply_config(int(q["load"]), int(q["keep"]), int(q["unload"]), int(q["grass"]), int(q["trees"]), int(q["rocks"]), int(q.get("bushes", 2)), int(q.get("flowers", 4)))
    _shape = ConcavePolygonShape3D.new()
    _shape.set_faces(PackedVector3Array([
        Vector3(-32, 0, -32), Vector3(32, 0, -32), Vector3(32, 0, 32),
        Vector3(-32, 0, -32), Vector3(32, 0, 32), Vector3(-32, 0, 32),
    ]))
    _debug_mesh = MeshInstance3D.new()
    _debug_mesh.name = "ChunkDebugLines"
    _debug_mesh.mesh = ImmediateMesh.new()
    _debug_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    _debug_mesh.visible = false
    add_child(_debug_mesh)


func _exit_tree() -> void:
    for k in in_flight.keys():
        var tid: int = in_flight[k]
        if use_threads and tid > 0:
            WorkerThreadPool.wait_for_task_completion(tid)
    in_flight.clear()


func apply_config(p_load: int, p_keep: int, p_unload: int, p_grass: int, p_trees: int, p_rocks: int, p_bushes: int = 2, p_flowers: int = 4) -> void:
    load_r = p_load
    keep_r = p_keep
    unload_r = p_unload
    grass_base = p_grass
    trees_base = p_trees
    rocks_base = p_rocks
    bushes_base = p_bushes
    flowers_base = p_flowers
    grass_enabled = p_grass > 0


func apply_quality() -> void:
    var q := Settings.get_quality()
    var changed := int(q["load"]) != load_r or int(q["grass"]) != grass_base or int(q["trees"]) != trees_base
    apply_config(int(q["load"]), int(q["keep"]), int(q["unload"]), int(q["grass"]), int(q["trees"]), int(q["rocks"]), int(q.get("bushes", 2)), int(q.get("flowers", 4)))
    if not _started:
        return
    if changed:
        reload_all()


func chunk_at(pos: Vector3) -> Vector2i:
    var cx := int(floor((pos.x + HALF_WORLD) / CHUNK))
    var cz := int(floor((pos.z + HALF_WORLD) / CHUNK))
    return Vector2i(clampi(cx, 0, GRID - 1), clampi(cz, 0, GRID - 1))


func chunk_center(k: Vector2i) -> Vector3:
    return Vector3(k.x * CHUNK - HALF_WORLD + CHUNK * 0.5, 0.0, k.y * CHUNK - HALF_WORLD + CHUNK * 0.5)


func inside_world(k: Vector2i) -> bool:
    return k.x >= 0 and k.y >= 0 and k.x < GRID and k.y < GRID


func cheb(a: Vector2i, b: Vector2i) -> int:
    return maxi(absi(a.x - b.x), absi(a.y - b.y))


func update_streaming(pos: Vector3, force: bool = false) -> void:
    builds_last_frame = 0
    var ck := chunk_at(pos)
    var center_changed := ck != _last_center
    if not force and not center_changed and queue.is_empty() and in_flight.is_empty():
        return
    _last_center = ck
    _started = true
    if center_changed or force:
        var want: Array = []
        for dz in range(-load_r, load_r + 1):
            for dx in range(-load_r, load_r + 1):
                var k := Vector2i(ck.x + dx, ck.y + dz)
                if not inside_world(k):
                    continue
                if chunks.has(k) or in_flight.has(k) or queue.has(k):
                    continue
                want.append([dx * dx + dz * dz, k])
        want.sort_custom(func(a, b): return a[0] < b[0])
        for w in want:
            queue.append(w[1])
        for k in chunks.keys():
            if cheb(k, ck) > unload_r:
                _free_chunk(k)
        for k in in_flight.keys():
            if cheb(k, ck) > unload_r + 1:
                in_flight.erase(k)
                queue.erase(k)
    var t0 := Time.get_ticks_usec()
    while queue.size() > 0 and in_flight.size() < MAX_TASKS:
        if builds_last_frame > 0 and float(Time.get_ticks_usec() - t0) / 1000.0 > BUILD_BUDGET_MS:
            break
        var k2: Vector2i = queue.pop_front()
        if chunks.has(k2) or in_flight.has(k2):
            continue
        if use_threads:
            var tid := WorkerThreadPool.add_task(_build_job.bind(k2, trees_base, rocks_base, grass_base, bushes_base, flowers_base), false, "chunk_build")
            in_flight[k2] = tid
        else:
            in_flight[k2] = 0
            task_results[k2] = _build_job_data(k2, trees_base, rocks_base, grass_base, bushes_base, flowers_base)
            _collect(k2)
        builds_last_frame += 1
    var collected := 0
    for k3 in in_flight.keys():
        if collected >= 1:
            break
        if not use_threads:
            _collect(k3)
            collected += 1
            continue
        var tid2: int = in_flight[k3]
        if WorkerThreadPool.is_task_completed(tid2):
            WorkerThreadPool.wait_for_task_completion(tid2)
            _collect(k3)
            collected += 1
    if center_changed or force:
        for k4 in chunks.keys():
            _update_chunk_view(k4, cheb(k4, ck))
    if _debug_draw:
        _debug_dirty = true


func _collect(k: Vector2i) -> void:
    if not in_flight.has(k):
        return
    in_flight.erase(k)
    if not task_results.has(k):
        return
    var data: Dictionary = task_results[k]
    task_results.erase(k)
    if chunks.has(k):
        return
    _finalize(k, data)


func _build_job(k: Vector2i, trees: int, rocks: int, grass: int, bushes: int, flowers: int) -> void:
    task_results[k] = _build_job_data(k, trees, rocks, grass, bushes, flowers)


## Pure computation: deterministic decor transforms for one chunk.
func _build_job_data(k: Vector2i, trees: int, rocks: int, grass: int, bushes: int, flowers: int) -> Dictionary:
    var t0 := Time.get_ticks_usec()
    var rng := RandomNumberGenerator.new()
    rng.seed = int(k.x) * 73856093 + int(k.y) * 19349663 + 7

    # FastNoiseLite for forest density + moisture
    var forest_noise := FastNoiseLite.new()
    forest_noise.seed = 42 + k.x * 100 + k.y
    forest_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
    forest_noise.frequency = 0.008
    forest_noise.fractal_octaves = 4

    var moisture_noise := FastNoiseLite.new()
    moisture_noise.seed = 99 + k.x * 50 + k.y * 77
    moisture_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
    moisture_noise.frequency = 0.012
    moisture_noise.fractal_octaves = 3

    var origin_x := k.x * CHUNK - HALF_WORLD + CHUNK * 0.5
    var origin_z := k.y * CHUNK - HALF_WORLD + CHUNK * 0.5

    # Exclusion: town of Solmere (origin), spawn, shrines
    var town_center := Vector2(32.0, 92.0)
    var town_radius := 60.0
    var spawn_pos := Vector2(32.0, 32.0)

    # Track placed positions for minimum spacing
    var placed: Array[Vector3] = []

    # Tree transforms grouped by kind
    var tree_xf_by_kind: Array = [[], [], [], [], [], []]
    var rock_xf: Array = []
    var bush_xf: Array = []
    var flower_xf: Array = []
    var grass_xf: Array = []

    # Jittered grid for trees (skip entirely when trees budget is 0)
    var grid_step := 40.0 if trees >= 5 else 60.0
    var half := 24.0
    var _place_trees := trees > 0
    var gx := -half
    while _place_trees and gx < half:
        var gz := -half
        while gz < half:
            var wx := origin_x + gx + rng.randf_range(-2.5, 2.5)
            var wz := origin_z + gz + rng.randf_range(-2.5, 2.5)
            var forest_val := (forest_noise.get_noise_2d(wx, wz) + 1.0) * 0.5
            var moisture_val := (moisture_noise.get_noise_2d(wx, wz) + 1.0) * 0.5
            # Forest zone threshold: high noise = forest
            var forest_prob := forest_val * 0.85
            if rng.randf() > forest_prob:
                gz += grid_step
                continue
            if ChunkStreamer._is_excluded(wx, wz, town_center, town_radius, spawn_pos):
                gz += grid_step
                continue
            var pos := Vector3(gx + rng.randf_range(-2.5, 2.5), 0.0, gz + rng.randf_range(-2.5, 2.5))
            pos.y = Terrain.height_at(origin_x + pos.x, origin_z + pos.z)
            var _tc35 := false
            for _pp in placed:
                if Vector2(pos.x - _pp.x, pos.z - _pp.z).length() < 3.5:
                    _tc35 = true
                    break
            if _tc35:
                gz += grid_step
                continue
            # Determine tree kind by zone + moisture + height
            var h := Terrain.height_at(wx, wz)
            var kind := 0  # broadleaf default
            if h > 120.0:
                kind = 1  # pine on high cold ground
            elif moisture_val < 0.3 and Vector2(wx - spawn_pos.x, wz - spawn_pos.y).length() > 60.0:
                kind = 4  # dead tree in dry areas (far from spawn only)
            elif moisture_val > 0.7 and h < 30.0:
                kind = 3  # willow near water
            elif forest_val > 0.75:
                kind = 2  # birch in dense forest
            elif (int(k.x + k.y) % 3 == 0) and Vector2(wx - spawn_pos.x, wz - spawn_pos.y).length() > 120.0:
                kind = 5  # crystal in element zones (far from spawn only)
            if trees < 5:
                if kind > 1:
                    kind = kind % 2
            if kind == 5 and Vector2(wx - spawn_pos.x, wz - spawn_pos.y).length() < 120.0:
                kind = 0
            var s := rng.randf_range(0.7, 2.2)
            var tilt := rng.randf_range(-0.05, 0.05)
            var b := Basis.from_euler(Vector3(tilt, rng.randf_range(0.0, TAU), tilt * 0.5)).scaled(Vector3(s, s, s))
            tree_xf_by_kind[kind].append(Transform3D(b, pos))
            placed.append(pos)
            gz += grid_step
        gx += grid_step

    # Extra scattered single trees in open areas
    var single_count := 0
    for i in single_count:
        var px := rng.randf_range(-29.0, 29.0)
        var pz := rng.randf_range(-29.0, 29.0)
        var wx := origin_x + px
        var wz := origin_z + pz
        if ChunkStreamer._is_excluded(wx, wz, town_center, town_radius, spawn_pos):
            continue
        var pos := Vector3(px, Terrain.height_at(wx, wz), pz)
        var _tc40 := false
        for _pp in placed:
            if Vector2(pos.x - _pp.x, pos.z - _pp.z).length() < 4.0:
                _tc40 = true
                break
        if _tc40:
            continue
        var kind := rng.randi() % 6
        if (kind == 4 or kind == 5) and Vector2(wx - spawn_pos.x, wz - spawn_pos.y).length() < 120.0:
            kind = 0
        var s := rng.randf_range(0.8, 1.6)
        var b := Basis.from_euler(Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)).scaled(Vector3(s, s, s))
        tree_xf_by_kind[kind].append(Transform3D(b, pos))
        placed.append(pos)

    # Bushes (avoid trees)
    for i in bushes:
        var px := rng.randf_range(-30.0, 30.0)
        var pz := rng.randf_range(-30.0, 30.0)
        var wx := origin_x + px
        var wz := origin_z + pz
        if ChunkStreamer._is_excluded(wx, wz, town_center, town_radius, spawn_pos):
            continue
        var pos := Vector3(px, Terrain.height_at(wx, wz), pz)
        var _tc20 := false
        for _pp in placed:
            if Vector2(pos.x - _pp.x, pos.z - _pp.z).length() < 2.0:
                _tc20 = true
                break
        if _tc20:
            continue
        var s := rng.randf_range(0.6, 1.4)
        var b := Basis.from_euler(Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)).scaled(Vector3(s, s, s))
        bush_xf.append(Transform3D(b, pos))
        placed.append(pos)

    # Rocks
    for i in rocks:
        var px := rng.randf_range(-29.0, 29.0)
        var pz := rng.randf_range(-29.0, 29.0)
        var wx := origin_x + px
        var wz := origin_z + pz
        if ChunkStreamer._is_excluded(wx, wz, town_center, town_radius, spawn_pos):
            continue
        var pos := Vector3(px, Terrain.height_at(wx, wz), pz)
        var _tc25 := false
        for _pp in placed:
            if Vector2(pos.x - _pp.x, pos.z - _pp.z).length() < 2.5:
                _tc25 = true
                break
        if _tc25:
            continue
        var s := rng.randf_range(0.35, 1.0)
        var b := Basis.from_euler(Vector3(rng.randf_range(-0.2, 0.2), rng.randf_range(0.0, TAU), rng.randf_range(-0.2, 0.2))).scaled(Vector3(s * 1.15, s * 0.8, s))
        rock_xf.append(Transform3D(b, pos))
        placed.append(pos)

    # Flowers
    for i in flowers:
        var px := rng.randf_range(-30.0, 30.0)
        var pz := rng.randf_range(-30.0, 30.0)
        var wx := origin_x + px
        var wz := origin_z + pz
        if ChunkStreamer._is_excluded(wx, wz, town_center, town_radius, spawn_pos):
            continue
        var pos := Vector3(px, Terrain.height_at(wx, wz), pz)
        var _tc12 := false
        for _pp in placed:
            if Vector2(pos.x - _pp.x, pos.z - _pp.z).length() < 1.2:
                _tc12 = true
                break
        if _tc12:
            continue
        var s := rng.randf_range(0.5, 1.2)
        var b := Basis.from_euler(Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)).scaled(Vector3(s, s, s))
        flower_xf.append(Transform3D(b, pos))

    # Grass: dense, jittered grid (disabled on low via grass=0)
    var grass_step := 24.0
    var gh := -24.0
    while grass > 0 and gh < 24.0:
        var gw := -24.0
        while grass > 0 and gw < 24.0:
            var wx := origin_x + gw + rng.randf_range(-1.0, 1.0)
            var wz := origin_z + gh + rng.randf_range(-1.0, 1.0)
            if ChunkStreamer._is_excluded(wx, wz, town_center, town_radius, spawn_pos):
                gw += grass_step
                continue
            var forest_val := (forest_noise.get_noise_2d(wx, wz) + 1.0) * 0.5
            # More grass in open areas, less in dense forest (forest floor has less grass)
            var grass_prob := 0.7 + (1.0 - forest_val) * 0.3
            if rng.randf() > grass_prob:
                gw += grass_step
                continue
            var gx2 := gw + rng.randf_range(-1.0, 1.0)
            var gz2 := gh + rng.randf_range(-1.0, 1.0)
            var s := rng.randf_range(0.75, 1.35)
            var b := Basis.from_euler(Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)).scaled(Vector3(s, s, s))
            var gy := Terrain.height_at(origin_x + gx2, origin_z + gz2)
            grass_xf.append(Transform3D(b, Vector3(gx2, gy, gz2)))
            gw += grass_step
        gh += grass_step

    var ms := float(Time.get_ticks_usec() - t0) / 1000.0
    return {
        "trees_by_kind": tree_xf_by_kind,
        "rocks": rock_xf,
        "bushes": bush_xf,
        "flowers": flower_xf,
        "grass": grass_xf,
        "ms": ms,
    }


func _finalize(k: Vector2i, data: Dictionary) -> void:
    var ms: float = float(data.get("ms", 0.0))
    if ms > max_build_ms:
        max_build_ms = ms
    var root := Node3D.new()
    root.name = "Chunk_%d_%d" % [k.x, k.y]
    root.position = chunk_center(k)
    add_child(root)
    var ground := MeshInstance3D.new()
    ground.name = "Ground"
    ground.mesh = Art.ground_mesh_for(k.x, k.y, 0)
    ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    root.add_child(ground)
    var body := StaticBody3D.new()
    body.name = "Body"
    body.collision_layer = 1
    body.collision_mask = 0
    var cs := CollisionShape3D.new()
    cs.name = "Shape"
    var trimesh := ground.mesh.create_trimesh_shape()
    if trimesh != null:
        cs.shape = trimesh
    else:
        cs.shape = _shape
    body.add_child(cs)
    root.add_child(body)

    # Trees by kind
    var trees_by_kind: Array = data["trees_by_kind"]
    var total_trees := 0
    for kind in 6:
        var xforms: Array = trees_by_kind[kind]
        if xforms.is_empty():
            continue
        var trees := _make_multimesh("Trees_%d" % kind, Art.tree_mesh_kind(kind), xforms)
        if trees != null:
            root.add_child(trees)
        total_trees += xforms.size()
        tree_count_by_kind[kind] = tree_count_by_kind.get(kind, 0) + xforms.size()
    total_trees_loaded += total_trees

    var rocks := _make_multimesh("Rocks", Art.rock_mesh(), data["rocks"])
    if rocks != null:
        root.add_child(rocks)

    var bushes := _make_multimesh("Bushes", Art.bush_mesh(), data["bushes"])
    if bushes != null:
        root.add_child(bushes)
    total_bushes_loaded += (data["bushes"] as Array).size()

    var flowers := _make_multimesh("Flowers", Art.flower_mesh(), data["flowers"])
    if flowers != null:
        root.add_child(flowers)
    total_flowers_loaded += (data["flowers"] as Array).size()

    var grass := _make_multimesh("Grass", Art.grass_mesh(), data["grass"])
    if grass != null:
        grass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        root.add_child(grass)
    chunks[k] = {"node": root, "ground": ground, "body": body, "shape": cs, "grass": grass, "lod": 0, "grass_count": (data["grass"] as Array).size()}
    built_total += 1
    _update_chunk_view(k, cheb(k, _last_center))
    _debug_dirty = true
    Log.info("STREAM", "chunk %d,%d built in %.2f ms (%d trees, %d bushes, %d rocks, %d flowers, %d grass)" % [k.x, k.y, ms, total_trees, (data["bushes"] as Array).size(), (data["rocks"] as Array).size(), (data["flowers"] as Array).size(), (data["grass"] as Array).size()])


func _make_multimesh(node_name: String, mesh: Mesh, xforms: Array) -> MultiMeshInstance3D:
    if xforms.is_empty():
        return null
    var mm := MultiMesh.new()
    mm.transform_format = MultiMesh.TRANSFORM_3D
    mm.mesh = mesh
    mm.instance_count = xforms.size()
    var buf := PackedFloat32Array()
    buf.resize(xforms.size() * 12)
    for i in xforms.size():
        var t: Transform3D = xforms[i]
        var bx := t.basis.x
        var by := t.basis.y
        var bz := t.basis.z
        var o := t.origin
        var j := i * 12
        buf[j] = bx.x
        buf[j + 1] = by.x
        buf[j + 2] = bz.x
        buf[j + 3] = o.x
        buf[j + 4] = bx.y
        buf[j + 5] = by.y
        buf[j + 6] = bz.y
        buf[j + 7] = o.y
        buf[j + 8] = bx.z
        buf[j + 9] = by.z
        buf[j + 10] = bz.z
        buf[j + 11] = o.z
    mm.buffer = buf
    var mmi := MultiMeshInstance3D.new()
    mmi.name = node_name
    mmi.multimesh = mm
    return mmi


func _update_chunk_view(k: Vector2i, dist: int) -> void:
    if not chunks.has(k):
        return
    var c: Dictionary = chunks[k]
    var rootn: Node3D = c["node"] as Node3D
    # Hide chunks beyond 1 to cut draws on Low.
    if is_instance_valid(rootn):
        rootn.visible = dist <= 1
    var far := dist > FAR_LOD_DIST
    var want_lod := 1 if far else 0
    if int(c["lod"]) != want_lod:
        c["lod"] = want_lod
        (c["ground"] as MeshInstance3D).mesh = Art.ground_mesh_for(k.x, k.y, want_lod)
    var g = c["grass"]
    if g != null:
        (g as Node3D).visible = grass_enabled and int(c["grass_count"]) > 0 and dist <= NEAR_GRASS_DIST


func _free_chunk(k: Vector2i) -> void:
    if not chunks.has(k):
        return
    var c: Dictionary = chunks[k]
    var node: Node = c["node"]
    if is_instance_valid(node):
        node.queue_free()
    chunks.erase(k)
    unloaded_total += 1
    _debug_dirty = true


func reload_all() -> void:
    for k in chunks.keys():
        _free_chunk(k)
    queue.clear()
    for k in in_flight.keys():
        var tid: int = in_flight[k]
        if use_threads and tid > 0:
            WorkerThreadPool.wait_for_task_completion(tid)
    in_flight.clear()
    task_results.clear()
    _last_center = Vector2i(-999, -999)
    if hero != null and is_instance_valid(hero):
        update_streaming(hero.global_position, true)


func reload_near(center_pos: Vector3) -> int:
    var ck := chunk_at(center_pos)
    var n := 0
    for k in chunks.keys():
        if cheb(k, ck) <= 1:
            _free_chunk(k)
            n += 1
    _last_center = Vector2i(-999, -999)
    update_streaming(center_pos, true)
    return n


func loaded_count() -> int:
    return chunks.size()


func queued_count() -> int:
    return queue.size() + in_flight.size()


func missing_collision_count() -> int:
    var n := 0
    for k in chunks.keys():
        var c: Dictionary = chunks[k]
        var shape = c.get("shape")
        if shape == null or not is_instance_valid(shape) or (shape as CollisionShape3D).shape == null:
            n += 1
    return n


func chunk_has_collision(k: Vector2i) -> bool:
    if not chunks.has(k):
        return false
    var shape = chunks[k].get("shape")
    return shape != null and is_instance_valid(shape) and (shape as CollisionShape3D).shape != null


func stats() -> Dictionary:
    return {"loaded": chunks.size(), "queued": queued_count(), "in_flight": in_flight.size(), "queue": queue.size(), "builds_last_frame": builds_last_frame, "max_build_ms": max_build_ms, "built_total": built_total, "unloaded_total": unloaded_total, "threads": use_threads}


func set_debug_draw(v: bool) -> void:
    _debug_draw = v
    if _debug_mesh != null:
        _debug_mesh.visible = v
    _debug_dirty = true


func _process(delta: float) -> void:
    if not _debug_draw or not _debug_dirty:
        _dbg_t += delta
        if _dbg_t > 0.5 and _debug_draw:
            _dbg_t = 0.0
            _debug_dirty = true
        return
    _dbg_t = 0.0
    _debug_dirty = false
    var im := _debug_mesh.mesh as ImmediateMesh
    im.clear_surfaces()
    if chunks.is_empty():
        return
    im.surface_begin(Mesh.PRIMITIVE_LINES)
    for k in chunks.keys():
        var c: Dictionary = chunks[k]
        var center: Vector3 = (c["node"] as Node3D).position
        var h := 32.0
        var y := 0.3
        var a := Vector3(center.x - h, y, center.z - h)
        var b := Vector3(center.x + h, y, center.z - h)
        var cc := Vector3(center.x + h, y, center.z + h)
        var d := Vector3(center.x - h, y, center.z + h)
        var col := Color(0.2, 1.0, 0.9) if int(c["lod"]) == 0 else Color(1.0, 0.85, 0.2)
        for pair in [[a, b], [b, cc], [cc, d], [d, a]]:
            im.surface_set_color(col)
            im.surface_add_vertex(pair[0])
            im.surface_set_color(col)
            im.surface_add_vertex(pair[1])
    im.surface_end()
