extends RefCounted

const Item = preload("res://items/item.gd")
const Arsenal = preload("res://arsenal/catalog.gd")
const Loot = preload("res://items/loot.gd")
const FIELDS := ["damage", "speed", "reach", "block", "mobility"]
var ids := {}


func encode(item: Item) -> Dictionary:
	if not item.has_meta("save_id"):
		item.set_meta("save_id", Crypto.new().generate_random_bytes(16).hex_encode())
	var id: String = item.get_meta("save_id")
	if ids.has(id) and ids[id] != item:
		# Godot Resource.duplicate can copy metadata from merchant stock.
		id = Crypto.new().generate_random_bytes(16).hex_encode()
		item.set_meta("save_id", id)
	ids[id] = item
	var row := {"id": id, "family": str(item.visual_id), "tier": int(item.rarity),
		"modifiers": item.modifiers.duplicate(), "affixes": item.affixes.duplicate()}
	for key in FIELDS:
		row[key] = item.get(key)
	return row


func decode(row) -> Item:
	if not row is Dictionary or not row.get("id") is String or row.id.is_empty():
		return null
	if not (row.get("family") is String or row.get("family") is StringName):
		return null
	if ids.has(row.id) or not row.get("tier") is int or row.tier < 0 or row.tier > 4:
		return null
	var item: Item = Arsenal.by_id(Loot.catalog,StringName(row.get("family","")))
	if not item or not row.get("modifiers") is Dictionary or not row.get("affixes") is Array:
		return null
	for key in FIELDS:
		if not row.get(key) is float or not is_finite(row[key]):
			return null
		item.set(key, row[key])
	for key in row.modifiers:
		if key not in FIELDS or not row.modifiers[key] is float or not is_finite(row.modifiers[key]):
			return null
		item.modifiers[key] = row.modifiers[key]
	for effect in row.affixes:
		if not Item.EFFECTS.has(effect) or effect in item.affixes:
			return null
		item.affixes.append(effect)
	if item.slot == Item.Slot.WEAPON:
		for key in ["damage", "speed", "reach"]:
			if item.get(key) <= 0 or item.stat(key) <= 0:
				return null
	item.rarity = row.tier
	item.set_meta("save_id", row.id)
	ids[row.id] = item
	return item
