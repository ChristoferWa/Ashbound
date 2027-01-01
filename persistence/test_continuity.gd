extends "res://persistence/test_transactions.gd"

# What is confirmed stays: new runs after a save with an extreme number, designs
# and the ore they cost, and answers given to listeners. Calls nothing that the
# code before the corrections lacks, so it also runs there.

const BUY := {"halberd": 2, "flail": 4}
const SMITH_ORE := 5


# The journal is complete, but cannot be read or removed for the moment.
class BlindStore extends "res://persistence/store.gd":
	var blind := false

	func _body(path: String) -> PackedByteArray:
		return PackedByteArray() if blind and path.ends_with("save.pending") else super._body(path)

	func _remove(path: String) -> bool:
		return not blind and DirAccess.remove_absolute(path) == OK


func _run() -> void:
	var only := OS.get_cmdline_user_args()
	var cases := {"new_runs": _new_runs, "new_run_stops": _new_run_stops, "new_run_faults": _new_run_faults, "ended_runs": _ended_runs,
		"later_builds": _later_builds, "smith": _smith, "smith_faults": _smith_faults, "listeners": _listeners, "signals": _signals,
		"unknown": _unknown, "victory_receipts": _victory_receipts, "rosters": _rosters}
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
	print("Save continuity checks: ", checks, ", failures: ", failures)
	quit(int(failures > 0))


# ---- new runs after a refused copy

# A newer copy of another run that this build cannot use.
func _foreign(number: int, lost := false) -> Dictionary:
	var data := _data()
	data.generation = number
	if lost:
		data.profile.erase("statistics")
	else:
		data.profile.progression.version = 99
	return data


func _idle() -> Dictionary:
	var data := _data()
	data.run = {}
	return data


func _start(service: Service) -> String:
	var host = _host()
	service.relics.begin_run([], 1)
	var ok := service.begin_run(host)
	service.relics.end_run()
	host.free()
	return service.checkpoint.run_id if ok else ""


func _new_runs() -> void:
	for number in [41, LIMIT / 2 - 1, LIMIT / 2, LIMIT - 3, LIMIT - 2, LIMIT - 1, LIMIT, 9223372036854775806, 9223372036854775807]:
		for place in NAMES:
			for lost in [false, true]:
				var good := _idle()
				var bad := _foreign(number, lost)
				var directory := _fresh()
				for name in NAMES:
					_put(directory, bad if name == place else good, name)
				var balance := 193
				for cycle in 3:
					var label := "%s copy %d in %s, run %d: " % ["damaged" if lost else "foreign", number, place, cycle]
					var service := _open(directory)
					check(service.load_profile() and not service.has_checkpoint(), label + "loads without a run")
					var id := _start(service)
					check(id != "", label + "starts")
					service.free()
					for start in 2:
						service = _open(directory)
						check(service.load_profile() and service.checkpoint.get("run_id") == id, label + "start %d has the run" % start)
						check(service.quarantine_notice.is_empty() and service.recovery_notice.is_empty(), label + "start %d reports nothing" % start)
						if service.has_checkpoint():
							service.checkpoint.hp = 50 + start
							check(service.save_profile(), label + "saves")
						service.free()
					service = _open(directory)
					check(service.load_profile() and service.checkpoint.get("hp") == 51, label + "has the last save")
					check(service.settle(id, "victory", 3), label + "ends")
					service.free()
					balance += 3
					service = _open(directory)
					check(service.load_profile() and not service.has_checkpoint() and service.profile.settled.get(id) == "victory", label + "stays ended")
					_whole(service, label, balance)
					check(service.profile.statistics.completed_runs == cycle + 1, label + "is counted once")
					service.free()
				check(_files(directory, "run-quarantine").is_empty(), "no run was set aside after %d" % number)
				check(_pack(bad) in _bytes(directory).values(), "the refused copy %d is kept" % number)
	# The same through the release.
	if not _claim_home():
		return
	_lay(HOME, {"save": _pack(_idle()), "save.pending": _pack(_foreign(LIMIT - 1))})
	for cycle in 3:
		var router = await _boot()
		router._open_campaign(false)
		check(router.current.get("playing") == true, "release, run %d starts" % cycle)
		var id: String = router.saves.checkpoint.get("run_id", "")
		_quit_game(router)
		router = await _boot()
		check(router.saves.checkpoint.get("run_id") == id and _dialogs(router).is_empty(), "release, run %d is there" % cycle)
		router._open_campaign(true)
		check(router.current.get("playing") == true, "release, run %d continues" % cycle)
		router.saves.clear_checkpoint()
		_quit_game(router)


