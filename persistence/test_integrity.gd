extends SceneTree

# Save integrity: legacy fixtures, run quarantine, changed catalogs and
# all-or-nothing restores. Fixtures are files written by the real 0.8.0, 0.9.0
# and 0.9.1 releases, see fixtures/make_fixture.gd.

# First on purpose. When checkpoint.gd is loaded before this scene, Godot 4.5.1
# cannot release the scripts that refer to each other and reports 42 resources
# at exit, even if nothing is ever instantiated. The release loads this first.
const Main = preload("res://main.tscn")
const Service = preload("save_service.gd")
const Store = preload("store.gd")
const Checkpoint = preload("checkpoint.gd")
const Migrations = preload("migrations.gd")
const Account = preload("res://progression/service.gd")
const Relics = preload("res://relics/service.gd")
const World = preload("res://world/run.gd")
const FIXTURES := "res://persistence/fixtures/"
const RELEASES := {"0.8.0": 189, "0.9.0": 193, "0.9.1": 193}
const OWNED := ["healing_flask_1", "weapon_discovery", "relic_slot_1", "relic_slot_2"]
# SHA-256 of every room ID, biome, encounter and edge. The generator 1 values
# were computed by the 0.8.0 release, generator 2 by 0.9.0. If one changes,
# the generator broke existing saves: fix the generator, not the hash.
const FROZEN := {
	1: {0: "c2d7b708f5289ba70ea49f26f0f294fc5f80d87a51716236e5c3671c5f5557d5",
		1: "d3da9c1230d65ebcaa183795ee7dd0489ee44f8208e38b7ca095bcaddc7bce3d",
		601: "d0b7faa94ebc8c863194ee93cfb112ccfc6a488bbe428312d5c83c4900f0d487",
		80090: "9b413b39a3313974286bfc26ad554958f3d5c97a1396fa2449226d8df74f944a",
		-7: "0f59a6bbf4ee9a395efa001e6f2a431c5c67660aa4096c5b076de7a38f823c1d",
		9223372036854775789: "b1353e2ac115d33669dd87b581e0dfa122aa8893e9e2326ba7ea44a148815919"},
	2: {0: "ac7096889506ad61d607af9940a6f4ff5b3a3cd061b4d04e387c84bfe4115f28",
		1: "d4b6cae9ca23fc05877a8e98366dca2e761fd4b6a09d2617872ae06757110d2c",
		601: "75e9f50168ea26d641cb76f0799c2258c17a59bbae24ea7371d91fc4950811f0",
		80090: "a91b61fc19a68428ab7fb8d3078b637afbc7c7f03f4f82433450f703b93bb234",
		-7: "c8ae73a8531fa418cb6a3b9de719ecea3580e0773c68f08a598582ff39d085cf",
		9223372036854775789: "67bedaac0f46aeb4844510ae2b6de6a769feb5498ace5416dce8fc5b6651e99e"},
}
var directories := []
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)


func _run() -> void:
	_generators()
	_migrations()
	for release in RELEASES:
		_legacy(release)
		_corrupt_runs(release)
		_catalogs(release)
		_restores(release)
		_fuzz(release)
	_run_problems()
	_storage()
	_bare_balance()
	await _router()
	for directory in directories:
		if DirAccess.dir_exists_absolute(directory):
			_clear(directory)
			DirAccess.remove_absolute(directory)
	print("Save integrity checks: ", checks, ", failures: ", failures)
	quit(int(failures > 0))


# ---- helpers

func _clear(directory: String) -> void:
	for name in DirAccess.get_files_at(directory):
		DirAccess.remove_absolute(directory.path_join(name))


func _fresh() -> String:
	var directory := "user://test-integrity-" + Crypto.new().generate_random_bytes(12).hex_encode()
	DirAccess.make_dir_recursive_absolute(directory)
	directories.append(directory)
	return directory


func _fixture(release: String, kind := "run") -> Dictionary:
	var bytes := FileAccess.get_file_as_bytes(FIXTURES + release + "-" + kind + ".save")
	return bytes_to_var(bytes.slice(32))


# Writes a file the way the old release did, digest included.
func _put(directory: String, data: Dictionary, name := "save") -> void:
	var body := var_to_bytes(data)
	var file := FileAccess.open(directory.path_join(name), FileAccess.WRITE)
	file.store_buffer(Store._digest(body))
	file.store_buffer(body)
	file.close()


