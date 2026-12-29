extends RefCounted

const Item = preload("res://items/item.gd")
# Index within this array is independent of the legacy shield at catalog[6].
static var EXTRA: Array[Item] = [
	load("res://arsenal/rapier.tres"), load("res://arsenal/scythe.tres"),
	load("res://arsenal/halberd.tres"), load("res://arsenal/twin_axes.tres"),
	load("res://arsenal/flail.tres"), load("res://arsenal/executioner.tres"),
	load("res://arsenal/buckler.tres"), load("res://arsenal/heater.tres"),
	load("res://arsenal/tower.tres"),
]
const DISCOVERY := [&"rapier", &"scythe", &"twin_axes", &"buckler"]
const SHIELDS := [&"buckler", &"heater", &"tower"]

static func group(id: StringName) -> String:
	return "weapon_discovery" if id in DISCOVERY else "advanced_arsenal"

static func unlocked(snapshot: Dictionary, id: StringName) -> bool:
	return snapshot.get(group(id), false) == true or id in snapshot.get("discoveries", [])

static func extend(base: Array[Item], snapshot: Dictionary) -> Array[Item]:
	var pool := base.duplicate()
	for item in EXTRA:
		if unlocked(snapshot, item.visual_id) and not pool.has(item):
			pool.append(item)
	return pool

static func shield_sprite(item: Item) -> int:
	var index := SHIELDS.find(item.visual_id)
	return index + 2 if index >= 0 else int(item.rarity > 0)

static func recovery(item: Item) -> float:
	if item:
		match item.visual_id:
			&"buckler": return .46
			&"heater": return .75
			&"tower": return .96
	return .65

# Save adapters can resolve stable string IDs even when the item is not in
# the current drop pool. The original numeric catalog remains unchanged.
static func by_id(base: Array[Item], id: StringName) -> Item:
	for item in base + EXTRA:
		if item.visual_id == id:
			return item.duplicate(true)
	return null
