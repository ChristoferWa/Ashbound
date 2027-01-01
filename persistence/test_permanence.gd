extends "res://persistence/test_recovery.gd"

# What the player owns, what was paid and which runs are over must survive
# damaged copies, stops at every single write, reloads and odd callers. Uses only
# calls that existed before the corrections, so it also runs on older code.

const GONE_RUN := 41
const PAID := {"iron_oath": 35, "echo_blade": 45}
const ALL := 1 << 40


# Stops like a killed process: one chosen write ends after `cut` bytes (-1: it
# never started, ALL: it was completed) and nothing reaches the disk afterwards.
class CutStore extends "res://persistence/store.gd":
	var stop_at := -1
	var cut := -1
	var steps := 0
	var dead := false
	var log := []

	func _reached(what: String) -> bool:
		log.append(what)
		steps += 1
		dead = dead or steps - 1 == stop_at
		return dead

	func _write(name: String, body: PackedByteArray, expected: int) -> bool:
		if dead:
			return false
		if not _reached(name):
			return super._write(name, body, expected)
		if cut >= 0:
			var file := FileAccess.open(root.path_join(name), FileAccess.WRITE)
			var bytes := _digest(body) + body
			file.store_buffer(bytes.slice(0, mini(cut, bytes.size()) if cut != ALL_BYTES else bytes.size()))
			file.close()
		return false

	func _promote() -> bool:
		if dead:
			return false
		if not _reached("rename"):
			return super._promote()
		if cut == ALL_BYTES:
			super._promote()
		return false

	# A killed process does not tidy up either.
	func _remove(path: String) -> bool:
		return not dead and DirAccess.remove_absolute(path) == OK

	const ALL_BYTES := 1 << 40


# Fails the restore after having agreed to it.
class BrokenAccount extends "res://progression/service.gd":
	var broken := false

	func restore_profile(data: Dictionary) -> bool:
		return not broken and super.restore_profile(data)


class BrokenRelics extends "res://relics/service.gd":
	var broken := false

	func restore_profile(data: Dictionary) -> bool:
		return not broken and super.restore_profile(data)


# Has a balance of its own but no way to pay into it.
class ClosedAccount:
	var shards := 193

	func serialize_profile() -> Dictionary:
		return {"balance": shards}

	func restore_profile(_data: Dictionary) -> bool:
		return true


# Keeps no balance. Rewards stay in the profile.
class PlainAccount:
	func serialize_profile() -> Dictionary:
		return {"unlocks": ["forge"]}

	func restore_profile(_data: Dictionary) -> bool:
		return true


# start_world stops after its first line, as a script error there would.
class HalfHost extends "res://persistence/campaign.gd":
	var half := false

	func start_world(world: World) -> void:
		if half:
			campaign = world
		else:
			super.start_world(world)


# Stops one line later: the world is entered, the room never finished loading.
class RoomlessHost extends "res://persistence/campaign.gd":
	var half := false

	func load_room() -> void:
		if not half:
			super.load_room()


func _run() -> void:
	var only := OS.get_cmdline_user_args()
	var cases := {"ownership": _ownership, "lost_ledger": _lost_ledger, "proofs": _proofs,
		"stops": _stops, "stops_other": _stops_other, "reloads": _reloads, "rewards": _rewards,
		"balances": _balances, "generations": _generations, "mounts": _mounts, "pauses": _pauses, "release": _release}
	for name in cases:
		if only.is_empty() or name in only:
			var before := failures
			var count := checks
			await cases[name].call()
			print("  %s: %d checks, %d failures" % [name, checks - count, failures - before])
	for directory in directories:
		if DirAccess.dir_exists_absolute(directory):
			_clear(directory)
			DirAccess.remove_absolute(directory)
	print("Save permanence checks: ", checks, ", failures: ", failures)
	quit(int(failures > 0))


# ---- helpers

func _data(format := 3, kind := "run") -> Dictionary:
	var data := _fixture("0.9.1", kind)
	if format == 3:
		Migrations.upgrade(data)
	data.generation = 36
	return data


func _newer(data: Dictionary, by := 5) -> Dictionary:
	data = data.duplicate(true)
	data.generation += by
	return data


func _pack(data: Dictionary) -> PackedByteArray:
	var body := var_to_bytes(data)
	return Store._digest(body) + body


func _lay(directory: String, files: Dictionary) -> void:
	_clear(directory)
	for name in files:
		_write(directory.path_join(name), files[name])


func _whole(service: Service, label: String, balance := 193) -> void:
	check(service.progression.balance() == balance, label + "balance is %d, not %d" % [balance, service.progression.balance()])
	for id in PAID:
		check(service.relics.owns(id), label + "owns " + id)
	for id in OWNED:
		check(service.progression.owns(id), label + "owns " + id)
	check(service.progression.export_state().relic_spending == PAID, label + "relic receipts")


# ---- B1: a payment and what it bought stay together

