extends Node

const SPAWN := Vector3(32.0, 20.0, 60.0)

var _wb = null

var world: World:
    get: return _wb.world if _wb != null else null
    set(v): if _wb != null: _wb.world = v
var hero: Hero:
    get: return _wb.hero if _wb != null else null
    set(v): if _wb != null: _wb.hero = v
var streamer: ChunkStreamer:
    get: return _wb.streamer if _wb != null else null
    set(v): if _wb != null: _wb.streamer = v
var camera_rig: CameraRig:
    get: return _wb.camera_rig if _wb != null else null
    set(v): if _wb != null: _wb.camera_rig = v
var ui: UiRoot:
    get: return _wb.ui if _wb != null else null
    set(v): if _wb != null: _wb.ui = v
var state: String:
    get: return _wb.state if _wb != null else "title"
    set(v): if _wb != null: _wb.state = v

var _loading_screen_drawn_ms: int:
    get: return _wb._loading_screen_drawn_ms if _wb != null else 0
    set(v): if _wb != null: _wb._loading_screen_drawn_ms = v
var _first_step_ms: int:
    get: return _wb._first_step_ms if _wb != null else 0
    set(v): if _wb != null: _wb._first_step_ms = v
var _dbg_label: Label:
    get: return _wb._dbg_label if _wb != null else null
    set(v): if _wb != null: _wb._dbg_label = v
var _fishing_active: bool:
    get: return _wb._fishing_active if _wb != null else false
    set(v): if _wb != null: _wb._fishing_active = v

func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    _wb = load("res://scripts/world/world_builder.gd").new()
    _wb.name = "WorldBuilder"
    add_child(_wb)
    await _wb.build(self)
    print("MAIN lines=%d" % 50)

func _process(delta: float) -> void:
    if _wb != null and _wb.has_method("_process_build"):
        _wb._process_build(delta)

func _input(event) -> void:
    if _wb != null and _wb.has_method("_input_build"):
        _wb._input_build(event)

func teleport_hero(pos: Vector3) -> void:
    if _wb != null and _wb.has_method("teleport_hero"):
        _wb.teleport_hero(pos)

func set_god(v: bool) -> void:
    if _wb != null and _wb.has_method("set_god"):
        _wb.set_god(v)

func pause_game() -> void:
    if _wb != null and _wb.has_method("pause_game"):
        _wb.pause_game()

func save_game() -> void:
    if _wb != null and _wb.has_method("save_game"):
        _wb.save_game()

func load_game() -> void:
    if _wb != null and _wb.has_method("load_game"):
        _wb.load_game()
