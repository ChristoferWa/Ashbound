extends Node

const Characters = preload("res://characters/service.gd")
const Store = preload("store.gd")
const Exploration = preload("res://exploration/rules.gd")
const Checkpoint = preload("checkpoint.gd")
const Ledger = preload("res://statistics/ledger.gd")
const VERSION := 2
signal warning(message: String)

var store: Store
var profile := {}
var checkpoint := {}
var run_stats := Ledger.fresh()
var progression
var relics
var _ready_to_save := false


func _init(directory := "user://ashbound") -> void:
	store = Store.new(directory)
	process_mode = Node.PROCESS_MODE_ALWAYS


static func defaults() -> Dictionary:
	return {"ash_shards": 0, "progression": {"unlocks": []},
		"relics": {"owned": [], "loadout": []}, "achievements": {},
		"statistics": Ledger.fresh(), "settled": {}, "claims": {}, "weapon_discoveries": {}}


# External services return plain values. Reject Resources, Nodes, Callables and
# cycles instead of letting Variant serialization replace them with nulls.
static func _plain(value, depth := 0) -> bool:
	if depth > 24:
		return false
	if value is Dictionary:
		for key in value:
			if not (key is String or key is StringName or key is int) or not _plain(value[key], depth + 1):
				return false
		return true
	if value is Array:
		for entry in value:
			if not _plain(entry, depth + 1):
				return false
		return true
	return value == null or value is String or value is StringName or value is bool or value is int or (value is float and is_finite(value))


static func _valid(data: Dictionary) -> bool:
	if not data.get("version") is int or data.version < 1 or data.version > VERSION:
		return false
	if not data.get("profile") is Dictionary:
		return false
	var p: Dictionary = data.profile
	if data.version == 1:
		if p.has("shards"):
			p.ash_shards = p.shards
			p.erase("shards")
		if not data.has("run"):
			data.run = {}
		data.version = 2
	if not p.get("ash_shards") is int or p.ash_shards < 0:
		return false
	p.merge(defaults())
	for key in ["progression", "relics", "achievements", "statistics", "settled", "claims", "weapon_discoveries"]:
		if not p[key] is Dictionary:
			return false
	for id in p.settled:
		if not id is String or p.settled[id] not in ["death", "victory", "abandon"]:
			return false
	for id in p.claims:
		if not id is String or not p.claims[id] is bool or not p.claims[id]:
			return false
	p.statistics.merge(Ledger.fresh())
	if not _plain(p) or not Ledger.valid(p.statistics) or not data.get("run") is Dictionary:
		return false
	if data.run.is_empty():
		return true
	if not _plain(data.run.get("relics")) or p.settled.has(data.run.get("run_id")):
		return false
	if Checkpoint.prepare(data.run).is_empty():
		return false
	for id in data.run.get("exploration", {}):
		if (data.run.exploration[id] == "claimed") != p.claims.has(data.run.run_id + "/" + id):
			return false
	return true


func load_profile() -> bool:
	_ready_to_save = false
	var data := store.load_best(VERSION, _valid)
	if not store.message.is_empty():
		warning.emit(store.message)
	if not store.writable:
		return false
	profile = data.get("profile", defaults())
	checkpoint = data.get("run", {})
	run_stats = checkpoint.get("stats", Ledger.fresh()).duplicate(true)
	if progression and not progression.restore_profile(profile.progression.duplicate(true)):
		warning.emit("Progression data could not be restored.")
		return false
	if relics and not relics.restore_profile(profile.relics.duplicate(true)):
		warning.emit("Relic data could not be restored.")
		return false
	_ready_to_save = true
	return true


func _commit(p: Dictionary, run: Dictionary, sync_services := true) -> bool:
	if not _ready_to_save:
		return false
	var data := {"version": VERSION, "profile": p.duplicate(true), "run": run.duplicate(true)}
	if sync_services and progression:
		data.profile.progression = progression.serialize_profile()
		if data.profile.progression.has("balance"):
			data.profile.ash_shards = data.profile.progression.balance
	if sync_services and relics:
		data.profile.relics = relics.serialize_profile()
	if not _valid(data):
		warning.emit("Invalid snapshot. Previous save retained." + (" (" + Checkpoint.validation_error + ")" if not Checkpoint.validation_error.is_empty() else ""))
		return false
	Characters.record_unlocks(data.profile)
	var saved := store.commit(data)
	if not store.message.is_empty():
		warning.emit(store.message)
	if saved:
		profile = data.profile
		checkpoint = data.run
	return saved


# Record only the cast cost. Never promote live combat to a room checkpoint.
func reserve_ability(state: Dictionary) -> bool:
	if not has_checkpoint():
		return false
	if checkpoint.has("ability") and checkpoint.ability.id != state.get("id"):
		return false
	var snapshot := checkpoint.duplicate(true)
	snapshot.ability = state
	return _commit(profile, snapshot)


