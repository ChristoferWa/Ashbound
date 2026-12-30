extends RefCounted

const LOADOUTS := {
	"vanguard": ["shield_bash", "iron_fortress", "crushing_strike"],
	"shade": ["shadowstep", "venom_burst", "fan_of_blades"],
	"ashweaver": ["flame_wave", "frost_nova", "arc_lightning"],
	"revenant": ["blood_rush", "soul_cleave", "last_stand"]
}

# Seconds, reach in world pixels, flat damage before resistance, HUD glyph, palette.
const DATA := {
	"shield_bash": [8, 84, 19, "SB", "ffca76"],
	"iron_fortress": [20, 0, 0, "IF", "99d9ff"],
	"crushing_strike": [12, 103, 42, "CS", "ff924a"],
	"shadowstep": [7, 152, 0, "SS", "b19bff"],
	"venom_burst": [12, 132, 9, "VB", "a6ee61"],
	"fan_of_blades": [10, 248, 15, "FB", "bce9fa"],
	"flame_wave": [10, 202, 21, "FW", "ff6938"],
	"frost_nova": [14, 146, 14, "FN", "70efff"],
	"arc_lightning": [12, 196, 26, "AL", "b8afff"],
	"blood_rush": [15, 0, 0, "BR", "ff5677"],
	"soul_cleave": [14, 97, 34, "SC", "76ffd6"],
	"last_stand": [22, 0, 0, "LS", "ffad69"]
}
const DURATIONS := {"iron_fortress": 5.0, "blood_rush": 4.0, "last_stand": 6.0}

static func valid(character: String, id: String) -> bool:
	return id in LOADOUTS.get(character, [])

static func entry(id: String) -> Dictionary:
	if not DATA.has(id):
		return {}
	var row: Array = DATA[id]
	return {"id":id, "name":id.capitalize(), "cooldown":float(row[0]), "reach":float(row[1]),
		"damage":row[2], "glyph":row[3], "color":Color(row[4]), "duration":DURATIONS.get(id, 0.0)}
