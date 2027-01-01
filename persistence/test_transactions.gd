extends "res://persistence/test_permanence.gd"

# Endings, payments and commits as one transaction: what a call returned must
# match what the next start finds. Starts from a save the real 0.9.1 release
# wrote right before the last boss. Uses only calls that existed before the
# corrections, so it also runs on older code.

const LAST := "res://persistence/fixtures/0.9.1-last-boss.save"
const LAST_SHA := "a19d6ec1918daf4c66b3f494682ce9ca7202f99bcb4765b02ae66591f260097c"
const HOME := "user://ashbound"
const PAID_LAST := {"boss/4": 24, "clear/4": 3, "victory": 10}
const LIMIT := 1 << 53


# Ordinary errors: the process goes on. Each name is a write that fails.
class FaultyStore extends "res://persistence/store.gd":
	var faults := []

	func _write(name: String, body: PackedByteArray, expected: int) -> bool:
		if name in faults:
			return false
		return super._write(name, body, expected) and not "unverified " + name in faults

	func _promote() -> bool:
		return not "rename" in faults and super._promote()

	# Spelled out, because older code has no such method to call.
	func _remove(path: String) -> bool:
		return not "discard" in faults and DirAccess.remove_absolute(path) == OK


func _run() -> void:
	var only := OS.get_cmdline_user_args()
	var cases := {"last_boss": _last_boss, "last_retries": _last_retries, "last_faults": _last_faults, "last_stops": _last_stops,
		"endings": _endings, "rooms": _rooms, "history": _history, "money": _money, "extremes": _extremes,
		"extreme_stops": _extreme_stops, "unconfirmed": _unconfirmed, "slots": _slot_marker, "evidence": _evidence, "notices": _notices}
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
	print("Save transaction checks: ", checks, ", failures: ", failures)
	quit(int(failures > 0))


# ---- helpers

func _last_data() -> Dictionary:
	return bytes_to_var(FileAccess.get_file_as_bytes(LAST).slice(32))


# An empty release directory. False if there is a real one.
func _claim_home() -> bool:
	if DirAccess.dir_exists_absolute(HOME):
		if HOME not in directories:
			check(false, "The release cases need an empty user directory. Set XDG_DATA_HOME.")
			return false
		_clear(HOME)
	else:
		DirAccess.make_dir_recursive_absolute(HOME)
		directories.append(HOME)
	return true


func _quit_game(router: Node) -> void:
	router.free()
	paused = false


# Boots the release with these files and continues the run.
func _resume(files: Dictionary, faults := []) -> Node:
	_lay(HOME, files)
	var router = await _boot()
	if not faults.is_empty():
		router.saves.store = FaultyStore.new(HOME)
		check(router.saves.load_profile(), "setup loads")
		router.saves.store.faults = faults
	router._open_campaign(true)
	check(router.current.get("playing") == true, "setup continues")
	router.current.set_physics_process(false)
	return router


# Clears the room. The last boss falls to a real blow, so that it is counted.
func _win(router: Node) -> void:
	var game = router.current
	for enemy in game.enemies:
		enemy.hp = 0
	if game.campaign.room().room_id == "null_crown":
		var boss: Dictionary = game.enemies[0]
		boss.hp = 1
		game.perform("attack")
		for frame in 120:
			if game.won:
				break
			game.hp = 90
			game.facing = 1
			game.hero = Vector2(boss.x - 30, boss.get("floor_y", boss.get("y", game.GROUND)))
			game._simulate(0.016)
		check(game.won, "the last boss falls")
		return
	game._simulate(0.016)


# Everything a finished or unfinished last run must agree on, exactly.
func _agrees(service: Service, old: Dictionary, over: bool, label: String, outcome := "victory") -> void:
	var id: String = old.run.run_id
	var p: Dictionary = service.profile
	var won: bool = over and outcome == "victory"
	var claims: Dictionary = old.profile.progression.claims.duplicate(true)
	var balance: int = old.profile.ash_shards
	if won:
		claims[id].merge(PAID_LAST)
		claims["@profile"] = {"first_victory": 15}
		balance += 24 + 3 + 10 + 15
	check(service.progression.balance() == balance, label + "balance is %d, not %d" % [balance, service.progression.balance()])
	check(service.progression.export_state().claims == claims, label + "receipts")
	check(p.settled.get(id) == (outcome if over else null), label + "ending")
	check(service.has_checkpoint() != over, label + "checkpoint")
	check(p.statistics.completed_runs == old.profile.statistics.completed_runs + int(won), label + "completed runs")
	check(p.statistics.deaths == old.profile.statistics.deaths + int(over and outcome == "death"), label + "deaths")
	check(p.statistics.bosses_defeated == old.profile.statistics.bosses_defeated + (old.run.stats.bosses_defeated + int(won) if over else 0), label + "bosses")
	check(service.relics.owns("iron_oath") and service.relics.owns("echo_blade") and "shade" in p.characters.unlocked, label + "belongings")