func _ownership() -> void:
	var damage := {
		"no owned": func(p): p.relics.erase("owned"),
		"no relics": func(p): p.erase("relics"),
		"empty owned": func(p): p.relics.owned = [],
		"partly owned": func(p): p.relics.owned.erase("echo_blade"),
		"empty relics": func(p): p.relics = {},
	}
	var runs := {
		"run": func(_d): pass,
		"broken run": _bad_seed,
		"no run": func(d): d.run = {},
	}
	for format in [2, 3]:
		for what in damage:
			for kind in runs:
				for place in NAMES:
					for fallback in [true, false]:
						var good := _data(format)
						runs[kind].call(good)
						var bad := _newer(good)
						damage[what].call(bad.profile)
						var files := {}
						if fallback:
							for name in NAMES:
								if name != place:
									files[name] = _pack(good)
						files[place] = _pack(bad)
						var directory := _fresh()
						_lay(directory, files)
						var label := "format %d, %s, %s in %s, %s: " % [format, what, kind, place, "fallback" if fallback else "alone"]
						for start in 3:
							var service := _open(directory)
							check(service.load_profile(), label + "loads")
							_whole(service, label)
							check(service.has_checkpoint() == (kind == "run"), label + "run")
							if start == 0:
								check(files[place] in _bytes(directory).values(), label + "original is kept")
								if fallback and place != "save.bak" and kind != "broken run":
									check(_bytes(directory)["save.bak"] == files["save.bak"], label + "working backup is not replaced")
							check(service.save_profile(), label + "saves")
							var stored: Dictionary = _load(directory).profile
							check(stored.relics.owned.size() == 2 and stored.ash_shards == 193, label + "is whole on disk")
							service.free()
	# The refuge from the review: 193 shards, Iron Oath paid for, and no way back.
	var bad := _data(3, "run")
	bad.run = {}
	bad.profile.relics.erase("owned")
	var directory := _fresh()
	_put(directory, bad)
	var service := _open(directory)
	service.load_profile()
	var refuge := Refuge.new(service.progression, service.relics, service)
	refuge.snapshot()
	check(refuge.perform("", "relic/iron_oath") == "Saved" and service.progression.balance() == 193, "a paid relic can be selected and is not charged again")
	service.free()
	# A receipt that only fits because the migration adjusted the books is no proof.
	bad = _data(2)
	bad.profile.relics.owned = []
	bad.profile.progression.balance += 50
	directory = _fresh()
	_put(directory, bad)
	var before := _bytes(directory)
	service = _open(directory)
	check(not service.load_profile() and not service.save_profile() and _bytes(directory) == before, "an unproven receipt gives nothing and destroys nothing")
	service.free()
	# A valid checksum around damaged books is no proof either.
	bad = _data(3)
	bad.profile.relics.owned = []
	bad.profile.progression.relic_spending["ember_heart"] = 1
	_clear(directory)
	_put(directory, bad)
	before = _bytes(directory)
	service = _open(directory)
	check(not service.load_profile() and _bytes(directory) == before, "a receipt the ledger does not carry gives nothing")
	service.free()
	# Owned without a receipt: allowed, whatever the format.
	for format in [2, 3]:
		var old := _data(format)
		var state: Dictionary = old.profile.progression
		state.balance += 80
		state.relic_spending = {}
		old.profile.ash_shards = state.balance
		directory = _fresh()
		_put(directory, old)
		for start in 2:
			service = _open(directory)
			check(service.load_profile() and service.save_profile() and service.has_checkpoint(), "format %d: relics without receipts load" % format)
			check(service.relics.owns("iron_oath") and service.progression.balance() == 273, "format %d: and stay" % format)
			service.free()
	# Retired relics are owned too, and lost ones come back inactive.
	var shelf: Dictionary = Relics.DATA.duplicate(true)
	shelf.erase("iron_oath")
	for lost in [false, true]:
		bad = _data()
		if lost:
			bad.profile.relics.owned = []
		directory = _fresh()
		_put(directory, bad)
		service = _open(directory, {}, shelf)
		check(service.load_profile() and service.save_profile(), "retired relic with a receipt loads")
		check(service.relics.inactive() == ["iron_oath"] and not service.relics.owns("iron_oath") and "iron_oath" in _load(directory).profile.relics.owned, "retired relic is still owned, inactive")
		service.free()
	# What was bought later is never undone by an older copy.
	var later := _newer(_data())
	later.profile.relics.owned.append("ember_heart")
	later.profile.progression.relic_spending["ember_heart"] = 30
	later.profile.progression.balance -= 30
	later.profile.ash_shards -= 30
	directory = _fresh()
	_put(directory, later)
	_put(directory, _data(), "save.bak")
	service = _open(directory)
	check(service.load_profile() and service.relics.owns("ember_heart") and service.progression.balance() == 163 and _files(directory, "save.refused").is_empty(), "a newer complete copy wins")
	# The service never writes such a save itself.
	service.relics._owned.erase("ember_heart")
	before = _bytes(directory)
	check(not service.save_profile() and _bytes(directory) == before, "a payment without its relic is never saved")
	service.free()


