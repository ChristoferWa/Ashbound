extends "res://persistence/test_integrity.gd"

# Recovery decisions: which copy may be opened, what may be overwritten and
# what the player is told. Reuses the helpers of test_integrity.gd.

const Refuge = preload("res://release/refuge_service.gd")
const NAMES := ["save", "save.pending", "save.bak"]
# The binary fixtures are evidence. Never regenerate or edit them.
const ORIGINALS := {
	"0.8.0-profile": [166, "46dadeaa44b5f010e7e1c870d99a0a1ffeff1aeee0d13f203ef0a737d6753f9c"],
	"0.8.0-run": [189, "f1c29b6a9795bf7e92247f0db6040bef05cbb0aae107d15da8bc13efde104d38"],
	"0.9.0-profile": [166, "46dadeaa44b5f010e7e1c870d99a0a1ffeff1aeee0d13f203ef0a737d6753f9c"],
	"0.9.0-run": [193, "66cd4d43b9e948530275aa4738939979b538fd8240b9aa6038213c4222883ec1"],
	"0.9.1-profile": [166, "46dadeaa44b5f010e7e1c870d99a0a1ffeff1aeee0d13f203ef0a737d6753f9c"],
	"0.9.1-run": [193, "068c2f28478ffe63494aa83159eb376e1b0fc2f398eb2140de8012fb537f6433"],
}
const CYCLES := 20


# Another progression provider. It has its own import_state and schema.
class OtherAccount:
	var state := {}
	var refuse := false

	func serialize_profile() -> Dictionary:
		return state.duplicate(true)

	func restore_profile(data: Dictionary) -> bool:
		if not refuse:
			state = data
		return not refuse

	func import_state(_data: Dictionary) -> bool:
		return false


# A host that never mounts the restored world.
class StuckHost extends "res://persistence/campaign.gd":
	var stuck := false

	func start_world(world: World) -> void:
		if not stuck:
			super.start_world(world)


func _run() -> void:
	_originals()
	_refused_profiles()
	_pending()
	_nothing_usable()
	_refused_storage()
	_finished_runs()
	_other_service()
	_ledgers()
	_ambiguous_ledgers()
	_two_balances()
	_prices()
	_loadouts()
	_slots()
	_retired_relics()
	_quarantine_storage()
	_interruptions()
	_atomic()
	await _routers()
	for directory in directories:
		if DirAccess.dir_exists_absolute(directory):
			_clear(directory)
			DirAccess.remove_absolute(directory)
	print("Save recovery checks: ", checks, ", failures: ", failures)
	quit(int(failures > 0))


# ---- helpers

func _bytes(directory: String) -> Dictionary:
	var result := {}
	for name in DirAccess.get_files_at(directory):
		result[name] = FileAccess.get_file_as_bytes(directory.path_join(name))
	return result


func _write(path: String, bytes: PackedByteArray) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()


func _unblock(path: String) -> void:
	if DirAccess.dir_exists_absolute(path):
		DirAccess.remove_absolute(path)


# The fixture and a newer generation of it.
func _pair() -> Array:
	var older := _fixture("0.9.0")
	var newer := older.duplicate(true)
	newer.generation += 1
	newer.profile.statistics.deaths = 41
	return [older, newer]


func _bad_seed(data: Dictionary) -> void:
	data.run.seed += 1


# Independent copy of everything reachable from a value, objects included.
func _snapshot(value, seen := {}):
	if value is Array:
		return value.map(func(entry): return _snapshot(entry, seen))
	if value is Dictionary:
		var rows := {}
		for key in value:
			rows[str(key)] = _snapshot(value[key], seen)
		return rows
	if value is Callable or value is Signal or value is RID:
		return "-"
	if not value is Object:
		return value
	if not is_instance_valid(value):
		return "freed"
	if value is RandomNumberGenerator:
		return [value.seed, value.state]
	var id: int = value.get_instance_id()
	if seen.has(id) or value is Script or value is SceneTree or value.get_script() == null:
		return id
	seen[id] = true
	var state := {"@": id}
	if value.has_meta("save_id"):
		state["save_id"] = value.get_meta("save_id")
	for property in value.get_property_list():
		if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			state[property.name] = _snapshot(value.get(property.name), seen)
	return state


func _same_state(parts: Array, before, label: String) -> void:
	var after = _snapshot(parts)
	check(after == before, label + _difference(before, after))


func _difference(a, b, path := "") -> String:
	if typeof(a) != typeof(b):
		return path + ": %s, then %s" % [a, b]
	if a is Dictionary or a is Array:
		for key in a if a is Dictionary else range(mini(a.size(), b.size())):
			var there: bool = b is Array or b.has(key)
			if not there or a[key] != b[key]:
				return _difference(a[key], b[key], path + "/" + str(key)) if there else path + "/" + str(key) + " is gone"
		return path + " changed size" if a.size() != b.size() else ""
	return path + ": %s, then %s" % [a, b] if a != b else ""


# Replacing a script drops the nodes its variables created but never mounted.
func _free_loose_nodes(node: Node) -> void:
	for property in node.get_property_list():
		if property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
			var value = node.get(property.name)
			if value is Node and is_instance_valid(value) and value.get_parent() == null and value != node:
				_free_loose_nodes(value)
				value.free()