func _load(directory: String, name := "save") -> Dictionary:
	return Store.new(directory)._read(directory.path_join(name))


func _open(directory: String, upgrades := {}, relic_catalog := {}) -> Service:
	var service := Service.new(directory)
	service.progression = Account.new()
	service.relics = Relics.new()
	if upgrades:
		service.progression.catalog = upgrades
	if relic_catalog:
		service.relics.catalog = relic_catalog
	root.add_child(service)
	return service


func _files(directory: String, prefix: String) -> Array:
	return Array(DirAccess.get_files_at(directory)).filter(func(name): return name.begins_with(prefix))


func _sync(service: Service) -> void:
	service.relics.sync_progression({"relic_slot_1": service.progression.owns("relic_slot_1"),
		"relic_slot_2": service.progression.owns("relic_slot_2")})


func _host() -> Node:
	var host = Main.instantiate()
	root.add_child(host)
	host.set_physics_process(false)
	host.start_run(4242)
	return host


func _live(host) -> Array:
	return [host.campaign, host.campaign.history.duplicate(), host.gear, host.gear.current(0),
		host.field.run, host.field.run.gold, host.hp, host.enemies.size(), host.drops.size(),
		host.loot._rng.state, host.ability.serialize() if host.get("ability") else null]


# ---- cases

func _generators() -> void:
	for version in FROZEN:
		for seed_value in FROZEN[version]:
			var rows := []
			for node in World.new(seed_value, version).graph:
				rows.append([node.room.room_id, node.room.biome_id, node.room.encounter_type, node.next])
			check(JSON.stringify(rows).sha256_text() == FROZEN[version][seed_value], "generator %d, seed %d is frozen" % [version, seed_value])


func _migrations() -> void:
	var data := {"version": 1, "profile": {"shards": 47}}
	check(Migrations.upgrade(data) and data.version == Migrations.LATEST, "format 1 climbs every step")
	check(data.profile.ash_shards == 47 and not data.profile.has("shards") and data.run == {}, "format 1 values")
	check(not Migrations.upgrade({"version": Migrations.LATEST + 1, "profile": {}}), "future format")
	check(not Migrations.upgrade({"version": 0, "profile": {}}) and not Migrations.upgrade({"version": 2}), "unusable envelope")
	for bad in [null, 7, [], {"version": 1, "owned": 3}, {"version": 1, "balance": -4, "owned": [], "claims": {}}]:
		data = {"version": 2, "profile": {"progression": bad}, "run": {}}
		check(Migrations.upgrade(data) and data.profile.progression == bad, "malformed account passes through untouched")
	var old := {"version": 1, "balance": 60, "owned": ["weapon_discovery"], "claims": {"r": {"e": 100}}, "relic_spending": {}}
	var new := Migrations.progression_1_to_2(old)
	check(new.prices == {"weapon_discovery": 40} and new.adjustment == 0 and old.version == 1, "historical price recorded")
	old.balance = 65
	check(Migrations.progression_1_to_2(old).adjustment == 5, "unexplained balance is kept")


func _legacy(release: String) -> void:
	for kind in ["profile", "run"]:
		var directory := _fresh()
		var old := _fixture(release, kind)
		_put(directory, old)
		var service := _open(directory)
		var label: String = release + " " + kind + " "
		check(service.load_profile(), label + "loads")
		check(service.quarantine_notice.is_empty() and _files(directory, "run-quarantine").is_empty(), label + "needs no quarantine")
		check(service.progression.balance() == old.profile.ash_shards, label + "balance")
		for id in OWNED:
			check(service.progression.owns(id), label + id)
		check(service.progression.export_state().adjustment == 0, label + "ledger adds up")
		check(service.relics.owns("iron_oath") and service.relics.owns("echo_blade"), label + "relics")
		check(service.relics.selected == ["iron_oath", "echo_blade"], label + "loadout")
		check(service.profile.statistics == _migrated(old).profile.statistics, label + "statistics")
		check(service.profile.settled == old.profile.settled and service.profile.claims == old.profile.claims, label + "receipts")
		check(service.profile.characters == old.profile.characters and service.profile.characters.selected == "shade", label + "character")
		check(_load(directory).version == 2, label + "loading alone does not rewrite the save")
		if kind == "run":
			_continue(service, old, label)
		check(service.save_profile(), label + "saves")
		check(_load(directory).version == 3, label + "is upgraded by the first save")
		var kept := _files(directory, "save.v2")
		check(kept.size() == 1 and _load(directory, kept[0]) == old, label + "original is kept")
		var again := _open(directory)
		check(again.load_profile() and again.progression.export_state() == service.progression.export_state(), label + "round trip")
		check(again.has_checkpoint() == (kind == "run"), label + "run survives the upgrade")
		check(again.save_profile() and _files(directory, "save.v2").size() == 1, label + "one original only")
		service.free()
		again.free()