# Starts the game again, twice, and compares.
func _restarts(old: Dictionary, over: bool, label: String, outcome := "victory") -> void:
	for start in 2:
		var service := _open(HOME)
		check(service.load_profile(), label + "start %d loads" % start)
		_agrees(service, old, over, label + "start %d: " % start, outcome)
		check(service.save_profile(), label + "start %d saves" % start)
		service.free()


func _staged_name(service: Service) -> String:
	return service.store._staged.keys()[0]


# ---- the last boss

func _last_boss() -> void:
	check(FileAccess.get_sha256(LAST) == LAST_SHA, "last boss fixture is unchanged")
	if not _claim_home():
		return
	var bytes := FileAccess.get_file_as_bytes(LAST)
	var old := _last_data()
	# Nothing fails.
	var router = await _resume({"save": bytes})
	check(router.current.campaign.room().room_id == "null_crown" and router.current.biome == 8 and router.account.balance() == 261, "the save is in front of the last boss")
	_win(router)
	check(router.current.won, "won")
	_agrees(router.saves, old, true, "control: ")
	_quit_game(router)
	_restarts(old, true, "control: ")
	# The review: no room for the kept original, then room, then a pause.
	router = await _resume({"save": bytes})
	var wall := HOME.path_join(_staged_name(router.saves))
	DirAccess.make_dir_absolute(wall)
	_win(router)
	check(router.saves.has_checkpoint() and FileAccess.get_file_as_bytes(HOME.path_join("save")) == bytes, "blocked: nothing is written")
	for i in 3:
		_pause(router.saves)
	check(FileAccess.get_file_as_bytes(HOME.path_join("save")) == bytes, "blocked: pausing writes nothing either")
	_unblock(wall)
	_pause(router.saves)
	_pause(router.saves)
	_agrees(router.saves, old, true, "freed and paused: ")
	_quit_game(router)
	_restarts(old, true, "freed and paused: ")
	# Killed while it was blocked: the run goes on, unpaid, and can be won.
	router = await _resume({"save": bytes})
	DirAccess.make_dir_absolute(wall)
	_win(router)
	_quit_game(router)
	_unblock(wall)
	var service := _open(HOME)
	service.load_profile()
	_agrees(service, old, false, "killed while blocked: ")
	service.free()
	router = await _boot()
	router._open_campaign(true)
	_win(router)
	_agrees(router.saves, old, true, "won again: ")
	_quit_game(router)
	_restarts(old, true, "won again: ")
	# A build before this one could save the payment without the ending.
	var half := old.duplicate(true)
	Migrations.upgrade(half)
	half.profile.progression.claims[old.run.run_id].merge(PAID_LAST)
	half.profile.progression.claims["@profile"] = {"first_victory": 15}
	half.profile.progression.balance = 313
	half.profile.ash_shards = 313
	_clear(HOME)
	_put(HOME, half)
	for start in 2:
		service = _open(HOME)
		check(service.load_profile() and not service.has_checkpoint() and service.progression.balance() == 313, "paid victory with a checkpoint is completed")
		check(service.profile.settled.get(old.run.run_id) == "victory" and service.profile.statistics.completed_runs == 1, "and counted once")
		check(_files(HOME, "run-quarantine").is_empty(), "and is no broken run")
		service.free()


# Whatever the player tries next, the ending is saved first or nothing is.
func _last_retries() -> void:
	if not _claim_home():
		return
	var bytes := FileAccess.get_file_as_bytes(LAST)
	var old := _last_data()
	var id: String = old.run.run_id
	var tries := {
		"save": func(r): r.saves.save_profile(),
		"settle again": func(r): r.saves.settle(id, "victory", 0),
		"settle as death": func(r): r.saves.settle(id, "death", 0),
		"abandon": func(r): r.saves.clear_checkpoint(),
		"checkpoint": func(r): r.saves.capture_checkpoint(r.current),
		"claim": func(r): r.saves.claim_reward(id, "extra", 5),
		"ability": func(r): r.saves.reserve_ability(r.saves.checkpoint.get("ability", {})),
		"discovery": func(r): r._discover({"discoveries": []}),
		"refuge": func(r): r.show_refuge(),
		"refuge, purchase": func(r): r.show_refuge(); r.adapter.perform("", "healing_flask_2"),
		"refuge, abandon": func(r): r.show_refuge(); r.adapter.perform("", "abandon"); r.adapter.perform("", "abandon"),
		"refuge, continue": func(r): r.show_refuge(); r._request_resume(),
		"refuge, new run": func(r): r.show_refuge(); r._request_new(),
		"direct continue": func(r): r.saves.restore_checkpoint(r.current, r.saves.checkpoint),
		# Refused while a run is mounted. Then nothing is saved until a restart.
		"reload": func(r): check(not r.saves.load_profile(), "no reload in the middle of a run"),
		"refuge, reload": func(r): r.show_refuge(); r.saves.load_profile(),
	}
	for what in tries:
		var router = await _resume({"save": bytes})
		var wall := HOME.path_join(_staged_name(router.saves))
		DirAccess.make_dir_absolute(wall)
		_win(router)
		tries[what].call(router)
		await process_frame
		check(_bytes(HOME).save == bytes, what + " while blocked writes nothing")
		_unblock(wall)
		tries[what].call(router)
		await process_frame
		_pause(router.saves)
		var over: bool = not what.ends_with("reload")
		if what != "reload":
			_agrees(router.saves, old, over, what + ": ")
		check(not router.saves.profile.claims.has(id + "/extra") and not router.account.owns("healing_flask_2"), what + ": nothing is slipped in")
		_quit_game(router)
		_restarts(old, over, what + ": ")


