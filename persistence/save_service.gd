extends Node

const Characters = preload("res://characters/service.gd")
const Store = preload("store.gd")
const Exploration = preload("res://exploration/rules.gd")
const Checkpoint = preload("checkpoint.gd")
const Ledger = preload("res://statistics/ledger.gd")
const Migrations = preload("migrations.gd")
const VERSION := Migrations.LATEST
const MAX_SHARDS := 2147483647
signal warning(message: String)
# The run is stored separately and the save was written without it.
signal quarantine_finished(message: String)
# These are also the names of the ledger events that settle() pays.
const OUTCOMES := ["death", "victory", "abandon"]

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
# The profile this session last loaded or saved. Only that, never live state,
# protects against files that have been rolled back since.
var _committed := {}
# Shown to the player when an older copy replaced one that is newer but damaged.
var recovery_notice := ""
# A finished run whose result is not on disk yet: run_id, outcome, shards and
# stats. Until it is, nothing else may be saved.
var _settlement := {}
var _settling := false
# Designs bought since the last checkpoint. The ore for them is only spent in the
# run so far, so both are saved by the same commit, or both are undone.
var _discovered := []
# While the ledger is ahead of the disk nobody is told anything.
var _holding := 0
var _held := [] # Rows of [signal, text].
# A service or listener that calls back in the middle of these is refused.
var _loading := false
var _committing := false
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
		if not id is String or not p.settled[id] is String or p.settled[id] not in OUTCOMES:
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
	data.format = data.get("version") # For _keeps, never saved.
	return Migrations.upgrade(data) and _valid_profile(data.profile) and _services_accept(data.profile)


# Only when no copy is consistent: paid relics that the ownership list lost come
# back if the ledger proves the payment. A ledger that needs an adjustment to
# balance could explain any receipt, so such a save stays closed.
func _repairable(data: Dictionary) -> bool:
	data.format = data.get("version")
	if not Migrations.upgrade(data) or not _valid_profile(data.profile):
		return false
	var missing := _paid_not_owned(data.profile)
	if missing.is_empty() or not is_same(_ledger(data.profile).get("adjustment"), 0):
		return false
	var owned = data.profile.relics.get("owned", [])
	if not owned is Array:
		return false
	data.profile.relics.owned = owned + missing
	return _services_accept(data.profile)


# Relics with a receipt in the ledger that the relic service does not own. No
# release ever wrote that: a purchase saves both sides together. Relics owned
# without a receipt are fine.
func _paid_not_owned(p: Dictionary) -> Array:
	if not _own_progression() or not _own_relics() or not p.progression.get("relic_spending") is Dictionary:
		return []
	var owned = p.relics.get("owned", [])
	return p.progression.relic_spending.keys().filter(func(id): return not owned is Array or id not in owned)


# Rules about what a payload means only hold for the services of this game.
# Others may have a schema where things can disappear.
func _own_progression() -> bool:
	return progression != null and progression.has_method("has_ledger")


func _own_relics() -> bool:
	return relics != null and relics.has_method("run_fits")


# The ledger as the progression service would read it, whatever its version.
func _ledger(p: Dictionary) -> Dictionary:
	if not _own_progression():
		return {}
	var state := _account_state(p)
	var version = state.get("version")
	return Migrations.progression_1_to_2(state) if (version is int or version is float) and version == 1 else state