# The purchase history itself is gone.
func _lost_ledger() -> void:
	for state in [null, {}, {"unlocks": []}]:
		for relics_too in [false, true]:
			for place in NAMES:
				var good := _data()
				var bad := _newer(good)
				bad.profile.erase("progression")
				if state != null:
					bad.profile.progression = state
				if relics_too:
					bad.profile.erase("relics")
				var directory := _fresh()
				for name in NAMES:
					_put(directory, bad if name == place else good, name)
				var label := "ledger %s%s in %s: " % [state, " and relics" if relics_too else "", place]
				for start in 2:
					var service := _open(directory)
					check(service.load_profile() and service.has_checkpoint(), label + "loads")
					_whole(service, label)
					check(service.save_profile(), label + "saves")
					service.free()
		# Alone: nothing proves the upgrades, but the run proves its slots.
		var bad := _data()
		bad.profile.erase("progression")
		if state != null:
			bad.profile.progression = state
		var directory := _fresh()
		_put(directory, bad)
		var original: PackedByteArray = _bytes(directory).save
		var label := "ledger %s alone: " % [state]
		for start in 3:
			var service := _open(directory)
			check(service.load_profile() and service.progression.balance() == 193 and service.relics.owns("iron_oath"), label + "keeps shards and relics")
			check(service.has_checkpoint() and _files(directory, "run-quarantine").is_empty(), label + "keeps the run")
			service.relics.end_run()
			_sync(service)
			var host := _host()
			check(service.has_checkpoint() and service.restore_checkpoint(host, service.checkpoint), label + "continues the run")
			check(service.relics.loadout().size() == 2 and service.capture_checkpoint(host), label + "with both relics")
			host.free()
			check(original in _bytes(directory).values(), label + "original is kept")
			if start == 2:
				check(service.clear_checkpoint(), label + "run ends")
				service.relics.end_run()
				_sync(service)
				check(service.relics.capacity() == 0 and not service.relics.valid_loadout(["iron_oath"]), label + "gives no slots away")
				check(not _load(directory).profile.has("unproven_slots"), label + "forgets the exception")
			service.free()
	# With a ledger there is proof that the slots were never bought.
	var data := _data()
	data.profile.progression.owned.erase("relic_slot_2")
	data.profile.progression.prices.erase("relic_slot_2")
	data.profile.progression.balance += 150
	data.profile.ash_shards += 150
	var directory := _fresh()
	_put(directory, data)
	var service := _open(directory)
	check(service.load_profile() and not service.has_checkpoint(), "a ledger still refuses slots that were never bought")
	service.free()


# ---- 8A: what proves that a run is over

func _proofs() -> void:
	var over := {
		"receipt": [true, func(d, id): d.profile.settled[id] = "victory"; d.run = {}],
		"receipt, run still there": [true, func(d, id): d.profile.settled[id] = "death"],
		"paid victory": [true, func(d, id): d.profile.progression.claims[id] = {"victory": 10}; d.run = {}],
		"another run": [true, func(d, _id): d.run.run_id = "another"],
		"unreadable receipts": [true, func(d, _id): d.profile.settled = 5; d.run = {}],
		"empty run only": [false, func(d, _id): d.run = {}],
		"no run field": [false, func(d, _id): d.erase("run")],
		"same run": [false, func(_d, _id): pass],
	}
	for what in over:
		for place in NAMES:
			var good := _data()
			var bad := _newer(good)
			over[what][1].call(bad, good.run.run_id)
			bad.profile.progression.version = 9
			var directory := _fresh()
			for name in NAMES:
				_put(directory, bad if name == place else good, name)
			for start in 3:
				var service := _open(directory)
				var label := "%s in %s, start %d: " % [what, place, start]
				check(service.load_profile() and service.has_checkpoint() != over[what][0], label + "Continue")
				_whole(service, label)
				check(service.save_profile() and _load(directory).get("generation", 0) >= 42, label + "generation")
				service.free()
	# The same number, but only one of the two says it is over.
	var good := _data()
	var bad := good.duplicate(true)
	bad.profile.settled[good.run.run_id] = "victory"
	bad.profile.progression.version = 9
	var directory := _fresh()
	_put(directory, good)
	_put(directory, bad, "save.bak")
	var service := _open(directory)
	check(service.load_profile() and not service.has_checkpoint(), "a receipt of the same generation counts")
	service.free()


# ---- B2 and section 3: stopped at every write, cut at every length

func _cuts(size: int) -> Array:
	return [-1, 0, 1, 8, 31, 32, 33, size / 2, size - 1, ALL]