func _last_faults() -> void:
	if not _claim_home():
		return
	var old := _last_data()
	var upgraded := old.duplicate(true)
	Migrations.upgrade(upgraded)
	Service._valid_profile(upgraded.profile)
	Service.Characters.record_unlocks(upgraded.profile)
	var balance := upgraded.duplicate(true)
	balance.profile.ash_shards += 9
	var account := upgraded.duplicate(true)
	account.profile.erase("characters")
	# [start, faults, is the ending on disk, may the game retry]
	var faults := {
		"pending": [upgraded, ["save.pending"], false, false],
		"pending written but not verified": [upgraded, ["unverified save.pending"], false, false],
		"pending not verified and stuck": [upgraded, ["unverified save.pending", "discard"], true, false],
		"backup": [upgraded, ["save.bak"], true, true],
		"rename": [upgraded, ["rename"], true, false],
		"backup and rename": [upgraded, ["save.bak", "rename"], true, false],
		"save.balance": [balance, [""], false, true],
		"save.account": [account, [""], false, true],
	}
	for what in faults:
		var start: Dictionary = faults[what][0]
		var router = await _resume({"save": _pack(start), "save.bak": _pack(start)}, faults[what][1])
		var saves: Service = router.saves
		if faults[what][1] == [""]:
			check(_staged_name(saves).begins_with(what), what + " waits to be kept")
			saves.store.faults = [_staged_name(saves)]
		_win(router)
		check(saves.profile.settled.has(old.run.run_id) == (what in ["backup", "rename", "backup and rename"]), what + ": says what it knows")
		if what == "pending not verified and stuck":
			check(saves.store.get("outcome") == 2, what + ": the outcome is unknown")
		if not saves.profile.settled.has(old.run.run_id):
			var told := " ".join(router.current.archive.find_children("*", "Label", true, false).map(func(node): return node.text))
			var expected: String = {"pending": "continues from its last checkpoint", "pending written but not verified": "continues from its last checkpoint",
				"pending not verified and stuck": "could not be confirmed"}.get(what, "try again")
			check(expected in told and ("ry again" in told) == faults[what][3], what + ": the player is told what to do")
		saves.store.faults = []
		for i in 2:
			_pause(saves)
		var over: bool = faults[what][2] or faults[what][3]
		if faults[what][3]:
			_agrees(saves, old, true, what + ", retried: ")
		_quit_game(router)
		_restarts(old, over, what + ": ")


	# Refused before it reaches the disk: nothing is owed and nothing is paid.
	var router = await _resume({"save": _pack(upgraded), "save.bak": _pack(upgraded)})
	var before := _bytes(HOME)
	router.saves.run_stats.damage_taken = -1000000
	_win(router)
	check(router.saves.has_checkpoint() and _bytes(HOME) == before, "an impossible ending is refused")
	_agrees(router.saves, old, false, "an impossible ending: ")
	_pause(router.saves)
	_quit_game(router)
	_restarts(old, false, "an impossible ending: ")


func _last_stops() -> void:
	if not _claim_home():
		return
	var bytes := FileAccess.get_file_as_bytes(LAST)
	var old := _last_data()
	var router = await _resume({"save": bytes})
	_win(router)
	var whole: int = _bytes(HOME).save.size()
	var steps := []
	check(whole < bytes.size(), "the run is gone from the save")
	_quit_game(router)
	var stop := 0
	while true:
		var died := false
		# The save without the run is shorter than the original.
		for cut in [-1, 0, 8, 32, 33, whole / 2, whole - 1, ALL]:
			_lay(HOME, {"save": bytes, "save.bak": bytes})
			router = await _boot()
			router.saves.store = CutStore.new(HOME)
			router.saves.load_profile()
			router._open_campaign(true)
			router.current.set_physics_process(false)
			router.saves.store.steps = 0
			router.saves.store.log.clear()
			router.saves.store.stop_at = stop
			router.saves.store.cut = cut
			_win(router)
			_pause(router.saves)
			died = router.saves.store.dead
			var step: String = router.saves.store.log.back()
			steps = router.saves.store.log
			_quit_game(router)
			if not died:
				break
			# The commit point is a complete journal.
			var over: bool = stop > 1 or (stop == 1 and cut == ALL)
			_restarts(old, over, "stopped at %s after %d bytes: " % [step, cut])
		if not died:
			check(steps.slice(1) == ["save.pending", "save.bak", "rename", "save.pending", "save.bak", "rename"], "one commit for the ending and one for the pause, not %s" % [steps])
			return
		stop += 1


