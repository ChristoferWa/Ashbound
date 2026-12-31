extends RefCounted

const DATA = preload("catalog.gd").DATA
const LIMITS := {
	"oath": 4.0, "venom": 5.0, "frost": 5.0, "slow": 1.5,
	"thunder": 3.0, "focus": 3.0, "guard": 3.0, "heal": 12.0, "echo": 2.0,
}
var selected: Array = []
# Relics that left the catalog stay in _owned, inactive, until they return.
var _owned := {}
# Replaceable so tests can model future catalogs.
var catalog: Dictionary = DATA
# More than this can never be equipped, whatever was bought.
const MAX_SLOTS := 2
var _capacity := 0
# Includes slots from retired upgrades. Only a run started with them may use it.
var _run_capacity := 0
# Slots the saved run itself proves, for a save that lost the purchase history.
var run_slots := 0
# Active relics. _equipped also names those retired since the run started, so
# that the save keeps them. Only _loadout may decide an effect.
var _loadout := []
var _equipped := []
var _running := false
var _rng := RandomNumberGenerator.new()
var _run := {}

func serialize_profile() -> Dictionary:
	var data := export_state()
	data.loadout = selected.duplicate()
	return data

func _payload(data: Dictionary) -> Dictionary:
	return {"version":data.get("version",1),"owned":data.get("owned",[])}

func can_restore_profile(data: Dictionary) -> bool:
	return data.get("loadout",[]) is Array and _parse_owned(_payload(data)) != null

func restore_profile(data: Dictionary) -> bool:
	if not can_restore_profile(data) or not import_state(_payload(data)):
		return false
	var picks: Array = data.get("loadout",[])
	# A retired relic stays owned but cannot occupy a slot in the next run.
	selected = []
	for id in picks:
		if id is String and owns(id) and id not in selected:
			selected.append(id)
	return true

func serialize_run() -> Dictionary:
	return checkpoint()

# Checks everything first. A rejected payload leaves the current run alone.
func restore_run(data: Dictionary) -> bool:
	if _parse_run(data).is_empty() or _active(data.ids).size() > maxi(_run_capacity, run_slots):
		return false
	end_run()
	return restore(data)

# False when no number of synchronized slots could ever make restore_run work.
func can_restore_run(data) -> bool:
	return data is Dictionary and not _parse_run(data).is_empty()

# Do the bought upgrades cover this run? bought(id) must also know retired ones.
func run_fits(data: Dictionary, bought: Callable) -> bool:
	return _active(data.ids).size() <= _slots(bought.call("relic_slot_1"), bought.call("relic_slot_2"))

static func _slots(first: bool, second: bool) -> int:
	return 0 if not first else (MAX_SLOTS if second else 1)

func _active(ids: Array) -> Array:
	return ids.filter(func(id): return owns(id))

func running() -> bool:
	return _running

func capacity() -> int:
	return _capacity

func owns(id: String) -> bool:
	return catalog.has(id) and _owned.has(id)

func inactive() -> Array:
	return _owned.keys().filter(func(id): return not catalog.has(id))

func loadout() -> Array:
	return _loadout.duplicate()

# Optional flags.retired lists bought upgrades that left the catalog. They add
# no slot for new runs, but a retired prerequisite does not disable its successor.
func sync_progression(flags: Dictionary) -> bool:
	if _running:
		return false
	var first: bool = flags.get("relic_slot_1") is bool and flags.relic_slot_1
	var second: bool = flags.get("relic_slot_2") is bool and flags.relic_slot_2
	var retired: Array = flags.get("retired", [])
	var had_first := first or "relic_slot_1" in retired
	_capacity = _slots(had_first if second else first, second)
	_run_capacity = _slots(had_first, second or "relic_slot_2" in retired)
	if selected.size() > _capacity:
		selected = selected.slice(0, _capacity)
	return true

func unlock(id: String, spend: Callable) -> bool:
	if _running or not catalog.has(id) or owns(id) or not spend.is_valid():
		return false
	var paid = spend.call(catalog[id].cost)
	if not paid is bool or not paid:
		return false
	_owned[id] = true
	return true

func export_state() -> Dictionary:
	return {"version": 1, "owned": _owned.keys()}

func import_state(data: Dictionary) -> bool:
	var next = _parse_owned(data)
	if _running or next == null:
		return false
	_owned = next
	return true

# The owned set, or null if the payload is unusable.
func _parse_owned(data: Dictionary):
	if not (data.get("version") is int or data.get("version") is float) or data.version != 1 or not data.get("owned") is Array:
		return null
	var next := {}
	for id in data.owned:
		if not id is String or id.is_empty() or next.has(id):
			return null
		next[id] = true
	return next

