extends SceneTree

const Loot = preload("res://items/loot.gd")
const Pack = preload("res://inventory/pack.gd")
const Item = preload("res://items/item.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	quit(1)
	var pack := Pack.new()
	var old := Loot.catalog[0].duplicate(true)
	var next := Loot.catalog[1].duplicate(true)
	pack.equip(old)
	assert(not pack.collect(old) and not pack.discard(old))
	assert(pack.collect(next) and not pack.collect(next))
	for i in Pack.CAPACITY - 1:
		assert(pack.collect(Loot.catalog[2].duplicate(true)))
	assert(not pack.collect(Loot.catalog[4].duplicate(true)))
	for i in 50:
		assert(pack.equip_carried(next))
		assert(not pack.equip_carried(next) and not pack.discard(next))
		assert(pack.carried().count(old) == 1 and not next in pack.carried())
		assert(pack.equip_carried(old))
	assert(pack.discard(next) and not pack.discard(next))
	assert(pack.carried().size() == Pack.CAPACITY - 1)
	quit(0)
	print("PASS inventory ownership")
