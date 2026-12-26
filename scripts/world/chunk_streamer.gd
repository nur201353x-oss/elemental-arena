class_name ChunkStreamer
extends Node3D
## 64 m chunk streaming for the 1024 x 1024 m world (16 x 16 chunks).
## Book 2 part 14: load 3 chunks (192 m), keep 4, unload beyond 5, far LOD from 2 chunks away.
## Book / M1: builds run on worker threads (sync on web), max 4 chunk builds per frame,
## 4 ms budget per frame. Each chunk owns 1 ground mesh, 1 collision body and MultiMeshes
## for trees, rocks and grass (one draw call per type per chunk).

const CHUNK := 64.0
const GRID := 16
const HALF_WORLD := 512.0
const MAX_TASKS := 4
const BUILD_BUDGET_MS := 4.0
const FAR_LOD_DIST := 2
const NEAR_GRASS_DIST := 1

var hero: Node3D = null
var load_r := 3
var keep_r := 4
var unload_r := 5
var grass_base := 220
var trees_base := 6
var rocks_base := 5
var grass_enabled := true
var use_threads := true
var frozen := false

var chunks: Dictionary = {}          # Vector2i -> Dictionary
var queue: Array[Vector2i] = []
var in_flight: Dictionary = {}       # Vector2i -> task id (worker) or 0
var task_results: Dictionary = {}    # Vector2i -> Dictionary (written by the worker)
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


func _ready() -> void:
    use_threads = not OS.has_feature("web") and OS.get_environment("EA_NO_THREADS") != "1"
    var q := Settings.get_quality()
    apply_config(int(q["load"]), int(q["keep"]), int(q["unload"]), int(q["grass"]), int(q["trees"]), int(q["rocks"]))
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


func apply_config(p_load: int, p_keep: int, p_unload: int, p_grass: int, p_trees: int, p_rocks: int) -> void:
    load_r = p_load
    keep_r = p_keep
    unload_r = p_unload
    grass_base = p_grass
    trees_base = p_trees
    rocks_base = p_rocks
    grass_enabled = p_grass > 0


## Quality switch: new radii and counts. Loaded chunks are rebuilt over the next frames.
func apply_quality() -> void:
    var q := Settings.get_quality()
    var changed := int(q["load"]) != load_r or int(q["grass"]) != grass_base or int(q["trees"]) != trees_base
    apply_config(int(q["load"]), int(q["keep"]), int(q["unload"]), int(q["grass"]), int(q["trees"]), int(q["rocks"]))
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


## Call every frame (main). Builds the chunks around `pos`.
func update_streaming(pos: Vector3, force: bool = false) -> void:
    builds_last_frame = 0
    var ck := chunk_at(pos)
    var center_changed := ck != _last_center
    if not force and not center_changed and queue.is_empty() and in_flight.is_empty():
        return
    _last_center = ck
    _started = true
    # 1. Queue missing chunks inside the load radius, nearest first.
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
        # 2. Unload chunks beyond the unload radius.
        for k in chunks.keys():
            if cheb(k, ck) > unload_r:
                _free_chunk(k)
        for k in in_flight.keys():
            if cheb(k, ck) > unload_r + 1:
                in_flight.erase(k)
                queue.erase(k)
    # 3. Start builds (threaded) within the per-frame budget.
    var t0 := Time.get_ticks_usec()
    while queue.size() > 0 and in_flight.size() < MAX_TASKS:
        if builds_last_frame > 0 and float(Time.get_ticks_usec() - t0) / 1000.0 > BUILD_BUDGET_MS:
            break
        var k2: Vector2i = queue.pop_front()
        if chunks.has(k2) or in_flight.has(k2):
            continue
        if use_threads:
            var tid := WorkerThreadPool.add_task(_build_job.bind(k2, trees_base, rocks_base, grass_base), false, "chunk_build")
            in_flight[k2] = tid
        else:
            # Web build (no worker threads): build on the main thread within the 4 ms budget.
            in_flight[k2] = 0
            task_results[k2] = _build_job_data(k2, trees_base, rocks_base, grass_base)
            _collect(k2)
        builds_last_frame += 1
    # 4. Collect finished worker tasks. At most 2 chunks are finalized per frame so the
    # main thread never does a big burst of node creation.
    var collected := 0
    for k3 in in_flight.keys():
        if collected >= 2:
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
    # 5. Apply LOD / grass visibility to loaded chunks near the hero.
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


func _build_job(k: Vector2i, trees: int, rocks: int, grass: int) -> void:
    task_results[k] = _build_job_data(k, trees, rocks, grass)