# Repeats action, stopped at every write it makes. verify gets each restart.
func _interrupt(files: Dictionary, action: Callable, verify: Callable, label: String) -> void:
	var directory := _fresh()
	var stop := 0
	while true:
		var steps := []
		for cut in _cuts(_pack(_data()).size()):
			_lay(directory, files)
			var service := _open(directory)
			service.store = CutStore.new(directory)
			service.store.stop_at = stop
			service.store.cut = cut
			action.call(service)
			var died: bool = service.store.dead
			steps = service.store.log
			service.free()
			if not died:
				check(stop > 2, label + "writes something")
				return
			for start in 3:
				service = _open(directory)
				var loaded := service.load_profile()
				var where := "%sstopped at %s (%d) after %d bytes, start %d: " % [label, steps.back(), stop, cut, start]
				check(loaded, where + "loads")
				if loaded:
					verify.call(service, directory, where)
				service.free()
		stop += 1


func _stops() -> void:
	for place in NAMES:
		for winner in NAMES:
			if winner == place:
				continue
			var good := _data()
			var id: String = good.run.run_id
			var ended := _newer(good)
			ended.profile.settled[id] = "victory"
			ended.profile.progression.version = 9
			ended.run = {}
			var files := {place: _pack(ended), winner: _pack(good)}
			_interrupt(files, func(service): service.load_profile(),
				func(service, directory, where):
					check(not service.has_checkpoint(), where + "ended run stays ended")
					check(not service.settle(id, "victory", 10), where + "is not paid again")
					_whole(service, where)
					check(service.profile.claims == good.profile.claims and not service.profile.settled.has(id), where + "receipts")
					check(service.save_profile() and _load(directory).get("generation", 0) >= 42, where + "generation")
					check(files[place] in _bytes(directory).values(), where + "original is kept"),
				"ended run in %s, older in %s: " % [place, winner])
	# The kept copy is not the only witness: its name still carries the number,
	# and the quarantine file still says why the run was set aside.
	for harm in ["cut", "gone"]:
		var older := _data()
		var over := _newer(older)
		over.profile.settled[older.run.run_id] = "victory"
		over.profile.progression.version = 9
		over.run = {}
		var place := _fresh()
		_put(place, older)
		_put(place, over, "save.bak")
		var first := _open(place)
		first.store = CutStore.new(place)
		first.store.stop_at = 3
		first.store.cut = 8
		first.load_profile()
		check(first.store.log.back() == "save.pending", "stopped in the journal")
		first.free()
		var name: String = _files(place, "save.refused")[0]
		if harm == "cut":
			_write(place.path_join(name), _bytes(place)[name].slice(0, 40))
		else:
			DirAccess.remove_absolute(place.path_join(name))
		for start in 2:
			var again := _open(place)
			check(again.load_profile() and not again.has_checkpoint(), "ended run stays ended although the kept copy is " + harm)
			check(again.save_profile() and (harm == "gone" or _load(place).generation >= 42), "generation although the kept copy is " + harm)
			again.free()
	# History never blocks a later run.
	var good := _data()
	var ended := _newer(good)
	ended.run.run_id = "another"
	ended.profile.progression.version = 9
	var directory := _fresh()
	_put(directory, ended)
	_put(directory, good, "save.bak")
	var service := _open(directory)
	service.load_profile()
	var host := _host()
	_sync(service)
	service.relics.begin_run([], 1)
	check(not service.has_checkpoint() and service.begin_run(host), "a new run starts after recovery")
	service.free()
	for start in 3:
		service = _open(directory)
		check(service.load_profile() and service.has_checkpoint() and service.save_profile(), "old recovery files do not end the new run")
		service.free()
	host.free()


func _stops_other() -> void:
	var good := _data()
	var bad := _newer(good)
	bad.profile.relics.erase("owned")
	var whole := func(service, directory, where):
		_whole(service, where)
		check(service.has_checkpoint(), where + "run")
		check(service.save_profile() and _load(directory).profile.relics.owned.size() == 2, where + "saves")
		check(_pack(bad) in _bytes(directory).values(), where + "original is kept")
	var act := func(service): service.load_profile(); service.save_profile()
	_interrupt({"save": _pack(bad)}, act, whole, "paid relics lost: ")
	_interrupt({"save": _pack(bad), "save.bak": _pack(good)}, act, whole, "paid relics lost, with fallback: ")
	# The last fight: the ledger pays, then the run is settled in the same commit.
	var id: String = good.run.run_id
	for number in [36, 9223372036854775807]:
		good = _data()
		good.generation = number
		_interrupt({"save": _pack(good), "save.bak": _pack(good)}, func(service): service.load_profile(); service.settle(id, "victory", 3),
			func(service, _directory, where):
				var done: bool = service.profile.settled.has(id)
				_whole(service, where, 196 if done else 193)
				check(service.has_checkpoint() != done, where + "paid and over, or neither")
				check(service.save_profile(), where + "saves"),
			"settling generation %d: " % number)


# ---- H3: a failed load leaves nothing behind