# ---- compatibility

func _originals() -> void:
	for name in ORIGINALS:
		var bytes := FileAccess.get_file_as_bytes(FIXTURES + name + ".save")
		var label: String = name + " original "
		check(bytes.slice(0, 32) == Store._digest(bytes.slice(32)), label + "checksum")
		check(FileAccess.get_sha256(FIXTURES + name + ".save") == ORIGINALS[name][1], label + "is unchanged")
		var source: Dictionary = bytes_to_var(bytes.slice(32))
		var directory := _fresh()
		_write(directory.path_join("save"), bytes)
		var account := {}
		var run := {}
		var stable := true
		for cycle in CYCLES:
			var service := _open(directory)
			var ok := service.load_profile() and service.quarantine_notice.is_empty()
			ok = ok and service.has_checkpoint() == name.ends_with("run")
			if cycle == 0:
				account = service.progression.export_state()
				run = service.checkpoint.duplicate(true)
				check(account.balance == ORIGINALS[name][0] and account.adjustment == 0, label + "balance")
				check(account.owned == source.profile.progression.owned and account.claims == source.profile.progression.claims, label + "purchases and claims")
				check(run == source.run, label + "run is unchanged")
			ok = ok and service.progression.export_state() == account and service.checkpoint == run
			ok = ok and service.profile.settled == source.profile.settled and service.profile.claims == source.profile.claims
			ok = ok and service.relics.export_state().owned == source.profile.relics.owned and service.relics.selected == source.profile.relics.loadout
			ok = ok and service.profile.characters == source.profile.characters
			ok = ok and service.save_profile() and _load(directory).profile.ash_shards == ORIGINALS[name][0]
			stable = stable and ok
			service.free()
		check(stable, label + "is stable for %d cycles" % CYCLES)
		var files := _bytes(directory)
		var kept := _files(directory, "save.v2")
		check(files.size() == 3 and files.has("save") and files.has("save.bak") and kept.size() == 1, label + "leaves one original and no quarantine")
		check(kept.size() == 1 and files[kept[0]] == bytes, label + "is kept byte for byte")
		if name.ends_with("run"):
			var service := _open(directory)
			service.load_profile()
			_continue(service, source, label + "after the cycles ")
			service.free()


# ---- C1: a copy the services refuse must never replace one they accept

func _refused_profiles() -> void:
	var breaks := {
		"duplicate purchase": func(p): p.progression.owned.append(p.progression.owned[0]),
		"account balance": func(p): p.progression.balance = -1,
		"account claims": func(p): p.progression.claims = {"r": {}},
		"account version": func(p): p.progression.version = 9,
		"duplicate relic": func(p): p.relics.owned.append(p.relics.owned[0]),
		"relic version": func(p): p.relics.version = 9,
		"relic loadout": func(p): p.relics.loadout = 5,
	}
	for what in breaks:
		for broken_run in [false, true]:
			for place in ["save", "save.pending"]:
				var pair := _pair()
				breaks[what].call(pair[1].profile)
				if broken_run:
					_bad_seed(pair[1])
				var directory := _fresh()
				_put(directory, pair[0], "save.bak")
				if place == "save.pending":
					_put(directory, pair[0])
				_put(directory, pair[1], place)
				var before := _bytes(directory)
				var label := "refused %s%s in %s " % [what, " and run" if broken_run else "", place]
				var service := _open(directory)
				check(service.load_profile(), label + "falls back")
				check(service.progression.balance() == 193 and service.relics.owns("echo_blade"), label + "restores the older profile")
				check(service.has_checkpoint() and service.checkpoint == pair[0].run, label + "keeps the older run")
				check(FileAccess.get_file_as_bytes(directory.path_join("save.bak")) == before["save.bak"], label + "leaves the working backup alone")
				var kept := _files(directory, "save.refused")
				check(kept.size() == 1 and _bytes(directory)[kept[0]] == before[place], label + "keeps the newer original byte for byte")
				check(service.save_profile(), label + "can save again")
				service.free()
				for restart in 2:
					service = _open(directory)
					check(service.load_profile() and service.progression.balance() == 193 and service.has_checkpoint(), label + "survives a restart")
					check(service.save_profile() and _files(directory, "save.refused") == kept, label + "is kept once")
					service.free()


func _pending() -> void:
	var pair := _pair()
	var directory := _fresh()
	for name in NAMES:
		_put(directory, pair[int(name == "save.pending")], name)
	var newest: PackedByteArray = _bytes(directory)["save.pending"]
	var service := _open(directory)
	check(service.load_profile() and service.profile.statistics.deaths == 41, "valid newest journal wins")
	check(_bytes(directory) == {"save": newest, "save.bak": newest}, "journal is promoted and mirrored")
	service.free()
	# Same generation, different content: the copy that loses is still kept.
	directory = _fresh()
	pair = _pair()
	pair[0].generation = pair[1].generation
	pair[0].profile.relics.version = 9
	_put(directory, pair[1])
	_put(directory, pair[0], "save.bak")
	var refused: PackedByteArray = _bytes(directory)["save.bak"]
	service = _open(directory)
	check(service.load_profile() and refused in _bytes(directory).values(), "refused copy of the same generation is kept")
	service.free()


