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
const ACCEL_WALK := 45.8      # reach walk speed in 0.12 s
const ACCEL_SPRINT := 42.5    # reach sprint speed in 0.20 s
const DECEL := 36.7           # stop in 0.15 s, never an instant stop
const TURN_SPEED := deg_to_rad(720.0)
const SPRINT_COST := 15.0
const GLIDE_COST := 8.0
const DODGE_COST := 22.0
const DODGE_TIME := 0.35
const DODGE_DIST := 6.0
const DODGE_IFRAME_START := 0.04
const DODGE_IFRAME_END := 0.26
const COYOTE_TIME := 0.1
const JUMP_BUFFER_TIME := 0.12
const APEX_HANG := 0.08
const AIR_CONTROL := 0.7
const AIR_DECEL := 0.0
const STEP_HEIGHT := 0.3
const SAFE_GROUND_Y := 0.0
const FALL_RESET := 3.0
const STAMINA_REGEN := 25.0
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
var _dodge_dir: Vector3 = Vector3.ZERO
var invincible: bool = false
var _was_on_floor: bool = true
var _safe_t: float = 0.0
var last_safe: Vector3 = Vector3.ZERO
var _attack_cd: float = 0.0
var _facing_dir: Vector3 = Vector3(0, 0, 1)
var _wind_t: float = 0.0
var _jump_cut_done: bool = true
var land_events: int = 0


func _ready() -> void:
    collision_layer = 2
    collision_mask = 1
    floor_max_angle = deg_to_rad(45.0)
    floor_snap_length = 0.35
    floor_stop_on_slope = true
    max_slides = 5
    var col := CollisionShape3D.new()
    col.name = "Capsule"
    var cap := CapsuleShape3D.new()
    cap.radius = 0.35
    cap.height = 1.7
    col.shape = cap
    col.position = Vector3(0, 0.85, 0)
    add_child(col)
    model = HeroModel.new()
    model.name = "AelinModel"
    add_child(model)
    last_safe = global_position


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
    var want_sprint := (Input.is_action_pressed("sprint") or touch_sprint) and moving and GameState.stamina > 0.0
    var sprinting := want_sprint and (on_floor or state != "idle") and state != "glide"
    if Input.is_action_just_pressed("dodge") or _dodge_requested:
        _dodge_requested = false
        if GameState.stamina >= 1.0 and _dodge_t < 0.0:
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
    var ground_y := SAFE_GROUND_Y
    if global_position.y < ground_y - FALL_RESET and not nofall_mode and not fly_mode:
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
    _attack_cd = 0.35
    model.play_attack()
    Log.info("COMBAT", "attack swing (hits arrive in M4)")


func press_skill() -> void:
    # Book 15: quick tap cycles the element; all four are unlocked from the start.
    var e := GameState.cycle_element()
    Log.info("ELEM", "element cycled to %s (skill cast arrives in M4)" % Elements.name_of(e))


func press_burst() -> void:
    if GameState.burst >= 100.0:
        Log.info("COMBAT", "burst ready (cast arrives in M4)")
    else:
        Log.info("COMBAT", "burst not charged (%.0f/100)" % GameState.burst)


func set_touch_move(v: Vector2, sprint: bool) -> void:
    touch_move = v.limit_length(1.0)
    touch_sprint = sprint


## Forward-and-back swing helper for bots/tests: hold a movement vector for n seconds.
func respawn(pos: Vector3) -> void:
    global_position = pos
    velocity = Vector3.ZERO
    _dodge_t = -1.0
    invincible = false
    _fall_speed = 0.0


func get_state() -> String:
    return state


func is_invincible() -> bool:
    return invincible


func _process(delta: float) -> void:
    if _attack_cd > 0.0:
        _attack_cd -= delta
    _wind_t += delta
    if model != null:
        var hspeed := Vector2(velocity.x, velocity.z).length()
        model.animate(delta, hspeed, state)
        var gust := 1.0 + 0.35 * sin(_wind_t * 0.9) + 0.15 * sin(_wind_t * 2.3)
        var wind := Vector3(1.3, 0.15, 0.5) * gust * (1.0 + hspeed * 0.09)
        if state == "glide":
            wind *= 1.8
        model.update_cloth(delta, wind)
