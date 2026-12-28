extends RefCounted

const Item = preload("res://items/item.gd")
static var catalog: Array[Item] = [
	load("res://items/greatsword.tres"), load("res://items/longsword.tres"), load("res://items/daggers.tres"),
	load("res://items/spear.tres"), load("res://items/warhammer.tres"), load("res://items/axe.tres"),
	load("res://items/shield.tres"),
]
# Exclusive cumulative thresholds per 10,000 rolls. Biomes are one-based.
const THRESHOLDS = [
	[8000, 10000, 10000, 10000, 10000],
	[6200, 9400, 10000, 10000, 10000],
	[5000, 8500, 9850, 10000, 10000],
	[4500, 8000, 9750, 9990, 10000],
]
var _rng := RandomNumberGenerator.new()


func _init(run_seed: int) -> void:
	_rng.seed = run_seed


static func tier_for(biome: int, ticket: int) -> Item.Tier:
	var row: Array = THRESHOLDS[clampi(biome, 1, THRESHOLDS.size()) - 1]
	for tier in row.size():
		if ticket < row[tier]:
			return tier as Item.Tier
	return Item.Tier.COMMON


func roll(biome: int) -> Item:
	var base: Item = catalog[_rng.randi_range(0, catalog.size() - 1)]
	var tier := tier_for(biome, _rng.randi_range(0, 9999))
	return make_item(base, tier, _rng.randi_range(0, 1) == 1)


static func make_item(base: Item, tier: Item.Tier, heavy: bool) -> Item:
	var item: Item = base.duplicate(true)
	item.rarity = tier
	item.modifiers.clear()
	if tier == Item.Tier.COMMON:
		return item
	if item.slot == Item.Slot.SHIELD:
		if heavy:
			item.modifiers = {"block": 3.0 * tier, "mobility": -1.5 * tier}
		else:
			item.modifiers = {"block": -1.0 * tier, "mobility": 1.25 * tier}
	else:
		var hit := 0.06 if heavy else -0.03
		var rate := -0.03 if heavy else 0.06
		item.modifiers = {"damage": base.damage * hit * tier, "speed": base.speed * rate * tier}
	return item
