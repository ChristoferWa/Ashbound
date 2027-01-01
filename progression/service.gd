extends RefCounted

signal changed

const Catalog = preload("res://progression/catalog.gd")
const Migrations = preload("res://persistence/migrations.gd")
const UPGRADES = Catalog.UPGRADES
const MAX_SHARDS := 2147483647
const MAX_ADJUSTMENT := 1 << 53
const PROFILE := "@profile"

# Replaceable so tests can model future catalogs.
var catalog: Dictionary = UPGRADES
# Nested dictionaries keep run and event boundaries unambiguous in JSON.
var _claims := {}
# Purchased ID to the price paid. IDs that left the catalog stay here, inactive.
var _owned := {}
var _adjustment := 0
var _balance := 0
var _relic_spending := {}

func balance() -> int:
	return _balance

func owns(id: String) -> bool:
	return catalog.has(id) and _owned.has(id)

# Bought at any time, whether or not this build still offers it.
func purchased(id: String) -> bool:
	return _owned.has(id)

# Purchases kept for the player although this build no longer offers them.
func inactive() -> Array:
	return _owned.keys().filter(func(id): return not catalog.has(id))

func _requirements_met(id: String, owned: Dictionary) -> bool:
	for prerequisite in catalog[id].requires:
		if not owned.has(prerequisite):
			return false
	return true

func can_purchase(id: String) -> bool:
	return catalog.has(id) and not owns(id) and _requirements_met(id, _owned) \
		and _balance >= catalog[id].cost

func purchase(id: String) -> bool:
	if not can_purchase(id):
		return false
	_owned[id] = int(catalog[id].cost)
	_balance -= _owned[id]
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
		if not catalog.has(id):
			continue
		var upgrade: Dictionary = catalog[id]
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

# What this event has paid, or 0.
func claimed(run_id: String, event_id: String) -> int:
	return _claims.get(run_id, {}).get(event_id, 0)

func spend_relic(id: String, cost: int) -> bool:
	if cost <= 0 or cost > _balance or _relic_spending.has(id):
		return false
	_relic_spending[id] = cost
	_balance -= cost
	return true

func serialize_profile() -> Dictionary:
	return export_state()

# The only two forms of a profile saved before the account had a ledger.
# Anything else without a version is damaged, not old.
static func _no_ledger(data: Dictionary) -> bool:
	return data.is_empty() or (data.size() == 1 and data.get("unlocks") is Array and data.unlocks.is_empty())

func has_ledger(data: Dictionary) -> bool:
	return not _no_ledger(data)

# Judges the payload alone. The account in memory never affects the answer.
func can_restore_profile(data: Dictionary) -> bool:
	return _no_ledger(data) or not _parse(data).is_empty()

# Replaces the whole account with a saved one, also with an empty one. Refusing
# changes nothing. Use import_state to merge into the account in play.
func restore_profile(data: Dictionary) -> bool:
	if _no_ledger(data):
		_install({"spending": {}, "adjustment": 0, "claims": {}, "owned": {}, "balance": 0})
		return true
	var next := _parse(data)
	if next.is_empty():
		return false
	_install(next)
	return true

# The save also stores the balance outside this payload. Before there was a
# ledger that was the only place, so it becomes the opening adjustment. Next to
# a ledger it is only a copy, and never a reason to create or remove shards.
func with_saved_balance(data: Dictionary, shards: int) -> Dictionary:
	if has_ledger(data) or shards == 0:
		return data
	return {"version": 2, "balance": shards, "owned": [], "prices": {}, "adjustment": shards, "claims": {}}

func export_state() -> Dictionary:
	return {"version": 2, "balance": _balance, "owned": _owned.keys(), "prices": _owned.duplicate(),
		"adjustment": _adjustment, "claims": _claims.duplicate(true), "relic_spending": _relic_spending.duplicate(true)}

func _whole(value: Variant) -> bool:
	return (value is int or value is float) and value >= 0 and value <= MAX_SHARDS and int(value) == value

# Whole, and small enough to be exact in JSON and safe to add up.
func _adjustment_valid(value: Variant) -> bool:
	return (value is int or value is float) and value >= -MAX_ADJUSTMENT and value <= MAX_ADJUSTMENT and int(value) == value

func import_state(data: Dictionary) -> bool:
	var next := _parse(data)
	if next.is_empty() or not _keeps_live(next):
		return false
	_install(next)
	return true

# An older run checkpoint must never erase a live receipt or purchase.
func _keeps_live(next: Dictionary) -> bool:
	for scope in _claims:
		for event in _claims[scope]:
			if next.claims.get(scope, {}).get(event) != _claims[scope][event]:
				return false
	for id in _owned:
		if next.owned.get(id) != _owned[id]:
			return false
	return true

func _install(next: Dictionary) -> void:
	_relic_spending = next.spending
	_adjustment = next.adjustment
	_claims = next.claims
	_owned = next.owned
	_balance = next.balance
	changed.emit()

# The account a payload describes, or nothing if any part is unusable. Reads no
# account data, so loading can compare several saves first.
func _parse(data: Dictionary) -> Dictionary:
	if _whole(data.get("version")) and data.version == 1:
		data = Migrations.progression_1_to_2(data)
	if not _whole(data.get("version")) or data.version != 2 or not _whole(data.get("balance")):
		return {}
	if not data.get("owned") is Array or not data.get("claims") is Dictionary:
		return {}
	var prices = data.get("prices")
	var adjustment = data.get("adjustment", 0)
	if not prices is Dictionary or prices.size() != data.owned.size():
		return {}
	if not _adjustment_valid(adjustment):
		return {}
	# Judge purchases by what was paid, never by today's catalog. Prices,
	# prerequisites and IDs may all have changed since.
	var owned := {}
	var claims := {}
	var total := int(adjustment)
	for id in data.owned:
		if not _valid_id(id) or owned.has(id) or not _whole(prices.get(id)):
			return {}
		owned[id] = int(prices[id])
		total -= owned[id]
	for scope in data.claims:
		var events = data.claims[scope]
		if not _valid_id(scope) or not events is Dictionary or events.is_empty():
			return {}
		claims[scope] = {}
		for event in events:
			var amount = events[event]
			if not _valid_id(event) or not _whole(amount) or amount == 0:
				return {}
			claims[scope][event] = int(amount)
			total += int(amount)
	var spending = data.get("relic_spending", {})
	if not spending is Dictionary:
		return {}
	for id in spending:
		if not _valid_id(id) or not _whole(spending[id]) or spending[id] <= 0:
			return {}
		total -= int(spending[id])
	if total != data.balance:
		return {}
	var paid := {}
	for id in spending:
		paid[id] = int(spending[id])
	return {"spending": paid, "adjustment": int(adjustment), "claims": claims, "owned": owned, "balance": total}
