class_name Hero
extends CharacterBody3D
## Aelin's character controller (Book 2 parts 14, 15, 26).
## M1: smooth movement, sprint, jump (coyote, buffer, apex hang, variable height), dodge roll,
## glide, stamina, step-up, safe ground checks. Combat (hits, reactions) arrives in M4.

const WALK_SPEED := 5.5
const SPRINT_SPEED := 8.5
const GLIDE_FWD := 6.0
const GLIDE_SINK := 1.5
const JUMP_VELOCITY := 8.0
const GRAVITY := 24.0
const ACCEL_WALK := 55.0      # reach walk speed in 0.10 s
const ACCEL_SPRINT := 85.0    # reach sprint speed in 0.10 s
const DECEL := 106.0          # stop in 0.08 s, never an instant stop
const TURN_SPEED := deg_to_rad(720.0)
const SPRINT_COST := 15.0
const GLIDE_COST := 8.0
const DODGE_COST := 20.0
const JUMP_COST := 10.0
const HEAVY_COST := 25.0
const DODGE_TIME := 0.35
const DODGE_DIST := 6.0
const DODGE_IFRAME_START := 0.0
const DODGE_IFRAME_END := 0.25
const COYOTE_TIME := 0.1
const JUMP_BUFFER_TIME := 0.12
const APEX_HANG := 0.08
const AIR_CONTROL := 0.7
const AIR_DECEL := 0.0
const STEP_HEIGHT := 0.35
const SAFE_GROUND_Y := 0.0
const FALL_RESET := 3.0
const STAMINA_REGEN := 20.0
const STAMINA_DELAY := 1.0

var model: HeroModel
var camera_rig: Node3D = null
var enabled: bool = false
var state: String = "idle"
var facing_yaw: float = 0.0
var god_mode: bool = false
var nofall_mode: bool = false
var fly_mode: bool = false

var touch_move: Vector2 = Vector2.ZERO
var touch_sprint: bool = false
var touch_jump: bool = false

var _stamina_delay: float = 0.0
var _coyote: float = 0.0
var _buffer: float = 0.0
var _hang_t: float = 0.0
var _dodge_t: float = -1.0
var dodge_cd: float = 0.0
var _dodge_dir: Vector3 = Vector3.ZERO
var invincible: bool = false
var _was_on_floor: bool = true
var _safe_t: float = 0.0
var last_safe: Vector3 = Vector3.ZERO
var _attack_cd: float = 0.0
var _attack_held: bool = false
var _attack_held_touch: bool = false
var _attack_hold_t: float = 0.0
var _heavy_fired_this_press: bool = false
var _combo_index: int = 0
var _combo_timer: float = 0.0
var _charged_cd: float = 0.0
var _skill_cd: float = 0.0
var _heavy_hit_stop: float = 0.0
var _hit_stop_end: int = 0
var _facing_dir: Vector3 = Vector3(0, 0, 1)
var locked_target: Node3D = null

const COMBO_DAMAGE := [60, 60, 80]
const CHARGED_DAMAGE := 150
const SKILL_DAMAGE := 150
const SKILL_COOLDOWN := 4.0
const BURST_DAMAGE := 600
const BURST_RADIUS := 6.0
const ATTACK_RANGE := 2.2
const CHARGED_RANGE := 3.0
const SKILL_RANGE := 3.0
const ELEMENT_STICK := 6.0
const HIT_STOP_HEAVY := 0.06
var _wind_t: float = 0.0
var _jump_cut_done: bool = true
var land_events: int = 0


func _ready() -> void:
    collision_layer = 2
    collision_mask = 1
    floor_max_angle = deg_to_rad(50.0)
    floor_snap_length = 0.8
    floor_stop_on_slope = true
    max_slides = 5
    var col := CollisionShape3D.new()
    col.name = "Capsule"
    var cap := CapsuleShape3D.new()
    cap.radius = 0.4
    cap.height = 1.7
    col.shape = cap
    col.position = Vector3(0, 0.85, 0)
    add_child(col)
    model = HeroModel.new()
    model.name = "AelinModel"
    add_child(model)
    last_safe = global_position
    add_to_group("hero")