func _migrated(data: Dictionary) -> Dictionary:
	data = data.duplicate(true)
	Migrations.upgrade(data)
	Service._valid_profile(data.profile)
	return data


func _continue(service: Service, old: Dictionary, label: String) -> void:
	_sync(service)
	var host := _host()
	check(service.has_checkpoint() and service.restore_checkpoint(host, service.checkpoint), label + "continues")
	check(host.campaign.world_version == old.run.get("world_version", 1), label + "generator")
	check(host.campaign.history == old.run.history and host.campaign.room().room_id == old.run.room, label + "room")
	var rows := []
	for node in host.campaign.graph:
		rows.append([node.room.room_id, node.next])
	check(rows == old.run.route, label + "topology")
	check(host.hp == old.run.hp and host.field.run.gold == old.run.economy.gold and host.field.run.gold > 0, label + "health and gold")
	check(host.gear.carried().size() == old.run.inventory.size() and host.gear.carried().size() > 0, label + "bag")
	check(service.relics.running() and service.relics.loadout() == old.run.relics.ids, label + "relic charges")
	check(service.capture_checkpoint(host), label + "captures again")
	host.free()


func _corrupt_runs(release: String) -> void:
	var breaks := {
		"room": func(run): run.route[3][0] = "renamed_room",
		"seed": func(run): run.seed += 1,
		"history": func(run): run.history[1] = 31,
		"weapon": func(run): run.weapon.family = "retired_blade",
		"relic timers": func(run): run.relics.run.timers.erase("oath"),
		"relic identity": func(run): run.relics.ids = ["never_owned"],
		"relics": func(run): run.relics = 5,
		"economy": func(run): run.economy.erase("_shops"),
		"generator": func(run): run.world_version = 99,
		"ability": func(run): run.ability = {"id": "retired"},
		"identity": func(run): run.erase("run_id"),
		"empty shell": func(run): run.clear(); run.junk = true,
	}
	for what in breaks:
		var directory := _fresh()
		var data := _fixture(release)
		breaks[what].call(data.run)
		_put(directory, data)
		_put(directory, data, "save.bak")
		var service := _open(directory)
		var label: String = release + " broken " + what + " "
		var warned := []
		service.warning.connect(func(message): warned.append(message))
		check(service.load_profile() and service.store.writable, label + "profile loads")
		check(not service.has_checkpoint() and not service.quarantine_notice.is_empty() and warned.size() == 1, label + "is reported")
		check(service.progression.balance() == RELEASES[release] and service.progression.owns("relic_slot_2"), label + "progression")
		check(service.relics.owns("echo_blade") and service.profile.statistics.enemies_defeated == data.profile.statistics.enemies_defeated, label + "records")
		var kept := _files(directory, "run-quarantine")
		check(kept.size() == 1, label + "is set aside once")
		if kept.size() == 1:
			var record := _load(directory, kept[0])
			check(record.run == data.run and record.version == 2 and record.reason is String and record.reason != "", label + "is kept unmodified")
		var saved := _load(directory)
		check(saved.version == 3 and saved.run == {} and saved.profile.ash_shards == RELEASES[release], label + "save is clean")
		check(not saved.profile.settled.has(data.run.get("run_id", "-")), label + "is not counted as an ending")
		var again := _open(directory)
		check(again.load_profile() and again.quarantine_notice.is_empty(), label + "is reported once")
		check(again.progression.export_state() == service.progression.export_state(), label + "account round trip")
		var host := _host()
		_sync(again)
		again.relics.begin_run([], 1)
		check(again.begin_run(host), label + "a new run can start")
		check(_files(directory, "run-quarantine") == kept, label + "survives the new run")
		host.free()
		service.free()
		again.free()