# Permanent history only grows, and what was written once never changes. A copy
# that contradicts an earlier one is damaged, however new it is. What the earlier
# copy does not have proves nothing. The selected character, the relic loadout,
# the balance and the run may change freely.
func _keeps(copy: Dictionary, earlier: Dictionary) -> bool:
	var a: Dictionary = copy.profile
	var b: Dictionary = earlier.profile
	for key in ["achievements", "weapon_discoveries"]:
		if not a.get(key, {}).has_all(b.get(key, {}).keys()):
			return false
	for key in ["settled", "claims"]:
		if not _same_entries(a.get(key, {}), b.get(key, {})):
			return false
	if not _unlocked(a).has_all(_unlocked(b).keys()):
		return false
	if b.get("arsenal_discoveries") is Array:
		var known = a.get("arsenal_discoveries")
		if not known is Array or not b.arsenal_discoveries.all(func(id): return id in known):
			return false
	if not _counts_up(a.get("statistics", {}), b.get("statistics", {})):
		return false
	if _own_relics() and not _names(a, ["relics", "owned"]).has_all(_names(b, ["relics", "owned"]).keys()):
		return false
	# Amounts are compared with each other, never with today's prices.
	if not _own_progression() or not progression.has_ledger(b.progression):
		return true
	var x := _ledger(a)
	var y := _ledger(b)
	for key in ["prices", "relic_spending"]:
		if not _same_entries(x.get(key, {}), y.get(key, {})):
			return false
	for run in y.get("claims", {}):
		if not _same_entries(x.get("claims", {}).get(run, {}), y.claims[run]):
			return false
	# Only a migration or a missing ledger creates an adjustment, and only once.
	# A difference the migration found just now is no reason to refuse a newer
	# copy that adds up without it.
	var guessed: bool = earlier.get("format", VERSION) < VERSION and x.get("adjustment", 0) == 0
	return guessed or x.get("adjustment", 0) == y.get("adjustment", 0)


static func _same_entries(a: Dictionary, b: Dictionary) -> bool:
	for key in b:
		if not a.has(key) or a[key] != b[key]:
			return false
	return true


# Lifetime counters and records never go down.
static func _counts_up(a: Dictionary, b: Dictionary) -> bool:
	for key in b:
		if b[key] is Dictionary:
			if not a.get(key, {}) is Dictionary or not _counts_up(a.get(key, {}), b[key]):
				return false
		elif b[key] is int and (not a.get(key, 0) is int or a.get(key, 0) < b[key]):
			return false
		elif not a.has(key) and not b[key] is int:
			return false
	return true


# Only what the character service would read: a list of texts.
static func _unlocked(p: Dictionary) -> Dictionary:
	var part = p.get("characters")
	var result := {}
	if part is Dictionary and part.get("unlocked") is Array:
		for id in part.unlocked:
			if id is String:
				result[id] = true
	return result


static func _names(p: Dictionary, path: Array) -> Dictionary:
	var part = p.get(path[0])
	var value = part.get(path[1]) if part is Dictionary else null
	if value is Dictionary:
		return value
	var result := {}
	if value is Array:
		for id in value:
			result[id] = true
	return result


# Asks the services themselves, so there is no second set of rules to maintain.
# Only the payment of a relic concerns both.
func _services_accept(p: Dictionary) -> bool:
	if not _paid_not_owned(p).is_empty():
		return false
	if progression and progression.has_method("can_restore_profile") and not progression.can_restore_profile(_account_state(p)):
		return false
	return not relics or not relics.has_method("can_restore_profile") or relics.can_restore_profile(p.relics)


# Lets our own account adopt shards its ledger does not know about. Payloads of
# other providers stay untouched.
func _account_state(p: Dictionary) -> Dictionary:
	var state: Dictionary = p.progression.duplicate(true)
	return progression.with_saved_balance(state, p.ash_shards) if _own_progression() else state


# True when the profile is loaded. Nobody is told anything before the load is over,
# and until then nothing can be saved. A listener that loads again only gets the
# result. When can_retry_load() is true afterwards, calling this again is safe.
func load_profile() -> bool:
	if _loading:
		return _ready_to_save
	if _committing or _holding > 0:
		return false
	_loading = true
	_ready_to_save = false
	var blocked := _hush()
	var loaded := _load()
	_unhush(blocked, loaded)
	_loading = false
	return _ready_to_save


# A file could not be read. Nothing was changed, so it may work in a moment.
func can_retry_load() -> bool:
	return not _ready_to_save and store.uncertain


