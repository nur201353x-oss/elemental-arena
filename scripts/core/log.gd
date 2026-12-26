extends Node
## Book 7.2 logger autoload.
## Log.info(tag, msg), Log.warn(tag, msg), Log.error(tag, msg).
## Every line: time, frame number, tag. INFO is hidden in release builds.
## Writes user://logs/aeloria.log, rotates at 1 MB, keeps the last 3 files.
## Log.error also writes a crash entry with the last 150 log lines.

const LOG_DIR := "user://logs"
const LOG_FILE := "user://logs/aeloria.log"
const CRASH_DIR := "user://logs"
const MAX_BYTES := 1024 * 1024
const RING_MAX := 150
const TAGS := ["WORLD", "STREAM", "HERO", "COMBAT", "ELEM", "AI", "BOSS", "UI", "SAVE", "AUDIO", "VFX", "PERF", "DATA", "DEBUG", "BOOT", "TEST"]

var verbose: bool = OS.is_debug_build() or OS.has_feature("debug_tools")
var lines: PackedStringArray = PackedStringArray()
var levels: PackedInt32Array = PackedInt32Array()
var tags: PackedStringArray = PackedStringArray()
var error_count: int = 0
var warn_count: int = 0
var crash_note: String = ""
var last_crash_path: String = ""
var boot_summary: String = ""
var game: Node = null

var _file: FileAccess = null
var _bytes: int = 0
var _warn_last: Dictionary = {}
var _last_crash_ms: int = -100000
var _boot_ms: int = 0

signal crash_saved(path: String)


func _ready() -> void:
    process_mode = Node.PROCESS_MODE_ALWAYS
    _boot_ms = Time.get_ticks_msec()
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(LOG_DIR))
    _rotate_if_needed()
    _open_file()


func info(tag: String, msg: String) -> void:
    var line := _format(0, tag, msg)
    _push(line, 0, tag)
    if verbose:
        print("LOG ", line)


func warn(tag: String, msg: String) -> void:
    var key := tag + "|" + msg
    var now := Time.get_ticks_msec()
    if _warn_last.has(key) and now - int(_warn_last[key]) < 1000:
        return
    _warn_last[key] = now
    if _warn_last.size() > 256:
        _warn_last.clear()
    warn_count += 1
    var line := _format(1, tag, msg)
    _push(line, 1, tag)
    print("LOG ", line)


func error(tag: String, msg: String) -> void:
    error_count += 1
    var line := _format(2, tag, msg)
    _push(line, 2, tag)
    print("LOG ", line)
    write_crash(msg)


## Boot line: version, commit, engine version, renderer, quality and device name.
func boot(version: String, commit: String, quality: String) -> void:
    var renderer := str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "gl_compatibility"))
    var device := OS.get_model_name() + " / " + OS.get_name()
    boot_summary = "Aeloria: Fourfold Tides %s commit %s | engine %s | renderer %s (GLES3 Compatibility) | quality %s | device %s" % [version, commit, Engine.get_version_info().get("string", "?"), renderer, quality, device]
    info("BOOT", boot_summary)


## Writes a crash entry: last 150 log lines plus the message, to user://logs/crash_<time>.txt.
func write_crash(msg: String) -> String:
    var now := Time.get_ticks_msec()
    if now - _last_crash_ms < 2000:
        return last_crash_path
    _last_crash_ms = now
    var path := "%s/crash_%s.txt" % [CRASH_DIR, _stamp()]
    var f := FileAccess.open(path, FileAccess.WRITE)
    if f == null:
        return ""
    f.store_line("Aeloria: Fourfold Tides crash entry")
    f.store_line("time: " + Time.get_datetime_string_from_system(true))
    f.store_line("engine: " + str(Engine.get_version_info().get("string", "?")))
    f.store_line("device: " + OS.get_model_name() + " / " + OS.get_name())
    f.store_line("message: " + msg)
    f.store_line("--- last %d log lines ---" % lines.size())
    for i in lines.size():
        f.store_line(lines[i])
    f.close()
    last_crash_path = path
    crash_note = "Crash saved: " + path.get_file()
    crash_saved.emit(path)
    return path


## Last `count` lines at level >= min_level (0 info, 1 warn, 2 error).
func recent(min_level: int, count: int) -> PackedStringArray:
    var out := PackedStringArray()
    var i := lines.size() - 1
    while i >= 0 and out.size() < count:
        if levels[i] >= min_level:
            out.append(lines[i])
        i -= 1
    out.reverse()
    return out


func all_lines() -> PackedStringArray:
    return lines


func _format(level: int, tag: String, msg: String) -> String:
    var ms := Time.get_ticks_msec()
    var t := "%s.%03d" % [Time.get_time_string_from_system(), ms % 1000]
    var lname: String = ["INFO", "WARN", "ERROR"][level]
    return "[%s] [%d] [%s] %s %s" % [t, Engine.get_process_frames(), tag, lname, msg]


func _push(line: String, level: int, tag: String) -> void:
    lines.append(line)
    levels.append(level)
    tags.append(tag)
    if lines.size() > RING_MAX:
        lines.remove_at(0)
        levels.remove_at(0)
        tags.remove_at(0)
    if _file != null:
        _file.store_line(line)
        if level >= 1:
            _file.flush()
        _bytes += line.length() + 1
        if _bytes >= MAX_BYTES:
            if _file != null:
                _file.close()
                _file = null
            _rotate_if_needed()
            _open_file()


func _stamp() -> String:
    var d := Time.get_datetime_dict_from_system()
    return "%04d%02d%02d-%02d%02d%02d-%03d" % [d.year, d.month, d.day, d.hour, d.minute, d.second, Time.get_ticks_msec() % 1000]


func _rotate_if_needed() -> void:
    var path := ProjectSettings.globalize_path(LOG_FILE)
    if not FileAccess.file_exists(LOG_FILE):
        return
    var len := 0
    var f := FileAccess.open(LOG_FILE, FileAccess.READ)
    if f != null:
        len = f.get_length()
        f.close()
    if len < MAX_BYTES:
        return
    DirAccess.remove_absolute(path + ".2")
    DirAccess.rename_absolute(path + ".1", path + ".2")
    DirAccess.rename_absolute(path, path + ".1")


func _open_file() -> void:
    var exists := FileAccess.file_exists(LOG_FILE)
    _file = FileAccess.open(LOG_FILE, FileAccess.READ_WRITE if exists else FileAccess.WRITE)
    if _file == null:
        return
    _file.seek_end()
    _bytes = _file.get_length()
