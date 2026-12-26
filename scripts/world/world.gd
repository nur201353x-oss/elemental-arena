class_name World
extends Node3D
## World look for M1 (Book 1 part 3 + laurentvv lighting skills):
## sun, procedural sky, AgX tonemap, depth fog into the sky low colour, slight bloom,
## zone palettes (Book 3 table) ready for all five looks. Town / grass is used now.

const PALETTES := {
    "town": {"main": "#7BC96F", "accent": "#FFE07A", "shadow": "#3F5B8C", "sky_top": "#4FA8FF", "sky_low": "#CBE9FF", "sun": "#FFF0DC", "sun_energy": 2.2, "ambient": 0.55, "fog_begin": 70.0, "fog_end": 360.0, "fog_density": 0.85},
    "fire": {"main": "#C94A32", "accent": "#FFB347", "shadow": "#4A2340", "sky_top": "#F2845C", "sky_low": "#FFE0B0", "sun": "#FFD9B0", "sun_energy": 2.2, "ambient": 0.58, "fog_begin": 60.0, "fog_end": 300.0, "fog_density": 1.0},
    "water": {"main": "#2E86DE", "accent": "#6FE3FF", "shadow": "#173A66", "sky_top": "#2F6FD0", "sky_low": "#B4F0FF", "sun": "#E8F4FF", "sun_energy": 2.1, "ambient": 0.62, "fog_begin": 70.0, "fog_end": 340.0, "fog_density": 0.9},
    "ice": {"main": "#9AD8F0", "accent": "#FFFFFF", "shadow": "#33538C", "sky_top": "#7FB6E8", "sky_low": "#EAF7FF", "sun": "#F2FAFF", "sun_energy": 2.0, "ambient": 0.66, "fog_begin": 55.0, "fog_end": 290.0, "fog_density": 1.05},
    "lightning": {"main": "#E060FF", "accent": "#FFE45C", "shadow": "#2A1F5C", "sky_top": "#3A2B7A", "sky_low": "#C3A8FF", "sun": "#E6D8FF", "sun_energy": 2.0, "ambient": 0.58, "fog_begin": 65.0, "fog_end": 320.0, "fog_density": 0.95},
}

var env: Environment
var sky_mat: ProceduralSkyMaterial
var sun: DirectionalLight3D
var world_env: WorldEnvironment
var palette_key: String = "town"
var palette: Dictionary = {}
var time_of_day: float = 11.0
var _sun_azimuth: float = -38.0


func _ready() -> void:
    _build_sky()
    _build_sun()
    apply_palette("town")
    apply_quality()
    apply_time(time_of_day)


func _build_sky() -> void:
    sky_mat = ProceduralSkyMaterial.new()
    sky_mat.sun_angle_max = 9.0
    sky_mat.sun_curve = 0.12
    sky_mat.sky_energy_multiplier = 1.0
    sky_mat.ground_bottom_color = Color("#6E8F6A")
    sky_mat.ground_horizon_color = Color("#CBE9FF")
    sky_mat.ground_curve = 0.08
    sky_mat.use_debanding = true
    var sky := Sky.new()
    sky.sky_material = sky_mat
    sky.radiance_size = Sky.RADIANCE_SIZE_128
    sky.process_mode = Sky.PROCESS_MODE_AUTOMATIC
    world_env = WorldEnvironment.new()
    world_env.name = "WorldEnvironment"
    env = Environment.new()
    env.background_mode = Environment.BG_SKY
    env.sky = sky
    env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
    env.ambient_light_sky_contribution = 1.0
    env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
    env.tonemap_mode = Environment.TONE_MAPPER_AGX
    env.tonemap_exposure = 1.0
    env.tonemap_white = 1.0
    env.glow_enabled = true
    env.glow_intensity = 0.35
    env.glow_strength = 0.9
    env.glow_bloom = 0.04
    env.glow_hdr_threshold = 1.15
    env.fog_enabled = true
    env.fog_mode = Environment.FOG_MODE_DEPTH
    env.fog_sky_affect = 0.0
    env.fog_aerial_perspective = 0.35
    env.fog_sun_scatter = 0.08
    env.fog_light_energy = 1.0
    env.adjustment_enabled = true
    env.adjustment_saturation = 1.06
    env.adjustment_contrast = 1.03
    env.adjustment_brightness = 1.0
    world_env.environment = env
    add_child(world_env)


func _build_sun() -> void:
    sun = DirectionalLight3D.new()
    sun.name = "Sun"
    sun.light_color = Color("#FFF0DC")
    sun.light_energy = 2.2
    sun.shadow_enabled = true
    sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
    sun.directional_shadow_max_distance = 120.0
    sun.shadow_bias = 0.05
    sun.shadow_normal_bias = 1.2
    sun.shadow_blur = 1.2
    sun.light_angular_distance = 0.0
    add_child(sun)
    apply_time(time_of_day)


func apply_palette(key: String) -> void:
    if not PALETTES.has(key):
        Log.warn("WORLD", "unknown palette '%s', using town" % key)
        key = "town"
    palette_key = key
    palette = PALETTES[key]
    sky_mat.sky_top_color = Color(palette["sky_top"])
    sky_mat.sky_horizon_color = Color(palette["sky_low"])
    sky_mat.ground_horizon_color = Color(palette["sky_low"])
    sky_mat.ground_bottom_color = Color(palette["sky_top"]).darkened(0.35)
    env.fog_light_color = Color(palette["sky_low"])
    env.fog_depth_begin = float(palette["fog_begin"])
    env.fog_depth_end = float(palette["fog_end"])
    env.fog_density = float(palette["fog_density"])
    env.ambient_light_energy = float(palette["ambient"])
    sun.light_color = Color(palette["sun"])
    sun.light_energy = float(palette["sun_energy"])
    env.background_energy_multiplier = 1.0
    Log.info("WORLD", "palette %s applied" % key)


## Sun height from the time of day (6 = sunrise, 12 = noon, 18 = sunset).
func apply_time(hours: float) -> void:
    time_of_day = clampf(hours, 0.0, 24.0)
    var t := (time_of_day - 6.0) / 12.0
    var elev := clampf(sin(t * PI), 0.15, 1.0) * 62.0
    if time_of_day < 6.0 or time_of_day > 18.0:
        elev = 22.0
        sun.light_color = Color("#BFD4FF")
        sun.light_energy = 0.8
    else:
        sun.light_color = Color(palette.get("sun", "#FFF0DC"))
        sun.light_energy = float(palette.get("sun_energy", 2.2)) * (0.75 + 0.25 * sin(t * PI))
    sun.rotation = Vector3(deg_to_rad(-elev), deg_to_rad(_sun_azimuth), 0.0)


func apply_quality() -> void:
    var want_shadow := Settings.shadows_enabled()
    if sun.shadow_enabled != want_shadow:
        sun.shadow_enabled = want_shadow
    Log.info("PERF", "world quality %s shadow=%s" % [Settings.quality_id(), str(want_shadow)])


func apply_brightness(b: float) -> void:
    env.adjustment_brightness = clampf(b, 0.5, 1.6)
