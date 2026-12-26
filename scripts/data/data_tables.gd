extends RefCounted
## Data tables from Book 2/3/4/6 and the boot validation from Book 7.6.
## A bad entry logs "DATA <table> <id>" and is skipped, never a crash.

static var ZONES := {
    "solmere": {"name": "Solmere", "kind": "town", "palette": "town", "center": Vector2(0, 0), "radius": 112.0},
    "cindralis": {"name": "Cindralis", "kind": "fire", "palette": "fire", "center": Vector2(0, -330), "radius": 150.0},
    "mareth_basin": {"name": "Mareth Basin", "kind": "water", "palette": "water", "center": Vector2(0, 330), "radius": 150.0},
    "vaelspire": {"name": "Vaelspire", "kind": "ice", "palette": "ice", "center": Vector2(-330, 0), "radius": 150.0},
    "keraun_steppe": {"name": "Keraun Steppe", "kind": "lightning", "palette": "lightning", "center": Vector2(330, 0), "radius": 150.0},
    "silverreach": {"name": "the Silverreach", "kind": "sea", "palette": "water", "center": Vector2(0, 0), "radius": 0.0},
    "titans_crown": {"name": "the Titan's Crown", "kind": "mountains", "palette": "ice", "center": Vector2(0, 0), "radius": 0.0},
}
const LANDMARKS := {
    "starwell": {"zone": "solmere", "name": "Starwell Fountain", "pos": Vector2(0, 0)},
}
static var ENEMIES := {
    "slime": {"name": "Slime", "hp": 220, "damage": 40, "range": 2.0},
    "wisp": {"name": "Wisp", "hp": 160, "damage": 35, "range": 8.0},
    "aegis_sentinel": {"name": "Aegis Sentinel", "hp": 420, "damage": 70, "range": 2.5},
    "stonehide_brute": {"name": "Stonehide Brute", "hp": 1200, "damage": 110, "range": 3.0},
    "skyrend_falcon": {"name": "Skyrend Falcon", "hp": 200, "damage": 45, "range": 10.0},
}
const ENEMY_NAMES := {
    "fire": {"slime": "Cinderslime", "wisp": "Emberwisp"},
    "water": {"slime": "Dewdrop Slime", "wisp": "Tidewisp"},
    "ice": {"slime": "Rimeslime", "wisp": "Frostwisp"},
    "lightning": {"slime": "Staticslime", "wisp": "Stormwisp"},
}
static var BOSSES := {
    "ignara": {"name": "Ignara, the Cinder Sovereign", "zone": "cindralis", "element": 1, "hp": 6000},
    "marethis": {"name": "Marethis, the Tidal Leviathan", "zone": "mareth_basin", "element": 2, "hp": 6000},
    "vaelith": {"name": "Vaelith, the Frozen Regent", "zone": "vaelspire", "element": 3, "hp": 6000},
    "zephyron": {"name": "Zephyron, the Storm Herald", "zone": "keraun_steppe", "element": 4, "hp": 6000},
}
static var ITEMS := {
    "lumen": {"name": "Lumen", "kind": "currency"},
    "star_shard": {"name": "Star Shard", "kind": "collectible"},
    "emberstone": {"name": "Emberstone", "kind": "material"},
    "tidesalt": {"name": "Tidesalt", "kind": "material"},
    "rime_glass": {"name": "Rime Glass", "kind": "material"},
    "stormpepper": {"name": "Stormpepper", "kind": "material"},
    "chest_key": {"name": "Chest Key", "kind": "key"},
}
static var RECIPES := {
    "hearty_stew": {"name": "Hearty Stew", "heal": 600, "item": "stormpepper"},
    "tide_broth": {"name": "Tide Broth", "heal": 300, "item": "tidesalt"},
    "ember_tea": {"name": "Ember Tea", "heal": 300, "item": "emberstone"},
    "frost_bun": {"name": "Frost Bun", "heal": 300, "item": "rime_glass"},
    "storm_skewer": {"name": "Storm Skewer", "buff": 0.1, "item": "stormpepper"},
    "tide_cake": {"name": "Tide Cake", "stamina": 20, "item": "tidesalt"},
}
static var QUESTS := {
    "prologue": {"name": "Prologue: The Dry Fountain", "zone": "solmere", "stages": ["prologue_1", "prologue_2"]},
    "cindralis": {"name": "Cindralis: The Sunken Forge", "zone": "cindralis", "stages": ["cindralis_1", "cindralis_2"]},
    "mareth_basin": {"name": "Mareth Basin: The Flooded Ruins", "zone": "mareth_basin", "stages": ["mareth_basin_1", "mareth_basin_2"]},
    "vaelspire": {"name": "Vaelspire: The Weeping Statues", "zone": "vaelspire", "stages": ["vaelspire_1", "vaelspire_2"]},
    "keraun_steppe": {"name": "Keraun Steppe: The Coils", "zone": "keraun_steppe", "stages": ["keraun_steppe_1", "keraun_steppe_2"]},
    "finale": {"name": "Finale: The Starwell Choice", "zone": "solmere", "stages": ["finale_1", "finale_2"]},
}
static var QUEST_STAGES := {
    "prologue_1": {"quest": "prologue", "text": "Find Warden Mirelle at the Starwell Fountain"},
    "prologue_2": {"quest": "prologue", "text": "Fill the Starwell: find 3 leak points"},
    "cindralis_1": {"quest": "cindralis", "text": "Relight the Sunken Forge"},
    "cindralis_2": {"quest": "cindralis", "text": "Calm Ignara at Emberthroat Volcano"},
    "mareth_basin_1": {"quest": "mareth_basin", "text": "Cross the flooded ruins"},
    "mareth_basin_2": {"quest": "mareth_basin", "text": "Calm Marethis under Lake Mirelle"},
    "vaelspire_1": {"quest": "vaelspire", "text": "Melt the Weeping Statues"},
    "vaelspire_2": {"quest": "vaelspire", "text": "Calm Vaelith on Hollow Crown Glacier"},
    "keraun_steppe_1": {"quest": "keraun_steppe", "text": "Charge the three coils"},
    "keraun_steppe_2": {"quest": "keraun_steppe", "text": "Calm Zephyron at the Split Sky Altar"},
    "finale_1": {"quest": "finale", "text": "Return to the Starwell"},
    "finale_2": {"quest": "finale", "text": "Make your choice"},
}
const DAILY_TASKS := ["Clear a camp", "Open a chest", "Ring a bell", "Win a timed trial", "Collect 3 items", "Beat a Warden again"]


