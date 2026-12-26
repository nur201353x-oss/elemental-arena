extends Node
## Minimal save autoload for M1 (Book 6.4 layout):
## user://aeloria_save.json = {version, settings:{}, state:{}, flags:{}}
## A corrupt file falls back to the backup copy aeloria_save.bak, then to a clean file.

const PATH := "user://aeloria_save.json"
const BAK := "user://aeloria_save.bak"
const VERSION := 1
const TOP_KEYS := ["version", "settings", "state", "flags"]

var data: Dictionary = {"version": VERSION, "settings": {}, "state": {}, "flags": {}}
var dirty: bool = false
var loaded: bool = false
var load_note: String = ""


func load_file() -> void:
    loaded = true
    load_note = "fresh"
    data = _fresh()
    if not FileAccess.file_exists(PATH):
        return
    var parsed = _read_json(PATH)
    if not (parsed is Dictionary):
        Log.warn("SAVE", "save file is corrupt, trying backup")
        parsed = _read_json(BAK) if FileAccess.file_exists(BAK) else null
        if not (parsed is Dictionary):
            Log.warn("SAVE", "backup is missing or corrupt, starting clean")
            return
        load_note = "backup"
    var d: Dictionary = parsed
    for key in d.keys():
        if not TOP_KEYS.has(key):
            Log.warn("SAVE", "unknown key dropped: " + str(key))
    if int(d.get("version", -1)) != VERSION:
        Log.warn("SAVE", "save version mismatch (%s != %d), starting clean" % [str(d.get("version", "?")), VERSION])
        return
    data = _fresh()
    for section in ["settings", "state", "flags"]:
        if d.has(section) and d[section] is Dictionary:
            data[section] = d[section]
        elif d.has(section):
            Log.warn("SAVE", "section '%s' has a bad type, dropped" % section)
    load_note = "loaded"
    Log.info("SAVE", "loaded %s (%s)" % [PATH, load_note])


func section(name: String) -> Dictionary:
    if not loaded:
        load_file()
    if data.has(name) and data[name] is Dictionary:
        return data[name]
    return {}


func get_value(key_path: String, default_value = null):
    if not loaded:
        load_file()
    var slash := key_path.find("/")
    if slash < 0:
        return default_value
    var sec: Dictionary = section(key_path.substr(0, slash))
    return sec.get(key_path.substr(slash + 1), default_value)


func set_value(key_path: String, value) -> void:
    if not loaded:
        load_file()
    var slash := key_path.find("/")
    if slash < 0:
        return
    var sec_name := key_path.substr(0, slash)
    if not data.has(sec_name) or not (data[sec_name] is Dictionary):
        data[sec_name] = {}
    data[sec_name][key_path.substr(slash + 1)] = value
    dirty = true


func erase_key(key_path: String) -> void:
    var slash := key_path.find("/")
    if slash >= 0:
        var sec_name := key_path.substr(0, slash)
        if data.has(sec_name) and data[sec_name] is Dictionary:
            data[sec_name].erase(key_path.substr(slash + 1))
            dirty = true


func save() -> bool:
    if FileAccess.file_exists(PATH):
        var src := FileAccess.open(PATH, FileAccess.READ)
        if src != null:
            var txt := src.get_as_text()
            src.close()
            var bak := FileAccess.open(BAK, FileAccess.WRITE)
            if bak != null:
                bak.store_string(txt)
                bak.close()
    var f := FileAccess.open(PATH, FileAccess.WRITE)
    if f == null:
        Log.error("SAVE", "cannot write " + PATH)
        return false
    f.store_string(JSON.stringify(data, "  "))
    f.close()
    dirty = false
    return true


func has_save() -> bool:
    if not loaded:
        load_file()
    var st: Dictionary = section("state")
    return bool(st.get("started", false))


func delete_all() -> void:
    DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
    DirAccess.remove_absolute(ProjectSettings.globalize_path(BAK))
    data = _fresh()
    loaded = true
    load_note = "deleted"
    Log.info("SAVE", "save deleted")


func _fresh() -> Dictionary:
    return {"version": VERSION, "settings": {}, "state": {}, "flags": {}}


func _read_json(path: String):
    var f := FileAccess.open(path, FileAccess.READ)
    if f == null:
        return null
    var txt := f.get_as_text()
    f.close()
    var parsed = JSON.parse_string(txt)
    return parsed