func _nothing_usable() -> void:
	for what in ["progression", "relics"]:
		var directory := _fresh()
		for i in NAMES.size():
			var data := _fixture("0.9.0")
			data.generation += i
			data.profile[what].version = 9
			_put(directory, data, NAMES[i])
		var before := _bytes(directory)
		var service := _open(directory)
		service.progression.grant_reward("live", "event", 7)
		service.relics._owned = {"iron_oath": true}
		var account: Dictionary = service.progression.export_state()
		check(not service.load_profile() and not service.save_profile(), "no usable %s disables saving" % what)
		check(_bytes(directory) == before, "no usable %s leaves every file alone" % what)
		check(service.progression.export_state() == account and service.relics.export_state().owned == ["iron_oath"], "failed load leaves live %s alone" % what)
		service.free()


func _refused_storage() -> void:
	var pair := _pair()
	pair[1].profile.progression.version = 9
	var directory := _fresh()
	_put(directory, pair[1])
	_put(directory, pair[0], "save.bak")
	var before := _bytes(directory)
	var service := _open(directory)
	service.load_profile()
	service.free()
	var names := _files(directory, "save.refused")
	check(names.size() == 1, "refused copy rehearsal")
	if names.is_empty():
		return
	_clear(directory)
	for name in before:
		_write(directory.path_join(name), before[name])
	DirAccess.make_dir_absolute(directory.path_join(names[0]))
	service = _open(directory)
	check(not service.load_profile() and not service.save_profile(), "no recovery until the newer original is stored")
	check(_bytes(directory) == before, "blocked recovery changes no file")
	_unblock(directory.path_join(names[0]))
	check(service.load_profile() and service.has_checkpoint() and service.save_profile(), "recovery succeeds once storage returns")
	check(_bytes(directory)[names[0]] == before["save"], "and then keeps the original")
	service.free()


func _finished_runs() -> void:
	# The newer copy cannot be opened, but it proves that the run is over.
	for proof in ["settled", "empty run", "other run"]:
		var pair := _pair()
		var id: String = pair[0].run.run_id
		pair[1].profile.progression.version = 9
		if proof == "settled":
			pair[1].profile.settled[id] = "victory"
			pair[1].run = {}
		elif proof == "empty run":
			pair[1].profile.settled = 5
			pair[1].run = {}
		else:
			pair[1].run.run_id = "another"
		var directory := _fresh()
		_put(directory, pair[1])
		_put(directory, pair[0], "save.bak")
		for start in 2:
			var service := _open(directory)
			check(service.load_profile() and service.progression.balance() == 193, "finished run (%s): profile" % proof)
			check(not service.has_checkpoint(), "finished run (%s) is not revived" % proof)
			check(not service.settle(id, "victory", 10), "finished run (%s) is not paid again" % proof)
			service.free()
		check(_files(directory, "run-quarantine").size() == 1, "finished run (%s) is kept once" % proof)


func _other_service() -> void:
	# No can_restore_profile: refusing must still not touch a file.
	var pair := _pair()
	var directory := _fresh()
	_put(directory, pair[1])
	_put(directory, pair[0], "save.bak")
	var before := _bytes(directory)
	var service := _open(directory)
	service.progression = OtherAccount.new()
	service.progression.refuse = true
	check(not service.load_profile() and _bytes(directory) == before, "refusing provider leaves the files alone")
	service.free()
	# A provider with its own schema never receives this game's ledger.
	for state in [{}, {"unlocks": []}]:
		directory = _fresh()
		_put(directory, {"version": 2, "generation": 1, "run": {}, "profile": {"ash_shards": 47, "progression": state}})
		service = _open(directory)
		service.progression = OtherAccount.new()
		check(service.load_profile() and service.progression.state == state, "other provider gets its own payload")
		check(service.save_profile() and _load(directory).profile.ash_shards == 47, "other provider keeps the shards")
		service.free()


# ---- H1: shards from before the ledger

