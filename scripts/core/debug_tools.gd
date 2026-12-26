extends Node
## Book 7 debug system autoload: overlay, commands, invariant checks, bug report.
## Behind one flag: DEBUG_TOOLS, on in debug builds, off in release builds.

var enabled: bool = OS.is_debug_build() or OS.has_feature("debug_tools")
var game: Node = null
var overlay_visible: bool = false
var debug_draw: bool = false
var god: bool = false
var nofall: bool = false
var fly: bool = false
var freeze_ai: bool = false
var time_of_day: float = 12.0
var weather: String = "clear"
var slow: float = 1.0

var history: Array[String] = []
var command_count: int = 0
var last_output: String = ""
var invariant_errors: int = 0
var last_invariant: String = ""

var _layer: CanvasLayer = null
var _bg: ColorRect = null
var _label: Label = null
var _cmd_input: LineEdit = null
var _out: Label = null
var _refresh_t: float = 0.0
var _inv_t: float = 0.0
var _touches: Dictionary = {}
var _corner_time: float = 0.0
var _frame_d: PackedFloat32Array = PackedFloat32Array()
var _frame_t: PackedFloat32Array = PackedFloat32Array()
var _frame_idx: int = 0
var _frame_fill: int = 0
var _start_ms: int = 0
const FRAME_SLOTS := 600
const TOUCH_CORNER := 240.0

signal overlay_toggled(visible: bool)


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    _start_ms = Time.get_ticks_msec()
    _frame_d.resize(FRAME_SLOTS)
    _frame_t.resize(FRAME_SLOTS)
    if enabled:
        _build_overlay()


func _build_overlay() -> void:
    _layer = CanvasLayer.new()
    _layer.layer = 40
    _layer.name = "DebugLayer"
    add_child(_layer)
    _bg = ColorRect.new()
    _bg.name = "DebugBg"
    _bg.color = Color(0.03, 0.05, 0.1, 0.82)
    _bg.position = Vector2(12, 12)
    _bg.size = Vector2(470, 430)
    _bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _bg.visible = false
    _layer.add_child(_bg)
    _label = Label.new()
    _label.name = "DebugLabel"
    _label.position = Vector2(12, 10)
    _label.size = Vector2(450, 360)
    _label.add_theme_font_size_override("font_size", 13)
    _label.add_theme_color_override("font_color", Color("#E9F2FF"))
    _label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var f = load("res://assets/fonts/VarelaRound-Regular.ttf")
    if f is Font:
        _label.add_theme_font_override("font", f)
    _bg.add_child(_label)
    _out = Label.new()
    _out.name = "DebugOut"
    _out.position = Vector2(12, 372)
    _out.size = Vector2(450, 24)
    _out.add_theme_font_size_override("font_size", 12)
    _out.add_theme_color_override("font_color", Color("#FFE07A"))
    _out.clip_text = true
    _bg.add_child(_out)
    _cmd_input = LineEdit.new()
    _cmd_input.name = "DebugCommand"
    _cmd_input.position = Vector2(12, 398)
    _cmd_input.size = Vector2(450, 26)
    _cmd_input.placeholder_text = "command... (help)"
    _cmd_input.add_theme_font_size_override("font_size", 13)
    _cmd_input.text_submitted.connect(_on_command_submitted)
    _bg.add_child(_cmd_input)


func set_overlay(v: bool) -> void:
    overlay_visible = v
    if _bg != null:
        _bg.visible = v
    if v:
        _refresh_overlay()
    overlay_toggled.emit(v)


func toggle_overlay() -> void:
    if not enabled:
        return
    set_overlay(not overlay_visible)


func record_frame(delta: float) -> void:
    _frame_d[_frame_idx] = delta * 1000.0
    _frame_t[_frame_idx] = float(Time.get_ticks_msec() - _start_ms) / 1000.0
    _frame_idx = (_frame_idx + 1) % FRAME_SLOTS
    if _frame_fill < FRAME_SLOTS:
        _frame_fill += 1
    if enabled and not game == null and not _bg == null:
        _inv_t += delta
        if _inv_t >= 0.5:
            _inv_t = 0.0
            check_invariants()


func worst_frame_ms(seconds: float) -> float:
    var now := float(Time.get_ticks_msec() - _start_ms) / 1000.0
    var worst := 0.0
    for i in _frame_fill:
        if now - _frame_t[i] <= seconds and _frame_d[i] > worst:
            worst = _frame_d[i]
    return worst


func avg_frame_ms() -> float:
    if _frame_fill == 0:
        return 0.0
    var sum := 0.0
    for i in _frame_fill:
        sum += _frame_d[i]
    return sum / float(_frame_fill)


