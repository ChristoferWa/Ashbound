extends RefCounted

const Loot = preload("res://items/loot.gd")
const Item = preload("res://items/item.gd")

# Separate streams keep visits, previews and collection order independent.
static func stream(run_seed: int, source: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([run_seed, source])
	return rng

static func stock(run_seed: int, location: String, biome: int) -> Array[Dictionary]:
	var rng := stream(run_seed, "merchant/" + location)
	var weapons: Array[Item] = []
	var shields: Array[Item] = []
	for base in Loot.catalog:
		if base.slot == Item.Slot.SHIELD:
			shields.append(base)
		else:
			weapons.append(base)
	var result: Array[Dictionary] = []
	for pool in [weapons, weapons, shields]:
		var base: Item = pool.pop_at(rng.randi_range(0, pool.size()-1))
		var tier := Loot.tier_for(biome, rng.randi_range(0, 9999))
		var item := Loot.make_item(base, tier, rng.randi_range(0, 1) == 1)
		var value := item.stat("block") if item.slot == Item.Slot.SHIELD else (
			item.stat("damage") * item.stat("speed") * 0.5 + item.reach * 0.08)
		var price := roundi((13 + value + 6 * biome) * (1 + 0.4 * tier))
		result.append({kind="gear", item=item, price=price, sold=false})
	result.append({kind="refill", price=14 + biome * 4, sold=false})
	result.append({kind="ward", price=10 + biome * 3, sold=false})
	return result

static func treasure(run_seed: int, location: String, biome: int, guarded: bool) -> Dictionary:
	var rng := stream(run_seed, "chest/" + location)
	var gold := rng.randi_range(11, 16) + 4 * biome
	return {
		gold=gold * (2 if guarded else 1),
		ore=3 if guarded else 1,
		item=Loot.new(rng.randi()).roll(biome) if guarded or rng.randf() < 0.3 else null,
	}
