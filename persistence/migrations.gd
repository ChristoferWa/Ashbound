extends RefCounted

# Numbered, append-only save migrations. Step N turns format N into N + 1 and
# must keep working forever: copy any catalog value it needs in here, because
# live catalogs change. Never edit a shipped step, add the next one instead.
const LATEST := 3

# Upgrade prices as sold by every release from 0.7.0 through 0.9.0. Frozen.
const PRICES_THROUGH_090 := {
	"healing_flask_1": 25, "healing_flask_2": 100, "weapon_discovery": 40,
	"advanced_arsenal": 120, "relic_slot_1": 50, "relic_slot_2": 150,
}


# Upgrades a decoded save in place. False leaves the file for a safe refusal.
static func upgrade(data: Dictionary) -> bool:
	if not data.get("version") is int or data.version < 1 or data.version > LATEST:
		return false
	if not data.get("profile") is Dictionary:
		return false
	while data.version < LATEST:
		match data.version:
			1: _1_to_2(data)
			2: _2_to_3(data)
		data.version += 1
	return true


# Development builds before 0.7.0 called the balance "shards".
static func _1_to_2(data: Dictionary) -> void:
	var p: Dictionary = data.profile
	if p.has("shards"):
		# Never let a stale copy of the balance lower the other one.
		p.ash_shards = maxi(p.shards, p.ash_shards) if p.shards is int and p.get("ash_shards") is int else p.shards
		p.erase("shards")
	if not data.has("run"):
		data.run = {}


# Purchases record the price that was paid.
static func _2_to_3(data: Dictionary) -> void:
	var state = data.profile.get("progression")
	if state is Dictionary and _whole(state.get("version")) and state.version == 1:
		data.profile.progression = progression_1_to_2(state)


static func _whole(value) -> bool:
	return (value is int or value is float) and is_finite(value) and value >= 0 and int(value) == value


# Account payload 1 to 2. Malformed payloads come back unchanged for the
# account to reject. The saved balance always wins: a difference that the
# historical prices cannot explain becomes an explicit adjustment.
static func progression_1_to_2(source: Dictionary) -> Dictionary:
	var state := source.duplicate(true)
	if not state.get("owned") is Array or not state.get("claims") is Dictionary or not _whole(state.get("balance")):
		return source
	var spending = state.get("relic_spending", {})
	if not spending is Dictionary:
		return source
	var left := 0
	for events in state.claims.values():
		if not events is Dictionary:
			return source
		for amount in events.values():
			if not _whole(amount):
				return source
			left += int(amount)
	for paid in spending.values():
		if not _whole(paid):
			return source
		left -= int(paid)
	state.prices = {}
	for id in state.owned:
		if not id is String:
			return source
		state.prices[id] = PRICES_THROUGH_090.get(id, 0)
		left -= state.prices[id]
	state.adjustment = int(state.balance) - left
	state.version = 2
	return state
