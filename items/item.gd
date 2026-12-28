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