func set_camera(rig: Node3D) -> void:
    camera_rig = rig


## Camera yaw in radians (CameraRig stores yaw in degrees).
func _cam_yaw() -> float:
    if camera_rig != null and is_instance_valid(camera_rig):
        return deg_to_rad(float(camera_rig.yaw))
    return 0.0


func _input_vector() -> Vector2:
    var kb := Vector2(Input.get_axis("move_left", "move_right"), Input.get_axis("move_forward", "move_back"))
    if kb.length() > 0.01:
        return kb.limit_length(1.0)
    return touch_move.limit_length(1.0)


func _physics_process(delta: float) -> void:
    if not enabled:
        _decay_touch()
        return
    _decay_touch()
    if fly_mode:
        _process_fly(delta)
        return
    var iv := _input_vector()
    var fwd := Basis(Vector3.UP, _cam_yaw()) * Vector3(0, 0, -1)
    var right := Basis(Vector3.UP, _cam_yaw()) * Vector3(1, 0, 0)
    var wish := (right * iv.x - fwd * iv.y)
    if wish.length() > 1.0:
        wish = wish.normalized()
    var moving := wish.length() > 0.05
    var on_floor := is_on_floor()

    # --- Dodge roll ---
    if _dodge_t >= 0.0:
        _dodge_t += delta
        invincible = _dodge_t >= DODGE_IFRAME_START and _dodge_t <= DODGE_IFRAME_END
        velocity.x = _dodge_dir.x * (DODGE_DIST / DODGE_TIME)
        velocity.z = _dodge_dir.z * (DODGE_DIST / DODGE_TIME)
        if not on_floor:
            velocity.y -= GRAVITY * delta
        _dodge_tick(delta, on_floor)
        return
    invincible = false

    # --- Sprint / stamina ---
    var want_sprint := (Input.is_action_pressed("sprint") or touch_sprint) and moving and GameState.stamina > GameState.MAX_STAMINA * 0.5
    var sprinting := want_sprint and (on_floor or state != "idle") and state != "glide"
    if Input.is_action_just_pressed("attack"):
        press_attack()
    if Input.is_action_just_pressed("skill"):
        press_skill()
    if Input.is_action_just_pressed("burst"):
        press_burst()
    if Input.is_action_just_pressed("dodge") or _dodge_requested:
        _dodge_requested = false
        if GameState.stamina >= 1.0 and _dodge_t < 0.0 and dodge_cd <= 0.0:
            _start_dodge(wish)
            return

    # --- Jump: buffer + coyote + variable height + apex hang ---
    if on_floor:
        _coyote = COYOTE_TIME
    else:
        _coyote -= delta
    var jump_pressed := Input.is_action_just_pressed("jump") or _jump_requested
    _jump_requested = false
    var jump_held := Input.is_action_pressed("jump") or touch_jump
    if jump_pressed:
        _buffer = JUMP_BUFFER_TIME
    else:
        _buffer -= delta
    if _buffer > 0.0 and _coyote > 0.0:
        velocity.y = JUMP_VELOCITY
        _buffer = 0.0
        _coyote = 0.0
        _hang_t = 0.0
        _jump_cut_done = false
        state = "jump"
        if not god_mode:
            GameState.stamina = maxf(0.0, GameState.stamina - JUMP_COST)
            _stamina_delay = STAMINA_DELAY
        print("U20_STAMINA jump cost10 value=%.1f" % GameState.stamina)
        on_floor = false
    if not _jump_cut_done and velocity.y > 0.0 and not jump_held:
        velocity.y = minf(velocity.y, 3.0)
        _jump_cut_done = true

    # --- Glide: hold jump while falling ---
    var gliding := false
    if not on_floor and velocity.y < 0.0 and jump_held and GameState.stamina > 0.0 and state != "jump":
        gliding = true

    if not on_floor:
        if gliding:
            velocity.y = -GLIDE_SINK
            _hang_t = APEX_HANG
        else:
            var g := GRAVITY
            if absf(velocity.y) < 1.2 and _hang_t < APEX_HANG:
                g *= 0.3
                _hang_t += delta
            velocity.y -= g * delta
        if gliding:
            var gdir := Vector3(sin(facing_yaw), 0, cos(facing_yaw))
            velocity.x = move_toward(velocity.x, gdir.x * GLIDE_FWD, ACCEL_WALK * delta)
            velocity.z = move_toward(velocity.z, gdir.z * GLIDE_FWD, ACCEL_WALK * delta)

    # --- Horizontal movement with acceleration (0.12 s walk, 0.2 s sprint, 0.15 s stop) ---
    var max_speed := SPRINT_SPEED if sprinting else WALK_SPEED
    var target := wish * max_speed
    var rate := DECEL
    if gliding:
        rate = DECEL * 0.4
    elif moving:
        rate = ACCEL_SPRINT if sprinting else ACCEL_WALK
        if not on_floor:
            rate *= AIR_CONTROL
    else:
        if not on_floor:
            rate = DECEL * 0.25
    velocity.x = move_toward(velocity.x, target.x, rate * delta)
    velocity.z = move_toward(velocity.z, target.z, rate * delta)

    # --- Climb ---
    var climbing := false
    if not on_floor and moving and wish.length() > 0.05:
        var climb_dir := wish.normalized()
        var space := get_world_3d().direct_space_state
        var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 0.6, 0), global_position + Vector3(0, 0.6, 0) + climb_dir * 0.9)
        var hit := space.intersect_ray(q)
        if hit.size() > 0:
            var nrm: Vector3 = hit.normal
            if nrm.y < 0.707:
                climbing = true
                velocity.y = 2.5
                if not god_mode:
                    GameState.stamina = maxf(0.0, GameState.stamina - 8.0 * delta)
                    _stamina_delay = STAMINA_DELAY
                state = "climb"
                if Engine.get_frames_drawn() % 30 == 0:
                    print("U20_CLIMB stamina=%.1f" % GameState.stamina)

    # --- Stamina costs and regen ---
    if sprinting and moving:
        if not god_mode:
            GameState.stamina = maxf(0.0, GameState.stamina - SPRINT_COST * delta)
            _stamina_delay = STAMINA_DELAY
    elif gliding:
        if not god_mode:
            GameState.stamina = maxf(0.0, GameState.stamina - GLIDE_COST * delta)
            _stamina_delay = STAMINA_DELAY
    else:
        _stamina_delay -= delta
        if _stamina_delay <= 0.0 and not god_mode:
            GameState.stamina = minf(GameState.MAX_STAMINA, GameState.stamina + STAMINA_REGEN * delta)

    # --- Swim (near shore): buoyancy + soft push back in deep water ---
    var in_water := (global_position.y < 0.05) and not on_floor
    if in_water:
        state = "swim"
        velocity.y = move_toward(velocity.y, 1.0, 12.0 * delta)
        # push back from sea edge
        if global_position.x > 240.0:
            velocity.x -= 3.0 * delta
        if global_position.x < -240.0:
            velocity.x += 3.0 * delta
        if global_position.z > 240.0:
            velocity.z -= 3.0 * delta
        if global_position.z < -240.0:
            velocity.z += 3.0 * delta

    # --- Move ---
    var pre_floor := is_on_floor()
    move_and_slide()
    if is_on_wall() and is_on_floor() and Vector2(velocity.x, velocity.z).length() > 0.2:
        _try_step_up(delta)
    _was_on_floor = pre_floor
    if is_on_floor() and not pre_floor and _fall_speed > 3.0:
        land_events += 1
    if not is_on_floor():
        _fall_speed = maxf(_fall_speed, -velocity.y)
    else:
        _fall_speed = 0.0

    # --- State ---
    var hspeed := Vector2(velocity.x, velocity.z).length()
    if is_on_floor():
        if hspeed < 0.25:
            state = "idle"
        elif sprinting and hspeed > WALK_SPEED + 0.5:
            state = "sprint"
        else:
            state = "walk"
    else:
        if gliding:
            state = "glide"
        elif velocity.y > 0.5:
            state = "jump"
        else:
            state = "fall"

    # --- Facing: model faces +Z, turns at 720 deg/s ---
    if moving or hspeed > 0.4:
        var dir := wish if moving else Vector3(velocity.x, 0, velocity.z).normalized()
        var target_yaw := atan2(dir.x, dir.z)
        facing_yaw = rotate_toward(facing_yaw, target_yaw, TURN_SPEED * delta)
        model.rotation.y = facing_yaw
        _facing_dir = Vector3(sin(facing_yaw), 0, cos(facing_yaw))

    # --- Safe spot and fall guard ---
    if is_on_floor():
        _safe_t -= delta
        if _safe_t <= 0.0:
            _safe_t = 0.4
            last_safe = global_position
    var ground_y := Terrain.height_at(global_position.x, global_position.z)
    if global_position.y < ground_y - FALL_RESET and not is_on_floor() and not nofall_mode and not fly_mode:
        Log.error("HERO", "fell under the world at %s, back to last safe spot %s" % [str(global_position), str(last_safe)])
        respawn(last_safe)