func _process(delta: float) -> void:
    if not enabled:
        return
    # 3 fingers held 1 s in the top-left corner toggles the overlay on a phone.
    _corner_time += delta
    if _corner_time >= 1.0:
        _corner_time = 0.0
        var in_corner := 0
        for id in _touches.keys():
            var p: Vector2 = _touches[id]
            if p.x <= TOUCH_CORNER and p.y <= TOUCH_CORNER:
                in_corner += 1
        if in_corner >= 3:
            toggle_overlay()
            _touches.clear()
    _refresh_t += delta
    if _refresh_t >= 0.25:
        _refresh_t = 0.0
        if overlay_visible:
            _refresh_overlay()


func _input(event: InputEvent) -> void:
    if not enabled:
        return
    if event is InputEventKey and event.pressed and not event.echo:
        if event.physical_keycode == KEY_F3:
            toggle_overlay()
            get_viewport().set_input_as_handled()
    elif event is InputEventScreenTouch:
        if event.pressed:
            _touches[event.index] = event.position
        else:
            _touches.erase(event.index)
    elif event is InputEventScreenDrag:
        _touches[event.index] = event.position


func _on_command_submitted(text: String) -> void:
    exec(text)
    _cmd_input.text = ""
    _cmd_input.release_focus()


func stats() -> Dictionary:
    var s := {
        "fps": Engine.get_frames_per_second(),
        "frame_ms": avg_frame_ms(),
        "worst5": worst_frame_ms(5.0),
        "draw_calls": int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)),
        "triangles": int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)),
        "particles": 0,
        "chunks": 0,
        "queued": 0,
        "enemies": 0,
        "hero_pos": Vector3.ZERO,
        "hero_state": "-",
        "memory_mb": int(OS.get_static_memory_usage() / 1048576.0),
    }
    if game != null:
        if game.has_method("debug_stats"):
            var gs: Dictionary = game.debug_stats()
            for k in gs.keys():
                s[k] = gs[k]
    return s


func _refresh_overlay() -> void:
    if not enabled or _label == null:
        return
    if not overlay_visible:
        return
    var s := stats()
    var lines := PackedStringArray()
    lines.append("AELORIA DEBUG  %s  %s" % [GameState.VERSION, GameState.COMMIT])
    lines.append("fps %d  frame %.1f ms  worst5s %.1f ms" % [int(s["fps"]), float(s["frame_ms"]), float(s["worst5"])])
    lines.append("draws %d  tris %d  particles %d" % [int(s["draw_calls"]), int(s["triangles"]), int(s["particles"])])
    lines.append("chunks %d loaded  queue %d  enemies %d" % [int(s["chunks"]), int(s["queued"]), int(s["enemies"])])
    var hp: Vector3 = s["hero_pos"]
    lines.append("hero %.1f %.1f %.1f  %s  state %s" % [hp.x, hp.y, hp.z, GameState.zone, str(s["hero_state"])])
    lines.append("hp %d/%d  stamina %d  element %s" % [int(GameState.hp), int(GameState.MAX_HP), int(GameState.stamina), Elements.name_of(GameState.element)])
    lines.append("quest %s  quality %s  mem %d MB" % [GameState.quest_stage, Settings.quality_id(), int(s["memory_mb"])])
    lines.append("--- last warn/error ---")
    var rec := Log.recent(1, 6)
    lines.append_array(rec)
    _label.text = "\n".join(lines)
    _out.text = last_output
    if Log.crash_note != "":
        _out.text = Log.crash_note


## Runs the Book 7.5 invariant checks. Cheap; called every 0.5 s in debug builds.
func check_invariants() -> int:
    var errs := 0
    var gs := GameState
    if gs.hp < 0.0 or gs.hp > gs.MAX_HP:
        errs += 1
        Log.error("DEBUG", "INVARIANT hero hp out of range: %s" % str(gs.hp))
        gs.hp = clampf(gs.hp, 0.0, gs.MAX_HP)
    if gs.stamina < 0.0 or gs.stamina > gs.MAX_STAMINA:
        errs += 1
        Log.error("DEBUG", "INVARIANT stamina out of range: %s" % str(gs.stamina))
        gs.stamina = clampf(gs.stamina, 0.0, gs.MAX_STAMINA)
    if not Elements.valid(gs.element):
        errs += 1
        Log.error("DEBUG", "INVARIANT bad element id %s, defaulting to fire" % str(gs.element))
        gs.element = Elements.FIRE
        gs.changed.emit("element")
    var tables = preload("res://scripts/data/data_tables.gd")
    if not tables.QUEST_STAGES.has(gs.quest_stage):
        errs += 1
        Log.error("DEBUG", "INVARIANT bad quest stage %s, resetting" % gs.quest_stage)
        gs.quest_stage = "prologue_1"
    if int(Save.data.get("version", -1)) != Save.VERSION:
        errs += 1
        Log.error("DEBUG", "INVARIANT save version mismatch: %s" % str(Save.data.get("version", "?")))
    if game != null:
        if game.has_method("check_invariants_extra"):
            errs += int(game.check_invariants_extra())
    invariant_errors += errs
    last_invariant = "ok" if errs == 0 else ("%d error(s)" % errs)
    return errs