## Pure computation, safe on a worker thread: deterministic decor transforms for one chunk.
func _build_job_data(k: Vector2i, trees: int, rocks: int, grass: int) -> Dictionary:
    var t0 := Time.get_ticks_usec()
    var rng := RandomNumberGenerator.new()
    rng.seed = int(k.x) * 73856093 + int(k.y) * 19349663 + 7
    var tree_xf: Array = []
    for i in trees:
        var pos := Vector3(rng.randf_range(-28.0, 28.0), 0.0, rng.randf_range(-28.0, 28.0))
        var s := rng.randf_range(0.85, 1.35)
        var b := Basis.from_euler(Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)).scaled(Vector3(s, s, s))
        tree_xf.append(Transform3D(b, pos))
    var rock_xf: Array = []
    for i in rocks:
        var pos := Vector3(rng.randf_range(-29.0, 29.0), -0.18 * rng.randf_range(0.5, 1.0), rng.randf_range(-29.0, 29.0))
        var s := rng.randf_range(0.35, 1.0)
        var b := Basis.from_euler(Vector3(rng.randf_range(-0.2, 0.2), rng.randf_range(0.0, TAU), rng.randf_range(-0.2, 0.2))).scaled(Vector3(s * 1.15, s * 0.8, s))
        rock_xf.append(Transform3D(b, pos))
    var grass_xf: Array = []
    for i in grass:
        var gx := rng.randf_range(-30.0, 30.0)
        var gz := rng.randf_range(-30.0, 30.0)
        var s := rng.randf_range(0.75, 1.35)
        var b := Basis.from_euler(Vector3(0.0, rng.randf_range(0.0, TAU), 0.0)).scaled(Vector3(s, s, s))
        grass_xf.append(Transform3D(b, Vector3(gx, 0.0, gz)))
    var ms := float(Time.get_ticks_usec() - t0) / 1000.0
    return {"trees": tree_xf, "rocks": rock_xf, "grass": grass_xf, "ms": ms}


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
    ground.mesh = Art.ground_mesh(0)
    ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    root.add_child(ground)
    var body := StaticBody3D.new()
    body.name = "Body"
    body.collision_layer = 1
    body.collision_mask = 0
    var cs := CollisionShape3D.new()
    cs.name = "Shape"
    cs.shape = _shape
    body.add_child(cs)
    root.add_child(body)
    var trees := _make_multimesh("Trees", Art.tree_mesh(), data["trees"])
    if trees != null:
        root.add_child(trees)
    var rocks := _make_multimesh("Rocks", Art.rock_mesh(), data["rocks"])
    if rocks != null:
        root.add_child(rocks)
    var grass := _make_multimesh("Grass", Art.grass_mesh(), data["grass"])
    if grass != null:
        grass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        root.add_child(grass)
    chunks[k] = {"node": root, "ground": ground, "body": body, "shape": cs, "grass": grass, "lod": 0, "grass_count": (data["grass"] as Array).size()}
    built_total += 1
    _update_chunk_view(k, cheb(k, _last_center))
    _debug_dirty = true
    Log.info("STREAM", "chunk %d,%d built in %.2f ms (%d trees, %d rocks, %d grass)" % [k.x, k.y, ms, (data["trees"] as Array).size(), (data["rocks"] as Array).size(), (data["grass"] as Array).size()])


func _make_multimesh(node_name: String, mesh: Mesh, xforms: Array) -> MultiMeshInstance3D:
    if xforms.is_empty():
        return null
    var mm := MultiMesh.new()
    mm.transform_format = MultiMesh.TRANSFORM_3D
    mm.mesh = mesh
    mm.instance_count = xforms.size()
    # one buffer upload instead of one call per instance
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
    var far := dist > FAR_LOD_DIST
    var want_lod := 1 if far else 0
    if int(c["lod"]) != want_lod:
        c["lod"] = want_lod
        (c["ground"] as MeshInstance3D).mesh = Art.ground_mesh(want_lod)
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


## Frees every chunk and queues a fresh build around the hero (quality change, debug `chunk reload`).
func reload_all() -> void:
    for k in chunks.keys():
        _free_chunk(k)
    queue.clear()
    for k in in_flight.keys():
        in_flight.erase(k)
    task_results.clear()
    _last_center = Vector2i(-999, -999)
    if hero != null and is_instance_valid(hero):
        update_streaming(hero.global_position, true)


## Frees and rebuilds the nearest chunks once (debug `chunk reload`).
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
