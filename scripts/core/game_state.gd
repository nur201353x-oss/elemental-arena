extends Node
## Persistent game state shared by the UI, the debug tools and the save file.
## M1 keeps the small set of fields the overlay and the UI shell show.

signal changed(key: String)

const VERSION := "0.1.0"
const COMMIT := "m1"
const HERO_NAME := "Aelin"
const HERO_TITLE := "Aelin, the Fourfold"
const MAX_HP := 1000.0
const MAX_STAMINA := 100.0
const STATE_KEYS := ["started", "zone", "pos", "quest_stage", "lumen", "level", "weapon_level", "element", "play_time"]

var zone: String = "solmere"
var pos: Vector3 = Vector3.ZERO
var quest_stage: String = "prologue_1"
var lumen: int = 0
var level: int = 1
var weapon_level: int = 1
var element: int = 1
var hp: float = MAX_HP
var stamina: float = MAX_STAMINA
var burst: float = 0.0
var in_combat: bool = false
var play_time: float = 0.0
var flags: Dictionary = {"chests": {}, "shrines": {}}
var explored_chunks: Dictionary = {}   # Vector2i -> true (fog lift on the full map)
var star_shards: Dictionary = {"cindralis": 0, "mareth_basin": 0, "vaelspire": 0, "keraun_steppe": 0, "total": 0}
var verified_checks: int = 0


func _ready() -> void:
    reload()
    _validate_boot()


## Reads the saved state fields (calls Save.load_file() first).
func reload() -> void:
    Save.load_file()
    var st: Dictionary = Save.section("state")
    for key in st.keys():
        if not STATE_KEYS.has(key):
            Log.warn("SAVE", "unknown state key dropped: " + str(key))
    zone = str(st.get("zone", "solmere"))
    var p = st.get("pos", [0.0, 0.0, 0.0])
    if p is Array and p.size() == 3:
        pos = Vector3(float(p[0]), float(p[1]), float(p[2]))
    quest_stage = str(st.get("quest_stage", "prologue_1"))
    lumen = int(st.get("lumen", 0))
    level = clampi(int(st.get("level", 1)), 1, 10)
    weapon_level = clampi(int(st.get("weapon_level", 1)), 1, 3)
    element = int(st.get("element", 1))
    if not Elements.valid(element):
        element = Elements.FIRE
    play_time = float(st.get("play_time", 0.0))
    flags = {"chests": {}, "shrines": {}}
    var fl: Dictionary = Save.section("flags")
    for k in fl.keys():
        if (k == "chests" or k == "shrines") and fl[k] is Dictionary:
            flags[k] = fl[k]


func _validate_boot() -> void:
    var tables = preload("res://scripts/data/data_tables.gd")
    var res: Dictionary = tables.validate()
    verified_checks = int(res.get("checked", 0))
    if int(res.get("errors", 0)) > 0:
        Log.warn("DATA", "data validation found %d problem(s); bad entries skipped" % int(res.get("errors", 0)))


func reset() -> void:
    zone = "solmere"
    pos = Vector3.ZERO
    quest_stage = "prologue_1"
    lumen = 0
    level = 1
    weapon_level = 1
    element = 1
    hp = MAX_HP
    stamina = MAX_STAMINA
    burst = 0.0
    play_time = 0.0
    flags = {"chests": {}, "shrines": {}}
    explored_chunks = {}
    changed.emit("reset")


func mark_started() -> void:
    Save.set_value("state/started", true)
    Save.set_value("state/zone", zone)
    Save.set_value("state/quest_stage", quest_stage)
    Save.set_value("state/element", element)
    for k in ["chests", "shrines"]:
        Save.set_value("flags/" + k, flags[k])
    Save.save()


func save_state(hero_pos: Vector3) -> void:
    pos = hero_pos
    Save.set_value("state/started", true)
    Save.set_value("state/zone", zone)
    Save.set_value("state/pos", [snappedf(pos.x, 0.01), snappedf(pos.y, 0.01), snappedf(pos.z, 0.01)])
    Save.set_value("state/quest_stage", quest_stage)
    Save.set_value("state/lumen", lumen)
    Save.set_value("state/level", level)
    Save.set_value("state/weapon_level", weapon_level)
    Save.set_value("state/element", element)
    Save.set_value("state/play_time", snappedf(play_time, 0.1))
    Save.set_value("flags/chests", flags["chests"])
    Save.set_value("flags/shrines", flags["shrines"])
    Save.save()


func set_quest(stage: String) -> bool:
    var tables = preload("res://scripts/data/data_tables.gd")
    if not tables.QUEST_STAGES.has(stage):
        Log.warn("CORE", "unknown quest stage: " + stage)
        return false
    quest_stage = stage
    Save.set_value("state/quest_stage", stage)
    Save.save()
    changed.emit("quest_stage")
    return true


func set_element(e: int) -> void:
    if not Elements.valid(e):
        Log.error("ELEM", "bad element id %s, defaulting to fire" % str(e))
        e = Elements.FIRE
    element = e
    changed.emit("element")


func cycle_element() -> int:
    element = Elements.cycle(element)
    changed.emit("element")
    return element


func add_lumen(n: int) -> void:
    lumen = maxi(0, lumen + n)
    changed.emit("lumen")


func zone_name() -> String:
    var tables = preload("res://scripts/data/data_tables.gd")
    return str(tables.ZONES.get(zone, {}).get("name", "Aeloria"))


func quest_text() -> String:
    var tables = preload("res://scripts/data/data_tables.gd")
    return str(tables.QUEST_STAGES.get(quest_stage, {}).get("text", "Prologue: The Dry Fountain"))


func waypoint_distance(from: Vector3) -> float:
    return Vector2(from.x, from.z).length()