func save_profile() -> bool:
	return _commit(profile, checkpoint)


# A roster choice must preserve the saved progression and relic payloads exactly.
func select_character(id: String) -> bool:
	if not _ready_to_save:
		return false
	var roster := Characters.new()
	roster.read_profile(profile)
	if not roster.choose(id, has_checkpoint()):
		return false
	var candidate := profile.duplicate(true)
	candidate.characters = roster.serialize()
	return _commit(candidate, {}, false)


func has_checkpoint() -> bool:
	return _ready_to_save and not checkpoint.is_empty()


func begin_run(host) -> bool:
	if not _ready_to_save or has_checkpoint():
		return false
	var id := Crypto.new().generate_random_bytes(16).hex_encode()
	var p := profile.duplicate(true)
	p.statistics.total_runs += 1
	run_stats = Ledger.fresh()
	return _capture(host, id, p)


func capture_checkpoint(host) -> bool:
	if host.get("chamber") and host.chamber.active:
		return false
	if not has_checkpoint() or checkpoint.seed != host.campaign.run_seed:
		return false
	if checkpoint.get("world_version", Checkpoint.World.LEGACY) != host.campaign.world_version:
		return false
	# A stale host must never roll claimed room rewards back to an earlier node.
	if host.campaign.history.slice(0, checkpoint.history.size()) != checkpoint.history:
		return false
	if checkpoint.cleared and host.campaign.current == checkpoint.current and not host.cleared():
		return false
	return _capture(host, checkpoint.run_id, profile)


func _capture(host, id: String, p: Dictionary) -> bool:
	if host.hp <= 0 or host.won:
		return false
	run_stats.deepest_biome = maxi(run_stats.deepest_biome, host.campaign.progression_depth())
	var cleared: bool = host.cleared()
	for enemy in host.enemies:
		if not cleared and enemy.hp < enemy.max_hp:
			return false
		if not enemy.has("summoner"):
			Ledger.encounter(run_stats, enemy.kind)
	for item in [host.gear.current(0), host.gear.current(1)] + host.gear.carried() + host.field.run.bag:
		Ledger.discover(run_stats, item)
	var permanent := p.duplicate(true)
	for key in run_stats.discovered_items:
		if key != "shield":
			permanent.weapon_discoveries[key] = true
	var site := Exploration.describe(host.campaign, host.campaign.current)
	var prior: Dictionary = checkpoint.get("exploration", {})
	var states: Dictionary = host.campaign.exploration
	if not Exploration.advance(prior, states, permanent.claims, id, site):
		return false
	if site and states.get(site.id) != prior.get(site.id):
		var stats: Dictionary = permanent.statistics
		if states[site.id] == "found":
			stats.secrets_found = stats.get("secrets_found", 0) + 1
			var category: String = Exploration.NAMES[site.kind]
			stats.get_or_add("secret_categories", {})[category] = true
		elif states[site.id] == "claimed" and site.kind != 6:
			stats.trials_won = stats.get("trials_won", 0) + 1
	var temporary: Dictionary = relics.serialize_run() if relics else checkpoint.get("relics", {})
	return _commit(permanent, Checkpoint.capture(host, id, run_stats, temporary))


func restore_checkpoint(host, data: Dictionary) -> bool:
	if not has_checkpoint() or data != checkpoint or profile.settled.has(data.run_id):
		return false
	var prepared := Checkpoint.prepare(data)
	if prepared.is_empty():
		return false
	Checkpoint.apply(host, data, prepared)
	run_stats = data.stats.duplicate(true)
	return not relics or relics.restore_run(data.relics.duplicate(true))


func claim_reward(run_id: String, event_id: String, shards: int) -> bool:
	if not has_checkpoint() or checkpoint.run_id != run_id or event_id.is_empty() or shards < 0:
		return false
	var key := run_id + "/" + event_id
	if profile.claims.has(key):
		return false
	var p := profile.duplicate(true)
	p.claims[key] = true
	p.ash_shards += shards
	return _commit(p, checkpoint)


func settle(run_id: String, outcome: String, shards: int) -> bool:
	if not has_checkpoint() or checkpoint.run_id != run_id or profile.settled.has(run_id):
		return false
	if outcome not in ["death", "victory", "abandon"] or shards < 0 or (outcome == "abandon" and shards != 0):
		return false
	var p := profile.duplicate(true)
	p.ash_shards += shards
	p.settled[run_id] = outcome
	Ledger.merge(p.statistics, run_stats, outcome)
	return _commit(p, {})


func clear_checkpoint() -> bool:
	return has_checkpoint() and settle(checkpoint.run_id, "abandon", 0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and _ready_to_save:
		save_profile()
