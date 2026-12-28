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