# Stopped at every write while a run is started, saved and ended.
func _new_run_stops() -> void:
	for number in [LIMIT - 2, LIMIT - 1, 9223372036854775807]:
		for place in ["save.pending", "save.bak"]:
			for cut in [-1, 0, 33, ALL]:
				var stop := 0
				while true:
					var directory := _fresh()
					_lay(directory, {"save": _pack(_idle()), place: _pack(_foreign(number))})
					var service := _open(directory)
					service.store = CutStore.new(directory)
					service.store.stop_at = stop
					service.store.cut = cut
					var label := "%d in %s, stop %d after %d: " % [number, place, stop, cut]
					var id := ""
					var saved := false
					var ended := false
					if service.load_profile():
						id = _start(service)
						if id != "":
							service.checkpoint.hp = 51
							saved = service.save_profile()
							ended = service.settle(id, "victory", 3)
					var died: bool = service.store.dead
					service.free()
					for start in 3:
						service = _open(directory)
						check(service.load_profile(), label + "start %d loads" % start)
						var done: bool = "victory" in service.profile.settled.values()
						check(done or not ended, label + "the ending is kept")
						_whole(service, label, 196 if done else 193)
						if id != "" and not done:
							check(service.checkpoint.get("run_id") == id, label + "the run is kept")
							check(service.checkpoint.get("hp") == 51 or not saved, label + "and its last save")
						check(not (done and service.has_checkpoint()), label + "no ended run")
						check(_files(directory, "run-quarantine").is_empty(), label + "no quarantine")
						check(service.save_profile(), label + "saves")
						service.free()
					stop += 1
					if not died:
						break


# Two errors at once, and the process goes on.
func _new_run_faults() -> void:
	var faults := ["save.pending", "save.bak", "rename", "unverified save.pending", "unverified save.bak", "discard"]
	for number in [LIMIT - 2, LIMIT - 1, 9223372036854775807]:
		for what in ["start", "save", "settle"]:
			for i in faults.size():
				for j in range(i, faults.size()):
					var directory := _fresh()
					_lay(directory, {"save": _pack(_idle()), "save.pending": _pack(_foreign(number))})
					var service := _open(directory)
					service.store = FaultyStore.new(directory)
					var label := "%d, %s with %s and %s failing: " % [number, what, faults[i], faults[j]]
					check(service.load_profile(), label + "loads")
					var id := "" if what == "start" else _start(service)
					service.store.faults = [faults[i], faults[j]]
					var said := false
					if what == "start":
						id = _start(service)
						said = id != ""
					elif what == "save":
						service.checkpoint.hp = 51
						said = service.save_profile()
					else:
						said = service.settle(id, "victory", 3)
					var unknown: bool = service.store.outcome == 2
					check(not (said and unknown), label + "one answer")
					service.free()
					for start in 2:
						service = _open(directory)
						check(service.load_profile(), label + "start %d loads" % start)
						var there: bool = service.has_checkpoint()
						if what == "save":
							there = service.checkpoint.get("hp") == 51
						elif what == "settle":
							there = service.profile.settled.get(id) == "victory"
						check(unknown or there == said, label + "start %d finds what was reported" % start)
						if what != "start" and not (what == "settle" and there):
							check(service.checkpoint.get("run_id") == id, label + "the run is there")
						_whole(service, label, 196 if what == "settle" and there else 193)
						service.free()


# The other direction: a run that ended in a copy we cannot use stays ended.
func _ended_runs() -> void:
	for number in [41, LIMIT - 2, LIMIT - 1, LIMIT, 9223372036854775807]:
		for generation in [36, LIMIT - 3, LIMIT - 2]:
			if number <= generation:
				continue
			for cut in [-1, 33, ALL]:
				var stop := 0
				while true:
					var good := _data()
					good.generation = generation
					var bad := _foreign(number)
					bad.profile.settled[good.run.run_id] = "victory"
					bad.run = {}
					var directory := _fresh()
					_lay(directory, {"save": _pack(good), "save.bak": _pack(good), "save.pending": _pack(bad)})
					var service := _open(directory)
					service.store = CutStore.new(directory)
					service.store.stop_at = stop
					service.store.cut = cut
					service.load_profile()
					service.save_profile()
					service.save_profile()
					var died: bool = service.store.dead
					service.free()
					for start in 3:
						service = _open(directory)
						var label := "ended in %d, loaded %d, stop %d after %d, start %d: " % [number, generation, stop, cut, start]
						check(service.load_profile() and not service.has_checkpoint(), label + "does not come back")
						check(not service.settle(good.run.run_id, "victory", 10), label + "is not paid again")
						_whole(service, label)
						service.save_profile()
						service.free()
					stop += 1
					if not died:
						break