func _reloads() -> void:
	var others := {
		"empty": [{"ash_shards": 0}, 0],
		"empty ledger": [{"ash_shards": 0, "progression": {}}, 0],
		"empty unlocks": [{"ash_shards": 0, "progression": {"unlocks": []}}, 0],
		"no ledger, 47": [{"ash_shards": 47}, 47],
		"full": [_data(3, "profile").profile, 166],
	}
	# Everything recovery has to write: the backup, a promoted journal, the kept original.
	var refused := _newer(_data())
	refused.profile.progression.version = 9
	var states := {
		"save.bak": {"save": _pack(_data())},
		"save": {"save.pending": _pack(_data())},
		"save.refused": {"save": _pack(refused), "save.bak": _pack(_data())},
	}
	for blocked in states:
		var kept := "save.refused.g41." + Store._digest(var_to_bytes(refused)).hex_encode().left(8)
		var wall: String = kept if blocked == "save.refused" else blocked
		for next in others:
			var directory := _fresh()
			_lay(directory, states[blocked])
			DirAccess.make_dir_absolute(directory.path_join(wall))
			_write(directory.path_join(wall).path_join("x"), PackedByteArray([1]))
			var service := _open(directory)
			var seen := []
			service.progression.changed.connect(func(): seen.append(service.progression.balance()))
			var account: Dictionary = service.progression.export_state()
			var shelf: Dictionary = service.relics.serialize_profile()
			var label := "%s blocked, then %s: " % [blocked, next]
			check(not service.load_profile() and not service.save_profile(), label + "load fails")
			check(service.progression.export_state() == account and service.relics.serialize_profile() == shelf, label + "services are untouched")
			check(seen.is_empty(), label + "nobody was told")
			DirAccess.remove_absolute(directory.path_join(wall).path_join("x"))
			_unblock(directory.path_join(wall))
			_clear(directory)
			_put(directory, {"version": 3, "generation": 50, "run": {}, "profile": others[next][0].duplicate(true)})
			check(service.load_profile() and service.save_profile(), label + "loads the other profile")
			var fresh := _open(directory)
			check(fresh.load_profile() and fresh.progression.balance() == others[next][1], label + "balance after a restart")
			check(fresh.progression.export_state() == service.progression.export_state(), label + "ledger")
			check(service.progression.balance() == others[next][1] and service.relics.export_state() == fresh.relics.export_state(), label + "nothing was inherited")
			check(service.relics.owns("iron_oath") == (next == "full"), label + "relics")
			fresh.free()
			service.free()
		# The same profile, tried again.
		var directory := _fresh()
		_lay(directory, states[blocked])
		DirAccess.make_dir_absolute(directory.path_join(wall))
		_write(directory.path_join(wall).path_join("x"), PackedByteArray([1]))
		var service := _open(directory)
		check(not service.load_profile(), blocked + " blocked: fails")
		DirAccess.remove_absolute(directory.path_join(wall).path_join("x"))
		_unblock(directory.path_join(wall))
		check(service.load_profile() and service.has_checkpoint() and service.save_profile(), blocked + " free: same profile loads")
		_whole(service, blocked + " free: ")
		service.free()
	# One of the two services fails although it had agreed.
	for part in ["relics", "account"]:
		var directory := _fresh()
		_put(directory, _data())
		_put(directory, _data(), "save.bak")
		var service := _open(directory)
		service.progression = BrokenAccount.new()
		service.relics = BrokenRelics.new()
		service.progression.grant_reward("live", "event", 7)
		service.relics._owned = {"ember_heart": true}
		(service.relics if part == "relics" else service.progression).broken = true
		var before := _bytes(directory)
		var account: Dictionary = service.progression.export_state()
		check(not service.load_profile() and not service.save_profile() and _bytes(directory) == before, part + " fails: nothing is written")
		service.relics.broken = false
		check(service.progression.export_state() == account and service.relics.export_state().owned == ["ember_heart"], part + " fails: both keep their state")
		service.progression.broken = false
		check(service.load_profile(), part + " recovers")
		_whole(service, part + " recovers: ")
		check(not service.progression.export_state().claims.has("live"), part + " recovers: nothing live is mixed in")
		service.free()
	# Live rewards that never were saved do not decide which copy is good.
	var directory := _fresh()
	_put(directory, _data())
	_put(directory, _data(), "save.bak")
	var service := _open(directory)
	service.load_profile()
	service.progression.grant_reward("unsaved", "event", 7)
	service.progression.purchase("healing_flask_2")
	check(service.load_profile(), "unsaved live state does not block a reload")
	_whole(service, "reload: ")
	# But files older than what this session saved are not taken for the truth.
	service.progression.grant_reward("saved", "event", 7)
	check(service.save_profile(), "session saves")
	_clear(directory)
	_put(directory, _data())
	var before := _bytes(directory)
	check(not service.load_profile() and service.progression.balance() == 200 and _bytes(directory) == before, "a rollback under a running session is refused")
	service.free()


# ---- M5: a receipt is a payment