func valid_loadout(ids: Array) -> bool:
	if ids.size() > _capacity:
		return false
	for id in ids:
		if not id is String or not owns(id) or ids.count(id) != 1:
			return false
	return true

func begin_run(ids: Array, seed_value: int) -> bool:
	if _running or not valid_loadout(ids):
		return false
	_running = true
	_loadout = ids.duplicate()
	_equipped = ids.duplicate()
	_rng.seed = seed_value
	_run = {
		"timers": {}, "saved": false, "heals": 0, "coins": 0, "chests": [],
		"mark": "", "slowed": "", "poisoned": "", "ticks": 0, "next": 0.0,
	}
	for key in LIMITS:
		_run.timers[key] = 0.0
	return true

func end_run() -> void:
	_running = false
	_loadout.clear()
	_equipped.clear()
	_run.clear()

func checkpoint() -> Dictionary:
	if not _running:
		return {}
	# JSON numbers cannot represent every 64-bit RNG state.
	return {"version": 1, "ids": _equipped.duplicate(), "rng": str(_rng.state), "run": _run.duplicate(true)}

func _bounded(value, limit: float, whole := false) -> bool:
	return (value is int or value is float) and value >= 0 and value <= limit and (not whole or value == floor(value))

# Returns the normalized run state, or nothing if any part is unusable.
func _parse_run(data: Dictionary) -> Dictionary:
	if not (data.get("version") is int or data.get("version") is float) or data.version != 1 or not data.get("ids") is Array or data.ids.size() > MAX_SLOTS:
		return {}
	for id in data.ids:
		# A relic retired during the run is kept by name, see _equipped.
		if not id is String or not _owned.has(id) or data.ids.count(id) != 1:
			return {}
	if not data.get("rng") is String or not data.rng.is_valid_int() or str(int(data.rng)) != data.rng:
		return {}
	if not data.get("run") is Dictionary:
		return {}
	var r: Dictionary = data.run.duplicate(true)
	if r.size() != 10 or not r.get("timers") is Dictionary or r.timers.size() != LIMITS.size():
		return {}
	for key in LIMITS:
		if not _bounded(r.timers.get(key), LIMITS[key]):
			return {}
	if not r.get("saved") is bool or not r.get("chests") is Array or r.chests.size() > 3:
		return {}
	for chest in r.chests:
		if not chest is String or chest.is_empty() or r.chests.count(chest) != 1:
			return {}
	for key in ["mark", "slowed", "poisoned"]:
		if not r.get(key) is String:
			return {}
	for key in ["heals", "coins", "ticks"]:
		if not _bounded(r.get(key), 9 if key == "coins" else 3, true):
			return {}
		r[key] = int(r[key])
	if not _bounded(r.get("next"), 1) or (r.ticks > 0 and r.poisoned.is_empty()):
		return {}
	return r

func restore(data: Dictionary) -> bool:
	if _running:
		return false
	var r := _parse_run(data)
	if r.is_empty() or _active(data.ids).size() > maxi(_run_capacity, run_slots):
		return false
	_running = true
	_equipped = data.ids.duplicate()
	_loadout = _active(data.ids)
	_run = r
	_rng.state = int(data.rng)
	return true

func _direct(c: Dictionary) -> bool:
	return _running and c.get("source") == "direct" and not c.get("secondary", false)

func _low(c: Dictionary) -> bool:
	return c.hp > 0 and c.hp * 10 <= c.get("maximum", 100) * 3

func modify_attack(stats: Dictionary, c: Dictionary) -> Dictionary:
	var result := stats.duplicate(true)
	if not _direct(c):
		return result
	var bonus := 0
	if "ember_heart" in _loadout and c.get("melee", false) and c.get("burning", false):
		bonus += 10
	if "blood_pact" in _loadout and _low(c):
		bonus += 16
	if "iron_oath" in _loadout and _run.timers.oath > 0:
		bonus += 18
	if "glass_crown" in _loadout:
		bonus += 12
	if "hunters_mark" in _loadout and c.get("elite", false) and _run.timers.focus > 0 and c.target == _run.mark:
		bonus += 12
	result.damage *= 1.0 + mini(25, bonus) / 100.0
	return result

func on_parry(c: Dictionary) -> void:
	if "iron_oath" in _loadout and c.get("perfect", false):
		_run.timers.oath = LIMITS.oath