# A later build may be able to read what this one refused. It is history then.
func _later_builds() -> void:
	var directory := _fresh()
	var refused := _foreign(LIMIT - 1)
	_lay(directory, {"save": _pack(_idle()), "save.pending": _pack(refused)})
	var service := _open(directory)
	service.load_profile()
	var id := _start(service)
	service.free()
	# Its bytes in the backup, as after a mirror that failed.
	_write(directory.path_join("save.bak"), _pack(refused))
	var store := Store.new(directory)
	var best := store.find_best(3, func(_data): return true)
	check(id != "" and best.get("run", {}).get("run_id") == id, "the new run wins over the old extreme copy")
	check(store.generation < 1000, "and the numbers stay low")
	for start in 2:
		service = _open(directory)
		check(service.load_profile() and service.checkpoint.get("run_id") == id and service.recovery_notice.is_empty(), "start %d: the copy in the backup is no news" % start)
		service.free()
	# The same for a run that an older build set aside by mistake.
	for known in [false, true]:
		var data := _data()
		var name := "run-quarantine.g%d.abcd" % (LIMIT - 1)
		if known:
			data["superseded"] = [name]
		_clear(directory)
		_put(directory, data)
		_put(directory, {"generation": LIMIT - 1, "reason": "already settled", "run": data.run}, name)
		service = _open(directory)
		check(service.load_profile() and service.has_checkpoint() == known, "a quarantine file counts only if the save did not come after it, %s" % known)
		service.free()
	# Numbers go on from there, they do not jump up and down.
	for number in [LIMIT - 2, LIMIT - 1]:
		_lay(directory, {"save": _pack(_idle()), "save.pending": _pack(_foreign(number))})
		for i in 3:
			service = _open(directory)
			service.load_profile()
			service.save_profile()
			service.free()
		for i in 5:
			service = _open(directory)
			service.load_profile()
			var before: int = service.store.generation
			service.save_profile()
			check(before < 1000 and service.store.generation == before + 1, "after %d, save %d has the next number" % [number, i])
			service.free()


# ---- designs and ore

func _ore(game) -> int:
	return game.field.run.materials.get("ore", 0)


func _buy(router: Node, design: String) -> void:
	var game = router.current
	game.get_node("Mobile").pause_game()
	game.inventory_ui.open()
	var smith = game.inventory_ui.get_node("Blacksmith")
	smith.open()
	var before := _ore(game)
	smith.rows[BUY[design]].pressed.emit()
	check(design in game.progression.discoveries and _ore(game) == before - SMITH_ORE, design + " is bought")
	smith.hide()
	game.inventory_ui.hide()
	game.get_node("Mobile")._switch(game.get_node("Mobile").Mode.PLAY)
	paused = false


func _designs(service: Service) -> Array:
	return service.profile.get("arsenal_discoveries", [])


# Ore and designs after a restart, as the player meets them. -1: no run.
func _forge(ore: int, designs: Array, label: String) -> void:
	for start in 2:
		var router = await _boot()
		check(_designs(router.saves) == designs, label + "start %d: designs are %s, not %s" % [start, designs, _designs(router.saves)])
		check(router.saves.has_checkpoint() == (ore >= 0), label + "start %d: run" % start)
		if router.saves.has_checkpoint():
			router._open_campaign(true)
			router.current.set_physics_process(false)
			check(_ore(router.current) == ore, label + "start %d: ore is %d, not %d" % [start, ore, _ore(router.current)])
			check(router.current.progression.discoveries == designs, label + "start %d: the run agrees" % start)
		_quit_game(router)