func _late(service: Service, id: String, call: String) -> bool:
	return service.claim_reward(id, "late", 3) if call == "claim" else service.settle(id, "victory", 3)


func _rewards() -> void:
	var directory := _fresh()
	_put(directory, _data())
	var service := _open(directory)
	service.load_profile()
	var id: String = service.checkpoint.run_id
	var told := []
	service.progression.changed.connect(func(): told.append(service.progression.balance()))
	check(service.claim_reward(id, "new_reward", 3) and service.progression.balance() == 196, "a reward is paid")
	check(told == [196], "the UI hears about it once, when it is saved")
	check(not service.claim_reward(id, "new_reward", 3) and not service.claim_reward(id, "new_reward", 5), "and only once")
	check(service.claim_reward(id, "nothing", 0) and service.progression.balance() == 196, "a reward of zero is only a receipt")
	for bad in [[id, "negative", -1], [id, "", 1], ["other", "event", 1], [id, "overflow", 2147483647], [id, "wrap", 9223372036854775807], [id, " spaces ", 1]]:
		var before := _bytes(directory)
		var account: Dictionary = service.progression.export_state()
		check(not service.claim_reward(bad[0], bad[1], bad[2]) and _bytes(directory) == before, "%s is refused" % [bad])
		check(service.progression.export_state() == account and not service.profile.claims.has(id + "/" + bad[1]), "%s leaves no receipt" % [bad])
	check(service.progression.grant_reward(id, "campaign", 4) and not service.claim_reward(id, "campaign", 4), "an event the campaign paid is not paid again")
	check(service.save_profile(), "save")
	service.free()
	for start in 2:
		service = _open(directory)
		check(service.load_profile() and service.progression.balance() == 200 and _load(directory).profile.ash_shards == 200, "the reward survives a restart")
		check(service.profile.claims.has(id + "/new_reward") and not service.claim_reward(id, "new_reward", 3), "so does the receipt")
		service.free()
	# A commit that fails takes the credit back.
	for call in ["claim", "settle"]:
		_clear(directory)
		_put(directory, _data())
		_put(directory, _data(), "save.bak")
		DirAccess.make_dir_absolute(directory.path_join("save.pending"))
		service = _open(directory)
		service.load_profile()
		told = []
		service.progression.changed.connect(func(): told.append(1))
		check(not _late(service, id, call) and service.progression.balance() == 193 and told.is_empty(), call + ": a failed commit pays nothing")
		check(service.has_checkpoint() and not service.profile.settled.has(id) and not service.profile.claims.has(id + "/late"), call + ": and leaves no receipt")
		_unblock(directory.path_join("save.pending"))
		check(service.load_profile() and _late(service, id, call) and service.progression.balance() == 196, call + ": the next try pays")
		service.free()
		service = _open(directory)
		check(service.load_profile() and service.progression.balance() == 196 and not _late(service, id, call), call + ": once")
		service.free()
	# Settling.
	for paid in [0, 3]:
		for outcome in ["victory", "death"]:
			_clear(directory)
			_put(directory, _data())
			service = _open(directory)
			service.load_profile()
			check(service.settle(id, outcome, paid) and not service.settle(id, outcome, paid), "%s with %d settles once" % [outcome, paid])
			service.free()
			service = _open(directory)
			check(service.load_profile() and service.progression.balance() == 193 + paid and service.profile.settled[id] == outcome, "%s with %d is paid" % [outcome, paid])
			service.free()
	_clear(directory)
	_put(directory, _data())
	service = _open(directory)
	service.load_profile()
	check(not service.settle(id, "victory", -1) and not service.settle(id, "abandon", 1) and not service.settle(id, "victory", 2147483647) and service.has_checkpoint(), "impossible payouts do not end the run")
	service.progression.grant_reward(id, "victory", 10)
	check(not service.settle(id, "victory", 3) and service.has_checkpoint(), "a different payout for the same victory is refused")
	check(service.settle(id, "victory", 10) and service.progression.balance() == 203, "the same payout is not paid twice")
	service.free()
	# Other providers.
	_clear(directory)
	_put(directory, _data())
	service = _open(directory)
	service.progression = ClosedAccount.new()
	service.load_profile()
	var before := _bytes(directory)
	check(not service.claim_reward(id, "r", 3) and not service.settle(id, "victory", 3) and _bytes(directory) == before, "a balance that cannot be paid into refuses rewards")
	check(service.has_checkpoint() and service.claim_reward(id, "r", 0) and service.settle(id, "victory", 0), "but still ends runs")
	service.free()
	for provider in [null, PlainAccount.new()]:
		_clear(directory)
		_put(directory, _data())
		service = _open(directory)
		service.progression = provider
		service.load_profile()
		check(service.claim_reward(id, "r", 3) and service.settle(id, "victory", 4) and _load(directory).profile.ash_shards == 200, "without a ledger the profile is paid")
		check(not service.settle(id, "victory", 4), "once")
		service.free()
	# A provider with its own schema may drop what it calls owned.
	_clear(directory)
	var older := _data()
	older.profile.progression = {"owned": ["a", "b"], "relic_spending": {"other": 1}}
	var newer := _newer(older)
	newer.profile.progression = {"owned": ["b"]}
	_put(directory, newer)
	_put(directory, older, "save.bak")
	service = _open(directory)
	service.progression = OtherAccount.new()
	check(service.load_profile() and service.progression.state == {"owned": ["b"]} and service.save_profile(), "rules about ownership are not applied to other providers")
	service.free()


