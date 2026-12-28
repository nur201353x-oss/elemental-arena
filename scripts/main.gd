extends Node
## Aeloria: Fourfold Tides - main controller (M1).
## Title -> play flow, world, hero, camera, chunk streaming, UI screens, debug hooks, autosave.

const SPAWN := Vector3(32.0, 0.3, 32.0)

var world: World
var streamer: ChunkStreamer
var hero: Hero
var camera_rig: CameraRig
var ui: UiRoot
var state: String = "title"     # title, playing, paused
var started: bool = false
var autosave_interval: float = 60.0
var stream_deadline_ms: float = 0.0

var _explore_t: float = 0.0
var _autosave_t: float = 0.0
var _paused_tree: bool = false
var _starwell: Node3D = null


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    InputSetup.ensure()
    Log.boot(GameState.VERSION, GameState.COMMIT, Settings.quality_id())
    Log.info("BOOT", "actions_ok=%s data_checks=%d" % [str(InputSetup.all_actions_registered()), GameState.verified_checks])

    world = World.new()
    world.name = "World"
    world.process_mode = Node.PROCESS_MODE_PAUSABLE
    add_child(world)

    hero = Hero.new()
    hero.name = "Hero"
    hero.process_mode = Node.PROCESS_MODE_PAUSABLE
    add_child(hero)
    hero.respawn(SPAWN)

    camera_rig = CameraRig.new()
    camera_rig.name = "CameraRig"
    camera_rig.process_mode = Node.PROCESS_MODE_PAUSABLE
    add_child(camera_rig)
    camera_rig.attach(hero)
    hero.set_camera(camera_rig)

    streamer = ChunkStreamer.new()
    streamer.name = "ChunkStreamer"
    streamer.hero = hero
    streamer.process_mode = Node.PROCESS_MODE_PAUSABLE
    add_child(streamer)
    streamer.update_streaming(hero.global_position, true)

    _build_starwell()

    ui = UiRoot.new()
    ui.name = "Ui"
    add_child(ui)
    ui.setup(self)
    ui.hud.hero = hero
    ui.hud.camera_rig = camera_rig
    ui.full_map.hero = hero

    DebugTools.game = self
    Settings.quality_changed.connect(_on_quality_changed)
    Settings.changed.connect(_on_setting_changed)
    _apply_quality_all()
    _mark_explored(true)
    _enter_title()


func _build_starwell() -> void:
    # Starwell Fountain, the town hub landmark at world (0, 0). Toon-shaded, shared materials.
    _starwell = Node3D.new()
    _starwell.name = "StarwellFountain"
    add_child(_starwell)
    var stone := Art.toon(Color("#C9CEDC"), 0.0, 0.0, 0.3)
    var water := Art.toon(Color("#5CC8FF"), 0.0, 0.0, 0.6)
    var gold := Art.toon(Color("#FFE07A"), 0.0, 0.0, 0.5)
    var basin := MeshInstance3D.new()
    var bm := CylinderMesh.new()
    bm.top_radius = 2.6
    bm.bottom_radius = 2.9
    bm.height = 0.7
    bm.radial_segments = 14
    bm.rings = 1
    basin.mesh = bm
    basin.material_override = stone
    basin.position = Vector3(0, 0.35, 0)
    _starwell.add_child(basin)
    var pool := MeshInstance3D.new()
    var pm := CylinderMesh.new()
    pm.top_radius = 2.25
    pm.bottom_radius = 2.25
    pm.height = 0.12
    pm.radial_segments = 14
    pm.rings = 1
    pool.mesh = pm
    pool.material_override = water
    pool.position = Vector3(0, 0.72, 0)
    _starwell.add_child(pool)
    var pillar := MeshInstance3D.new()
    var cm := CylinderMesh.new()
    cm.top_radius = 0.28
    cm.bottom_radius = 0.5
    cm.height = 2.4
    cm.radial_segments = 8
    cm.rings = 1
    pillar.mesh = cm
    pillar.material_override = stone
    pillar.position = Vector3(0, 1.6, 0)
    _starwell.add_child(pillar)
    var bowl := MeshInstance3D.new()
    var bm2 := SphereMesh.new()
    bm2.radius = 0.75
    bm2.height = 0.85
    bm2.radial_segments = 10
    bm2.rings = 5
    bowl.mesh = bm2
    bowl.material_override = gold
    bowl.position = Vector3(0, 2.95, 0)
    _starwell.add_child(bowl)
    Log.info("WORLD", "Starwell Fountain landmark placed at Solmere centre")


# ------------------------------------------------------------------ flow

