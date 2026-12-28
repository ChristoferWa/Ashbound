extends "res://items/equipment.gd"

const CAPACITY := 12
var _carried: Array[Item] = []


func carried() -> Array[Item]:
	return _carried.duplicate()


func collect(item: Item) -> bool:
	if not item or _carried.size() >= CAPACITY or item in _carried or item in _slots.values():
		return false
	_carried.append(item)
	return true


func discard(item: Item) -> bool:
	if not item in _carried:
		return false
	_carried.erase(item)
	return true


func equip_carried(item: Item) -> bool:
	if not item in _carried:
		return false
	equip(item)
	return true


# Swap in place before emitting changed so observers see a consistent loadout.
func equip(item: Item) -> Item:
	var previous := current(item.slot)
	if previous == item:
		return previous
	var index := _carried.find(item)
	if index >= 0:
		if previous:
			_carried[index] = previous
		else:
			_carried.remove_at(index)
	elif previous:
		if _carried.size() >= CAPACITY:
			return null
		_carried.append(previous)
	return super.equip(item)