func _ledgers() -> void:
	for format in [1, 2, 3]:
		for state in [null, {}, {"unlocks": []}]:
			var label := "format %d with progression %s " % [format, state]
			var p := {"shards" if format == 1 else "ash_shards": 47}
			if state != null:
				p.progression = state
			var directory := _fresh()
			_put(directory, {"version": format, "generation": 1, "run": {}, "profile": p})
			var service := _open(directory)
			check(service.load_profile() and service.progression.balance() == 47, label + "is adopted")
			check(service.save_profile() and _load(directory).profile.ash_shards == 47, label + "survives saving")
			service.free()
			for cycle in 3:
				service = _open(directory)
				check(service.load_profile() and service.save_profile() and service.progression.balance() == 47 and _load(directory).profile.ash_shards == 47, label + "is credited once")
				service.free()
			service = _open(directory)
			service.load_profile()
			check(service.progression.grant_reward("r", "e", 3) and service.save_profile(), label + "takes a reward")
			service.free()
			for cycle in 3:
				service = _open(directory)
				check(service.load_profile() and service.save_profile() and service.progression.balance() == 50 and _load(directory).profile.ash_shards == 50, label + "is 50 after the reward")
				check(not service.progression.grant_reward("r", "e", 3), label + "pays the reward once")
				service.free()
			service = _open(directory)
			service.load_profile()
			check(service.progression.purchase("healing_flask_1") and service.save_profile(), label + "can buy")
			service.free()
			service = _open(directory)
			check(service.load_profile() and service.progression.balance() == 25 and service.progression.owns("healing_flask_1") and _load(directory).profile.ash_shards == 25, label + "is 25 after the purchase")
			service.free()
			# The same profile with a run that cannot be continued.
			directory = _fresh()
			var data := _fixture("0.9.0")
			data.version = maxi(2, format)
			_bad_seed(data)
			data.profile.erase("progression")
			if state != null:
				data.profile.progression = state
			_put(directory, data)
			service = _open(directory)
			check(service.load_profile() and not service.has_checkpoint(), label + "loads without its broken run")
			check(service.progression.balance() == 193 and _load(directory).profile.ash_shards == 193, label + "keeps 193 through the automatic save")
			service.free()
			# The same again, but the run cannot be set aside yet.
			var names := _files(directory, "run-quarantine")
			_clear(directory)
			_put(directory, data)
			DirAccess.make_dir_absolute(directory.path_join(names[0]))
			var before := _bytes(directory)
			service = _open(directory)
			check(service.load_profile() and service.progression.balance() == 193 and _bytes(directory).values().all(func(bytes): return bytes == before.save), label + "is untouched while quarantine is blocked")
			service.free()
			_unblock(directory.path_join(names[0]))
			service = _open(directory)
			check(service.load_profile() and _load(directory).profile.ash_shards == 193 and _load(directory).run == {}, label + "recovers after a restart")
			service.free()


func _ambiguous_ledgers() -> void:
	var bare := _fixture("0.9.0", "profile")
	bare.profile.progression.erase("version")
	for state in [{"unlocks": ["forge"]}, {"junk": 1}, bare.profile.progression, null, 7]:
		var directory := _fresh()
		_put(directory, {"version": 2, "generation": 1, "run": {}, "profile": {"ash_shards": 47, "progression": state}})
		var before := _bytes(directory)
		var service := _open(directory)
		check(not service.load_profile() and not service.save_profile() and _bytes(directory) == before, "ambiguous account is refused before any write")
		service.free()


func _two_balances() -> void:
	# The profile and the ledger disagree. The ledger can account for every shard
	# and always wins. Until the second review the higher number won, so that 200
	# outside gave 7 shards nobody had earned.
	for format in [2, 3]:
		for shards in [200, 100, 0, 1 << 40]:
			var expected := 193
			var label := "format %d with 193 in the ledger and %d outside " % [format, shards]
			var data := _fixture("0.9.0")
			if format == 3:
				Migrations.upgrade(data)
			data.profile.ash_shards = shards
			var directory := _fresh()
			_put(directory, data)
			var original: PackedByteArray = _bytes(directory).save
			for cycle in 4:
				var service := _open(directory)
				check(service.load_profile() and service.has_checkpoint() and service.progression.balance() == expected, label + "loads")
				check(service.save_profile() and _load(directory).profile.ash_shards == expected and _load(directory).profile.progression.balance == expected, label + "is settled once")
				service.free()
			check(original in _bytes(directory).values() and _bytes(directory).size() == 3, label + "keeps the original")


# ---- M3: prices and the ledger

func _prices() -> void:
	check(Migrations.PRICES_THROUGH_090 == {"healing_flask_1": 25, "healing_flask_2": 100, "weapon_discovery": 40,
		"advanced_arsenal": 120, "relic_slot_1": 50, "relic_slot_2": 150}, "historical prices are frozen")
	var old := {"version": 1, "balance": 10, "owned": Migrations.PRICES_THROUGH_090.keys(), "claims": {"r": {"e": 495}}, "relic_spending": {}}
	var state := Migrations.progression_1_to_2(old)
	check(state.adjustment == 0 and state.prices == Migrations.PRICES_THROUGH_090, "historical prices add up")
	check(Migrations.progression_1_to_2(state) == state, "account migration does not repeat")
	# An upgrade of unknown price costs nothing now and records the difference.
	old.owned = ["lost_upgrade"]
	state = Migrations.progression_1_to_2(old)
	check(state.prices == {"lost_upgrade": 0} and state.adjustment == -485 and Account.new().import_state(state), "unknown price keeps the balance")
	var good := Account.new()
	good.grant_reward("r", "e", 100)
	good.purchase("healing_flask_1")
	var bad := {
		"duplicate purchase": func(s): s.owned.append("healing_flask_1"),
		"missing price": func(s): s.prices = {"other": 25},
		"extra price": func(s): s.prices.other = 1,
		"balance": func(s): s.balance += 1,
		"huge balance": func(s): s.balance = Account.MAX_SHARDS + 1; s.adjustment = s.balance - 75,
		"wrapped adjustment": func(s): s.adjustment = 9223372036854775807; s.claims.r.e = 2147483647,
		"huge adjustment": func(s): s.adjustment = 1e300,
		"infinite adjustment": func(s): s.adjustment = INF,
		"nan balance": func(s): s.balance = NAN,
		"fractional adjustment": func(s): s.adjustment = 0.5,
	}
	for what in bad:
		state = good.export_state()
		bad[what].call(state)
		var fresh := Account.new()
		check(not fresh.import_state(state) and fresh.balance() == 0, "ledger refuses " + what)
	# A later catalog never charges again, however often the save is loaded.
	var upgrades: Dictionary = Account.UPGRADES.duplicate(true)
	for id in upgrades:
		upgrades[id].cost = 999
	var directory := _fresh()
	_put(directory, _fixture("0.9.0"))
	for cycle in 5:
		var service := _open(directory, upgrades)
		check(service.load_profile() and service.save_profile() and service.progression.balance() == 193, "new prices never charge old purchases")
		check(service.progression.export_state().prices.relic_slot_2 == 150, "price paid is kept")
		service.free()