func _catalogs(release: String) -> void:
	# Every price moves, one owned upgrade and one equipped relic retire, and a
	# new prerequisite appears that the player never bought.
	var upgrades: Dictionary = Account.UPGRADES.duplicate(true)
	for id in upgrades:
		upgrades[id].cost += 13
	upgrades.erase("weapon_discovery")
	upgrades.advanced_arsenal.requires = []
	upgrades.relic_slot_1.requires = ["advanced_arsenal"]
	var shelf: Dictionary = Relics.DATA.duplicate(true)
	shelf.erase("echo_blade")
	for id in shelf:
		shelf[id].cost += 7
	var directory := _fresh()
	_put(directory, _fixture(release, "profile"))
	var service := _open(directory, upgrades, shelf)
	var label: String = release + " new catalog "
	var funds: int = _fixture(release, "profile").profile.ash_shards
	check(service.load_profile(), label + "loads")
	check(service.progression.balance() == funds, label + "keeps the balance")
	check(service.progression.owns("relic_slot_2") and service.progression.owns("relic_slot_1"), label + "keeps purchases")
	check(not service.progression.owns("weapon_discovery") and service.progression.inactive() == ["weapon_discovery"], label + "upgrade is inactive")
	check(service.progression.get_run_modifiers().weapon_discovery_tier == 0, label + "inactive upgrade has no effect")
	check(not service.relics.owns("echo_blade") and service.relics.inactive() == ["echo_blade"], label + "relic is inactive")
	check(service.relics.selected == ["iron_oath"], label + "retired relic frees its slot")
	_sync(service)
	check(service.relics.begin_run(service.relics.selected, 1), label + "relics start")
	service.relics.end_run()
	var before: int = service.progression.balance()
	check(service.progression.purchase("advanced_arsenal") and before - service.progression.balance() == 133, label + "charges the new price")
	check(service.save_profile(), label + "saves")
	service.free()
	# The original catalog returns: nothing was forgotten or charged again.
	service = _open(directory)
	check(service.load_profile() and service.progression.balance() == before - 133, label + "price paid is remembered")
	check(service.progression.export_state().prices.advanced_arsenal == 133 and service.progression.export_state().prices.relic_slot_2 == 150, label + "old and new prices coexist")
	check(service.progression.owns("weapon_discovery") and service.relics.owns("echo_blade"), label + "retired IDs come back")
	service.free()
	# Unknown IDs from a sibling build, in the save itself.
	directory = _fresh()
	var data := _fixture(release, "profile")
	data.profile.progression.owned.append("mystery_upgrade")
	data.profile.relics.owned.append("mystery_relic")
	data.profile.characters.unlocked.append("mystery_character")
	_put(directory, data)
	for step in 2:
		service = _open(directory)
		check(service.load_profile() and service.save_profile(), label + "unknown IDs load")
		service.free()
	var saved := _load(directory).profile as Dictionary
	check("mystery_upgrade" in saved.progression.owned and "mystery_relic" in saved.relics.owned, label + "unknown IDs are kept")
	check("mystery_character" in saved.characters.unlocked, label + "unknown character is kept")
	check(saved.ash_shards == funds, label + "unknown IDs cost nothing")
	# A balance the ledger cannot explain never blocks the player.
	directory = _fresh()
	data = _fixture(release, "profile")
	data.profile.progression.balance += 5
	_put(directory, data)
	service = _open(directory)
	check(service.load_profile() and service.progression.balance() == funds + 5 and service.progression.export_state().adjustment == 5, label + "unexplained balance")
	service.free()
	# A relic retired in the middle of a run does not end that run.
	directory = _fresh()
	_put(directory, _fixture(release))
	service = _open(directory, {}, shelf)
	check(service.load_profile() and service.has_checkpoint(), label + "run with a retired relic is kept")
	_sync(service)
	var host := _host()
	check(service.restore_checkpoint(host, service.checkpoint) and service.capture_checkpoint(host), label + "and continues")
	host.free()
	service.free()