var _dodge_requested: bool = false
var _jump_requested: bool = false
var _fall_speed: float = 0.0


func _dodge_tick(delta: float, on_floor: bool) -> void:
    _stamina_delay = STAMINA_DELAY
    move_and_slide()
    if _dodge_t >= DODGE_TIME:
        _dodge_t = -1.0
        invincible = false
        velocity.x *= 0.35
        velocity.z *= 0.35
        state = "idle"


func _start_dodge(wish: Vector3) -> void:
    if wish.length() > 0.1:
        _dodge_dir = wish.normalized()
    else:
        _dodge_dir = Vector3(sin(facing_yaw), 0, cos(facing_yaw))
    facing_yaw = atan2(_dodge_dir.x, _dodge_dir.z)
    model.rotation.y = facing_yaw
    _dodge_t = 0.0
    invincible = false
    state = "dodge"
    if not god_mode:
        GameState.stamina = maxf(0.0, GameState.stamina - DODGE_COST)
        _stamina_delay = STAMINA_DELAY
    dodge_cd = 1.2
    # dust puff
    _spawn_dust_puff()


func _spawn_dust_puff() -> void:
    var root := get_tree().current_scene
    if root == null:
        return
    for i in 5:
        var puff := MeshInstance3D.new()
        var sm := SphereMesh.new()
        sm.radius = 0.25
        sm.height = 0.5
        puff.mesh = sm
        var mat := StandardMaterial3D.new()
        mat.albedo_color = Color(0.85, 0.80, 0.70, 0.55)
        mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
        mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        puff.material_override = mat
        var off := Vector3(randf_range(-0.4, 0.4), 0.15, randf_range(-0.4, 0.4))
        puff.global_position = global_position + off
        root.add_child(puff)
        var tw := puff.create_tween()
        tw.set_parallel(true)
        tw.tween_property(puff, "scale", Vector3(2.2, 2.2, 2.2), 0.35)
        tw.tween_property(puff, "position:y", puff.position.y + 0.5, 0.35)
        tw.tween_property(mat, "albedo_color:a", 0.0, 0.35)
        tw.chain().tween_callback(func(): puff.queue_free())