# ---- H2: only runs that can be continued are offered

func _loadouts() -> void:
	var cases := {
		"no relics": [[], true], "one relic": [["iron_oath"], true],
		"two relics": [["iron_oath", "echo_blade"], true],
		"two relics, one unknown": [["iron_oath", "old_relic"], true],
		"three relics": [["iron_oath", "echo_blade", "extra"], false],
		"duplicate relics": [["iron_oath", "iron_oath"], false],
		"relic never owned": [["ember_heart"], false],
	}
	for what in cases:
		var directory := _fresh()
		var data := _fixture("0.9.0")
		data.profile.relics.owned.append_array(["extra", "old_relic"])
		data.run.relics.ids = cases[what][0]
		_put(directory, data)
		var service := _open(directory)
		var kept: bool = cases[what][1]
		check(service.load_profile() and service.has_checkpoint() == kept, what + (" is offered" if kept else " is set aside"))
		check(_files(directory, "run-quarantine").size() == int(not kept), what + " quarantine")
		_sync(service)
		var host := _host()
		if service.has_checkpoint():
			check(service.restore_checkpoint(host, service.checkpoint) and service.capture_checkpoint(host), what + " continues")
			check(service.checkpoint.relics.ids == cases[what][0], what + " keeps its loadout")
		else:
			var names := _files(directory, "run-quarantine")
			check(names.size() == 1 and _load(directory, names[0]).run == data.run, what + " is kept unmodified")
			service.relics.begin_run([], 1)
			check(service.begin_run(host), what + " leaves room for a new run")
		host.free()
		service.free()


func _slots() -> void:
	# Two relics but only one slot was ever bought. Buying the second is not
	# possible while a run is saved, so the player would be stuck.
	var directory := _fresh()
	var data := _fixture("0.9.0")
	data.profile.progression.owned.erase("relic_slot_2")
	_put(directory, data)
	var service := _open(directory)
	check(service.load_profile() and not service.has_checkpoint() and _files(directory, "run-quarantine").size() == 1, "more relics than bought slots is set aside")
	service.free()
	# Bought slots that this build retired still carry the run they started.
	for gone in [["relic_slot_2"], ["relic_slot_1"], ["relic_slot_1", "relic_slot_2"]]:
		var upgrades: Dictionary = Account.UPGRADES.duplicate(true)
		for id in gone:
			upgrades.erase(id)
		directory = _fresh()
		_put(directory, _fixture("0.9.0"))
		service = _open(directory, upgrades)
		check(service.load_profile() and service.has_checkpoint(), "retired %s keeps the run" % [gone])
		service.relics.sync_progression(Refuge.new(service.progression, service.relics, service).flags())
		check(service.relics.capacity() == service.progression.get_run_modifiers().relic_slots, "retired %s agrees on slots for new runs" % [gone])
		var host := _host()
		check(service.restore_checkpoint(host, service.checkpoint) and service.capture_checkpoint(host), "retired %s continues the run" % [gone])
		check(service.relics.loadout().size() == 2, "retired %s keeps both relics until the run ends" % [gone])
		host.free()
		service.free()


# ---- M1: a retired relic does nothing

func _relics(ids: Array, retired: Array, charge := true) -> Relics:
	var shelf: Dictionary = Relics.DATA.duplicate(true)
	for id in retired:
		shelf.erase(id)
	var service := Relics.new()
	service.catalog = shelf
	service.import_state({"version": 1, "owned": Relics.DATA.keys()})
	service.sync_progression({"relic_slot_1": true, "relic_slot_2": true})
	var timers := {}
	for key in Relics.LIMITS:
		timers[key] = 0.0
	if charge:
		timers.oath = 4.0
		timers.focus = 3.0
		timers.slow = 1.5
	check(service.restore_run({"version": 1, "ids": ids, "rng": "77", "run": {"timers": timers, "saved": false, "heals": 0,
		"coins": 0, "chests": [], "mark": "r/0" if charge else "", "slowed": "r/0" if charge else "",
		"poisoned": "r/1" if charge else "", "ticks": 3 if charge else 0, "next": 1.0 if charge else 0.0}}), "relic run %s restores" % [ids])
	return service