func exec(text: String) -> String:
    if not enabled:
        return "debug tools are off in release builds"
    var t := text.strip_edges()
    if t == "":
        return ""
    history.append(t)
    if history.size() > 10:
        history.remove_at(0)
    command_count += 1
    var parts := t.split(" ", false)
    var cmd := parts[0].to_lower()
    var args: Array = []
    for i in range(1, parts.size()):
        args.append(parts[i])
    var out := _exec(cmd, args)
    last_output = out
    Log.info("DEBUG", "cmd '%s' -> %s" % [t, out])
    if overlay_visible:
        _refresh_overlay()
    return out


func _exec(cmd: String, args: Array) -> String:
    var arg0: String = str(args[0]).to_lower() if args.size() > 0 else ""
    match cmd:
        "help":
            return "god nofall fly tp pos spawn boss element burst stamina lumen level weapon quality time weather slow freezeai killall quest flag save load newgame chunk debugdraw reaction report"
        "god":
            god = not god
            if game != null and game.has_method("set_god"):
                game.set_god(god)
            return "god " + _onoff(god)
        "nofall":
            nofall = not nofall
            return "nofall " + _onoff(nofall)
        "fly":
            fly = not fly
            if game != null and game.has_method("set_fly"):
                game.set_fly(fly)
            return "fly " + _onoff(fly)
        "tp":
            var tables = preload("res://scripts/data/data_tables.gd")
            if tables.ZONES.has(arg0) and float(tables.ZONES[arg0].get("radius", 0.0)) > 0.0:
                var c: Vector2 = tables.ZONES[arg0]["center"]
                _teleport(Vector3(c.x, 0.5, c.y))
                GameState.zone = arg0
                return "teleported to " + str(tables.ZONES[arg0]["name"])
            if tables.LANDMARKS.has(arg0):
                var lm: Vector2 = tables.LANDMARKS[arg0]["pos"]
                _teleport(Vector3(lm.x, 0.5, lm.y))
                return "teleported to " + str(tables.LANDMARKS[arg0]["name"])
            return "unknown place '%s' (try solmere, cindralis, mareth_basin, vaelspire, keraun_steppe, starwell)" % arg0
        "pos":
            if args.size() >= 2:
                _teleport(Vector3(float(args[0]), 0.5, float(args[1])))
                return "teleported to %.1f %.1f" % [float(args[0]), float(args[1])]
            return "usage: pos <x> <z>"
        "spawn":
            if game != null and game.has_method("spawn_enemy"):
                return str(game.spawn_enemy(str(args[0]).to_lower() if args.size() > 0 else "slime", clampi(int(args[1]) if args.size() > 1 else 1, 1, 10)))
            return "spawn: enemies arrive in M4"
        "boss":
            if game != null and game.has_method("spawn_boss"):
                return str(game.spawn_boss(arg0))
            return "boss: Wardens arrive in M5"
        "element":
            var e := Elements.from_name(arg0)
            if e == 0:
                return "usage: element <fire|water|ice|lightning>"
            GameState.set_element(e)
            return "element " + Elements.name_of(e)
        "burst":
            GameState.burst = 100.0
            GameState.changed.emit("burst")
            return "burst charged (cast in M4)"
        "stamina":
            GameState.stamina = GameState.MAX_STAMINA
            if game != null and game.has_method("refill_stamina"):
                game.refill_stamina()
            return "stamina full"
        "lumen":
            GameState.add_lumen(int(args[0]) if args.size() > 0 else 0)
            return "lumen %d" % GameState.lumen
        "level":
            GameState.level = clampi(int(args[0]) if args.size() > 0 else 1, 1, 10)
            GameState.changed.emit("level")
            return "level %d" % GameState.level
        "weapon":
            GameState.weapon_level = clampi(int(args[0]) if args.size() > 0 else 1, 1, 3)
            GameState.changed.emit("weapon_level")
            return "weapon %d" % GameState.weapon_level
        "quality":
            var q := arg0
            if q == "med":
                q = "medium"
            if not ["low", "medium", "high"].has(q):
                return "usage: quality <low|med|high>"
            Settings.set_value("graphics/quality", q)
            return "quality " + q
        "time":
            if args.size() == 0:
                return "time %.1f h" % time_of_day
            time_of_day = clampf(float(args[0]), 0.0, 24.0)
            if game != null and game.has_method("apply_time"):
                game.apply_time(time_of_day)
            return "time %.1f h" % time_of_day
        "weather":
            if not ["clear", "rain", "snow", "storm"].has(arg0):
                return "usage: weather <clear|rain|snow|storm>"
            weather = arg0
            if game != null and game.has_method("apply_weather"):
                game.apply_weather(weather)
            return "weather " + weather + " (zone weather arrives in M3)"
        "slow":
            slow = clampf(float(args[0]) if args.size() > 0 else 1.0, 0.25, 1.0)
            Engine.time_scale = slow
            return "time scale %.2f" % slow
        "freezeai":
            freeze_ai = not freeze_ai
            if game != null and game.has_method("set_freeze_ai"):
                game.set_freeze_ai(freeze_ai)
            return "freezeai " + _onoff(freeze_ai)
        "killall":
            if game != null and game.has_method("kill_all_enemies"):
                return str(game.kill_all_enemies())
            return "killall: no enemies yet"
        "quest":
            if not arg0.is_empty() and GameState.set_quest(arg0):
                return "quest " + arg0
            return "usage: quest <stage> (e.g. prologue_2)"
        "flag":
            if arg0.is_empty():
                return "usage: flag <chest_id|shrine_id>"
            var bucket := "chests" if arg0.contains("chest") else "shrines"
            var cur := bool(GameState.flags[bucket].get(arg0, false))
            GameState.flags[bucket][arg0] = not cur
            return "flag %s = %s" % [arg0, str(not cur)]
        "save":
            if game != null and game.has_method("save_game"):
                game.save_game()
            else:
                GameState.save_state(Vector3.ZERO)
            return "saved"
        "load":
            Save.load_file()
            if game != null and game.has_method("load_game"):
                game.load_game()
            return "loaded"
        "newgame":
            if game != null and game.has_method("start_new_adventure"):
                game.start_new_adventure()
            return "new game"
        "chunk":
            if game == null or not game.has_method("chunk_command"):
                return "chunk: not ready"
            return str(game.chunk_command(arg0))
        "debugdraw":
            if arg0 == "on":
                debug_draw = true
            elif arg0 == "off":
                debug_draw = false
            else:
                return "usage: debugdraw <on|off>"
            if game != null and game.has_method("set_debug_draw"):
                game.set_debug_draw(debug_draw)
            return "debugdraw " + _onoff(debug_draw)
        "reaction":
            return "reaction: reactions arrive in M4"
        "report":
            return "report saved: " + write_report()
        _:
            return "Unknown command '%s'. Type help." % cmd