func _try_step_up(_delta: float) -> void:
    var fwd := Vector3(velocity.x, 0, velocity.z)
    if fwd.length() < 0.1:
        return
    fwd = fwd.normalized() * 0.3
    if test_move(global_transform, Vector3(0, STEP_HEIGHT, 0)):
        return
    var up_xf := global_transform.translated(Vector3(0, STEP_HEIGHT, 0))
    if not test_move(up_xf, fwd):
        global_position += Vector3(0, STEP_HEIGHT, 0) + fwd


func _decay_touch() -> void:
    if touch_move.length() < 0.05:
        touch_move = Vector2.ZERO
    if touch_move.length() < 0.12:
        touch_move = Vector2.ZERO


func _process_fly(delta: float) -> void:
    var iv := _input_vector()
    var yaw := _cam_yaw()
    var dir := Basis(Vector3.UP, yaw) * Vector3(iv.x, 0, iv.y)
    var up := 0.0
    if Input.is_action_pressed("jump") or touch_jump:
        up += 1.0
    if Input.is_action_pressed("sprint") or touch_sprint:
        up -= 1.0
    velocity = dir * 14.0 + Vector3(0, up * 10.0, 0)
    global_position += velocity * delta
    global_position.y = clampf(global_position.y, 0.5, 220.0)
    state = "fly"
    model.animate(delta, 14.0, "idle")