# Every hook the campaign calls, measured by what it returns.
func _effects(service: Relics) -> Array:
	var c := {"source": "direct", "target": "r/0", "hp": 20, "maximum": 100, "damage": 100, "melee": true, "burning": true,
		"elite": true, "boss": false, "alive": true, "poisoned": true, "nearby": "r/1", "distance": 50.0, "arc": "r/1"}
	var log := [service.modify_attack({"damage": 100.0}, c).damage, service.speed_factor("r/0"), service.dodge_cooldown(1.0),
		service.gold_bonus("currency", 25), service.chest_bonus("chest"), service.tick(1.0), service.tick(1.0)]
	service.on_parry({"perfect": true})
	log.append(service.modify_attack({"damage": 100.0}, c).damage)
	for hit in 40:
		log.append(service.on_hit(c))
		log.append(service.speed_factor("r/0"))
		log.append(service.tick(0.5))
	log.append_array([service.on_kill(c), service.on_damage({"hp": 20, "damage": 10, "blocked": true}), service.on_damage({"hp": 20, "damage": 40})])
	return log


func _retired_relics() -> void:
	var nothing := _effects(_relics([], [], false))
	for id in Relics.DATA:
		check(_effects(_relics([id], [])) != nothing, id + " is measured by the probe")
		check(_effects(_relics([id], [id])) == nothing, id + " has no effect once retired")
	# The example from the review: a perfect parry, then 100 damage.
	var service := _relics(["iron_oath", "echo_blade"], ["iron_oath"], false)
	service.on_parry({"perfect": true})
	check(service.modify_attack({"damage": 100.0}, {"source": "direct", "hp": 100}).damage == 100.0, "retired Iron Oath adds no damage")
	check(service.loadout() == ["echo_blade"] and service.inactive() == ["iron_oath"], "only the live relic is active")
	check(service.checkpoint().ids == ["iron_oath", "echo_blade"], "the saved loadout still names both")
	# It comes back once, with the charges it had already spent.
	service = _relics(["last_ember"], [], false)
	check(service.on_damage({"hp": 5, "damage": 50}) == 4, "Last Ember saves once")
	var saved := service.checkpoint()
	service = _relics([], ["last_ember"], false)
	check(service.restore_run(saved) and service.on_damage({"hp": 5, "damage": 50}) == 50, "retired Last Ember does not save")
	saved = service.checkpoint()
	service = _relics([], [], false)
	check(service.restore_run(saved) and service.loadout() == ["last_ember"], "a returning relic is active once")
	check(service.on_damage({"hp": 5, "damage": 50}) == 50, "a returning relic is not recharged")
	# A retired relic does not use up a slot.
	service = _relics([], ["iron_oath"], false)
	saved.ids = ["iron_oath", "echo_blade"]
	service.end_run()
	service.sync_progression({"relic_slot_1": true})
	check(service.restore_run(saved) and service.loadout() == ["echo_blade"], "retired relic needs no slot")
	# The same through a real save.
	var shelf: Dictionary = Relics.DATA.duplicate(true)
	shelf.erase("iron_oath")
	var directory := _fresh()
	_put(directory, _fixture("0.9.0"))
	for cycle in 3:
		var saves := _open(directory, {}, shelf if cycle < 2 else {})
		_sync_after_load(saves)
		var host := _host()
		check(saves.restore_checkpoint(host, saves.checkpoint), "run with retired relic resumes")
		saves.relics.on_parry({"perfect": true})
		var hit: float = saves.relics.modify_attack({"damage": 100.0}, {"source": "direct", "hp": 100}).damage
		check(is_equal_approx(hit, 100.0 if cycle < 2 else 118.0), "retired relic is inert until its ID returns")
		check(saves.capture_checkpoint(host) and saves.checkpoint.relics.ids == ["iron_oath", "echo_blade"], "saved loadout is preserved")
		check(saves.profile.relics.owned.count("iron_oath") == 1, "ownership is preserved once")
		host.free()
		saves.free()


func _sync_after_load(service: Service) -> void:
	check(service.load_profile() and service.has_checkpoint(), "setup")
	_sync(service)


# ---- M2: the player is told what actually happened

func _claims_success(notice: String) -> bool:
	return "was set aside" in notice


func _quarantine_storage() -> void:
	var data := _fixture("0.9.0")
	_bad_seed(data)
	var directory := _fresh()
	_put(directory, data)
	var service := _open(directory)
	check(service.load_profile() and _claims_success(service.quarantine_notice), "finished quarantine is announced")
	service.free()
	var name: String = _files(directory, "run-quarantine")[0]
	# Either the quarantine file or the save journal cannot be written.
	for blocked in [name, "save.pending"]:
		_clear(directory)
		_put(directory, data)
		var before := _bytes(directory)
		DirAccess.make_dir_absolute(directory.path_join(blocked))
		for start in 2:
			service = _open(directory)
			var told := []
			service.warning.connect(func(message): told.append(message))
			check(service.load_profile() and not service.has_checkpoint(), blocked + " blocked: profile loads")
			check(not service.quarantine_notice.is_empty() and not _claims_success(service.quarantine_notice), blocked + " blocked: no success is claimed")
			check(told.filter(_claims_success).is_empty(), blocked + " blocked: no success is signalled")
			check(FileAccess.get_file_as_bytes(directory.path_join("save")) == before.save, blocked + " blocked: original is kept")
			var refuge := Refuge.new(service.progression, service.relics, service)
			var account: Dictionary = service.progression.export_state()
			refuge.perform("", "healing_flask_2")
			refuge.perform("", "relic/ember_heart")
			check(service.progression.export_state() == account and not service.relics.owns("ember_heart"), blocked + " blocked: nothing is spent that cannot be saved")
			check(refuge.available, blocked + " blocked: the refuge stays open for another try")
			if start == 0:
				service.free()
			else:
				_unblock(directory.path_join(blocked))
				check(refuge.perform("", "healing_flask_2") == "Saved", blocked + " free again: the next purchase works")
				check(_claims_success(service.quarantine_notice) and told.filter(_claims_success).size() == 1, blocked + " free again: success is told once")
				check(_load(directory, name).get("run") == data.run and _load(directory).get("run") == {}, blocked + " free again: run is set aside")
				check(_load(directory).profile.ash_shards == 93, blocked + " free again: purchase is stored")
				service.free()
		service = _open(directory)
		check(service.load_profile() and service.quarantine_notice.is_empty() and service.progression.balance() == 93, blocked + " free again: restart is clean")
		service.free()


