extends SceneTree

const Scene = preload("res://main.tscn")
const Save = preload("res://persistence/save_service.gd")
const Arsenal = preload("res://arsenal/catalog.gd")
const Loot = preload("res://items/loot.gd")
const Item = preload("res://items/item.gd")
const Codec = preload("res://persistence/items.gd")
const Rewards = preload("res://encounters/rewards.gd")
const Legacy := ["fire", "poison", "bleed", "lightning", "fury", "riposte", "harvest",
	"wildfire", "tempest", "sanctuary"]
var game


func _initialize() -> void:
	_run.call_deferred()


func _generation() -> void:
	var seen := {}
	for shield in [false, true]:
		var base = Loot.catalog[6 if shield else 0]
		for tier in 5:
			for ticket in 60:
				var item := Loot.make_item(base, tier, ticket % 2 == 0, ticket)
				assert(item.affixes.size() == [0,0,1,2,2][tier])
				for id in item.affixes:
					assert(Item.EFFECTS.has(id) and item.affixes.count(id) == 1)
					if id not in Legacy:
						assert(tier in [2,3])
						seen[id] = true
				var row := Codec.new().encode(item)
				var restored := Codec.new().decode(row)
				assert(restored.affixes == item.affixes and restored.get_meta("save_id") == row.id)
				assert(restored.modifiers == item.modifiers and restored.visual_id == item.visual_id)
	assert(seen.size() == 20)
	var legacy := Loot.catalog[0].duplicate(true)
	legacy.affixes.assign(["fire", "riposte"])
	var old_row := Codec.new().encode(legacy)
	assert(Codec.new().decode(old_row).affixes == legacy.affixes)
	old_row.affixes.append("unknown")
	assert(not Codec.new().decode(old_row))
	for biome in range(1, 5):
		var counts := [0,0,0,0,0]
		for ticket in 10000:
			counts[Loot.tier_for(biome, ticket)] += 1
		assert(counts == [[8000,2000,0,0,0],[6200,3200,600,0,0],
			[5000,3500,1350,150,0],[4500,3500,1750,240,10]][biome - 1])
	var first := Loot.new(8127)
	var replay := Loot.new(8127)
	var drops := {}
	for i in 12000:
		var biome := 1 + i % 4
		var item := first.roll(biome)
		var other := replay.roll(biome)
		assert(item.label() == other.label() and item.affixes == other.affixes)
		assert(biome == 4 or item.rarity != Item.Tier.LEGENDARY)
		for id in item.affixes:
			if id not in Legacy:
				drops[id] = true
	assert(drops.size() == 20)
	var shop_effects := {}
	for seed_value in 100:
		var shop := Rewards.stock(seed_value, "market", 4)
		var repeat_shop := Rewards.stock(seed_value, "market", 4)
		for i in 3:
			assert(shop[i].item.affixes == repeat_shop[i].item.affixes)
			for id in shop[i].item.affixes:
				shop_effects[id] = true
	assert(shop_effects.size() > 8)


func _restore() -> void:
	var directory := "user://test-builds-" + Crypto.new().generate_random_bytes(12).hex_encode()
	var save := Save.new(directory)
	root.add_child(save)
	assert(save.load_profile())
	game.start_run(8733)
	var blade := Loot.make_item(Arsenal.EXTRA[0], 3, true, 6)
	var shield := Loot.make_item(Loot.catalog[6], 3, false, 6)
	game.gear.equip(blade)
	game.gear.equip(shield)
	var pack_item := Loot.make_item(Loot.catalog[0], 3, false, 9)
	assert(game.gear.collect(pack_item))
	assert(save.begin_run(game))
	var upcoming = game.loot.roll(4)
	game.start_run(5)
	assert(save.load_profile() and save.restore_checkpoint(game, save.checkpoint))
	assert(game.gear.current(0).affixes == ["chilling", "shatter"])
	assert(game.gear.current(1).affixes == ["thunder_guard", "conductive"])
	assert(game.gear.carried().back().affixes == ["static_charge", "stormbound"])
	assert(game.gear.current(0).get_meta("save_id") == blade.get_meta("save_id"))
	assert(game.loot.roll(4).affixes == upcoming.affixes)
	game.inventory_ui.open()
	game.inventory_ui._select(game.gear.carried().back())
	assert("Stormbound" in game.inventory_ui.details.text and "Lose Shatter" in game.inventory_ui.details.text)
	game.inventory_ui.close()
	game.get_node("Mobile")._switch(0)
	save.free()
	for file in DirAccess.get_files_at(directory):
		DirAccess.remove_absolute(directory.path_join(file))
	DirAccess.remove_absolute(directory)


func _run() -> void:
	_generation()
	game = Scene.instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	_restore()
	game.free()
	await process_frame
	print("PASS 20 affixes, seeded drops, tiers, merchants, equipment UI and disk checkpoint")
	quit()