# Death, abandon and a victory that is not the first.
func _endings() -> void:
	if not _claim_home():
		return
	for what in ["death", "abandon", "victory"]:
		var old := _last_data()
		if what == "victory":
			old.profile.progression.claims["@profile"] = {"first_victory": 15}
			old.profile.progression.balance += 15
			old.profile.ash_shards += 15
		var bytes := _pack(old)
		var router = await _resume({"save": bytes})
		var wall := HOME.path_join(_staged_name(router.saves))
		DirAccess.make_dir_absolute(wall)
		var end := func():
			if what == "victory":
				_win(router)
			elif what == "death":
				router.current.hp = 0
				router.current._simulate(0.016)
			else:
				router.saves.clear_checkpoint()
		end.call()
		check(_bytes(HOME).save == bytes, what + " blocked: nothing is written")
		_unblock(wall)
		_pause(router.saves)
		var balance: int = old.profile.ash_shards + (37 if what == "victory" else 0)
		check(router.account.balance() == balance and not router.saves.has_checkpoint(), what + ": saved by the pause")
		_quit_game(router)
		for start in 2:
			var service := _open(HOME)
			check(service.load_profile() and service.progression.balance() == balance and service.profile.settled.get(old.run.run_id) == what and not service.has_checkpoint(), what + ": restart agrees")
			check(service.profile.statistics.deaths == int(what == "death") and service.profile.statistics.completed_runs == int(what == "victory"), what + ": is counted once")
			service.free()


# Rewards in the middle of a run belong to the checkpoint of the cleared room.
func _rooms() -> void:
	if not _claim_home():
		return
	for faults in [["kept"], ["save.pending"], ["unverified save.pending"]]:
		var router = await _resume({"save": FileAccess.get_file_as_bytes(FIXTURES + "0.9.1-run.save")}, ["none"])
		var game = router.current
		var saves: Service = router.saves
		# On to the next room that pays.
		saves.store.faults = []
		var paying := false
		for step in 60:
			if game.campaign.room().encounter_type in ["boss", "elite"] and not game.cleared():
				paying = true
				break
			_win(router)
			game.hp = 90
			game._travel(game.campaign.routes().back())
		check(paying and not saves.checkpoint.cleared, "found a room that pays")
		var label := "%s fails: " % [faults]
		var before: Dictionary = router.account.export_state()
		var room: int = game.campaign.current
		if faults == ["kept"]:
			saves.store.preserve("save.test")
			saves.store.faults = [_staged_name(saves)]
		else:
			saves.store.faults = faults
		_win(router)
		check(not saves.checkpoint.cleared and router.account.export_state() == before, label + "no reward without its checkpoint")
		game._travel(game.campaign.routes().back())
		check(game.campaign.current == room, label + "the room cannot be left unsaved")
		saves.store.faults = []
		_pause(saves)
		var service := _open(HOME)
		check(service.load_profile() and service.progression.export_state() == before and not service.checkpoint.cleared, label + "disk agrees")
		service.free()
		if faults == ["kept"]:
			paused = false
			game._simulate(0.016)
			check(saves.checkpoint.cleared and router.account.balance() > before.balance, label + "the next try pays")
			var paid: int = router.account.balance()
			game._simulate(0.016)
			_pause(saves)
			service = _open(HOME)
			check(service.load_profile() and service.progression.balance() == paid and service.checkpoint.cleared, label + "once")
			service.free()
		_quit_game(router)


# ---- permanent history