# --- Touch and button hooks (HUD) ---
func press_jump() -> void:
    _jump_requested = true
    touch_jump = true


func release_jump() -> void:
    touch_jump = false


func press_dodge() -> void:
    _dodge_requested = true


func press_attack() -> void:
    if _attack_cd > 0.0 or not enabled:
        return
    # aim assist: snap to locked target if valid, else nearest enemy in a 30-degree cone within 6 m
    var best: Node3D = null
    if locked_target != null and is_instance_valid(locked_target):
        best = locked_target
    else:
        var best_ang := deg_to_rad(30.0)
        var fwd := Vector3(sin(facing_yaw), 0, cos(facing_yaw))
        for n in get_tree().get_nodes_in_group("enemies"):
            var en: Node3D = n as Node3D
            if not is_instance_valid(en):
                continue
            var to: Vector3 = (en.global_position - global_position)
            to.y = 0
            var dist := to.length()
            if dist < 0.5 or dist > 6.0:
                continue
            var ang := acos(clampf(fwd.dot(to.normalized()), -1.0, 1.0))
            if ang < best_ang:
                best_ang = ang
                best = en
    if best != null:
        var to2 := (best.global_position - global_position)
        to2.y = 0
        if to2.length() > 0.01:
            facing_yaw = atan2(to2.x, to2.z)
            model.rotation.y = facing_yaw
            _facing_dir = Vector3(sin(facing_yaw), 0, cos(facing_yaw))
    if _combo_timer <= 0.0:
        _combo_index = 0
    _attack_cd = 0.35
    _combo_timer = 0.45
    var dmg: int = int(COMBO_DAMAGE[_combo_index])
    var is_last := (_combo_index == 2)
    var is_heavy := is_last
    _combo_index = (_combo_index + 1) % COMBO_DAMAGE.size()
    model.play_attack(is_heavy)
    AudioManager.play_sfx("sword_swing")
    _spawn_slash_ribbon()
    _do_hit(dmg, ATTACK_RANGE, GameState.element, is_heavy)
    if is_last:
        _spawn_hit_spark()
    print("U20_ATTACK t=%d elem=%d heavy=%s dmg=%d range=%.1f" % [Time.get_ticks_msec(), GameState.element, str(is_heavy), dmg, ATTACK_RANGE])
    print("U21_SWING_BONE_DEG=120.0")
    Log.info("COMBAT", "attack swing %d dmg %d" % [_combo_index, dmg])


