extends Node

const Characters = preload("res://characters/service.gd")
const Store = preload("store.gd")
const Exploration = preload("res://exploration/rules.gd")
const Checkpoint = preload("checkpoint.gd")
const Ledger = preload("res://statistics/ledger.gd")
const Migrations = preload("migrations.gd")
const VERSION := Migrations.LATEST
signal warning(message: String)
# The run is stored separately and the save was written without it.
signal quarantine_finished(message: String)

var store: Store
var profile := {}
var checkpoint := {}
var run_stats := Ledger.fresh()
var progression
var relics
var _ready_to_save := false
# Shown to the player until the next load. Empty when the run loaded normally.
var quarantine_notice := ""
# The run is unusable but could not be set aside yet. Nothing can be saved.
var quarantine_pending := false
var _quarantine_reason := ""
# What the last load found odd but could handle. For logs and tests.
var diagnostics := PackedStringArray()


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


static func _valid_profile(p) -> bool:
	if not p is Dictionary or not p.get("ash_shards") is int or p.ash_shards < 0:
		return false
	p.merge(defaults())
	for key in ["progression", "relics", "achievements", "statistics", "settled", "claims", "weapon_discoveries"]:
		if not p[key] is Dictionary:
			return false
	for id in p.settled:
		if not id is String or not p.settled[id] is String or p.settled[id] not in ["death", "victory", "abandon"]:
			return false
	for id in p.claims:
		if not id is String or not p.claims[id] is bool or not p.claims[id]:
			return false
	p.statistics.merge(Ledger.fresh())
	return _plain(p) and Ledger.valid(p.statistics)


static var run_problem := ""


# Can this run be continued with an already valid profile? Sets run_problem.
# A bool on purpose: a script error in here yields false, never "no problem".
static func _valid_run(run, p: Dictionary) -> bool:
	run_problem = "run data"
	if not run is Dictionary:
		return false
	if run.is_empty():
		return true
	run_problem = "relic data"
	if not _plain(run.get("relics")):
		return false
	run_problem = "already settled"
	if p.settled.has(run.get("run_id")):
		return false
	Checkpoint.validation_error = ""
	run_problem = "checkpoint"
	if Checkpoint.prepare(run).is_empty():
		if not Checkpoint.validation_error.is_empty():
			run_problem = Checkpoint.validation_error
		return false
	run_problem = "exploration receipts"
	for id in run.get("exploration", {}):
		if (run.exploration[id] == "claimed") != p.claims.has(run.run_id + "/" + id):
			return false
	return true


# Strict: only a completely valid snapshot may be written.
static func _valid(data: Dictionary) -> bool:
	return data.get("version") is int and data.version == VERSION and _valid_profile(data.get("profile")) \
		and _valid_run(data.get("run"), data.profile)


# Tolerant about the run, strict about the permanent profile: a file is only
# usable if the services would accept their part. Changes no live state.
func _openable(data: Dictionary) -> bool:
	return Migrations.upgrade(data) and _valid_profile(data.profile) and _services_accept(data.profile)


# Asks the services themselves, so there is no second set of rules to maintain.
func _services_accept(p: Dictionary) -> bool:
	if progression and progression.has_method("can_restore_profile") and not progression.can_restore_profile(_account_state(p)):
		return false
	return not relics or not relics.has_method("can_restore_profile") or relics.can_restore_profile(p.relics)


# Lets our own account adopt shards its ledger does not know about. Payloads of
# other providers stay untouched.
func _account_state(p: Dictionary) -> Dictionary:
	var state: Dictionary = p.progression.duplicate(true)
	return progression.with_saved_balance(state, p.ash_shards) if progression.has_method("with_saved_balance") else state


func load_profile() -> bool:
	_ready_to_save = false
	quarantine_notice = ""
	diagnostics.clear()
	var data := store.find_best(VERSION, _openable)
	if not store.message.is_empty():
		warning.emit(store.message)
		return false
	# No file has changed yet. A provider without can_restore_profile may still
	# refuse here, and then every copy stays as it is.
	var loaded: Dictionary = data.get("profile", defaults())
	if relics and not relics.restore_profile(loaded.relics.duplicate(true)):
		warning.emit("Relic data could not be restored.")
		return false
	if progression and not progression.restore_profile(_account_state(loaded)):
		warning.emit("Progression data could not be restored.")
		return false
	var recovered := store.recover()
	if not store.message.is_empty():
		warning.emit(store.message)
	if not recovered:
		return false
	var original := store.original()
	if not original.is_empty():
		_check_balances(original, loaded)
	profile = loaded
	checkpoint = {}
	run_stats = Ledger.fresh()
	quarantine_pending = false
	_ready_to_save = true
	var run = data.get("run")
	if run == null:
		run = {}
	var problem := _run_blocker(run)
	if problem.is_empty():
		checkpoint = run
		run_stats = checkpoint.get("stats", Ledger.fresh()).duplicate(true)
	else:
		_quarantine(original, problem)
	return true