func _history() -> void:
	var damage := {
		"characters": func(p): p.erase("characters"),
		"one character": func(p): p.characters.unlocked.erase("shade"),
		"a retired character": func(p): p.characters.unlocked.erase("old_hero"),
		"statistics": func(p): p.erase("statistics"),
		"characters and statistics": func(p): p.erase("characters"); p.erase("statistics"),
		"one counter": func(p): p.statistics.enemies_defeated -= 1,
		"one counter gone": func(p): p.statistics.erase("playtime_ms"),
		"bestiary": func(p): p.statistics.bestiary = {},
		"one species": func(p): p.statistics.bestiary.erase("old_beast"),
		"discovered items": func(p): p.statistics.discovered_items = {},
		"weapon usage": func(p): p.statistics.weapon_usage["old_blade"] = 1,
		"secrets": func(p): p.statistics.erase("secrets_found"),
		"secret categories": func(p): p.statistics.erase("secret_categories"),
		"achievements": func(p): p.achievements = {},
		"weapon discoveries": func(p): p.weapon_discoveries = {},
		"arsenal discoveries": func(p): p.arsenal_discoveries = [],
		"arsenal discoveries gone": func(p): p.erase("arsenal_discoveries"),
		"settled": func(p): p.settled = {},
		"settled otherwise": func(p): p.settled["old_run"] = "victory",
		"claims": func(p): p.claims.erase("old_run/site"),
	}
	var rich := _data()
	rich.profile.characters.unlocked.append("old_hero")
	rich.profile.statistics.bestiary["old_beast"] = 4
	rich.profile.statistics.discovered_items["old_blade"] = 1
	rich.profile.statistics.weapon_usage["old_blade"] = 7
	rich.profile.statistics["secrets_found"] = 2
	rich.profile.statistics["secret_categories"] = {"Vault": true}
	rich.profile.statistics.playtime_ms = 1000
	rich.profile.achievements["first_parry"] = true
	rich.profile.weapon_discoveries["old_blade"] = true
	rich.profile["arsenal_discoveries"] = ["rapier"]
	rich.profile.settled["old_run"] = "death"
	rich.profile.claims["old_run/site"] = true
	for what in damage:
		for place in NAMES:
			var bad := _newer(rich)
			damage[what].call(bad.profile)
			var directory := _fresh()
			for name in NAMES:
				_put(directory, bad if name == place else rich, name)
			for start in 3:
				var service := _open(directory)
				var label := "%s lost in %s, start %d: " % [what, place, start]
				check(service.load_profile() and service.has_checkpoint(), label + "loads")
				var lost := false
				for key in ["statistics", "settled", "claims", "achievements", "weapon_discoveries", "arsenal_discoveries"]:
					lost = lost or service.profile.get(key) != rich.profile[key]
				check(not lost and service.profile.get("characters", {}).get("unlocked") == rich.profile.characters.unlocked, label + "everything is still there")
				check(_pack(bad) in _bytes(directory).values(), label + "the damaged copy is kept")
				check(service.save_profile(), label + "saves")
				service.free()
		# Alone it still opens. What is lost cannot be invented, but is not hidden.
		var bad := _newer(rich)
		damage[what].call(bad.profile)
		var directory := _fresh()
		_put(directory, bad)
		var service := _open(directory)
		check(service.load_profile() and service.save_profile() and service.progression.balance() == 193, what + " lost, alone: loads")
		if what in ["characters", "statistics", "characters and statistics"]:
			check(_pack(bad) in _bytes(directory).values() and not service.diagnostics.is_empty(), what + " lost, alone: the original is kept")
		service.free()
	# What may change does, and what an old release never had is not missed.
	var fine := {
		"another character": func(a, _b): a.characters.selected = "vanguard",
		"another loadout": func(a, _b): a.relics.loadout = [],
		"more of everything": func(a, _b): a.statistics.deaths += 1; a.statistics.bestiary["slime"] = 99; a.achievements["new"] = true; a.settled["new"] = "death",
		"older copy without characters": func(_a, b): b.erase("characters"),
		"older copy without newer statistics": func(_a, b): b.statistics.erase("secrets_found"); b.statistics.erase("secret_categories"),
		"older copy without arsenal": func(_a, b): b.erase("arsenal_discoveries"); b.erase("weapon_discoveries"); b.erase("achievements"),
	}
	for what in fine:
		var a := _newer(rich)
		var b := rich.duplicate(true)
		fine[what].call(a.profile, b.profile)
		var directory := _fresh()
		_put(directory, a)
		_put(directory, b, "save.bak")
		var service := _open(directory)
		check(service.load_profile() and service.store.generation == 41 and _files(directory, "save.refused").is_empty(), what + ": the newer copy wins")
		check(_load(directory, "save.bak").generation == 41, what + ": and is mirrored")
		service.free()


# ---- money