# ---- interrupted transactions

func _interruptions() -> void:
	var directory := _fresh()
	_put(directory, _fixture("0.9.0"))
	var service := _open(directory)
	service.load_profile()
	service.save_profile()
	var id: String = service.checkpoint.run_id
	var kept := _bytes(directory)
	var old: PackedByteArray = kept.save
	service.progression.grant_reward(id, "victory", 10)
	check(service.settle(id, "victory", 0), "settle")
	var new: PackedByteArray = _bytes(directory).save
	service.free()
	# Every state the files can be in when the process stops mid-commit.
	var states := []
	for cut in [0, 1, 32, 33, new.size() / 2, new.size() - 1]:
		states.append([old, new.slice(0, cut), old, false])
	for cut in [0, 32, new.size() / 2, new.size() - 1]:
		states.append([old, new, new.slice(0, cut), true])
	states.append_array([[old, new, old, true], [old, new, new, true], [new, null, new, true], [new, null, old, true],
		[new, null, new.slice(0, 40), true], [new.slice(0, 40), new, old, true], [new.slice(0, 40), null, old, false]])
	for i in states.size():
		_clear(directory)
		for slot in 3:
			if states[i][slot] != null:
				_write(directory.path_join(NAMES[slot]), states[i][slot])
		var done: bool = states[i][3]
		for start in 2:
			service = _open(directory)
			var label := "interruption %d, start %d " % [i, start]
			check(service.load_profile() and service.has_checkpoint() != done, label + "opens the last committed state")
			check(service.progression.balance() == (203 if done else 193), label + "pays exactly once")
			check(service.save_profile() and _bytes(directory).save == _bytes(directory)["save.bak"], label + "saves and mirrors")
			service.free()
	# Any one of the three paths cannot be written during a commit.
	for blocked in ["save.pending", "save.bak"]:
		_clear(directory)
		_write(directory.path_join("save"), old)
		if blocked != "save.bak":
			_write(directory.path_join("save.bak"), old)
		service = _open(directory)
		service.load_profile()
		if blocked == "save.bak":
			DirAccess.remove_absolute(directory.path_join(blocked))
		DirAccess.make_dir_absolute(directory.path_join(blocked))
		service.progression.grant_reward(id, "victory", 10)
		var settled: bool = service.settle(id, "victory", 0)
		check(settled == (blocked == "save.bak"), "blocked %s reports the truth" % blocked)
		check(FileAccess.get_file_as_bytes(directory.path_join("save")) == old if not settled else _load(directory).run == {}, "blocked %s keeps a complete save" % blocked)
		service.free()
		_unblock(directory.path_join(blocked))
		service = _open(directory)
		check(service.load_profile() and service.has_checkpoint() != settled, "blocked %s restarts cleanly" % blocked)
		service.free()


# ---- M4: Continue happens completely or not at all

func _atomic() -> void:
	for release in ["0.8.0", "0.9.0", "0.9.1"]:
		var directory := _fresh()
		_put(directory, _fixture(release))
		var service := _open(directory)
		_sync_after_load(service)
		var host = load("res://persistence/campaign.tscn").instantiate()
		_free_loose_nodes(host)
		host.set_script(StuckHost)
		host.external_save = service
		host.progression_service = service.progression
		host.relic_service = service.relics
		root.add_child(host)
		host.set_physics_process(false)
		host.start_run(4242)
		host.spawn_drop(300.0)
		host.field.run.gold = 17
		check(service.relics.begin_run(["iron_oath"], 77), release + " live relics")
		service.relics.on_parry({"perfect": true})
		service.run_stats.deaths = 3
		var good := service.checkpoint
		var parts := [host, service.relics, service.progression, service.profile, service.run_stats]
		var before = _snapshot(parts)
		check(var_to_str(before).length() > 20000, release + " snapshot reaches the whole world")
		var breaks := {
			"relic ids": func(run): run.relics.ids = ["ember_heart"],
			"relic count": func(run): run.relics.ids = ["iron_oath", "echo_blade", "extra"],
			"last drop": func(run): run.drops.append({"x": 1.0, "item": {}}),
			"last bag item": func(run): run.economy.bag.append({}),
			"random state": func(run): run.rng = [1],
			"ability": func(run): run.ability = {"id": "retired"},
			"statistics": func(run): run.stats.deaths = -1,
			"route": func(run): run.route.pop_back(),
		}
		for what in breaks:
			service.checkpoint = good.duplicate(true)
			breaks[what].call(service.checkpoint)
			check(not service.restore_checkpoint(host, service.checkpoint), release + " refuses " + what)
			service.checkpoint = good
			_same_state(parts, before, release + " changes nothing for " + what)
		var files := _bytes(directory)
		# The latest possible failure: the relics are in, the world is not.
		host.stuck = true
		check(not service.restore_checkpoint(host, service.checkpoint), release + " reports a world that did not mount")
		host.stuck = false
		_same_state(parts, before, release + " rolls back a world that did not mount")
		host.stuck = true
		service.relics.end_run()
		check(not service.restore_checkpoint(host, service.checkpoint) and not service.relics.running(), release + " rolls back to no relics")
		host.stuck = false
		check(service.checkpoint == good and _bytes(directory) == files, release + " failed restores leave the save alone")
		check(service.restore_checkpoint(host, service.checkpoint), release + " then restores")
		var rng: Array = good.rng
		check([host.loot._rng.state, host.loot._affix_rng.state, host.loot._selection.state].slice(0, rng.size()) == rng, release + " random streams")
		check(service.relics.checkpoint() == good.relics and service.run_stats == good.stats, release + " relics and statistics")
		var again: Dictionary = Checkpoint.capture(host, good.run_id, service.run_stats, service.relics.serialize_run())
		again.time = good.time
		for key in good:
			check(again.get(key) == good[key], release + " captures the same " + key)
		host.free()
		service.free()