# Why this run can never be continued with the loaded profile, or nothing.
# Missing slots that were bought but are not synchronized yet do not count.
func _run_blocker(run) -> String:
	if not _valid_run(run, profile):
		return run_problem
	if run.is_empty():
		return ""
	if _ended_later(run.run_id):
		return "already settled"
	if not relics:
		return ""
	if relics.has_method("can_restore_run") and not relics.can_restore_run(run.relics):
		return "relic state"
	if relics.has_method("run_fits") and progression and progression.has_method("purchased") and not relics.run_fits(run.relics, progression.purchased):
		return "relic slots"
	return ""


# Falling back to an older copy must not bring back a run that has ended since.
# A newer copy proves that even if its profile is unusable.
func _ended_later(id: String) -> bool:
	for record in store.newer:
		var p = record.get("profile")
		if p is Dictionary and p.get("settled") is Dictionary and p.settled.has(id):
			return true
		var run = record.get("run")
		if run is Dictionary and (run.is_empty() or (run.get("run_id") is String and run.run_id != id)):
			return true
	return false


# Keeps the original before its format or balance changes, and notes what the
# ledger cannot explain. Never decides anything: the account already has.
func _check_balances(original: Dictionary, loaded: Dictionary) -> void:
	var migrated: bool = original.version < VERSION
	if migrated:
		store.preserve("save.v%d" % original.version)
	if not progression or not progression.has_method("with_saved_balance"):
		return
	var inside = loaded.progression.get("balance")
	if inside != null and inside != loaded.ash_shards:
		_note("Saved balances differ: %d in the ledger, %d in the profile. Kept %d." % [inside, loaded.ash_shards, progression.balance()])
		if not migrated:
			store.preserve("save.balance")
	var difference: int = progression.export_state().adjustment
	if migrated and difference != 0:
		_note("The purchase history does not explain %d of the shards. The balance was kept." % difference)


func _note(text: String) -> void:
	diagnostics.append(text)
	print("Save check: ", text)


# The untouched run is written to its own file before the save drops it. If
# that write fails the save stays as it was, and every commit tries again.
func _quarantine(original: Dictionary, problem: String) -> void:
	store.preserve("run-quarantine", {"version": original.version, "reason": problem,
		"time": int(Time.get_unix_time_from_system()), "run": original.get("run")})
	quarantine_pending = true
	_quarantine_reason = problem
	if save_profile():
		return
	quarantine_notice = "Your saved run could not be continued (%s), and there is no room to store it separately. Your original save is unchanged. Free up storage: until then nothing new can be saved." % problem
	warning.emit(quarantine_notice)


# Retry after a storage problem. True when no quarantine is waiting. Call it
# before the player spends anything, outside a run.
func finish_quarantine() -> bool:
	if not quarantine_pending:
		return true
	var saved := save_profile() if store.writable else load_profile()
	return saved and not quarantine_pending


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
	# Never replace a good save with one the next start would refuse.
	if sync_services and not _services_accept(data.profile):
		warning.emit("Invalid account data. Previous save retained.")
		return false
	Characters.record_unlocks(data.profile)
	var saved := store.commit(data)
	if not store.message.is_empty():
		warning.emit(store.message)
	if saved:
		profile = data.profile
		checkpoint = data.run
		if quarantine_pending:
			quarantine_pending = false
			quarantine_notice = "Your saved run could not be continued (%s). It was set aside, and your permanent progress is safe." % _quarantine_reason
			warning.emit(quarantine_notice)
			quarantine_finished.emit(quarantine_notice)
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
	# restore_run changes nothing when it refuses. If the host does not mount
	# the prepared world, the relics go back as well.
	var relics_before: Dictionary = relics.serialize_run() if relics else {}
	if relics and not relics.restore_run(data.relics.duplicate(true)):
		return false
	if not Checkpoint.apply(host, data, prepared):
		if relics and not relics_before.is_empty():
			relics.restore_run(relics_before)
		elif relics and relics.has_method("end_run"):
			relics.end_run()
		return false
	run_stats = data.stats.duplicate(true)
	return true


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
