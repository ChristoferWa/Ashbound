extends RefCounted

# Keys are public save IDs. Keep them stable across display name changes.
const UPGRADES := {
	"healing_flask_1": {
		"name": "Healing Flask I", "category": "Flasks", "cost": 25,
		"requires": [], "description": "Start with 3 charges and refill up to 3.",
		"modifier": "max_flask_charges", "value": 3,
	},
	"healing_flask_2": {
		"name": "Healing Flask II", "category": "Flasks", "cost": 100,
		"requires": ["healing_flask_1"], "description": "Start with 4 charges and refill up to 4.",
		"modifier": "max_flask_charges", "value": 4,
	},
	"weapon_discovery": {
		"name": "Weapon Discovery", "category": "Weapons", "cost": 40,
		"requires": [], "description": "Add the first set of new weapon choices.",
		"modifier": "weapon_discovery_tier", "value": 1,
	},
	"advanced_arsenal": {
		"name": "Advanced Arsenal", "category": "Weapons", "cost": 120,
		"requires": ["weapon_discovery"], "description": "Add the advanced set of weapon choices.",
		"modifier": "weapon_discovery_tier", "value": 2,
	},
	"relic_slot_1": {
		"name": "Relic Slot I", "category": "Relics", "cost": 50,
		"requires": [], "description": "Equip one passive relic.",
		"modifier": "relic_slots", "value": 1,
	},
	"relic_slot_2": {
		"name": "Relic Slot II", "category": "Relics", "cost": 150,
		"requires": ["relic_slot_1"], "description": "Equip two passive relics at once.",
		"modifier": "relic_slots", "value": 2,
	},
}