func _money() -> void:
	var damage := {
		"price": func(s): s.prices["weapon_discovery"] = 1; s.balance += 39,
		"reward": func(s): s.claims.fixture.setup = 5110; s.balance += 4599,
		"relic payment": func(s): s.relic_spending["iron_oath"] = 1; s.balance += 34,
		"adjustment": func(s): s.adjustment += 500; s.balance += 500,
		"negative adjustment": func(s): s.adjustment -= 100; s.balance -= 100,
		"reward turned into adjustment": func(s): s.claims.erase("fixture"); s.adjustment += 511,
	}
	var old_damage := {
		"unexplained balance": func(s): s.balance += 500,
		"relic payment": func(s): s.relic_spending["iron_oath"] = 1,
		"reward": func(s): s.claims.fixture.setup = 5110; s.balance += 4599,
	}
	for format in [2, 3]:
		var kinds: Dictionary = damage if format == 3 else old_damage
		for what in kinds:
			for older in [2, 3]:
				for place in NAMES:
					var good := _data(older)
					var bad := _newer(_data(format))
					kinds[what].call(bad.profile.progression)
					bad.profile.ash_shards = bad.profile.progression.balance
					var directory := _fresh()
					for name in NAMES:
						_put(directory, bad if name == place else good, name)
					var backup: PackedByteArray = _bytes(directory)["save.bak"]
					for start in 2:
						var service := _open(directory)
						var label := "format %d %s in %s, older format %d: " % [format, what, place, older]
						check(service.load_profile() and service.has_checkpoint(), label + "loads")
						_whole(service, label)
						check(service.progression.export_state().adjustment == 0, label + "adjustment")
						if start == 0 and place != "save.bak":
							check(_bytes(directory)["save.bak"] == backup, label + "the working backup stays")
						check(service.save_profile() and _pack(bad) in _bytes(directory).values(), label + "original is kept")
						service.free()
	# A later catalog, a later purchase and a later reward are no contradiction.
	var later := _newer(_data())
	later.profile.progression.owned.append("healing_flask_2")
	later.profile.progression.prices["healing_flask_2"] = 77
	later.profile.progression.claims["later"] = {"boss/1": 13}
	later.profile.progression.balance += 13 - 77
	later.profile.ash_shards = later.profile.progression.balance
	var upgrades: Dictionary = Account.UPGRADES.duplicate(true)
	for id in upgrades:
		upgrades[id].cost = 999
	for older in [2, 3]:
		var directory := _fresh()
		_put(directory, later)
		_put(directory, _data(older), "save.bak")
		var service := _open(directory, upgrades)
		check(service.load_profile() and service.progression.balance() == 129 and service.progression.export_state().prices.healing_flask_2 == 77, "newer purchase wins over format %d" % older)
		service.free()
	# Alone, an old balance is kept as before, also next to a copy that agrees.
	var odd := _data(2)
	odd.profile.progression.balance += 500
	odd.profile.ash_shards += 500
	for twin in [false, true]:
		var directory := _fresh()
		_put(directory, odd)
		if twin:
			_put(directory, _newer(odd, -1), "save.bak")
		for start in 2:
			var service := _open(directory)
			check(service.load_profile() and service.progression.balance() == 693 and service.progression.export_state().adjustment == 500 and service.save_profile(), "an old balance without a better copy is kept")
			service.free()
	# The migrated, settled copy is not refused because of its odd older self.
	var clean := _newer(_data())
	var directory := _fresh()
	_put(directory, clean)
	_put(directory, odd, "save.bak")
	var service := _open(directory)
	check(service.load_profile() and service.progression.balance() == 193, "a guess from the migration never beats a newer clean ledger")
	service.free()
	# No free relic for a made up receipt that an adjustment pays for.
	for mode in ["format 3", "format 2", "old ledger in format 3"]:
		var data := _data(3 if mode == "format 3" else 2)
		data.profile.progression.relic_spending["venom_fang"] = 1
		if mode == "format 3":
			data.profile.progression.adjustment += 1
		if mode == "old ledger in format 3":
			data.version = 3
		directory = _fresh()
		_put(directory, data)
		var before := _bytes(directory)
		service = _open(directory)
		check(not service.load_profile() and not service.relics.owns("venom_fang") and _bytes(directory) == before, mode + ": an adjusted ledger proves no relic")
		service.free()


# ---- extreme generations: the answer must match the disk

func _act(service: Service, what: String, id: String) -> bool:
	if what == "claim":
		return service.claim_reward(id, "new", 3)
	if what == "settle":
		return service.settle(id, "victory", 3)
	service.checkpoint.hp = 51
	return service.save_profile()


func _is_new(service: Service, what: String, id: String) -> bool:
	if what == "claim":
		return service.profile.claims.has(id + "/new")
	if what == "settle":
		return service.profile.settled.has(id)
	return service.checkpoint.get("hp") == 51


func _extremes() -> void:
	for number in [36, LIMIT - 2, LIMIT - 1, LIMIT, LIMIT + 1, 9223372036854775806, 9223372036854775807]:
		for place in NAMES:
			for what in ["claim", "settle", "save"]:
				for fault in ["", "save.pending", "save.bak", "rename", "unverified save.pending", "unverified save.bak"]:
					var data := _data()
					data.generation = number
					var id: String = data.run.run_id
					var directory := _fresh()
					_put(directory, data, place)
					var service := _open(directory)
					service.store = FaultyStore.new(directory)
					var label := "generation %d in %s, %s with %s failing: " % [number, place, what, fault if fault else "nothing"]
					check(service.load_profile(), label + "loads")
					service.store.faults = [fault]
					var said := _act(service, what, id)
					check(said or fault != "", label + "succeeds")
					var money: int = service.progression.balance()
					service.free()
					for start in 2:
						service = _open(directory)
						check(service.load_profile(), label + "start %d loads" % start)
						check(_is_new(service, what, id) == said, label + "start %d finds what was reported (%s)" % [start, said])
						var paid := 3 if said and what != "save" else 0
						_whole(service, label, 193 + paid)
						check(money == 193 + paid, label + "so did the account in play")
						check(service.has_checkpoint() != (said and what == "settle"), label + "checkpoint")
						service.free()
					# Once more without the fault.
					service = _open(directory)
					service.load_profile()
					check(_act(service, what, id) == not (said and what != "save"), label + "can be done once")
					check(service.save_profile() and service.save_profile(), label + "and saving goes on")
					service.free()
					service = _open(directory)
					check(service.load_profile() and _is_new(service, what, id), label + "and is there at the end")
					_whole(service, label, 193 + (3 if what != "save" else 0))
					service.free()