func _enter_title() -> void:
    state = "title"
    started = false
    hero.enabled = false
    hero.respawn(SPAWN)
    hero.facing_yaw = 0.0
    hero.model.rotation.y = 0.0
    camera_rig.attach(hero)
    camera_rig.set_orbit(true)
    camera_rig.orbit_center = hero.global_position + Vector3(0, 1.1, 0)
    camera_rig.orbit_radius = 8.5
    camera_rig.orbit_side_offset = 3.0
    get_tree().paused = false
    ui.show_title()


func start_new_adventure() -> void:
    get_tree().paused = false
    GameState.reset()
    GameState.zone = "solmere"
    _begin_play(SPAWN, 180.0)
    GameState.mark_started()
    Log.info("WORLD", "new adventure started in Solmere at %s" % str(SPAWN))


func continue_game() -> void:
    get_tree().paused = false
    GameState.reload()
    var p := GameState.pos
    p.x = clampf(p.x, -500.0, 500.0)
    p.z = clampf(p.z, -500.0, 500.0)
    p.y = 0.3
    _begin_play(p, 180.0)
    Log.info("SAVE", "continued from %s in %s" % [str(p), GameState.zone])


func _begin_play(pos: Vector3, yaw: float) -> void:
    state = "playing"
    started = true
    hero.enabled = true
    hero.respawn(pos)
    hero.touch_move = Vector2.ZERO
    hero.touch_sprint = false
    camera_rig.attach(hero)
    camera_rig.set_orbit(false)
    camera_rig.target_yaw = yaw
    camera_rig.target_pitch = camera_rig.DEFAULT_PITCH
    camera_rig.snap()
    streamer.update_streaming(hero.global_position, true)
    _mark_explored(true)
    ui.show_hud()


func pause_game() -> void:
    if state != "playing":
        return
    state = "paused"
    get_tree().paused = true
    ui.open_pause()
    Log.info("UI", "game paused at %s" % str(hero.global_position))


func resume_game() -> void:
    if state != "paused":
        return
    get_tree().paused = false
    state = "playing"
    ui.show_hud()
    Log.info("UI", "game resumed")


func return_to_title() -> void:
    GameState.save_state(hero.global_position)
    _enter_title()


func quit_game() -> void:
    if started:
        GameState.save_state(hero.global_position)
    Log.info("BOOT", "quit requested")
    get_tree().quit()


func save_game() -> void:
    GameState.save_state(hero.global_position)
    Log.info("SAVE", "game saved at %s" % str(hero.global_position))


func load_game() -> void:
    Save.load_file()
    GameState.reload()
    var p := GameState.pos
    p.x = clampf(p.x, -500.0, 500.0)
    p.z = clampf(p.z, -500.0, 500.0)
    p.y = 0.3
    if state != "playing":
        _begin_play(p, 180.0)
    else:
        hero.respawn(p)
        camera_rig.snap()
        streamer.update_streaming(hero.global_position, true)
    Log.info("SAVE", "game loaded at %s" % str(p))


# ------------------------------------------------------------------ frame

func _process(delta: float) -> void:
    DebugTools.record_frame(delta)
    if state == "title":
        streamer.update_streaming(hero.global_position)
        return
    if state == "paused":
        streamer.update_streaming(hero.global_position)
        return
    GameState.play_time += delta
    streamer.update_streaming(hero.global_position)
    _explore_t += delta
    if _explore_t >= 0.5:
        _explore_t = 0.0
        _mark_explored(false)
    _autosave_t += delta
    if _autosave_t >= autosave_interval:
        _autosave_t = 0.0
        GameState.save_state(hero.global_position)
        Log.info("SAVE", "autosave")


func _mark_explored(force: bool) -> void:
    var ck := streamer.chunk_at(hero.global_position)
    for dz in range(-2, 3):
        for dx in range(-2, 3):
            var k := Vector2i(ck.x + dx, ck.y + dz)
            if streamer.inside_world(k) and not GameState.explored_chunks.has(k):
                GameState.explored_chunks[k] = true
                if force and ui != null and ui.full_map != null:
                    ui.full_map.canvas.queue_redraw()


func _input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and not event.echo:
        if event.is_action_pressed("pause"):
            if ui.settings_menu.visible:
                ui.settings_menu.close_menu()
            elif ui.full_map.visible:
                ui.full_map.close_map()
            elif ui.info_panel.visible:
                ui.info_panel.close_panel()
            elif state == "playing":
                pause_game()
            elif state == "paused":
                resume_game()
            get_viewport().set_input_as_handled()
        elif event.is_action_pressed("map") and state == "playing":
            ui.open_map()
            get_viewport().set_input_as_handled()
        elif event.is_action_pressed("toggle_fps"):
            Settings.set_value("graphics/fps_counter", not bool(Settings.get_value("graphics/fps_counter")))
        elif event.is_action_pressed("toggle_quality"):
            Settings.cycle_quality()


