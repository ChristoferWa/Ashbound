extends RefCounted

# Costs are permanent progression currency. The host owns the wallet.
const DATA := {
	"ember_heart": {
		"name": "Ember Heart", "cost": 25, "trigger": "Melee impact",
		"description": "+10% melee damage against already burning enemies.",
		"synergy": "Fire · Wildfire"},
	"iron_oath": {
		"name": "Iron Oath", "cost": 35, "trigger": "Perfect parry",
		"description": "Your next connected hit within 4s deals +18% damage. Holds one charge.",
		"synergy": "Riposte · Tempest"},
	"venom_fang": {
		"name": "Venom Fang", "cost": 40, "trigger": "Poisoned hit",
		"description": "Spread poison to one foe within 100 px. 2 damage/s for 3s. 5s cooldown.",
		"synergy": "Poison"},
	"blood_pact": {
		"name": "Blood Pact", "cost": 35, "trigger": "At or below 30% HP",
		"description": "Deal +16% damage but take +15% damage while wounded.",
		"synergy": "Fury · Last Ember"},
	"phantom_feather": {
		"name": "Phantom Feather", "cost": 20, "trigger": "Successful dodge start",
		"description": "Dodge cooldown −8%. Parry and dodge protection stay unchanged.",
		"synergy": "Mobile melee"},
	"frost_sigil": {
		"name": "Frost Sigil", "cost": 30, "trigger": "Heavy hit",
		"description": "Deal 25+ direct damage to slow one non-boss by 20% for 1.5s. 5s cooldown.",
		"synergy": "Heavy weapons"},
	"ash_collector": {
		"name": "Ash Collector", "cost": 20, "trigger": "Run gold pickup",
		"description": "Earn 1 extra run gold per 10 collected. No bonus on shards or bonus gold.",
		"synergy": "Merchant purchases"},
	"last_ember": {
		"name": "Last Ember", "cost": 60, "trigger": "Lethal damage",
		"description": "Once per run, survive a lethal blow with 1 HP. No extra immunity.",
		"synergy": "Blood Pact · Crimson Chalice"},
	"thunder_rune": {
		"name": "Thunder Rune", "cost": 45, "trigger": "Lightning chain",
		"description": "When lightning arcs, its first living victim takes 5 extra damage. 3s cooldown.",
		"synergy": "Lightning · Tempest"},
	"hunters_mark": {
		"name": "Hunter's Mark", "cost": 30, "trigger": "Repeated elite hits",
		"description": "Hit the same elite again within 3s for +12% damage. Switching targets resets focus.",
		"synergy": "Fast weapons"},
	"guardian_stone": {
		"name": "Guardian Stone", "cost": 25, "trigger": "Successful guard",
		"description": "Reduce a blocked hit by 3 more damage, minimum 1. 3s cooldown.",
		"synergy": "Shield block"},
	"crimson_chalice": {
		"name": "Crimson Chalice", "cost": 50, "trigger": "Direct kill below half HP",
		"description": "Heal 4 HP on a direct kill below 50% HP. 12s cooldown. Three uses per run.",
		"synergy": "Harvest · Last Ember"},
	"echo_blade": {
		"name": "Echo Blade", "cost": 45, "trigger": "Direct hit",
		"description": "20% chance to repeat 20% damage against the same target, up to 6. 2s cooldown.",
		"synergy": "Multi-hit chains"},
	"wanderers_charm": {
		"name": "Wanderer's Charm", "cost": 25, "trigger": "Chest opened",
		"description": "Gain 3 run gold from each of the first three distinct chests per run.",
		"synergy": "Treasure routes"},
	"glass_crown": {
		"name": "Glass Crown", "cost": 40, "trigger": "All direct attacks",
		"description": "Deal +12% damage but take +18% damage from all sources.",
		"synergy": "Guardian Stone · Last Ember"},
}