func _smith() -> void:
	if not _claim_home():
		return
	var bytes := FileAccess.get_file_as_bytes(LAST)
	# Bought in an unfinished room: ore and design come back together, each time.
	_lay(HOME, {"save": bytes})
	for design in ["halberd", "flail", "halberd"]:
		var router = await _boot()
		router._open_campaign(true)
		var game = router.current
		game.set_physics_process(false)
		check(_ore(game) == 7, "seven ore before buying " + design)
		_buy(router, design)
		await process_frame
		await process_frame
		for i in 2:
			root.propagate_notification(Node.NOTIFICATION_APPLICATION_PAUSED)
		# An ability is saved in the middle of a fight, without the rest.
		var ability: Dictionary = game.ability.serialize()
		check(router.saves.reserve_ability(ability), "an ability is saved after buying " + design)
		check(router.saves.save_profile(), "so is the profile")
		_quit_game(router)
		await _forge(7, [], "unfinished room, %s: " % design)
	# The run ends after buying: the ore is gone, so the design stays.
	for ending in ["victory", "death", "abandon"]:
		var router = await _resume({"save": bytes})
		_buy(router, "halberd")
		if ending == "victory":
			_win(router)
		elif ending == "death":
			router.current.hp = 0
			router.current._simulate(0.016)
		else:
			router.saves.clear_checkpoint()
		check(ending in router.saves.profile.settled.values(), ending + " after buying")
		_quit_game(router)
		await _forge(-1, ["halberd"], ending + ": ")
	# In a room that is cleared later, and in one that is cleared already.
	for cleared in [false, true]:
		var router = await _resume({"save": FileAccess.get_file_as_bytes(FIXTURES + "0.9.1-run.save")})
		_to_paying_room(router)
		var game = router.current
		if cleared:
			_win(router)
		else:
			# Ore picked up in this fight pays for a part of it.
			router.saves.checkpoint.economy.materials["ore"] = 2
			check(router.saves.save_profile(), "two ore at the door")
		game.field.run.materials["ore"] = 7
		_buy(router, "halberd")
		if not cleared:
			router.saves.save_profile()
			var service := _open(HOME)
			check(service.load_profile() and _designs(service).is_empty() and service.checkpoint.economy.materials.ore == 2, "nothing is saved in the fight")
			service.free()
			_win(router)
		await process_frame
		await process_frame
		check(_ore(game) == 2, "two ore left")
		_quit_game(router)
		await _forge(2, ["halberd"], "cleared %s: " % ("before" if cleared else "after"))
	# Continue in the same session undoes both as well.
	var router = await _resume({"save": bytes})
	_buy(router, "halberd")
	router.current.playing = false
	router.current._continue()
	check(router.current.playing and _ore(router.current) == 7 and router.current.progression.discoveries == [], "Continue returns the ore and takes the design")
	_buy(router, "flail")
	_win(router)
	check(_designs(router.saves) == ["flail"], "only the design that was paid for is saved")
	_quit_game(router)


func _smith_faults() -> void:
	if not _claim_home():
		return
	for fault in ["save.pending", "unverified save.pending", "save.bak", "rename"]:
		var router = await _resume({"save": FileAccess.get_file_as_bytes(LAST)}, ["none"])
		_buy(router, "halberd")
		router.saves.store.faults = [fault]
		_win(router)
		router.saves.store.faults = []
		_pause(router.saves)
		_quit_game(router)
		var service := _open(HOME)
		check(service.load_profile(), fault + ": loads")
		var over := not service.has_checkpoint()
		check(_designs(service) == (["halberd"] if over else []), fault + ": design and run agree")
		check(over or service.checkpoint.economy.materials.ore == 7, fault + ": and the ore")
		service.free()


# ---- listeners