# ---- the release scene

func _boot(catalog := {}) -> Node:
	var router = load("res://release/router.tscn").instantiate()
	if catalog:
		router.account.catalog = catalog
	root.add_child(router)
	await process_frame
	return router


func _dialogs(router: Node) -> Array:
	return router.get_children().filter(func(node): return node is AcceptDialog).map(func(node): return node.dialog_text)


func _routers() -> void:
	var directory := "user://ashbound"
	if DirAccess.dir_exists_absolute(directory):
		failures += 1
		push_error("The router cases need an empty user directory. Set XDG_DATA_HOME.")
		return
	DirAccess.make_dir_recursive_absolute(directory)
	directories.append(directory)
	# Too many relics: set aside, told, and a new run starts at once.
	var data := _fixture("0.9.0")
	data.profile.relics.owned.append("extra")
	data.run.relics.ids.append("extra")
	_put(directory, data)
	var router = await _boot()
	check(router.adapter.available and not router.saves.has_checkpoint(), "router: impossible loadout is not offered")
	check(_dialogs(router).size() == 1 and _claims_success("".join(_dialogs(router))), "router: player is told")
	router._open_campaign(false)
	check(router.current.get("playing") == true and router.saves.has_checkpoint(), "router: a new run starts")
	router.free()
	# A valid run continues after both slot upgrades and one relic retired.
	var upgrades: Dictionary = Account.UPGRADES.duplicate(true)
	upgrades.erase("relic_slot_1")
	upgrades.erase("relic_slot_2")
	_clear(directory)
	_put(directory, _fixture("0.9.1"))
	router = await _boot(upgrades)
	router._open_campaign(true)
	check(router.current.get("playing") == true and router.relics.loadout().size() == 2, "router: Continue works without the slot upgrades")
	router.free()
	# Continue fails for a passing reason: nothing is lost, the next try works.
	_clear(directory)
	_put(directory, _fixture("0.9.1"))
	router = await _boot()
	var refuge: Node = router.current
	var files := _bytes(directory)
	var parts := [router.account, router.relics, router.saves.profile, router.saves.checkpoint]
	var before = _snapshot(parts)
	var good: Dictionary = router.saves.checkpoint
	router.saves.checkpoint = good.duplicate(true)
	router.saves.checkpoint.rng = []
	router._open_campaign(true)
	check(router.current == refuge and not paused and not router.relics.running(), "router: failed Continue returns to the refuge")
	router.saves.checkpoint = good
	check(_snapshot(parts) == before and _bytes(directory) == files, "router: failed Continue changes nothing")
	router._open_campaign(true)
	check(router.current.get("playing") == true and router.current.campaign.history == good.history, "router: Continue works afterwards")
	router.free()
	paused = false
	# No room for the quarantine file.
	data = _fixture("0.9.0")
	_bad_seed(data)
	_clear(directory)
	_put(directory, data)
	router = await _boot()
	var name: String = _files(directory, "run-quarantine")[0]
	router.free()
	_clear(directory)
	_put(directory, data)
	_put(directory, data, "save.bak")
	files = _bytes(directory)
	DirAccess.make_dir_absolute(directory.path_join(name))
	router = await _boot()
	check(_dialogs(router).size() == 1 and not _claims_success("".join(_dialogs(router))), "router: blocked quarantine is not called done")
	router._request_new()
	await process_frame
	await process_frame
	check(router.current.get("campaign") == null and _bytes(directory).save == files.save, "router: no run starts that cannot be saved")
	check(router.account.balance() == 193, "router: balance is intact")
	_unblock(directory.path_join(name))
	router._request_new()
	await process_frame
	await process_frame
	check(router.current.get("campaign") != null and router.saves.has_checkpoint(), "router: the next try starts a run")
	check(_dialogs(router).size() == 1 and _claims_success(_dialogs(router).back()), "router: and then tells the player")
	router.free()
	paused = false
