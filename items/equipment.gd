extends RefCounted

const Item = preload("res://items/item.gd")

signal changed(slot: Item.Slot, item: Item)

var _slots: Dictionary[Item.Slot, Item] = {}


func current(slot: Item.Slot) -> Item:
	return _slots.get(slot)


func equip(item: Item) -> Item:
	var previous := current(item.slot)
	_slots[item.slot] = item
	changed.emit(item.slot, item)
	return previous


func compare(candidate: Item) -> Dictionary[String, float]:
	var previous := current(candidate.slot)
	var differences: Dictionary[String, float] = {}
	var keys := ["block", "mobility"] if candidate.slot == Item.Slot.SHIELD else ["damage", "speed", "reach"]
	for key in keys:
		differences[key] = candidate.stat(key) - (previous.stat(key) if previous else 0.0)
	return differences