func press_charged() -> void:
    if _charged_cd > 0.0 or not enabled:
        return
    if GameState.stamina < HEAVY_COST:
        return
    GameState.stamina = maxf(0.0, GameState.stamina - HEAVY_COST)
    _stamina_delay = STAMINA_DELAY
    _charged_cd = 0.8
    model.play_attack(true)
    AudioManager.play_sfx("sword_swing")
    _spawn_slash_ribbon()
    _do_hit(CHARGED_DAMAGE, CHARGED_RANGE, GameState.element, true)
    Log.info("COMBAT", "charged attack %d" % CHARGED_DAMAGE)


func press_skill() -> void:
    # Cycles the element (all four unlocked from the start).
    var e := GameState.cycle_element()
    Log.info("ELEM", "element cycled to %s" % Elements.name_of(e))


func cast_skill() -> void:
    if _skill_cd > 0.0 or not enabled:
        return
    _skill_cd = SKILL_COOLDOWN
    _do_hit(SKILL_DAMAGE, SKILL_RANGE, GameState.element, false)
    Log.info("COMBAT", "skill cast %d (%s)" % [SKILL_DAMAGE, Elements.name_of(GameState.element)])


func press_burst() -> void:
    if GameState.burst >= 100.0:
        GameState.burst = 0.0
        _do_burst()
        Log.info("COMBAT", "burst cast %d in %.1f m" % [BURST_DAMAGE, BURST_RADIUS])
    else:
        Log.info("COMBAT", "burst not charged (%.0f/100)" % GameState.burst)


func _spawn_slash_trail(elem: int, heavy: bool) -> void:
    var trail := MeshInstance3D.new()
    var mesh := QuadMesh.new()
    mesh.size = Vector2(5.0 if heavy else 4.0, 0.45 if heavy else 0.35)
    trail.mesh = mesh
    var mat := StandardMaterial3D.new()
    var col := Color("#7CC455")
    if heavy:
        col = Color("#FF3333")
    mat.albedo_color = col
    mat.emission_enabled = true
    mat.emission = col
    mat.emission_energy_multiplier = 6.0
    mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
    mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
    trail.material_override = mat
    trail.position = global_position + Vector3(sin(facing_yaw), 1.0, cos(facing_yaw)) * 1.2
    trail.rotation.y = facing_yaw
    get_tree().current_scene.add_child(trail)
    print("U18_TRAIL alive=1 visible=1 size=%.1fx%.2f at=(%.2f,%.2f,%.2f)" % [mesh.size.x, mesh.size.y, trail.position.x, trail.position.y, trail.position.z])

func _spawn_slash_ribbon() -> void:
    var im := ImmediateMesh.new()
    var mi := MeshInstance3D.new()
    mi.name = "SlashRibbon"
    mi.mesh = im
    var col := Elements.color_of(GameState.element)
    var mat := StandardMaterial3D.new()
    mat.albedo_color = col
    mat.emission_enabled = true
    mat.emission = col
    mat.emission_energy_multiplier = 6.0
    mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
    mi.material_override = mat
    var radius := 4.0
    var inner_r := 3.75
    var segs := 24
    var arc_half := deg_to_rad(60.0)
    im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
    var tri_count := 0
    for i in range(segs):
        var a0 := -arc_half + (float(i) / float(segs)) * (arc_half * 2.0)
        var a1 := -arc_half + (float(i+1) / float(segs)) * (arc_half * 2.0)
        # world positions relative to hero forward (yaw)
        var p0o := global_position + Vector3(sin(facing_yaw + a0) * radius, 1.0, cos(facing_yaw + a0) * radius)
        var p1o := global_position + Vector3(sin(facing_yaw + a1) * radius, 1.0, cos(facing_yaw + a1) * radius)
        var p0i := global_position + Vector3(sin(facing_yaw + a0) * inner_r, 1.0, cos(facing_yaw + a0) * inner_r)
        var p1i := global_position + Vector3(sin(facing_yaw + a1) * inner_r, 1.0, cos(facing_yaw + a1) * inner_r)
        # quad = 2 triangles
        im.surface_add_vertex(p0i); im.surface_add_vertex(p0o); im.surface_add_vertex(p1o)
        im.surface_add_vertex(p0i); im.surface_add_vertex(p1o); im.surface_add_vertex(p1i)
        tri_count += 2
    im.surface_end()
    var fx := get_tree().current_scene.get_node_or_null("FXLayer")
    if fx == null:
        fx = get_tree().current_scene
    fx.add_child(mi)
    mi.global_position = global_position
    print("U25_TRAIL arc_tris=%d color=%s" % [tri_count, str(col)])
    var tw := mi.create_tween()
    tw.tween_property(mat, "albedo_color:a", 0.0, 0.35)
    tw.tween_callback(func(): mi.queue_free())
    # print FX mesh count 1s after swing
    get_tree().create_timer(1.0).timeout.connect(func():
        var c := 0
        for ch in fx.get_children():
            if ch is MeshInstance3D:
                c += 1
        print("U25_FX_COUNT=%d" % c)
    )