func _load() -> bool:
	quarantine_notice = ""
	recovery_notice = ""
	diagnostics.clear()
	var data := store.find_best(VERSION, _openable, _keeps)
	if data.is_empty() and not store.message.is_empty() and not store.uncertain:
		data = store.find_best(VERSION, _repairable, _keeps, true)
	if not store.message.is_empty():
		_warn(store.message)
		return false
	var loaded: Dictionary = data.get("profile", defaults())
	# Permanent history only: going back to an older checkpoint is fine. A build
	# from before the roster never wrote one, and no other file here has it.
	var known := _committed
	if data.get("format", VERSION) < VERSION and not loaded.has("characters"):
		known = known.duplicate()
		known.erase("characters")
	if not known.is_empty() and not _keeps({"profile": loaded}, {"profile": known}):
		_warn("The save files are older than this session. Files preserved. Restart to use them.")
		return false
	# The files are repaired before the services see anything, so a failed load
	# leaves the live state alone. A provider that cannot be asked in advance has
	# to try first instead: if it refuses, every copy stays as it is.
	var before := []
	if not _install(loaded, false, before):
		return false
	var recovered := store.recover()
	if not store.message.is_empty():
		_warn(store.message)
	if not recovered:
		_uninstall(before)
		return false
	if not _install(loaded, true, before):
		return false
	var original := store.original()
	if not original.is_empty():
		_check_account(original, loaded)
	profile = loaded
	_committed = loaded.duplicate(true)
	checkpoint = {}
	run_stats = Ledger.fresh()
	quarantine_pending = false
	_settlement = {}
	_discovered = []
	if store.newer.any(func(record): return record.generation > store.generation):
		recovery_notice = "The newest save could not be used, so an older copy was loaded. Your latest progress may be missing. The newer file was kept."
		_warn(recovery_notice)
	var run = data.get("run")
	if run == null:
		run = {}
	_grant_slots(run)
	var problem := _run_blocker(run)
	_ready_to_save = true
	if problem.is_empty() and not run.is_empty() and _won_and_paid(run.run_id):
		# Older builds could save the payment without the ending. Finish it.
		checkpoint = run
		run_stats = run.get("stats", Ledger.fresh()).duplicate(true)
		_note("The run had been won and paid already. It was completed.")
		settle(run.run_id, "victory", 0)
		return true
	if problem.is_empty():
		checkpoint = run
		run_stats = checkpoint.get("stats", Ledger.fresh()).duplicate(true)
	else:
		_quarantine(original, problem)
	return true


# Restores the services that can (or cannot) be asked in advance. All or nothing.
func _install(p: Dictionary, asked: bool, before: Array) -> bool:
	for service in [relics, progression]:
		if not service or service.has_method("can_restore_profile") != asked:
			continue
		var state: Dictionary = service.serialize_profile()
		var next: Dictionary = p.relics.duplicate(true) if is_same(service, relics) else _account_state(p)
		if not service.restore_profile(next):
			_uninstall(before)
			_warn(("Relic" if is_same(service, relics) else "Progression") + " data could not be restored.")
			return false
		before.append([service, state])
	return true


func _uninstall(before: Array) -> void:
	for row in before:
		row[0].restore_profile(row[1])


# Without any purchase history nothing can tell which slots were bought, except
# the run: it could not have started without them. The first save writes a new
# ledger, so the profile remembers this until the run ends.
func _grant_slots(run) -> void:
	if not _own_relics():
		return
	relics.run_slots = 0
	if not profile.get("unproven_slots") is String:
		profile.erase("unproven_slots")
	if not _valid_run(run, profile) or run.is_empty() or not relics.can_restore_run(run.relics):
		return
	if _own_progression() and not progression.has_ledger(profile.progression):
		profile.unproven_slots = run.run_id
	# Nothing can be bought during a run, so a ledger with purchases is the real
	# one. It knows which slots were bought.
	elif _own_progression() and not (_ledger(profile).get("owned", []).is_empty() and _ledger(profile).get("relic_spending", {}).is_empty()):
		profile.erase("unproven_slots")
	if profile.get("unproven_slots") == run.run_id:
		relics.run_slots = run.relics.ids.size()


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
	if relics.has_method("run_fits") and profile.get("unproven_slots") != run.run_id and progression and progression.has_method("purchased") and not relics.run_fits(run.relics, progression.purchased):
		return "relic slots"
	return ""


func _won_and_paid(id: String) -> bool:
	return _own_progression() and progression.claimed(id, "victory") > 0 and not _claimed(profile, id, "victory")


# claim_reward leaves a receipt here as well. Older builds let it use the names of
# the endings, so an event with such a receipt does not prove that a run ended.
static func _claimed(p: Dictionary, id: String, event: String) -> bool:
	return p.get("claims") is Dictionary and p.claims.has(id + "/" + event)