# ---- M6: two balances

func _balances() -> void:
	for format in [2, 3]:
		# 228 is the balance before Iron Oath was bought for 35.
		for outside in [228, 194, 192, 158, 0]:
			var data := _data(format)
			data.profile.ash_shards = outside
			var directory := _fresh()
			_put(directory, data)
			var original: PackedByteArray = _bytes(directory).save
			var label := "format %d, %d outside a ledger of 193: " % [format, outside]
			for start in 3:
				var service := _open(directory)
				check(service.load_profile() and service.save_profile(), label + "loads")
				_whole(service, label)
				check(service.progression.export_state().adjustment == 0 and _load(directory).profile.ash_shards == 193, label + "nothing is created or lost")
				service.free()
			check(original in _bytes(directory).values(), label + "original is kept")
	# An adjustment and prices that no longer apply are part of the ledger.
	var data := _data()
	data.profile.progression.adjustment = 20
	data.profile.progression.prices["healing_flask_1"] = 5
	data.profile.progression.balance = 233
	data.profile.ash_shards = 300
	var directory := _fresh()
	_put(directory, data)
	for start in 3:
		var service := _open(directory)
		check(service.load_profile() and service.progression.balance() == 233 + start, "adjusted ledger keeps its own balance")
		check(service.progression.grant_reward("r", str(start), 1) and service.save_profile(), "and takes rewards")
		service.free()


# ---- L1

func _generations() -> void:
	var limit := 1 << 53
	for number in [limit - 2, limit - 1, limit, limit + 1, 9223372036854775806, 9223372036854775807]:
		for place in NAMES:
			var data := _data()
			data.generation = number
			var directory := _fresh()
			_put(directory, data, place)
			var label := "generation %d in %s: " % [number, place]
			for start in 3:
				var service := _open(directory)
				check(service.load_profile() and service.has_checkpoint(), label + "loads")
				_whole(service, label, 193 + 2 * start)
				for step in 2:
					service.progression.grant_reward("r%d" % start, str(step), 1)
					check(service.save_profile() and service.store.message.is_empty(), label + "saves again and again")
				check(_load(directory).get("generation", 0) > 0 and _bytes(directory).save == _bytes(directory)["save.bak"], label + "is mirrored")
				service.free()
	# A refused copy with such a number is kept, but does not set the count.
	for number in [limit - 1, limit, 9223372036854775807]:
		for place in NAMES:
			var good := _data()
			var bad := good.duplicate(true)
			bad.generation = number
			bad.profile.settled[good.run.run_id] = "death"
			bad.profile.progression.version = 9
			var directory := _fresh()
			for name in NAMES:
				_put(directory, bad if name == place else good, name)
			for start in 3:
				var service := _open(directory)
				var label := "refused generation %d in %s: " % [number, place]
				check(service.load_profile() and not service.has_checkpoint() and service.save_profile(), label + "recovers")
				_whole(service, label)
				check(_pack(bad) in _bytes(directory).values(), label + "original is kept")
				service.free()
	for number in [0, -1, -9223372036854775807]:
		var data := _data()
		data.generation = number
		var directory := _fresh()
		_put(directory, data)
		var before := _bytes(directory)
		var service := _open(directory)
		check(not service.load_profile() and not service.save_profile() and _bytes(directory) == before, "generation %d is no save" % number)
		service.free()


# ---- 8C: a world that only got halfway

func _mounts() -> void:
	for script in [HalfHost, RoomlessHost]:
		var directory := _fresh()
		_put(directory, _data())
		var service := _open(directory)
		_sync_after_load(service)
		var host = load("res://persistence/campaign.tscn").instantiate()
		_free_loose_nodes(host)
		host.set_script(script)
		host.external_save = service
		host.progression_service = service.progression
		host.relic_service = service.relics
		root.add_child(host)
		host.set_physics_process(false)
		host.start_run(4242)
		service.relics.begin_run(["iron_oath"], 77)
		var relics: Dictionary = service.relics.checkpoint()
		var stats: Dictionary = service.run_stats.duplicate(true)
		var files := _bytes(directory)
		var good: Dictionary = service.checkpoint.duplicate(true)
		host.half = true
		check(not service.restore_checkpoint(host, service.checkpoint), "a half mounted world is reported")
		check(service.relics.checkpoint() == relics and service.run_stats == stats and service.checkpoint == good and _bytes(directory) == files, "and nothing outside it has changed")
		host.half = false
		check(service.restore_checkpoint(host, service.checkpoint), "the next try works")
		host.free()
		service.free()


