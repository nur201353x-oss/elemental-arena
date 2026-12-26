class_name CameraRig
extends Node3D
## Third-person spring-arm camera (Book 2 part 14 + Book 26):
## distance 5.5 m, height 2.0 m, FOV 60, follow speed 8, collision mask layer 1 only,
## yaw and pitch smoothed with 0.08 s lag, pitch -25 to 45 degrees.

const DISTANCE := 5.5
const HEIGHT := 2.0
const FOV := 60.0
const FOLLOW_SPEED := 8.0
const LAG := 0.08
const PITCH_MIN := -25.0
const PITCH_MAX := 45.0
const DEFAULT_PITCH := 18.0

var target: Node3D = null
var yaw: float = 0.0
var pitch: float = DEFAULT_PITCH
var target_yaw: float = 0.0
var target_pitch: float = DEFAULT_PITCH
var arm: SpringArm3D
var cam: Camera3D
var orbit: bool = false
var orbit_center: Vector3 = Vector3(32, 1.0, 32)
var orbit_speed: float = 0.18
var orbit_radius: float = 11.0
var orbit_side_offset: float = 0.0
var _orbit_yaw: float = 0.6


func _ready() -> void:
    top_level = true
    arm = SpringArm3D.new()
    arm.name = "SpringArm"
    arm.spring_length = DISTANCE
    arm.margin = 0.2
    arm.collision_mask = 1
    var probe := SphereShape3D.new()
    probe.radius = 0.3
    arm.shape = probe
    add_child(arm)
    cam = Camera3D.new()
    cam.name = "Camera"
    cam.fov = FOV
    cam.near = 0.1
    cam.far = 700.0
    cam.current = true
    arm.add_child(cam)


func attach(t: Node3D) -> void:
    target = t
    if t != null:
        orbit_center = t.global_position + Vector3(0, 1.2, 0)


func snap() -> void:
    if target != null and is_instance_valid(target):
        global_position = target.global_position + Vector3(0, HEIGHT, 0)
    yaw = target_yaw
    pitch = target_pitch
    _apply_rotation()


## Rotate from a drag in pixels (camera drag on the right side of the screen, or mouse drag).
func add_look(delta_px: Vector2) -> void:
    if orbit:
        return
    var sens := 0.22 * float(Settings.get_value("controls/camera_sensitivity"))
    target_yaw -= delta_px.x * sens
    target_pitch = clampf(target_pitch + delta_px.y * sens, PITCH_MIN, PITCH_MAX)


func set_orbit(v: bool) -> void:
    orbit = v
    if not v and target != null and is_instance_valid(target):
        # Keep the hero on the same side when gameplay starts.
        target_yaw = yaw


func _apply_rotation() -> void:
    rotation = Vector3(-deg_to_rad(pitch), deg_to_rad(yaw), 0.0)


func _process(delta: float) -> void:
    if orbit:
        _orbit_yaw += delta * orbit_speed
        var base := orbit_center
        if target != null and is_instance_valid(target):
            base.y = target.global_position.y + 1.3
        global_position = base + Vector3(sin(_orbit_yaw) * orbit_radius, 3.2 + sin(_orbit_yaw * 0.6) * 0.6, cos(_orbit_yaw) * orbit_radius)
        yaw = rad_to_deg(_orbit_yaw) + 180.0
        pitch = 16.0
        var target_pt := base + Vector3(0, 0.6, 0)
        if orbit_side_offset > 0.01:
            var to_base := target_pt - global_position
            var right := to_base.cross(Vector3.UP).normalized()
            target_pt -= right * orbit_side_offset
        look_at(target_pt, Vector3.UP)
        return
    if target == null or not is_instance_valid(target):
        return
    var want_pos := target.global_position + Vector3(0, HEIGHT, 0)
    var k := 1.0 - exp(-FOLLOW_SPEED * delta)
    global_position = global_position.lerp(want_pos, k)
    var ky := 1.0 - exp(-delta / LAG) if LAG > 0.0 else 1.0
    yaw = lerp_angle(deg_to_rad(yaw), deg_to_rad(target_yaw), ky)
    yaw = rad_to_deg(yaw)
    pitch = lerpf(pitch, target_pitch, ky)
    _apply_rotation()


func forward_flat() -> Vector3:
    return Vector3(-sin(deg_to_rad(yaw)), 0, -cos(deg_to_rad(yaw)))


func right_flat() -> Vector3:
    return Vector3(cos(deg_to_rad(yaw)), 0, -sin(deg_to_rad(yaw)))