func _restores(release: String) -> void:
	var directory := _fresh()
	_put(directory, _fixture(release))
	var service := _open(directory)
	check(service.load_profile(), release + " restore setup")
	_sync(service)
	var host := _host()
	check(service.relics.begin_run(["iron_oath"], 77), release + " live relics")
	var world_before := _live(host)
	var relics_before: Dictionary = service.relics.checkpoint()
	var stats_before: Dictionary = service.run_stats.duplicate(true)
	var good: Dictionary = service.checkpoint
	var breaks := {
		"relic version": func(run): run.relics = {"version": 1},
		"relic timers": func(run): run.relics.run.timers.oath = 9999.0,
		"relic list": func(run): run.relics.ids = ["ember_heart"],
		"relic generator": func(run): run.relics.rng = "x",
		"ability": func(run): run.ability = {"id": "retired"},
		"drops": func(run): run.drops = [{"x": 1.0, "item": {}}],
		"economy": func(run): run.economy.gold = -1,
		"route": func(run): run.route.pop_back(),
	}
	for what in breaks:
		# Damage the stored checkpoint itself, a differing copy is refused early.
		service.checkpoint = good.duplicate(true)
		breaks[what].call(service.checkpoint)
		check(not service.restore_checkpoint(host, service.checkpoint), release + " refuses bad " + what)
		check(_live(host) == world_before, release + " world untouched by bad " + what)
		check(service.relics.checkpoint() == relics_before, release + " relics untouched by bad " + what)
		check(service.run_stats == stats_before, release + " statistics untouched by bad " + what)
	service.checkpoint = good
	# Not enough slots right now: same promise, and the save itself is fine.
	service.relics.end_run()
	service.relics.sync_progression({})
	check(not service.restore_checkpoint(host, service.checkpoint) and _live(host) == world_before, release + " missing slots")
	check(service.has_checkpoint(), release + " refusal keeps the checkpoint")
	_sync(service)
	check(service.restore_checkpoint(host, service.checkpoint) and host.campaign.history.size() == 10, release + " good restore still works")
	host.free()
	service.free()


# Replace every value in the run, one at a time, by something of the wrong
# type. Whatever happens to the run, the profile must open.
func _fuzz(release: String) -> void:
	var paths := []
	_paths(_fixture(release).run, [], paths)
	var directory := _fresh()
	var lost := 0
	var host := _host()
	for path in paths:
		for value in [null, "?", {"?": 1}]:
			var data := _fixture(release)
			var parent = data.run
			for key in path.slice(0, -1):
				parent = parent[key]
			parent[path.back()] = value
			_clear(directory)
			_put(directory, data)
			var service := _open(directory)
			var ok: bool = service.load_profile() and service.progression.balance() == RELEASES[release]
			ok = ok and (service.has_checkpoint() or _files(directory, "run-quarantine").size() == 1)
			if service.has_checkpoint():
				# Whatever validation accepts must also restore completely.
				_sync(service)
				ok = ok and service.restore_checkpoint(host, service.checkpoint) and host.campaign.history.size() == 10
			if not ok:
				lost += 1
				push_error("%s fuzz %s = %s" % [release, path, value])
			service.free()
	host.free()
	check(paths.size() > 60 and lost == 0, release + " fuzzed runs never block the profile")


func _paths(value, path: Array, out: Array) -> void:
	if path.size() > 4 or not (value is Dictionary or value is Array):
		return
	# The first entries of long lists stand for the rest.
	for key in value if value is Dictionary else range(mini(value.size(), 2)):
		out.append(path + [key])
		_paths(value[key], path + [key], out)


func _run_problems() -> void:
	# A run that already ended must not be playable, or paid, twice.
	var directory := _fresh()
	var data := _fixture("0.9.0")
	data.profile.settled[data.run.run_id] = "death"
	_put(directory, data)
	var service := _open(directory)
	check(service.load_profile() and not service.has_checkpoint(), "settled run is set aside")
	service.free()
	for value in [null, 12, "text", []]:
		directory = _fresh()
		data = _fixture("0.9.0")
		data.run = value
		_put(directory, data)
		service = _open(directory)
		check(service.load_profile() and service.save_profile(), "run of the wrong type")
		service.free()