func _onoff(v: bool) -> String:
    return "on" if v else "off"


func _teleport(p: Vector3) -> void:
    if game != null and game.has_method("teleport_hero"):
        game.teleport_hero(p)


func write_report() -> String:
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://bugreports"))
    var s := stats()
    var d := Time.get_datetime_dict_from_system()
    var name := "report_%04d%02d%02d-%02d%02d%02d.txt" % [d.year, d.month, d.day, d.hour, d.minute, d.second]
    var path := "user://bugreports/" + name
    var f := FileAccess.open(path, FileAccess.WRITE)
    if f == null:
        Log.error("DEBUG", "cannot write bug report " + path)
        return ""
    f.store_line("Aeloria: Fourfold Tides bug report")
    f.store_line("version: %s  commit: %s" % [GameState.VERSION, GameState.COMMIT])
    f.store_line("engine: " + str(Engine.get_version_info().get("string", "?")))
    f.store_line("device: " + OS.get_model_name() + " / " + OS.get_name())
    f.store_line("zone: %s  position: %s  quest: %s" % [GameState.zone, str(s["hero_pos"]), GameState.quest_stage])
    f.store_line("fps: %d  frame_ms: %.1f  worst5s_ms: %.1f" % [int(s["fps"]), float(s["frame_ms"]), float(s["worst5"])])
    f.store_line("quality: %s  settings: %s" % [Settings.quality_id(), JSON.stringify(Settings.to_dict())])
    f.store_line("screenshot: none")
    f.store_line("--- last 10 commands ---")
    for c in history:
        f.store_line(c)
    f.store_line("--- last 60 log lines ---")
    for line in Log.recent(0, 60):
        f.store_line(line)
    f.close()
    var abs_path := ProjectSettings.globalize_path(path)
    if DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD):
        DisplayServer.clipboard_set(abs_path)
    Log.info("DEBUG", "bug report written: " + path)
    return path
