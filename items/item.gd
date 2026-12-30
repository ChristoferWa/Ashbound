extends Resource

enum Tier { COMMON, UNCOMMON, RARE, EPIC, LEGENDARY }
enum Slot { WEAPON, SHIELD }

@export var title: String
@export var visual_id: StringName
@export var slot: Slot = Slot.WEAPON
@export var rarity: Tier = Tier.COMMON
@export var damage: float
@export var speed: float # Attacks per second
@export var reach: float
@export var block: float # Percentage points
@export var mobility: float # Percentage points
@export var modifiers: Dictionary[String, float] = {}
@export var affixes: Array[String] = []

const EFFECTS := {
	"scorching": "Scorching · +8% direct damage to burning enemies",
	"combustion": "Combustion · burning kills deal 5 to up to 2 foes within 85 px, 2s cooldown",
	"ember_strike": "Ember Strike · every third connecting swing burns one foe for 4 ticks of 2 at 0.5s intervals. Resets after 4s idle",
	"heatwave": "Heatwave · hitting a burning foe deals 3 fire damage to one other foe within 100 px, 1.5s cooldown",
	"toxic_edge": "Toxic Edge · poison on hit, 2 damage every 0.8s for 4 ticks",
	"corrosion": "Corrosion · +7% direct damage to poisoned enemies",
	"virulent": "Virulent · poisoned kills spread 3 poison ticks to one foe within 100 px, 3s cooldown",
	"venom_harvest": "Venom Harvest · poisoned kills heal 3 below 70 HP, 6s cooldown",
	"chilling": "Chilling · hits slow approach by 20% for 1.5s (10% on bosses)",
	"shatter": "Shatter · +15% damage to chilled foes, consuming chill and preventing rechill for 2.5s",
	"frozen_guard": "Frozen Guard · perfect parry chills up to 3 foes within 100 px for 1.5s",
	"winters_grasp": "Winter’s Grasp · hitting a chilled foe chills up to 2 others within 100 px, 3s cooldown",
	"conductive": "Conductive · +2 lightning damage to foes shocked by lightning within 3s",
	"static_charge": "Static Charge · every third connecting swing deals 3 lightning to one target. Resets after 3s idle",
	"stormbound": "Stormbound · Static Charge arcs for 5 to up to 2 other foes within 130 px, 2s cooldown",
	"thunder_guard": "Thunder Guard · perfect parry shocks up to 2 foes within 100 px for 4, 2s cooldown",
	"executioners_edge": "Executioner’s Edge · +12% direct damage to foes at 30% health or less",
	"momentum": "Momentum · dodge for +8% attack speed for 1.5s, 3s cooldown",
	"bloodsteel": "Bloodsteel · +10% direct damage at 25 HP or less",
	"counterforce": "Counterforce · perfect parry adds 5 damage to the next melee contact within 2s",

	"fire": "Fire · 2 damage every 0.5s for 1.5s",
	"poison": "Poison · 2 damage each second for 5s",
	"bleed": "Bleed · 3 damage per stack after 1s (max 3)",
	"lightning": "Chain lightning · 4 to a nearby foe, 1s cooldown",
	"riposte": "Perfect parry · +20% damage for 2s",
	"fury": "Fury · +15% speed at 35 HP or less",
	"harvest": "Harvest · heal 4 on kill below 50 HP",
	"wildfire": "Wildfire · burning kills ignite nearby foes",
	"tempest": "Tempest · perfect parry empowers your next hit to shock all nearby foes for 8",
	"sanctuary": "Sanctuary · perfect parry heals 6 over 3s",
}


func stat(key: String) -> float:
	return float(get(key)) + modifiers.get(key, 0.0)


func label() -> String:
	var style := ""
	if not modifiers.is_empty():
		if slot == Slot.SHIELD:
			style = "Reinforced " if modifiers.get("block", 0.0) > 0 else "Light "
		else:
			style = "Heavy " if modifiers.get("damage", 0.0) > 0 else "Swift "
	return "%s %s%s" % [Tier.keys()[rarity].capitalize(), style, title]


func affix_names() -> String:
	var names := PackedStringArray()
	for id in affixes:
		names.append(EFFECTS[id].get_slice(" · ", 0))
	return " + ".join(names)


func comparison_suffix() -> String:
	return "" if affixes.is_empty() else "\n" + affix_names()