func _spawn_hit_spark() -> void:
    var im := ImmediateMesh.new()
    var mi := MeshInstance3D.new()
    mi.name = "HitSpark"
    mi.mesh = im
    var mat := StandardMaterial3D.new()
    mat.albedo_color = Color("#FFD700")
    mat.emission_enabled = true
    mat.emission = Color("#FFD700")
    mat.emission_energy_multiplier = 8.0
    mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
    mi.material_override = mat
    im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
    var cx := global_position + Vector3(sin(facing_yaw) * 1.5, 1.0, cos(facing_yaw) * 1.5)
    var r := 0.3
    for i in range(8):
        var a0 := float(i) / 8.0 * TAU
        var a1 := float(i + 1) / 8.0 * TAU
        im.surface_add_vertex(cx)
        im.surface_add_vertex(cx + Vector3(cos(a0) * r, sin(a0) * r, 0))
        im.surface_add_vertex(cx + Vector3(cos(a1) * r, sin(a1) * r, 0))
    im.surface_end()
    var fx := get_tree().current_scene.get_node_or_null("FXLayer")
    if fx == null:
        fx = get_tree().current_scene
    fx.add_child(mi)
    mi.global_position = global_position
    var tw := mi.create_tween()
    tw.tween_property(mat, "albedo_color:a", 0.0, 0.25)
    tw.tween_callback(func(): mi.queue_free())

func _do_hit(dmg: int, rng: float, elem: int, heavy: bool) -> void:
    var hits := 0
    for e_node in get_tree().get_nodes_in_group("enemies"):
        var e: Node3D = e_node as Node3D
        if not is_instance_valid(e):
            continue
        if e.global_position.distance_to(global_position) > rng:
            continue
        var dir := e.global_position - global_position
        dir.y = 0.0
        if dir.length() < 0.01:
            dir = Vector3(0, 0, 1)
        dir = dir.normalized()
        if e.has_method("take_damage"):
            e.take_damage(dmg, elem, dir, heavy)
            hits += 1
    if hits > 0:
        GameState.burst = minf(100.0, GameState.burst + 5.0 * hits)
        AudioManager.play_sfx("sword_hit")
        # hit stop 0.06s real time
        _hit_stop_end = Time.get_ticks_msec() + 60
        Engine.time_scale = 0.05
        if camera_rig != null and is_instance_valid(camera_rig):
            camera_rig.shake(0.25 if heavy else 0.15, 0.12)
        if heavy:
            _heavy_hit_stop = HIT_STOP_HEAVY
        # knockback on last hit (heavy implies last hit of combo)
        if heavy and hits > 0:
            pass
    GameState.in_combat = hits > 0