## Validates every table: unique ids, numbers in range, references exist.
## Returns {"checked": int, "errors": int}. Bad entries are skipped (erased), never a crash.
static func validate() -> Dictionary:
    var checked := 0
    var errors := 0
    for id in ZONES.keys():
        checked += 1
        var z = ZONES[id]
        if not (z is Dictionary) or not z.has("name") or float(z.get("radius", -1.0)) < 0.0 or not ["town", "fire", "water", "ice", "lightning", "sea", "mountains"].has(str(z.get("kind", ""))):
            errors += 1
            Log.warn("DATA", "ZONES %s" % str(id))
            ZONES.erase(id)
    for id in ENEMIES.keys():
        checked += 1
        var e = ENEMIES[id]
        if not (e is Dictionary) or int(e.get("hp", 0)) <= 0 or int(e.get("hp", 0)) > 10000 or int(e.get("damage", 0)) <= 0 or float(e.get("range", 0.0)) <= 0.0:
            errors += 1
            Log.warn("DATA", "ENEMIES %s" % str(id))
            ENEMIES.erase(id)
    for id in BOSSES.keys():
        checked += 1
        var b = BOSSES[id]
        if not (b is Dictionary) or int(b.get("hp", 0)) != 6000 or not ZONES.has(str(b.get("zone", ""))) or not Elements.valid(int(b.get("element", 0))):
            errors += 1
            Log.warn("DATA", "BOSSES %s" % str(id))
            BOSSES.erase(id)
    for id in ITEMS.keys():
        checked += 1
        var it = ITEMS[id]
        if not (it is Dictionary) or str(it.get("name", "")) == "":
            errors += 1
            Log.warn("DATA", "ITEMS %s" % str(id))
            ITEMS.erase(id)
    for id in RECIPES.keys():
        checked += 1
        var r = RECIPES[id]
        if not (r is Dictionary) or (r.has("item") and not ITEMS.has(str(r["item"]))) or int(r.get("heal", 0)) < 0 or int(r.get("heal", 0)) > 1000:
            errors += 1
            Log.warn("DATA", "RECIPES %s" % str(id))
            RECIPES.erase(id)
    for id in QUESTS.keys():
        checked += 1
        var q = QUESTS[id]
        if not (q is Dictionary) or not ZONES.has(str(q.get("zone", ""))) or not (q.get("stages", []) is Array) or q.get("stages", []).is_empty():
            errors += 1
            Log.warn("DATA", "QUESTS %s" % str(id))
            QUESTS.erase(id)
            continue
        for st in q["stages"]:
            if not QUEST_STAGES.has(str(st)) or str(QUEST_STAGES[str(st)].get("quest", "")) != str(id):
                errors += 1
                Log.warn("DATA", "QUEST_STAGES %s" % str(st))
                QUEST_STAGES.erase(str(st))
    return {"checked": checked, "errors": errors}