func _storage() -> void:
	# The quarantine file cannot be written: the save must stay as it was.
	var directory := _fresh()
	var data := _fixture("0.9.0")
	data.run.seed += 1
	_put(directory, data)
	var before := FileAccess.get_file_as_bytes(directory.path_join("save"))
	var service := _open(directory)
	check(service.load_profile(), "rehearsal")
	var name: String = _files(directory, "run-quarantine")[0]
	service.free()
	_clear(directory)
	_put(directory, data)
	DirAccess.make_dir_absolute(directory.path_join(name)) # Blocks the path.
	service = _open(directory)
	check(service.load_profile(), "profile loads without quarantine storage")
	check(not service.save_profile() and FileAccess.get_file_as_bytes(directory.path_join("save")) == before, "nothing is overwritten first")
	DirAccess.remove_absolute(directory.path_join(name))
	check(service.save_profile() and _load(directory, name).run == data.run and _load(directory).run == {}, "a later save finishes the job")
	service.free()
	# Stopped after quarantine, before the clean save: repeated without copies.
	_put(directory, data)
	DirAccess.remove_absolute(directory.path_join("save.bak"))
	service = _open(directory)
	check(service.load_profile() and _files(directory, "run-quarantine").size() == 1, "interrupted quarantine repeats safely")
	service.free()
	# Never roll the profile back to an older copy to rescue a run.
	directory = _fresh()
	var older := _fixture("0.9.0")
	var newer := older.duplicate(true)
	newer.generation += 1
	newer.profile.statistics.deaths = 41
	newer.run.seed += 1
	_put(directory, newer)
	_put(directory, older, "save.bak")
	service = _open(directory)
	check(service.load_profile() and service.profile.statistics.deaths == 41, "newest profile wins")
	service.free()
	# An intact newer file with an unreadable profile is kept when an older
	# copy takes over.
	directory = _fresh()
	newer.profile.statistics = "?"
	_put(directory, newer)
	_put(directory, older, "save.bak")
	service = _open(directory)
	check(service.load_profile() and service.has_checkpoint() and service.save_profile(), "older copy takes over")
	var kept := _files(directory, "save.refused")
	check(kept.size() == 1 and _load(directory, kept[0]) == newer, "refused newer copy is kept")
	service.free()
	# Broken permanent data still disables saving and leaves the files alone.
	directory = _fresh()
	_put(directory, newer)
	before = FileAccess.get_file_as_bytes(directory.path_join("save"))
	service = _open(directory)
	check(not service.load_profile() and not service.save_profile(), "unreadable profile blocks saving")
	check(FileAccess.get_file_as_bytes(directory.path_join("save")) == before, "unreadable profile is untouched")
	service.free()
	data = _fixture("0.9.0")
	data.version = Migrations.LATEST + 1
	_put(directory, data)
	service = _open(directory)
	check(not service.load_profile() and not service.save_profile() and _load(directory) == data, "newer format is untouched")
	service.free()


func _bare_balance() -> void:
	# Early saves held shards but no ledger. The first save used to erase them.
	var directory := _fresh()
	_put(directory, {"version": 1, "profile": {"shards": 47}, "generation": 1})
	var service := _open(directory)
	check(service.load_profile() and service.progression.balance() == 47, "bare balance is adopted")
	check(service.save_profile() and _load(directory).profile.ash_shards == 47, "bare balance survives saving")
	check(service.progression.grant_reward("r", "e", 3) and service.save_profile(), "bare balance grows")
	service.free()
	service = _open(directory)
	check(service.load_profile() and service.progression.balance() == 50, "bare balance round trip")
	service.free()


func _router() -> void:
	# The release scene, on its own directory. Runners must isolate user data.
	var directory := "user://ashbound"
	if DirAccess.dir_exists_absolute(directory):
		print("Skipped the router case: user://ashbound already exists.")
		return
	DirAccess.make_dir_recursive_absolute(directory)
	directories.append(directory)
	var data := _fixture("0.9.0")
	data.run.route[3][0] = "renamed_room"
	_put(directory, data)
	var router = load("res://release/router.tscn").instantiate()
	root.add_child(router)
	await process_frame
	check(router.adapter.available and router.account.balance() == RELEASES["0.9.0"], "router keeps the profile")
	var dialogs: Array = router.get_children().filter(func(node): return node is AcceptDialog)
	check(dialogs.size() == 1 and "set aside" in dialogs[0].dialog_text, "player is told")
	if not dialogs.is_empty():
		dialogs[0].confirmed.emit()
	router._open_campaign(false)
	check(router.current.get("campaign") != null and router.saves.has_checkpoint(), "player can start over at once")
	router.free()
	_clear(directory)
	_put(directory, _fixture("0.8.0"))
	router = load("res://release/router.tscn").instantiate()
	root.add_child(router)
	await process_frame
	router._open_campaign(true)
	check(router.current.get("playing") == true and router.current.campaign.room().room_id == _fixture("0.8.0").run.room, "0.8.0 run resumes in the release scene")
	router.free()
	paused = false