func _extreme_stops() -> void:
	for number in [LIMIT - 1, LIMIT, 9223372036854775807]:
		for place in ["save", "save.bak"]:
			for what in ["claim", "save"]:
				var data := _data()
				data.generation = number
				var id: String = data.run.run_id
				_interrupt({place: _pack(data)}, func(service): service.load_profile(); _act(service, what, id),
					func(service, _directory, where):
						var done := _is_new(service, what, id)
						_whole(service, where, 196 if done and what == "claim" else 193)
						check(service.has_checkpoint() and (done or service.checkpoint.hp == data.run.hp), where + "old or new, whole")
						check(service.save_profile() and _bytes(service.store.root).save == _bytes(service.store.root)["save.bak"], where + "saves"),
					"generation %d in %s, %s: " % [number, place, what])


# ---- a journal that was written but could not be verified

func _unconfirmed() -> void:
	# Saved, but only in the journal. Nothing may write there before a reload.
	var only := _fresh()
	_put(only, _data())
	_put(only, _data(), "save.bak")
	var first := _open(only)
	first.store = FaultyStore.new(only)
	first.load_profile()
	first.store.faults = ["save.bak", "rename"]
	check(first.claim_reward(first.checkpoint.run_id, "new", 3), "saved in the journal alone")
	first.store.faults = ["save.pending"]
	check(not first.save_profile(), "nothing more is saved")
	first.free()
	first = _open(only)
	check(first.load_profile() and first.progression.balance() == 196, "the confirmed payment survives")
	first.free()
	for stuck in [false, true]:
		for what in ["claim", "settle", "save"]:
			var directory := _fresh()
			_put(directory, _data())
			_put(directory, _data(), "save.bak")
			var service := _open(directory)
			service.store = FaultyStore.new(directory)
			service.load_profile()
			var id: String = service.checkpoint.run_id
			service.store.faults = ["unverified save.pending"] + (["discard"] if stuck else [])
			var label := "%s, unverified%s: " % [what, " and stuck" if stuck else ""]
			check(not _act(service, what, id), label + "is not reported as saved")
			check(service.store.get("outcome") == (2 if stuck else 1), label + "outcome")
			service.store.faults = []
			var files := _bytes(directory)
			# Nothing may build on a guess.
			check(not service.save_profile() and not service.claim_reward(id, "next", 5) and not service.settle(id, "death", 0), label + "nothing else is saved")
			_pause(service)
			check(_bytes(directory) == files, label + "nothing else is written")
			# Loading again answers the question, in the same session or the next.
			var fresh := _open(directory)
			check(fresh.load_profile() and _is_new(fresh, what, id) == stuck, label + "a restart finds the truth")
			_whole(fresh, label, 193 + (3 if stuck and what != "save" else 0))
			check(not fresh.profile.claims.has(id + "/next"), label + "no later claim")
			fresh.free()
			check(service.load_profile() and _is_new(service, what, id) == stuck, label + "so does a reload")
			_whole(service, label, 193 + (3 if stuck and what != "save" else 0))
			check(_act(service, what, id) != (stuck and what != "save"), label + "and the retry pays only if it has to")
			_whole(service, label, 193 + (3 if what != "save" else 0))
			service.free()


# ---- smaller findings

func _slot_marker() -> void:
	# The marker does not outrank a ledger that has purchases.
	var data := _data()
	for id in ["relic_slot_1", "relic_slot_2"]:
		data.profile.progression.owned.erase(id)
		data.profile.progression.prices.erase(id)
	data.profile.progression.balance += 200
	data.profile.ash_shards += 200
	data.profile["unproven_slots"] = data.run.run_id
	var directory := _fresh()
	_put(directory, data)
	var service := _open(directory)
	check(service.load_profile() and not service.has_checkpoint() and not service.profile.has("unproven_slots"), "a marker gives no slots against a real ledger")
	service.free()
	# It ends with the run, however the run ends, and does not reach the next.
	for ending in ["death", "victory", "abandon", "quarantine"]:
		data = _data()
		data.profile.erase("progression")
		directory = _fresh()
		_put(directory, data)
		service = _open(directory)
		check(service.load_profile() and service.has_checkpoint() and service.save_profile() and _load(directory).profile.get("unproven_slots") == data.run.run_id, "marker is stored with the run")
		var id: String = service.checkpoint.run_id
		if ending == "quarantine":
			service.free()
			data = _load(directory)
			_bad_seed(data)
			for name in ["save", "save.bak"]:
				_put(directory, data, name)
			service = _open(directory)
			check(service.load_profile() and not service.has_checkpoint(), "quarantine")
		else:
			check(service.settle(id, ending, 0), ending)
		check(not _load(directory).profile.has("unproven_slots"), "marker ends with " + ending)
		service.relics.end_run()
		_sync(service)
		check(service.relics.capacity() == 0 and not service.relics.begin_run(["iron_oath"], 1) and service.relics.begin_run([], 1), "no slots after " + ending)
		var host := _host()
		check(service.begin_run(host) and not service.profile.has("unproven_slots"), "the next run has no marker after " + ending)
		host.free()
		service.free()


