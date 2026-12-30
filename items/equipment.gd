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


func active_effects() -> Array[String]:
	var result: Array[String] = []
	for item in _slots.values():
		for effect in item.affixes:
			if not result.has(effect):
				result.append(effect)
	return result


# A new snapshot every time. Never modify a shared template or a rolled item.
func stats(hp: int = 100, riposte_seconds: float = 0, speed_factor := 1.0) -> Dictionary:
	var result := {}
	for slot in [Item.Slot.WEAPON, Item.Slot.SHIELD]:
		var item := current(slot)
		var keys := ["block", "mobility"] if slot == Item.Slot.SHIELD else ["damage", "speed", "reach"]
		for key in keys:
			result[key] = item.stat(key) if item else 0.0
	var effects := active_effects()
	result.speed *= speed_factor
	if hp <= 35 and "fury" in effects:
		result.speed *= 1.15
	if riposte_seconds > 0 and "riposte" in effects:
		result.damage *= 1.2
	return result
