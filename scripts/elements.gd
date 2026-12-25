class_name Elem
## Element ids, colours, reaction table and reaction labels.
## Kept as constants so combat code allocates nothing at runtime.

const NONE := 0
const FIRE := 1
const WATER := 2
const ICE := 3
const LIGHTNING := 4

const NAMES: Array[String] = ["None", "Fire", "Water", "Ice", "Lightning"]

const COLORS: Array[Color] = [
	Color(0.85, 0.88, 0.95),
	Color(1.0, 0.45, 0.16),
	Color(0.20, 0.58, 1.0),
	Color(0.55, 0.92, 1.0),
	Color(0.72, 0.45, 1.0),
]

# Reaction ids
const RXN_NONE := 0
const RXN_MELT := 1
const RXN_VAPORIZE := 2
const RXN_FREEZE := 3
const RXN_OVERLOAD := 4
const RXN_SUPERCONDUCT := 5
const RXN_SHOCK := 6

const RXN_NAMES: Array[String] = ["", "MELT", "VAPORIZE", "FREEZE", "OVERLOAD", "SUPERCONDUCT", "SHOCK"]

const RXN_COLORS: Array[Color] = [
	Color(1, 1, 1),
	Color(1.0, 0.62, 0.25),   # melt: hot orange
	Color(1.0, 0.75, 0.45),   # vaporize: steam gold
	Color(0.62, 0.95, 1.0),   # freeze: pale cyan
	Color(1.0, 0.35, 0.55),   # overload: hot pink
	Color(0.72, 0.55, 1.0),   # superconduct: violet
	Color(0.45, 0.70, 1.0),   # shock: blue violet
]

# Packed reaction table: index = existing * 5 + incoming.
# Value = reaction_id * 100 + (multiplier * 10). 0 = same/none.
# Order matters: Melt 2x = fire onto ice, Vaporize 2x = water onto fire; reversed = 1.5x.
const _TABLE: PackedInt32Array = [
	0, 0, 0, 0, 0,
	0, 0, 215, 120, 425,     # existing FIRE  + water=vaporize 1.5, ice=melt 2.0, lightning=overload 2.5
	0, 220, 0, 310, 612,     # existing WATER + fire=vaporize 2.0, ice=freeze, lightning=shock 1.2
	0, 115, 310, 0, 515,     # existing ICE   + fire=melt 1.5, water=freeze, lightning=superconduct 1.5
	0, 425, 612, 515, 0,     # existing LIGHTNING + fire=overload, water=shock, ice=superconduct
]

## Returns reaction_id * 100 + multiplier*10, or 0 when there is no reaction.
static func react(existing: int, incoming: int) -> int:
	if existing <= 0 or existing > 4 or incoming <= 0 or incoming > 4:
		return 0
	return _TABLE[existing * 5 + incoming]

static func next_element(e: int) -> int:
	return (e % 4) + 1

## "VAPORIZE 2.0x" without allocating every frame: only called on reactions.
static func reaction_label(code: int) -> String:
	var rid: int = code / 100
	var tenths: int = code % 100
	return "%s %d.%dx" % [RXN_NAMES[rid], tenths / 10, tenths % 10]