func _evidence() -> void:
	# A quarantine file from before the loaded save says nothing about it.
	for number in [1, 35, 36]:
		var data := _data()
		var directory := _fresh()
		_put(directory, data)
		_put(directory, {"generation": number, "reason": "already settled", "run": data.run}, "run-quarantine.g%d.abcd" % number)
		for start in 2:
			var service := _open(directory)
			check(service.load_profile() and service.has_checkpoint() == (number < 36), "quarantine file %d and save 36" % number)
			service.free()
	# A claim cannot take the name of an ending, so the ending always works.
	var directory := _fresh()
	_put(directory, _data())
	for id in ["victory", "death", "abandon"]:
		var service := _open(directory)
		service.load_profile()
		check(not service.claim_reward(service.checkpoint.run_id, id, 3) and service.progression.balance() == 193, id + " is a reserved name")
		service.free()
	var service := _open(directory)
	service.load_profile()
	check(service.settle(service.checkpoint.run_id, "victory", 10) and service.progression.balance() == 203, "and the ending pays")
	service.free()
	# In one session, an older copy of the same history is an ordinary fallback.
	directory = _fresh()
	_put(directory, _data())
	service = _open(directory)
	service.load_profile()
	service.checkpoint.hp = 51
	service.save_profile()
	_clear(directory)
	_put(directory, _data())
	check(service.load_profile() and service.checkpoint.hp == 76, "the same history may go back to an older checkpoint")
	service.free()
	# It may not lose history. Only a roster that an old format never had is excused.
	for format in [2, 3]:
		for lost in ["characters", "statistics", "one character"]:
			service = _open(directory)
			_clear(directory)
			_put(directory, _data())
			service.load_profile()
			service.save_profile()
			var data := _newer(_data(format))
			if lost == "one character":
				data.profile.characters.unlocked.erase("shade")
			else:
				data.profile.erase(lost)
			_clear(directory)
			_put(directory, data)
			check(service.load_profile() == (format == 2 and lost == "characters"), "format %d without %s in the same session" % [format, lost])
			service.free()


func _notices() -> void:
	if not _claim_home():
		return
	# An older copy took over: the player is told, and nothing is promised.
	var bad := _newer(_data())
	bad.profile.progression.version = 9
	_lay(HOME, {"save": _pack(bad), "save.bak": _pack(_data())})
	var router = await _boot()
	var text := "".join(_dialogs(router))
	check(_dialogs(router).size() == 1 and "older copy" in text and "may be missing" in text and not "safe" in text, "fallback is announced")
	router.free()
	bad.profile.settled[bad.run.run_id] = "victory"
	_lay(HOME, {"save": _pack(bad), "save.bak": _pack(_data())})
	router = await _boot()
	text = "".join(_dialogs(router))
	check(_dialogs(router).size() == 1 and "older copy" in text and "set aside" in text and not "safe" in text, "together with a quarantine too")
	router.free()
	_lay(HOME, {"save": _pack(_data()), "save.bak": _pack(_data())})
	router = await _boot()
	check(_dialogs(router).is_empty(), "an ordinary start says nothing")
	router.free()
	# An ending that is not saved is explained, in the run and in the refuge.
	router = await _resume({"save": FileAccess.get_file_as_bytes(LAST)})
	var wall := HOME.path_join(_staged_name(router.saves))
	DirAccess.make_dir_absolute(wall)
	_win(router)
	var labels: Array = router.current.archive.find_children("*", "Label", true, false).map(func(node): return node.text)
	check("not saved yet" in " ".join(labels), "the archivist says that the result is not saved")
	router.show_refuge()
	check("not saved yet" in router.adapter.perform("", "abandon"), "so does the refuge")
	_unblock(wall)
	check("was saved" in router.adapter.perform("", "abandon") and router.saves.profile.settled.values().has("victory"), "and then that it is")
	_quit_game(router)
	# The campaign without the router must not stay half mounted.
	for script in [HalfHost, RoomlessHost]:
		var directory := _fresh()
		_put(directory, _data())
		var game = load("res://persistence/campaign.tscn").instantiate()
		_free_loose_nodes(game)
		game.set_script(script)
		game.save_directory = directory
		game.progression_service = Account.new()
		game.relic_service = Relics.new()
		root.add_child(game)
		game.set_physics_process(false)
		game.relic_service.sync_progression({"relic_slot_1": true, "relic_slot_2": true})
		var files := _bytes(directory)
		game.half = true
		# start_world works again when the campaign clears up.
		game.saves.warning.connect(func(_text): pass)
		var restore: bool = game.saves.restore_checkpoint(game, game.saves.checkpoint)
		game.half = false
		check(not restore, "half mounted is refused")
		game.saves.checkpoint.rng = []
		game._continue()
		check(not game.playing and game.campaign._entered == game.campaign.current and game.field._room == game.campaign.room().room_id, "a failed Continue leaves a whole world behind")
		check(game.saves.has_checkpoint() and _bytes(directory) == files, "and the save alone")
		game.free()
		paused = false
