extends RefCounted

const Rewards = preload("res://encounters/rewards.gd")
const Item = preload("res://items/item.gd")
const Flask = preload("res://consumables/flask.gd")

var progression := {}
var relic_service
var gold := 0
var materials := {}
var bag: Array[Item] = []
var flask := Flask.new()
var ward := false
var transition_amount := 5
var _seed: int
var _shops := {}
var _chests := {}
var _rested := {}
var _slain := {}
var _drops := {}
var _serial := 0

func _init(run_seed: int) -> void:
	_seed = run_seed

func transition_hp(hp: int, maximum: int) -> int:
	flask.cancel()
	return mini(maximum, hp + maxi(0, transition_amount)) if hp > 0 else hp

func absorb(damage: int) -> int:
	if ward and damage > 0:
		ward = false
		return maxi(0, damage - 12)
	return damage

func rested(id: String) -> bool:
	return _rested.has(id)

func rest(id: String) -> bool:
	if rested(id) or not flask.refill():
		return false
	_rested[id] = true
	return true

func stock(id: String, biome: int) -> Array:
	if not _shops.has(id):
		_shops[id] = Rewards.stock(_seed, id, clampi(biome, 1, 4), progression)
	# Resources need an explicit copy as well as a fresh row dictionary.
	var rows: Array = _shops[id].duplicate(true)
	for row in rows:
		if row.kind == "gear":
			row.item = row.item.duplicate(true)
	return rows

func buy(id: String, index: int) -> bool:
	if not _shops.has(id) or index < 0 or index >= _shops[id].size():
		return false
	var row: Dictionary = _shops[id][index]
	if row.sold or gold < row.price:
		return false
	# No callbacks or awaits between validation, delivery and debit.
	match row.kind:
		"gear":
			bag.append(row.item.duplicate(true))
		"refill":
			if not flask.refill():
				return false
		"ward":
			if ward:
				return false
			ward = true
		_:
			return false
	row.sold = true
	gold -= row.price
	return true

func _drop(room: String, point: Vector2, kind: String, count: int, item: Item = null) -> void:
	_serial += 1
	_drops[_serial] = {room=room, point=point, kind=kind, count=count, item=item}

func defeat(room: String, id: String, biome: int, point: Vector2, elite := false) -> void:
	var key := [room, id]
	if _slain.has(key):
		return
	_slain[key] = true
	var rng := Rewards.stream(_seed, "enemy/" + str(key))
	var coins := rng.randi_range(3, 6) + 2 * clampi(biome, 1, 4)
	_drop(room, point, "currency", coins * (3 if elite else 1))
	if elite or rng.randf() < 0.33:
		_drop(room, point + Vector2(10,0), "material", 2 if elite else 1)

func chest(room: String, id: String, biome: int, point: Vector2, guards: Array = []) -> void:
	var key := [room, id]
	if not _chests.has(key):
		var loot := Rewards.treasure(_seed, str(key), clampi(biome,1,4), not guards.is_empty(), progression)
		_chests[key] = {guards=guards.duplicate(), loot=loot, point=point, opened=false}

func chest_state(room: String, id: String) -> String:
	var entry: Dictionary = _chests.get([room,id], {})
	if entry.is_empty() or entry.opened:
		return "closed_out"
	for guard in entry.guards:
		if not _slain.has([room,guard]):
			return "guarded"
	return "ready"

func open(room: String, id: String, hero: Vector2) -> bool:
	if chest_state(room,id) != "ready":
		return false
	var entry: Dictionary = _chests[[room,id]]
	var point: Vector2 = entry.point
	if hero.distance_to(point) > 48:
		return false
	entry.opened = true
	if relic_service:
		gold += relic_service.chest_bonus(room+"/"+id)
	_drop(room, point, "currency", entry.loot.gold)
	_drop(room, point + Vector2(10,0), "material", entry.loot.ore)
	if entry.loot.item:
		_drop(room, point - Vector2(10,0), "gear", 1, entry.loot.item)
	return true

func nearby(room: String, hero: Vector2) -> Dictionary:
	var found := {}
	for id in _drops:
		var drop: Dictionary = _drops[id]
		if drop.room == room and hero.distance_to(drop.point) <= 48:
			found[id] = drop.kind
	return found

func markers(room: String) -> Array:
	var result := []
	for drop in _drops.values():
		if drop.room == room:
			result.append([drop.point, drop.kind, drop.get("item")])
	return result

func collect(room: String, hero: Vector2, id: int, manual := false) -> bool:
	var drop: Dictionary = _drops.get(id, {})
	if drop.is_empty() or drop.room != room or hero.distance_to(drop.point) > 48:
		return false
	match drop.kind:
		"currency":
			gold += drop.count
			if relic_service:
				gold += relic_service.gold_bonus("currency",drop.count)
		"material": materials["ore"] = materials.get("ore", 0) + drop.count
		"gear":
			if not manual:
				return false
			bag.append(drop.item)
		_: return false
	_drops.erase(id)
	return true
