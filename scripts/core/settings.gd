extends Node
## Settings autoload (Book 2 part 28 settings tabs). Every change applies at once and is saved.

signal changed(key: String)
signal quality_changed()

const DEFAULTS := {
    "graphics/quality": "high",
    "graphics/fps_counter": true,
    "graphics/brightness": 1.0,
    "graphics/shadows": true,
    "graphics/resolution_scale": 100,
    "controls/stick_size": 1.0,
    "controls/button_size": 1.0,
    "controls/button_opacity": 0.85,
    "controls/left_handed": false,
    "controls/camera_sensitivity": 1.0,
    "audio/master": 80,
    "audio/music": 70,
    "audio/effects": 80,
    "audio/voice": false,
    "game/damage_numbers": true,
    "game/show_minimap": true,
    "game/language": "en",
}

const RANGES := {
    "graphics/brightness": [0.6, 1.4],
    "graphics/resolution_scale": [75, 100],
    "controls/stick_size": [0.7, 1.4],
    "controls/button_size": [0.7, 1.4],
    "controls/button_opacity": [0.4, 1.0],
    "controls/camera_sensitivity": [0.5, 2.0],
    "audio/master": [0, 100],
    "audio/music": [0, 100],
    "audio/effects": [0, 100],
}

const ENUMS := {
    "graphics/quality": ["low", "medium", "high"],
    "game/language": ["en"],
}

const FPS_OPTIONS := ["low", "medium", "high"]

## Quality presets: shadows, shadow atlas, MSAA, streaming radii, grass, trees, rocks, particles, res scale.
const QUALITY := {
    "low": {"label": "Low", "shadow": false, "shadow_size": 1024, "msaa": false, "load": 2, "keep": 3, "unload": 4, "grass": 0, "trees": 2, "rocks": 2, "particles": 0.5, "res": 0.75},
    "medium": {"label": "Medium", "shadow": true, "shadow_size": 1024, "msaa": false, "load": 3, "keep": 4, "unload": 5, "grass": 110, "trees": 5, "rocks": 4, "particles": 0.75, "res": 0.9},
    "high": {"label": "High", "shadow": true, "shadow_size": 2048, "msaa": true, "load": 3, "keep": 4, "unload": 5, "grass": 220, "trees": 6, "rocks": 5, "particles": 1.0, "res": 1.0},
}

var values: Dictionary = {}
var ready_done: bool = false


func _ready() -> void:
    values = DEFAULTS.duplicate(true)
    if OS.has_feature("mobile"):
        values["graphics/quality"] = "medium"
    elif OS.has_feature("web"):
        values["graphics/quality"] = "low"
    Save.load_file()
    var saved: Dictionary = Save.section("settings")
    for key in saved.keys():
        if DEFAULTS.has(key):
            values[key] = _sanitize(key, saved[key])
        else:
            Log.warn("SAVE", "unknown setting dropped: " + str(key))
    _apply_audio()
    ready_done = true


func get_value(key: String):
    return values.get(key, DEFAULTS.get(key))


func get_quality() -> Dictionary:
    return QUALITY.get(str(values.get("graphics/quality", "high")), QUALITY["high"])


func quality_id() -> String:
    return str(values.get("graphics/quality", "high"))


func set_value(key: String, value, persist: bool = true) -> void:
    if not DEFAULTS.has(key):
        Log.warn("CORE", "unknown setting key: " + key)
        return
    var v = _sanitize(key, value)
    if values.get(key) == v:
        return
    values[key] = v
    if persist:
        Save.set_value("settings/" + key, v)
        Save.save()
    if key.begins_with("audio/"):
        _apply_audio()
    changed.emit(key)
    if key == "graphics/quality":
        quality_changed.emit()
    Log.info("CORE", "setting %s = %s" % [key, str(v)])


func cycle_quality() -> String:
    var i := FPS_OPTIONS.find(quality_id())
    var next_id: String = FPS_OPTIONS[(i + 1) % FPS_OPTIONS.size()]
    set_value("graphics/quality", next_id)
    return next_id


func shadows_enabled() -> bool:
    return bool(values.get("graphics/shadows", true)) and bool(get_quality().get("shadow", true))


func resolution_scale() -> float:
    var s := float(values.get("graphics/resolution_scale", 100)) / 100.0
    return clampf(s * float(get_quality().get("res", 1.0)), 0.5, 1.0)


## Pushes the render-side settings to the engine. Call on Quality changed and at boot.
func apply_engine(viewport: Viewport) -> void:
    if viewport == null:
        return
    var q := get_quality()
    RenderingServer.directional_shadow_atlas_set_size(int(q["shadow_size"]), true)
    viewport.msaa_3d = Viewport.MSAA_2X if bool(q["msaa"]) else Viewport.MSAA_DISABLED
    viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
    viewport.scaling_3d_scale = resolution_scale()
    Log.info("PERF", "quality %s -> shadow_size %d msaa %s scale %.2f" % [quality_id(), int(q["shadow_size"]), str(q["msaa"]), resolution_scale()])


func _sanitize(key: String, value):
    var def = DEFAULTS[key]
    if def is bool:
        if value is bool:
            return value
        if value is int or value is float:
            return value != 0
        return def
    if def is int or def is float:
        var n = value
        if not (n is int or n is float):
            return def
        if RANGES.has(key):
            var r: Array = RANGES[key]
            n = clampf(float(n), float(r[0]), float(r[1]))
        if def is int:
            return int(round(n))
        return float(n)
    if def is String:
        var s := str(value)
        if ENUMS.has(key) and not ENUMS[key].has(s):
            return def
        return s
    return def


func _apply_audio() -> void:
    var buses := [["Music", "audio/music"], ["Effects", "audio/effects"]]
    for b in buses:
        var idx := AudioServer.get_bus_index(b[0])
        if idx < 0:
            AudioServer.add_bus()
            idx = AudioServer.bus_count - 1
            AudioServer.set_bus_name(idx, b[0])
            AudioServer.set_bus_send(idx, "Master")
        var v := float(values.get(b[1], 80)) / 100.0
        AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(v, 0.0001)))
        AudioServer.set_bus_mute(idx, v <= 0.001)
    var mv := float(values.get("audio/master", 80)) / 100.0
    AudioServer.set_bus_volume_db(0, linear_to_db(maxf(mv, 0.0001)))
    AudioServer.set_bus_mute(0, mv <= 0.001)


func to_dict() -> Dictionary:
    return {"quality": quality_id(), "fps_counter": values["graphics/fps_counter"], "brightness": values["graphics/brightness"], "shadows": values["graphics/shadows"], "resolution_scale": values["graphics/resolution_scale"], "stick_size": values["controls/stick_size"], "button_size": values["controls/button_size"], "button_opacity": values["controls/button_opacity"], "left_handed": values["controls/left_handed"], "camera_sensitivity": values["controls/camera_sensitivity"], "master": values["audio/master"], "music": values["audio/motion"], "effects": values["audio/effects"], "show_damage_numbers": values["game/damage_numbers"], "show_minimap": values["game/show_minimap"]}