func _on_quality_changed() -> void:
    _apply_quality_all()


func _on_setting_changed(key: String) -> void:
    if key == "graphics/shadows":
        world.apply_quality()
    elif key == "graphics/resolution_scale":
        Settings.apply_engine(get_viewport())


func _apply_quality_all() -> void:
    Settings.apply_engine(get_viewport())
    world.apply_quality()
    streamer.apply_quality()


# ------------------------------------------------------------------ hooks used by UI, HUD and debug tools

func on_camera_drag(rel: Vector2) -> void:
    if camera_rig != null:
        camera_rig.add_look(rel)


func current_palette() -> Dictionary:
    return world.palette if world != null else World.PALETTES["town"]


func teleport_hero(p: Vector3) -> void:
    var keep := p
    keep.x = clampf(keep.x, -508.0, 508.0)
    keep.z = clampf(keep.z, -508.0, 508.0)
    keep.y = Terrain.height_at(keep.x, keep.z) + 2.0
    hero.respawn(keep)
    for i in 5:
        hero.move_and_slide()
    hero.last_safe = hero.global_position
    if state == "playing":
        camera_rig.snap()
        if streamer != null:
            streamer.update_streaming(hero.global_position, true)
        _mark_explored(true)
    Log.info("DEBUG", "hero teleported to %s" % str(keep))


func set_god(v: bool) -> void:
    hero.god_mode = v
    if v:
        GameState.hp = GameState.MAX_HP


func set_fly(v: bool) -> void:
    hero.fly_mode = v
    hero.velocity = Vector3.ZERO
    if not v:
        hero.respawn(Vector3(hero.global_position.x, 0.3, hero.global_position.z))


func set_freeze_ai(_v: bool) -> void:
    pass


func refill_stamina() -> void:
    GameState.stamina = GameState.MAX_STAMINA


func apply_time(hours: float) -> void:
    world.apply_time(hours)


func apply_weather(w: String) -> void:
    Log.info("WORLD", "weather set to %s (zone weather arrives in M3)" % w)


func save_state_now() -> void:
    save_game()


func chunk_command(arg: String) -> String:
    match arg:
        "here":
            var k := streamer.chunk_at(hero.global_position)
            return "chunk %d,%d centre %s loaded=%s" % [k.x, k.y, str(streamer.chunk_center(k)), str(streamer.chunks.has(k))]
        "stats":
            var s := streamer.stats()
            return "loaded=%d queue=%d in_flight=%d threads=%s built=%d unloaded=%d max_build_ms=%.2f" % [int(s["loaded"]), int(s["queue"]), int(s["in_flight"]), str(s["threads"]), int(s["built_total"]), int(s["unloaded_total"]), float(s["max_build_ms"])]
        "reload":
            var n := streamer.reload_near(hero.global_position)
            return "rebuilt %d nearest chunks" % n
        _:
            return "usage: chunk <here|stats|reload>"


func set_debug_draw(v: bool) -> void:
    streamer.set_debug_draw(v)


func kill_all_enemies() -> String:
    return "killall: no enemies yet (M4)"


func debug_stats() -> Dictionary:
    return {
        "chunks": streamer.loaded_count(),
        "queued": streamer.queued_count(),
        "hero_pos": hero.global_position,
        "hero_state": hero.get_state() + ("/fly" if hero.fly_mode else ""),
        "enemies": 0,
        "particles": 0,
    }


## Extra invariant checks for the world and the hero (Book 7.5).
func check_invariants_extra() -> int:
    var errs := 0
    if hero != null and is_instance_valid(hero):
        if hero.global_position.y < -3.0 and not DebugTools.nofall and not hero.fly_mode:
            errs += 1
            Log.error("DEBUG", "INVARIANT hero under the world at %s, respawning" % str(hero.global_position))
            hero.respawn(hero.last_safe)
        if absf(hero.global_position.x) > 600.0 or absf(hero.global_position.z) > 600.0:
            errs += 1
            Log.error("DEBUG", "INVARIANT hero outside world bounds at %s" % str(hero.global_position))
            hero.respawn(hero.last_safe)
    if streamer != null:
        var missing := streamer.missing_collision_count()
        if missing > 0:
            errs += 1
            Log.error("DEBUG", "INVARIANT %d loaded chunk(s) without collision shape" % missing)
    return errs