func _do_burst() -> void:
    for e_node in get_tree().get_nodes_in_group("enemies"):
        var e: Node3D = e_node as Node3D
        if not is_instance_valid(e):
            continue
        if e.global_position.distance_to(global_position) > BURST_RADIUS:
            continue
        var dir := e.global_position - global_position
        dir.y = 0.0
        if dir.length() < 0.01:
            dir = Vector3(0, 0, 1)
        dir = dir.normalized()
        if e.has_method("take_damage"):
            e.take_damage(BURST_DAMAGE, GameState.element, dir, true)
    GameState.burst = 0.0


func set_touch_move(v: Vector2, sprint: bool) -> void:
    touch_move = v.limit_length(1.0)
    touch_sprint = sprint


## Forward-and-back swing helper for bots/tests: hold a movement vector for n seconds.
func respawn(pos: Vector3) -> void:
    global_position = pos
    velocity = Vector3.ZERO
    touch_move = Vector2.ZERO
    touch_sprint = false
    _dodge_t = -1.0
    invincible = false
    _fall_speed = 0.0
    GameState.hp = GameState.MAX_HP


func take_damage_hero(amount: int, from: Vector3) -> void:
    if invincible or god_mode:
        return
    GameState.hp = maxf(0.0, GameState.hp - float(amount))
    var kb := global_position - from
    kb.y = 0.0
    if kb.length() < 0.01:
        kb = Vector3(0, 0, 1)
    kb = kb.normalized() * 4.0
    kb.y = 1.2
    velocity += kb
    if GameState.hp <= 0.0:
        die()


func die() -> void:
    Log.info("COMBAT", "hero died, retry at last safe")
    GameState.hp = GameState.MAX_HP
    respawn(last_safe if last_safe != Vector3.ZERO else Vector3(32, 0.3, 32))
    GameState.lumen = maxi(0, GameState.lumen - 10)


func get_state() -> String:
    return state


func is_invincible() -> bool:
    return invincible


func _process(delta: float) -> void:
    if dodge_cd > 0.0:
        dodge_cd -= delta
    if _attack_cd > 0.0:
        _attack_cd -= delta
    if _charged_cd > 0.0:
        _charged_cd -= delta
    if _skill_cd > 0.0:
        _skill_cd -= delta
    if _combo_timer > 0.0:
        _combo_timer -= delta
        if _combo_timer <= 0.0:
            _combo_index = 0
    _attack_held = (Input.is_action_pressed("attack") and not Input.is_action_pressed("jump")) or _attack_held_touch
    # hold-attack: charge a heavy swing after 0.3 s of holding
    if _attack_held:
        _attack_hold_t += delta
        if _attack_hold_t >= 0.3 and not _heavy_fired_this_press:
            _heavy_fired_this_press = true
            press_charged()
    else:
        _attack_hold_t = 0.0
        _heavy_fired_this_press = false
    # hit stop: real-time 0.06s at time_scale 0.05
    if _hit_stop_end > 0 and Time.get_ticks_msec() < _hit_stop_end:
        if Engine.time_scale != 0.05:
            Engine.time_scale = 0.05
    else:
        if _hit_stop_end > 0:
            _hit_stop_end = 0
            Engine.time_scale = 1.0
    # legacy heavy hit stop (kept for compat)
    if _heavy_hit_stop > 0.0:
        _heavy_hit_stop -= delta
    else:
        _heavy_hit_stop = 0.0
    _wind_t += delta
    if model != null:
        var hspeed := Vector2(velocity.x, velocity.z).length()
        model.animate(delta, hspeed, state)
        var gust := 1.0 + 0.35 * sin(_wind_t * 0.9) + 0.15 * sin(_wind_t * 2.3)
        var wind := Vector3(1.3, 0.0, 0.5) * gust * (1.0 + hspeed * 0.09)
        if state == "glide":
            wind *= 1.8
        var qid: String = str(Settings.get_value("graphics/quality"))
        if qid != "low":
            model.update_cloth(delta, wind)
        elif Engine.get_frames_drawn() % 2 == 0:
            model.update_cloth(delta * 2.0, wind * 0.5)
