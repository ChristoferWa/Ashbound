extends RefCounted

const DEFAULT := "vanguard"
const ROSTER := {
	"vanguard": {
		"name": "The Vanguard", "weapon": "longsword",
		"description": "Balanced melee defender",
		"passive": "Bulwark: block 1 extra damage (minimum 1 taken). Perfect parries cut recovery by 0.10s.",
		"requirement": "Available from the start", "goal": 0,
		"modifiers": {"guard": 1, "parry_refund": 0.10}
	},
	"shade": {
		"name": "The Shade", "weapon": "daggers",
		"description": "Mobile duelist",
		"passive": "Viper: 6% shorter dodge cooldown. Second combo hits poison. Critical hits deal +10% against poisoned foes.",
		"requirement": "Defeat 50 enemies", "goal": 50,
		"modifiers": {"dodge": 0.94, "poison_step": 2, "critical": 1.10}
	},
	"ashweaver": {
		"name": "The Ashweaver", "weapon": "spear",
		"description": "Elemental reach fighter",
		"passive": "Kindle: combo openers ignite. Deal +6% against burning, poisoned or bleeding foes.",
		"requirement": "Defeat the Executioner in biome 1", "goal": 1,
		"modifiers": {"fire_step": 1, "afflicted": 1.06}
	},
	"revenant": {
		"name": "The Revenant", "weapon": "greatsword",
		"description": "High-risk heavy striker",
		"passive": "Defiance: at 35 HP or less, deal +12% direct damage and take +10% damage.",
		"requirement": "Reach biome 3", "goal": 3,
		"modifiers": {"threshold": 35, "outgoing": 1.12, "incoming_percent": 110}
	},
}

var _selected := DEFAULT
var _unlocked := [DEFAULT]
var _counts := {}
# Unlocks this build does not know. Kept so a later build can honour them.
var _inactive := []

func available() -> Array:
	return ROSTER.keys()

func unlocked() -> Array:
	return _unlocked.duplicate()

func selected_id() -> String:
	return _selected

func modifiers() -> Dictionary:
	return ROSTER[_selected].modifiers.duplicate()

func starting_equipment() -> Dictionary:
	return {"weapon": ROSTER[_selected].weapon, "shield": "shield"}

func evaluate(stats: Dictionary) -> Array:
	var gained := []
	_counts = {
		"vanguard": 0,
		"shade": stats.get("enemies_defeated", 0),
		"ashweaver": stats.get("bestiary", {}).get("executioner", 0),
		"revenant": stats.get("deepest_biome", 0),
	}
	for id in ROSTER:
		if id not in _unlocked and _counts[id] >= ROSTER[id].goal:
			_unlocked.append(id)
			gained.append(id)
	return gained

func progress(id: String) -> int:
	if not ROSTER.has(id):
		return 0
	var goal: int = ROSTER[id].goal
	return goal if id in _unlocked else clampi(_counts.get(id, 0), 0, goal)

func serialize() -> Dictionary:
	return {"selected": _selected, "unlocked": unlocked() + _inactive}

# Read only the optional character section. Never merge a run into the ledger.
func restore(data: Dictionary, stats: Dictionary) -> void:
	_unlocked = [DEFAULT]
	_inactive = []
	if data.get("unlocked") is Array:
		for id in data.unlocked:
			if id is String and ROSTER.has(id) and id not in _unlocked:
				_unlocked.append(id)
			elif id is String and not ROSTER.has(id) and id not in _inactive:
				_inactive.append(id)
	evaluate(stats)
	var pick = data.get("selected")
	_selected = pick if pick is String and pick in _unlocked else DEFAULT

func read_profile(profile: Dictionary) -> void:
	var data = profile.get("characters")
	restore(data if data is Dictionary else {}, profile.get("statistics", {}))

# Called on a copy already being committed, including after Ledger.merge.
static func record_unlocks(profile: Dictionary) -> void:
	var roster := new()
	roster.read_profile(profile)
	profile["characters"] = roster.serialize()

# Only the pre-run draft changes here. SaveService checks the live run lock
# before committing a draft and never exposes a mutable runtime selection.
func choose(id: String, active_run: bool) -> bool:
	if active_run or id not in _unlocked:
		return false
	_selected = id
	return true