# ---- 8D: the app goes to the background at the worst moment

func _pause(service: Service) -> void:
	service.notification(Node.NOTIFICATION_APPLICATION_PAUSED)


func _pauses() -> void:
	# During recovery: warnings are the only point where others get a word in.
	var good := _data()
	var bad := _newer(good)
	bad.profile.progression.version = 9
	bad.profile.settled[good.run.run_id] = "victory"
	bad.run = {}
	var directory := _fresh()
	_put(directory, bad)
	_put(directory, good, "save.bak")
	var service := _open(directory)
	service.warning.connect(func(_message): _pause(service))
	check(service.load_profile() and not service.has_checkpoint(), "pause during recovery")
	service.free()
	service = _open(directory)
	check(service.load_profile() and not service.has_checkpoint() and _load(directory).get("generation", 0) >= 42, "pause during recovery: restart")
	_whole(service, "pause during recovery: ")
	service.free()
	# While a quarantine waits for storage.
	bad = _data()
	_bad_seed(bad)
	directory = _fresh()
	_put(directory, bad)
	service = _open(directory)
	service.load_profile()
	service.free()
	var name: String = _files(directory, "run-quarantine")[0]
	_clear(directory)
	_put(directory, bad)
	_put(directory, bad, "save.bak")
	var before := _bytes(directory)
	DirAccess.make_dir_absolute(directory.path_join(name))
	service = _open(directory)
	service.load_profile()
	for i in 3:
		_pause(service)
	check(service.quarantine_pending and _bytes(directory) == before, "pause while quarantine waits changes nothing")
	_unblock(directory.path_join(name))
	_pause(service)
	check(not service.quarantine_pending and _load(directory, name).run == bad.run and _load(directory).run == {}, "pause finishes the quarantine once there is room")
	_whole(service, "pause and quarantine: ")
	service.free()
	# After a purchase that could not be saved.
	for what in ["healing_flask_2", "relic/ember_heart"]:
		directory = _fresh()
		var data := _data()
		data.run = {}
		_put(directory, data)
		_put(directory, data, "save.bak")
		service = _open(directory)
		service.load_profile()
		var refuge := Refuge.new(service.progression, service.relics, service)
		DirAccess.make_dir_absolute(directory.path_join("save.pending"))
		check(refuge.perform("", what) != "Saved" and not refuge.available, what + " could not be saved")
		_unblock(directory.path_join("save.pending"))
		_pause(service)
		check(refuge.perform("", "healing_flask_2") == "Save unavailable", what + ": the refuge stays closed")
		service.free()
		service = _open(directory)
		check(service.load_profile(), what + ": restart")
		_whole(service, what + ": not paid, not bought: ")
		check(not service.relics.owns("ember_heart") and not service.progression.owns("healing_flask_2"), what + ": is not owned")
		service.free()


# ---- the release scene

func _release() -> void:
	var directory := "user://ashbound"
	if DirAccess.dir_exists_absolute(directory):
		check(false, "The release cases need an empty user directory. Set XDG_DATA_HOME.")
		return
	DirAccess.make_dir_recursive_absolute(directory)
	directories.append(directory)
	# Paid relics lost: Continue through the router, then win. Boss receipts first.
	for lost in [false, true]:
		for blocked in [false, true]:
			var data := _fixture("0.9.1")
			if lost:
				data.profile.relics.erase("owned")
			_clear(directory)
			_put(directory, data)
			var label := "release%s%s: " % [", relics lost" if lost else "", ", settlement blocked" if blocked else ""]
			var router = await _boot()
			var id: String = router.saves.checkpoint.get("run_id", "")
			router._open_campaign(true)
			check(router.current.get("playing") == true and router.relics.loadout().size() == 2, label + "Continue")
			if router.current.get("playing") != true:
				router.free()
				paused = false
				continue
			var start: int = router.account.balance()
			for biome in range(1, 5):
				router.account.on_boss_killed(id, biome)
			var expected: int = router.account.balance() + 10 + (0 if router.account.export_state().claims.get("@profile", {}).has("first_victory") else 15)
			if blocked:
				DirAccess.make_dir_absolute(directory.path_join("save.pending"))
			router.current.won = true
			router.current._simulate(0.016)
			check(router.account.balance() == expected and expected > start, label + "victory is paid once")
			check(router.saves.has_checkpoint() == blocked, label + "run is over unless the disk refused")
			_unblock(directory.path_join("save.pending"))
			_pause(router.saves)
			router.free()
			paused = false
			router = await _boot()
			check(router.saves.has_checkpoint() == blocked, label + "restart agrees")
			check(router.account.balance() == (start if blocked else expected), label + "balance agrees with the run")
			check(router.relics.owns("iron_oath") and router.relics.owns("echo_blade"), label + "relics")
			router.free()
			paused = false