func _listeners() -> void:
	# A listener that saves as soon as the ledger changes or a warning comes.
	for fault in ["none", "save.pending", "save.bak", "kept"]:
		for outcome in ["victory", "death"]:
			for hook in [false, true]:
				var directory := _fresh()
				_put(directory, _data(2 if fault == "kept" else 3))
				var service := _open(directory)
				service.store = FaultyStore.new(directory)
				service.load_profile()
				var id: String = service.checkpoint.run_id
				var label := "%s, %s fails, hook %s: " % [outcome, fault, hook]
				var calls := [0]
				var save := func(_text = ""):
					calls[0] += 1
					if calls[0] < 6:
						service.save_profile()
				service.progression.changed.connect(save)
				service.warning.connect(save)
				service.store.faults = [_staged_name(service) if fault == "kept" else fault]
				if hook:
					service.settle(id, outcome, 3, func(): service.progression.grant_reward(id, "extra", 4))
				else:
					service.settle(id, outcome, 3)
				service.store.faults = []
				calls[0] = mini(calls[0], 1)
				var waiting := []
				service.progression.changed.connect(func(): waiting.append(service.settlement_pending()))
				service.save_profile()
				check(not true in waiting, label + "nobody hears of a balance before the ending is done")
				var paid := 7 if hook else 3
				var over: bool = fault != "save.pending"
				check(calls[0] > 0, label + "the listener was called")
				if over:
					check(service.profile.settled.get(id) == outcome and service.progression.balance() == 193 + paid, label + "ended")
				service.free()
				service = _open(directory)
				service.load_profile()
				check(service.has_checkpoint() != over, label + "restart: run")
				_whole(service, label + "restart: ", 193 + (paid if over else 0))
				var stats: Dictionary = service.profile.statistics
				check(stats.completed_runs == int(over and outcome == "victory") and stats.deaths == int(over and outcome == "death"), label + "counted once, not %d and %d" % [stats.completed_runs, stats.deaths])
				service.free()
	# Warned that the backup failed, without a ledger that holds warnings back.
	for what in ["settle", "start"]:
		var directory := _fresh()
		_put(directory, _data() if what == "settle" else _idle())
		var service := _open(directory)
		service.progression = null
		service.store = FaultyStore.new(directory)
		service.load_profile()
		var calls := [0]
		service.warning.connect(func(_text):
			calls[0] += 1
			if calls[0] < 6:
				service.save_profile())
		service.store.faults = ["save.bak"]
		var id: String = service.checkpoint.get("run_id", "")
		if what == "settle":
			service.settle(id, "victory", 0)
		else:
			id = _start(service)
		check(calls[0] > 0, what + ": the listener was warned")
		service.free()
		service = _open(directory)
		service.load_profile()
		if what == "settle":
			check(service.profile.settled.get(id) == "victory" and service.profile.statistics.completed_runs == 1, "a warned listener counts no run twice")
		else:
			check(service.checkpoint.get("run_id") == id, "a warned listener does not save over the new run")
		service.free()
	# One that saves when it is warned, while a room reward is refused.
	if not _claim_home():
		return
	var router = await _resume({"save": FileAccess.get_file_as_bytes(FIXTURES + "0.9.1-run.save")})
	_to_paying_room(router)
	var before: Dictionary = router.account.export_state()
	router.saves.warning.connect(func(_text):
		router.saves.run_stats.deaths = 0
		router.saves.save_profile())
	router.saves.run_stats.deaths = -1
	_win(router)
	var service := _open(HOME)
	check(service.load_profile() and service.progression.export_state() == before and not service.checkpoint.cleared, "a warned listener saves no reward without its room")
	service.free()
	_quit_game(router)


func _to_paying_room(router: Node) -> void:
	var game = router.current
	for step in 60:
		if game.campaign.room().encounter_type in ["boss", "elite"] and not game.cleared():
			return
		_win(router)
		game.hp = 90
		game._travel(game.campaign.routes().back())
	check(false, "found a room that pays")


func _signals() -> void:
	if not _claim_home():
		return
	var router = await _resume({"save": FileAccess.get_file_as_bytes(FIXTURES + "0.9.1-run.save")})
	_to_paying_room(router)
	var game = router.current
	var balance: int = router.account.balance()
	var seen := []
	router.account.changed.connect(func(): seen.append(router.account.balance()))
	# Refused before the disk, and by the disk.
	router.saves.run_stats.deaths = -1
	_win(router)
	game._travel(game.campaign.routes().back())
	router.saves.run_stats.deaths = 0
	check(not router.saves.checkpoint.cleared and seen.is_empty(), "a refused checkpoint tells nobody of a reward, not %s" % [seen])
	router.saves.store._staged["save.test.g1.0"] = [var_to_bytes({"generation": 1}), 1]
	var wall := HOME.path_join("save.test.g1.0")
	DirAccess.make_dir_absolute(wall)
	game._simulate(0.016)
	check(not router.saves.checkpoint.cleared and seen.is_empty(), "nor does a blocked one, not %s" % [seen])
	_unblock(wall)
	paused = false
	game._simulate(0.016)
	check(router.saves.checkpoint.cleared and router.account.balance() > balance and seen == [router.account.balance()], "a saved one tells once, not %s" % [seen])
	_quit_game(router)


# ---- answers