func dodge_cooldown(seconds: float) -> float:
	return seconds * 0.92 if "phantom_feather" in _loadout else seconds

func on_damage(c: Dictionary) -> int:
	var amount: int = c.damage
	if c.get("avoided", false):
		return 0
	if not _running or amount <= 0 or c.hp <= 0:
		return amount
	var risk := 18 if "glass_crown" in _loadout else 0
	if "blood_pact" in _loadout and _low(c):
		risk += 15
	amount = ceili(amount * (100 + risk) / 100.0)
	if "guardian_stone" in _loadout and c.get("blocked", false) and _run.timers.guard <= 0 and amount > 1:
		amount = maxi(1, amount - 3)
		_run.timers.guard = LIMITS.guard
	if "last_ember" in _loadout and not _run.saved and amount >= c.hp:
		_run.saved = true
		amount = c.hp - 1
	return amount

func _secondary(id: String, amount: int, kind: String) -> Dictionary:
	return {"source": "relic", "secondary": true, "target": id, "damage": amount, "kind": kind}

# Commit each connection before the next target in a wide swing. The host
# can then defer secondary effects until after the equipment pass.
func commit_hit(c: Dictionary) -> Dictionary:
	var receipt := c.duplicate()
	if not _direct(c) or c.damage <= 0:
		return receipt
	receipt.committed = true
	var t: Dictionary = _run.timers
	t.oath = 0.0
	if "hunters_mark" in _loadout:
		_run.mark = c.target if c.get("elite", false) else ""
		t.focus = LIMITS.focus if _run.mark != "" else 0.0
	return receipt

func on_hit(c: Dictionary) -> Array:
	var hits := []
	if not _direct(c) or c.damage <= 0:
		return hits
	if not c.get("committed", false):
		commit_hit(c)
	var t: Dictionary = _run.timers
	if "frost_sigil" in _loadout and t.frost <= 0 and c.damage >= 25 and not c.get("boss", false) and c.alive:
		_run.slowed = c.target
		t.slow = LIMITS.slow
		t.frost = LIMITS.frost
	if "venom_fang" in _loadout and t.venom <= 0 and c.get("poisoned", false):
		var other: String = c.get("nearby", "")
		if other != "" and other != c.target and absf(c.get("distance", INF)) <= 100:
			_run.poisoned = other
			_run.ticks = 3
			_run.next = 1.0
			t.venom = LIMITS.venom
	var arc: String = c.get("arc", "")
	if "thunder_rune" in _loadout and arc != "" and arc != c.target and t.thunder <= 0:
		hits.append(_secondary(arc, 5, "lightning"))
		t.thunder = LIMITS.thunder
	if "echo_blade" in _loadout and c.alive and t.echo <= 0 and _rng.randi_range(1, 5) == 1:
		hits.append(_secondary(c.target, clampi(roundi(c.damage * 0.2), 1, 6), "echo"))
		t.echo = LIMITS.echo
	return hits

func speed_factor(id: String) -> float:
	if "frost_sigil" in _loadout and _run.timers.slow > 0 and id == _run.slowed:
		return 0.8
	return 1.0

func on_kill(c: Dictionary) -> int:
	if not _direct(c) or "crimson_chalice" not in _loadout or _run.heals >= 3 or _run.timers.heal > 0:
		return 0
	var maximum: int = c.get("maximum", 100)
	if c.hp <= 0 or c.hp * 2 >= maximum:
		return 0
	_run.timers.heal = LIMITS.heal
	_run.heals += 1
	return mini(4, maximum - c.hp)

func gold_bonus(kind: String, count: int) -> int:
	if "ash_collector" not in _loadout or kind != "currency" or count <= 0:
		return 0
	_run.coins += count
	var bonus := floori(_run.coins / 10.0)
	_run.coins %= 10
	return bonus

func chest_bonus(id: String) -> int:
	if "wanderers_charm" not in _loadout or id.is_empty() or id in _run.chests or _run.chests.size() >= 3:
		return 0
	_run.chests.append(id)
	return 3

func tick(delta: float) -> Array:
	var hits := []
	if not _running or delta <= 0 or not is_finite(delta):
		return hits
	for key in LIMITS:
		_run.timers[key] = maxf(0, _run.timers[key] - delta)
	if "venom_fang" in _loadout and _run.ticks > 0:
		_run.next -= delta
		while _run.next <= 0 and _run.ticks > 0:
			hits.append(_secondary(_run.poisoned, 2, "poison"))
			_run.ticks -= 1
			_run.next += 1.0
		if _run.ticks == 0:
			_run.next = 0.0
	return hits