# Falling back to an older copy must not bring back a run that has ended since.
# A copy we cannot open may still prove that. So does the file of a run that was
# set aside for this reason, if the game stopped before the save dropped it. The
# store leaves out files from before the loaded save: that save knew better.
func _ended_later(id: String) -> bool:
	for record in store.set_aside:
		if is_same(record.get("reason"), "already settled") and record.get("run") is Dictionary and is_same(record.run.get("run_id"), id):
			return true
	for record in store.newer:
		var p = record.get("profile")
		var receipts = p.get("settled") if p is Dictionary else null
		if receipts is Dictionary and receipts.has(id):
			return true
		if p is Dictionary and p.get("progression") is Dictionary and _names(p, ["progression", "claims"]).get(id) is Dictionary \
				and p.progression.claims[id].has("victory") and not _claimed(p, id, "victory"):
			return true
		# What follows is only a conclusion from the order of the copies.
		if record.generation <= store.generation or record.generation >= Store.MAX_GENERATION:
			continue
		var run = record.get("run")
		if not run is Dictionary:
			continue
		if run.get("run_id") is String and run.run_id != id:
			return true
		if run.is_empty():
			if not receipts is Dictionary:
				return true
			_note("A newer copy without a run has no receipt for this one. The run was kept.")
	return false


# Keeps the original before anything in it is replaced, and notes what does not
# add up. Never decides anything: the services already have.
func _check_account(original: Dictionary, loaded: Dictionary) -> void:
	var migrated: bool = original.version < VERSION
	if migrated:
		store.preserve("save.v%d" % original.version)
	if not _own_progression():
		return
	if _own_relics():
		var saved: Dictionary = original.duplicate(true)
		Migrations.upgrade(saved)
		_valid_profile(saved.profile)
		var restored := _paid_not_owned(saved.profile)
		if not restored.is_empty():
			_note("Paid relics were missing and came back from the ledger: %s." % ", ".join(restored))
			store.preserve("save.account")
	if not migrated and not progression.has_ledger(loaded.progression):
		_note("The purchase history is missing. The balance was kept.")
		store.preserve("save.account")
	var roster = original.profile.get("characters")
	if not migrated and not (roster is Dictionary and roster.get("unlocked") is Array and original.profile.get("statistics") is Dictionary):
		_note("Characters or lifetime statistics are missing.")
		store.preserve("save.account")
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
	if _commit(profile, checkpoint):
		return
	quarantine_notice = "Your saved run could not be continued (%s), and there is no room to store it separately. Your original save is unchanged. Free up storage: until then nothing new can be saved." % problem
	_warn(quarantine_notice)


# Retry after a storage problem. True when no quarantine is waiting. Call it
# before the player spends anything, outside a run.
func finish_quarantine() -> bool:
	if not quarantine_pending:
		return true
	var saved := save_profile() if store.writable else load_profile()
	return saved and not quarantine_pending


# True when the data is saved. False when it is not, see Store.commit for the one
# exception. After that every further save is refused until a reload.
func _commit(p: Dictionary, run: Dictionary, sync_services := true) -> bool:
	if _committing or not _ready_to_save or (settlement_pending() and not _settling):
		return false
	_committing = true
	_holding += 1
	var saved := _write_commit(p, run, sync_services)
	_committing = false
	_release()
	return saved


func _write_commit(p: Dictionary, run: Dictionary, sync_services: bool) -> bool:
	var data := {"version": VERSION, "profile": p.duplicate(true), "run": run.duplicate(true)}
	if sync_services and progression:
		data.profile.progression = progression.serialize_profile()
		if data.profile.progression.has("balance"):
			data.profile.ash_shards = data.profile.progression.balance
	if sync_services and relics:
		data.profile.relics = relics.serialize_profile()
	if run.is_empty() or not is_same(data.profile.get("unproven_slots"), run.get("run_id")):
		data.profile.erase("unproven_slots")
	if not _valid(data):
		_warn("Invalid snapshot. Previous save retained." + (" (" + Checkpoint.validation_error + ")" if not Checkpoint.validation_error.is_empty() else ""))
		return false
	# Never replace a good save with one the next start would refuse.
	if sync_services and not _services_accept(data.profile):
		_warn("Invalid account data. Previous save retained.")
		return false
	Characters.record_unlocks(data.profile)
	var saved := store.commit(data)
	# A listener may save again at once, so everything is up to date first.
	var set_aside := saved and quarantine_pending
	if saved:
		profile = data.profile
		_committed = profile.duplicate(true)
		checkpoint = data.run
		quarantine_pending = false
	if not store.message.is_empty():
		_warn(store.message)
	if saved:
		if set_aside:
			quarantine_notice = "Your saved run could not be continued (%s). It was set aside%s." % [_quarantine_reason, ", and your permanent progress is safe" if recovery_notice.is_empty() else ""]
			_warn(quarantine_notice)
			_held.append([quarantine_finished, quarantine_notice])
	return saved


