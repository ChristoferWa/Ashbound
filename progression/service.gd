extends RefCounted

signal changed

const Catalog = preload("res://progression/catalog.gd")
const UPGRADES = Catalog.UPGRADES
const MAX_SHARDS := 2147483647
const PROFILE := "@profile"

# Nested dictionaries keep run and event boundaries unambiguous in JSON.
var _claims := {}
var _owned := {}
var _balance := 0
var _relic_spending := {}

func balance() -> int:
	return _balance

func owns(id: String) -> bool:
	return _owned.has(id)

func _requirements_met(id: String, owned: Dictionary) -> bool:
	for prerequisite in UPGRADES[id].requires:
		if not owned.has(prerequisite):
			return false
	return true

func can_purchase(id: String) -> bool:
	return UPGRADES.has(id) and not owns(id) and _requirements_met(id, _owned) \
		and _balance >= UPGRADES[id].cost

func purchase(id: String) -> bool:
	if not can_purchase(id):
		return false
	_balance -= UPGRADES[id].cost
	_owned[id] = true
	changed.emit()
	return true

func _valid_id(value: Variant) -> bool:
	return value is String and not value.is_empty() and value.strip_edges() == value

func grant_reward(run_id: String, event_id: String, amount: int) -> bool:
	if not _valid_id(run_id) or not _valid_id(event_id) or run_id == PROFILE:
		return false
	return _credit(run_id, event_id, amount)

func _credit(scope: String, event: String, amount: int) -> bool:
	if amount <= 0 or amount > MAX_SHARDS - _balance:
		return false
	if _claims.get(scope, {}).has(event):
		return false
	if not _claims.has(scope):
		_claims[scope] = {}
	_claims[scope][event] = amount
	_balance += amount
	changed.emit()
	return true

func get_run_modifiers() -> Dictionary:
	var result := {"max_flask_charges": 2, "weapon_discovery_tier": 0, "relic_slots": 0}
	for id in _owned:
		var upgrade: Dictionary = UPGRADES[id]
		result[upgrade.modifier] = maxi(result[upgrade.modifier], upgrade.value)
	return result

func on_new_run() -> Dictionary:
	return get_run_modifiers()

func on_boss_killed(run_id: String, biome: int) -> bool:
	if biome < 1 or biome > 4:
		return false
	return grant_reward(run_id, "boss/%d" % biome, [12, 16, 20, 24][biome - 1])

func on_elite_killed(run_id: String, biome: int) -> bool:
	if biome < 1 or biome > 4:
		return false
	return grant_reward(run_id, "elite/%d" % biome, 4)

func on_biome_cleared(run_id: String, biome: int) -> bool:
	if not _claims.get(run_id, {}).has("boss/%d" % biome) or biome < 1 or biome > 4:
		return false
	return grant_reward(run_id, "clear/%d" % biome, 3)

func on_run_completed(run_id: String) -> bool:
	for biome in range(1, 5):
		if not _claims.get(run_id, {}).has("boss/%d" % biome):
			return false
	# Both receipts can safely be retried after an interrupted save.
	var awarded := grant_reward(run_id, "victory", 10)
	var first := _credit(PROFILE, "first_victory", 15)
	return awarded or first

func spend_relic(id: String, cost: int) -> bool:
	if cost <= 0 or cost > _balance or _relic_spending.has(id):
		return false
	_relic_spending[id] = cost
	_balance -= cost
	return true

func serialize_profile() -> Dictionary:
	return export_state()

func restore_profile(data: Dictionary) -> bool:
	if not data.has("version"):
		return data.get("unlocks", []).is_empty()
	return import_state(data)

func export_state() -> Dictionary:
	return {"version": 1, "balance": _balance, "owned": _owned.keys(), "claims": _claims.duplicate(true), "relic_spending": _relic_spending.duplicate(true)}

func _whole(value: Variant) -> bool:
	return (value is int or value is float) and value >= 0 and value <= MAX_SHARDS and int(value) == value

func import_state(data: Dictionary) -> bool:
	# Validate a detached candidate before replacing any live account data.
	if not _whole(data.get("version")) or data.version != 1 or not _whole(data.get("balance")):
		return false
	if not data.get("owned") is Array or not data.get("claims") is Dictionary:
		return false
	var owned := {}
	var claims := {}
	var total := 0
	for id in data.owned:
		if not _valid_id(id) or not UPGRADES.has(id) or owned.has(id):
			return false
		owned[id] = true
		total -= UPGRADES[id].cost
	for id in owned:
		if not _requirements_met(id, owned):
			return false
	for scope in data.claims:
		var events = data.claims[scope]
		if not _valid_id(scope) or not events is Dictionary or events.is_empty():
			return false
		claims[scope] = {}
		for event in events:
			var amount = events[event]
			if not _valid_id(event) or not _whole(amount) or amount == 0:
				return false
			claims[scope][event] = int(amount)
			total += int(amount)
	var spending: Dictionary = data.get("relic_spending", {})
	for id in spending:
		if not _valid_id(id) or not _whole(spending[id]) or spending[id] <= 0:
			return false
		total -= int(spending[id])
	if total != data.balance or not owned.has_all(_owned.keys()):
		return false
	# An older run checkpoint must never erase a live receipt or purchase.
	for scope in _claims:
		for event in _claims[scope]:
			if claims.get(scope, {}).get(event) != _claims[scope][event]:
				return false
	_relic_spending = spending.duplicate(true)
	_claims = claims
	_owned = owned
	_balance = total
	changed.emit()
	return true