func _unknown() -> void:
	for blind in [false, true]:
		for what in ["claim", "settle", "save"]:
			var directory := _fresh()
			_put(directory, _data())
			_put(directory, _data(), "save.bak")
			var service := _open(directory)
			service.store = BlindStore.new(directory) if blind else FaultyStore.new(directory)
			service.load_profile()
			var id: String = service.checkpoint.run_id
			if blind:
				service.store.blind = true
			else:
				service.store.faults = ["unverified save.pending", "discard"]
			var label := "%s, %s: " % [what, "unreadable" if blind else "unverified"]
			check(not _act(service, what, id) and service.store.outcome == 2, label + "the answer is unknown")
			for i in 2:
				_pause(service)
				service.save_profile()
				service.claim_reward(id, "next", 5)
				service.clear_checkpoint()
				check(service.store.outcome == 2, label + "and stays unknown")
			if what == "settle":
				check("could not be confirmed" in service.settlement_notice(), label + "the player is told so")
			if blind:
				service.store.blind = false
			else:
				service.store.faults = []
			check(service.load_profile() and _is_new(service, what, id), label + "a reload finds it")
			check(service.save_profile() and service.store.outcome == 0, label + "and the next answer is certain")
			_whole(service, label, 196 if what != "save" else 193)
			service.free()


func _victory_receipts() -> void:
	# claim_reward could use the name of an ending before. That ended nothing.
	for event in ["victory", "death", "abandon"]:
		var data := _data()
		var id: String = data.run.run_id
		data.profile.claims[id + "/" + event] = true
		data.profile.progression.claims.get_or_add(id, {})[event] = 3
		data.profile.progression.balance += 3
		data.profile.ash_shards += 3
		var directory := _fresh()
		_put(directory, data)
		for start in 2:
			var service := _open(directory)
			check(service.load_profile() and service.has_checkpoint() and service.profile.statistics.completed_runs == 0, "a reward called %s does not end the run" % event)
			check(service.save_profile(), "and it is saved")
			service.free()
		# Nor does it in a newer copy that is refused.
		var bad := _newer(data)
		bad.profile.progression.version = 99
		_lay(directory, {"save": _pack(bad), "save.bak": _pack(data)})
		var service := _open(directory)
		check(service.load_profile() and service.has_checkpoint(), "nor in a newer copy, " + event)
		# It can still end, and that name is not paid twice.
		check(service.settle(id, event, 0 if event == "abandon" else 10), "%s can be settled" % event)
		service.free()
		service = _open(directory)
		check(service.load_profile() and not service.has_checkpoint() and service.profile.settled.get(id) == event, "and is over, " + event)
		_whole(service, event + ": ", 196)
		service.free()
	# A victory the campaign paid has no such receipt. It is still completed.
	var data := _data()
	data.profile.progression.claims.get_or_add(data.run.run_id, {})["victory"] = 10
	data.profile.progression.balance += 10
	data.profile.ash_shards += 10
	var directory := _fresh()
	_put(directory, data)
	for start in 2:
		var service := _open(directory)
		check(service.load_profile() and not service.has_checkpoint() and service.profile.statistics.completed_runs == 1, "a paid victory is completed")
		_whole(service, "paid victory: ", 203)
		service.free()


func _rosters() -> void:
	var good := _data()
	good.profile.characters.unlocked.append("old_hero")
	var shapes := {
		"dictionary": {"vanguard": true, "shade": true, "old_hero": true},
		"text": "old_hero", "nothing": null, "numbers": [1, 2, 3],
		"names": [&"vanguard", &"shade", &"old_hero"], "nested": [["vanguard", "shade", "old_hero"]],
	}
	for what in shapes:
		var bad := _newer(good)
		bad.profile.characters.unlocked = shapes[what]
		var directory := _fresh()
		_lay(directory, {"save": _pack(bad), "save.bak": _pack(good)})
		for start in 2:
			var service := _open(directory)
			check(service.load_profile() and service.save_profile(), what + ": loads")
			check(service.profile.characters.unlocked == good.profile.characters.unlocked, what + ": nobody is lost")
			check(_pack(bad) in _bytes(directory).values(), what + ": the damaged copy is kept")
			service.free()
		# Alone it opens, and the original is kept.
		if what in ["dictionary", "text", "nothing"]:
			_lay(directory, {"save": _pack(bad)})
			var service := _open(directory)
			check(service.load_profile() and service.save_profile() and _pack(bad) in _bytes(directory).values(), what + ", alone: the original is kept")
			service.free()