# The designs the campaign knows now. New ones were bought since the checkpoint.
func discover(ids: Array) -> void:
	_discovered = ids.filter(func(id): return id not in known_designs())


func known_designs() -> Array:
	var known = profile.get("arsenal_discoveries")
	return known.duplicate() if known is Array else []


func _add_discoveries(p: Dictionary) -> void:
	if not _discovered.is_empty():
		p["arsenal_discoveries"] = known_designs() + _discovered


# Record only the cast cost. Never promote live combat to a room checkpoint.
func reserve_ability(state: Dictionary) -> bool:
	if not has_checkpoint():
		return false
	if checkpoint.has("ability") and checkpoint.ability.id != state.get("id"):
		return false
	var snapshot := checkpoint.duplicate(true)
	snapshot.ability = state
	return _commit(profile, snapshot)


# A finished run goes first. It takes the purchases and rewards along.
func save_profile() -> bool:
	if settlement_pending():
		return _finish_settlement()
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
	_discovered = []
	return _capture(host, id, p)


# reward credits what the room paid. It happens in the same commit as the
# checkpoint that says the room is cleared, or not at all.
func capture_checkpoint(host, reward := Callable()) -> bool:
	if not reward.is_valid() or not _can_undo():
		if reward.is_valid():
			reward.call()
		return _capture_checkpoint(host)
	var before: Dictionary = progression.serialize_profile()
	var blocked := _hush()
	reward.call()
	var saved := _capture_checkpoint(host)
	if not saved:
		progression.restore_profile(before)
	_unhush(blocked, saved and progression.serialize_profile() != before)
	return saved


func _can_undo() -> bool:
	return progression != null and progression.serialize_profile().has("balance")


# Between these two the ledger may be ahead of the disk. A listener that saves
# there would save rewards without the rest of the transaction, so the signals
# of the ledger and our own warnings wait until it is over.
func _hush() -> bool:
	_holding += 1
	if not progression:
		return false
	var before: bool = progression.is_blocking_signals()
	progression.set_block_signals(true)
	return before


func _unhush(before: bool, changed: bool) -> void:
	_holding -= 1
	if progression:
		progression.set_block_signals(before)
		if changed and not before and progression.has_signal("changed"):
			progression.emit_signal("changed")
	_holding += 1
	_release()


func _release() -> void:
	_holding -= 1
	while _holding == 0 and not _held.is_empty():
		var row: Array = _held.pop_front()
		row[0].emit(row[1])


func _warn(text: String) -> void:
	_holding += 1
	_held.append([warning, text])
	_release()


func _capture_checkpoint(host) -> bool:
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
	_add_discoveries(permanent)
	var saved := _commit(permanent, Checkpoint.capture(host, id, run_stats, temporary))
	if saved:
		_discovered = []
	return saved


func restore_checkpoint(host, data: Dictionary) -> bool:
	if settlement_pending() or not has_checkpoint() or data != checkpoint or profile.settled.has(data.run_id):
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
	_discovered = []
	return true


# Pays a reward and commits it with everything in p. One owner of the balance:
# with a ledger the ledger pays, otherwise ash_shards does. A provider that has a
# balance but cannot take a reward is refused, because the commit would replace
# ash_shards with that balance and leave a receipt without a payment. When this
# returns false, nothing has been paid and nobody was told otherwise.
func _pay(p: Dictionary, run: Dictionary, run_id: String, event_id: String, shards: int) -> bool:
	var ledger: bool = progression != null and progression.serialize_profile().has("balance")
	if shards == 0:
		return _commit(p, run)
	if not ledger:
		if shards > MAX_SHARDS - p.ash_shards:
			return false
		p.ash_shards += shards
		return _commit(p, run)
	if not progression.has_method("grant_reward"):
		warning.emit("This progression service cannot take rewards. Nothing was claimed.")
		return false
	var before: Dictionary = progression.serialize_profile()
	var blocked := _hush()
	var saved: bool = progression.grant_reward(run_id, event_id, shards)
	if saved and not _commit(p, run):
		saved = false
		progression.restore_profile(before)
	_unhush(blocked, saved)
	return saved


