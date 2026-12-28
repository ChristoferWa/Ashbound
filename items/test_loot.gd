extends SceneTree

const Loot = preload("loot.gd")
const Equipment = preload("equipment.gd")
const Picker = preload("res://ui/equipment_picker.gd")
const Item = preload("res://items/item.gd")


func _initialize() -> void:
	quit(1)
	var expected := [
		[8000, 2000, 0, 0, 0],
		[6200, 3200, 600, 0, 0],
		[5000, 3500, 1350, 150, 0],
		[4500, 3500, 1750, 240, 10],
	]
	for biome in range(0, 6):
		var counts := [0, 0, 0, 0, 0]
		for ticket in 10000:
			counts[Loot.tier_for(biome, ticket)] += 1
		assert(counts == expected[clampi(biome, 1, 4) - 1])

	var first := Loot.new(505)
	var replay := Loot.new(505)
	var legends := 0
	var seen := {}
	for i in 40000:
		var biome := 1 + i % 4
		var a := first.roll(biome)
		var b := replay.roll(biome)
		assert(a != b and a.visual_id == b.visual_id)
		assert(a.rarity == b.rarity and a.modifiers == b.modifiers and a.affixes == b.affixes)
		seen[a.visual_id] = true
		if a.rarity == Item.Tier.LEGENDARY:
			assert(biome == 4)
			legends += 1
	assert(legends > 0 and seen.size() == 7)

	for base: Item in Loot.catalog:
		assert(base.modifiers.is_empty() and base.affixes.is_empty())
		for tier in range(1, 5):
			for heavy in [true, false]:
				var item := Loot.make_item(base, tier, heavy)
				assert(item.affixes.size() == [0,0,1,2,2][tier])
				if item.slot == Item.Slot.WEAPON:
					assert((item.stat("damage") - base.damage) * (item.stat("speed") - base.speed) < 0)
					var ratio := item.stat("damage") * item.stat("speed") / (base.damage * base.speed)
					assert(ratio > 1.0 and ratio < 1.1)
				else:
					assert((item.stat("block") - base.block) * (item.stat("mobility") - base.mobility) < 0)

	var gear := Equipment.new()
	gear.equip(Loot.catalog[0])
	gear.equip(Loot.catalog[6])
	assert(gear.compare(Loot.catalog[2]).damage == -16.0)
	var picker := Picker.new()
	root.add_child(picker)
	picker.present(gear, [Loot.catalog[1], Loot.catalog[2]])
	picker._choices.select(1)
	picker._choices.item_selected.emit(1)
	assert("-16.00" in picker._details.text)
	picker._equip.pressed.emit()
	assert(not picker.visible and gear.current(Item.Slot.WEAPON) == Loot.catalog[2])
	assert(gear.current(Item.Slot.SHIELD) == Loot.catalog[6])
	picker.present(gear, [])
	assert(not picker.visible)
	print("PASS: loot and equipment. Legendary drops per 10000 eligible: ", legends)
	quit(0)
