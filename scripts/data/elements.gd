class_name Elements
extends RefCounted
## Element ids, names and colours (Book 2 part 16). Aelin has all four from the start.

const FIRE := 1
const WATER := 2
const ICE := 3
const LIGHTNING := 4

const IDS := [FIRE, WATER, ICE, LIGHTNING]
const NAMES := {FIRE: "Fire", WATER: "Water", ICE: "Ice", LIGHTNING: "Lightning"}
const COLORS := {
    FIRE: Color("#FF7A3C"),
    WATER: Color("#4FB8FF"),
    ICE: Color("#A8E6FF"),
    LIGHTNING: Color("#B58CFF"),
}
const SHORT := {FIRE: "F", WATER: "W", ICE: "I", LIGHTNING: "L"}


static func valid(e: int) -> bool:
    return IDS.has(e)


static func cycle(e: int) -> int:
    var i := IDS.find(e)
    if i < 0:
        return FIRE
    return IDS[(i + 1) % IDS.size()]


static func name_of(e: int) -> String:
    return str(NAMES.get(e, "Fire"))


static func color_of(e: int) -> Color:
    return COLORS.get(e, COLORS[FIRE])


static func from_name(s: String) -> int:
    var t := s.strip_edges().to_lower()
    for id in IDS:
        if str(NAMES[id]).to_lower() == t:
            return id
    return 0