# Pays once per event. An event the ledger has already paid is refused. So are
# the names that settle() uses: a claim must never be able to block the ending.
func claim_reward(run_id: String, event_id: String, shards: int) -> bool:
	if event_id in OUTCOMES or not has_checkpoint() or checkpoint.run_id != run_id or event_id.is_empty() or shards < 0:
		return false
	var key := run_id + "/" + event_id
	if profile.claims.has(key):
		return false
	var p := profile.duplicate(true)
	p.claims[key] = true
	return _pay(p, checkpoint, run_id, event_id, shards)


# Ends the run: payouts, receipts, statistics and the removal of the checkpoint
# are one commit. reward credits what the campaign itself pays for the ending.
# shards is the ledger event named after the outcome. If the campaign has already
# paid that same amount, the run ends without a second payment.
#
# If the disk refuses, the ending is kept in memory as a pending settlement. The
# account in play then shows its rewards, but nothing else can be saved, so the
# disk still holds the run without them. Every later save, pause or settle tries
# to finish it. After a restart the run continues from its checkpoint.
func settle(run_id: String, outcome: String, shards: int, reward := Callable()) -> bool:
	if not has_checkpoint() or checkpoint.run_id != run_id or profile.settled.has(run_id):
		return false
	if settlement_pending():
		return _finish_settlement() # The first outcome stands.
	if outcome not in OUTCOMES or shards < 0 or (outcome == "abandon" and shards != 0):
		return false
	var undo := _can_undo()
	var before: Dictionary = progression.serialize_profile() if undo else {}
	var blocked := _hush() if undo else false
	if reward.is_valid():
		reward.call()
	_settlement = {"run_id": run_id, "outcome": outcome, "shards": shards, "stats": run_stats.duplicate(true)}
	var tries := store.attempts
	var saved := _finish_settlement()
	if not saved and store.attempts == tries:
		# Refused before it reached the disk. Trying again would not help.
		_settlement = {}
		if undo:
			progression.restore_profile(before)
	if undo:
		_unhush(blocked, progression.serialize_profile() != before)
	# A listener may have finished it in the meantime.
	return saved or profile.settled.get(run_id) == outcome


# True while the result of a finished run is waiting to be saved.
func settlement_pending() -> bool:
	return not _settlement.is_empty()


# What the player can do about it.
func can_retry_settlement() -> bool:
	return settlement_pending() and _ready_to_save and store.writable


func settlement_notice() -> String:
	if not settlement_pending():
		return ""
	if can_retry_settlement():
		return "The result of your last run is not saved yet. Free up storage and try again. If you close the game now, the run continues from its last checkpoint."
	if store.outcome == Store.UNKNOWN:
		return "The result of your last run could not be confirmed. Restart the game to see whether it was saved."
	return "The result of your last run could not be saved. Restart the game. The run continues from its last checkpoint."


func _finish_settlement() -> bool:
	if _settling:
		return false
	var end := _settlement
	var p := profile.duplicate(true)
	p.settled[end.run_id] = end.outcome
	_add_discoveries(p)
	Ledger.merge(p.statistics, end.stats, end.outcome)
	var shards: int = end.shards
	if _claimed(p, end.run_id, end.outcome):
		shards = 0 # An older build paid it as an ordinary reward.
	elif shards > 0 and progression and progression.has_method("claimed") and progression.claimed(end.run_id, end.outcome) == shards:
		shards = 0
	var undo := _can_undo()
	var before: int = progression.serialize_profile().balance if undo else 0
	var blocked := _hush() if undo else false
	_settling = true
	var saved := _pay(p, {}, end.run_id, end.outcome, shards)
	_settling = false
	if saved:
		_settlement = {}
		_discovered = []
	if undo:
		_unhush(blocked, progression.serialize_profile().balance != before)
	return saved


func clear_checkpoint() -> bool:
	return has_checkpoint() and settle(checkpoint.run_id, "abandon", 0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and _ready_to_save:
		save_profile()
