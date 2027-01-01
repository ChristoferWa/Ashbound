extends "res://persistence/test_continuity.gd"

# A file that cannot be read now may be fine in a moment. Nothing may be decided
# from that, nothing may replace it, and the player gets on when it is back. Calls
# nothing that the code before the correction lacks, so it also runs there.
# The cases with real file permissions need a user that is bound by them: as root
# they print SKIPPED.

const INT64_MAX := 9223372036854775807
const START_AGAIN := "could not be read right now"


# Denies reading. Every look at a file counts as one attempt.
class DeniedStore extends "res://persistence/store.gd":
	var deny := Callable()
	var garble := Callable() # Looks that come back with wrong bytes.
	var looks := {}

	func _body(path: String) -> PackedByteArray:
		var name := path.get_file()
		looks[name] = looks.get(name, 0) + 1
		if garble.is_valid() and garble.call(name, looks[name]):
			set("_state", 1) # DAMAGED. Older code has no such thing.
			return PackedByteArray()
		return PackedByteArray() if deny.is_valid() and deny.call(name, looks[name]) else super._body(path)


# Stops at a write, and cannot read one kind of file.
class HiddenCutStore extends CutStore:
	var hidden := ""

	func _body(path: String) -> PackedByteArray:
		return PackedByteArray() if hidden != "" and path.get_file().begins_with(hidden) else super._body(path)


# Services that call back while they are being used.
class NosyAccount extends "res://progression/service.gd":
	var call_back := Callable()
	var busy := false

	func _nose() -> void:
		if call_back.is_valid() and not busy:
			busy = true
			call_back.call()
			busy = false

	func can_restore_profile(data: Dictionary) -> bool:
		_nose()
		return super.can_restore_profile(data)

	func restore_profile(data: Dictionary) -> bool:
		_nose()
		var ok := super.restore_profile(data)
		_nose()
		return ok

	func serialize_profile() -> Dictionary:
		_nose()
		return super.serialize_profile()


# Remembers every commit that had a payment without its receipt, or the reverse.
class AuditStore extends "res://persistence/store.gd":
	var halves := 0
	var without_run := 0

	func commit(data: Dictionary) -> bool:
		without_run += int(data.run.is_empty())
		if not data.run.is_empty():
			var paid: bool = data.profile.progression.claims.get(data.run.run_id, {}).has("nosy")
			halves += int(paid != data.profile.claims.has(data.run.run_id + "/nosy"))
		return super.commit(data)


class NosyRelics extends "res://relics/service.gd":
	var call_back := Callable()
	var busy := false

	func can_restore_run(data) -> bool:
		if call_back.is_valid() and not busy:
			busy = true
			call_back.call()
			busy = false
		return super.can_restore_run(data)


func _run() -> void:
	var only := OS.get_cmdline_user_args()
	var cases := {"copies": _copies, "states": _states, "evidence_files": _evidence_files, "evidence_stops": _evidence_stops,
		"without_run": _without_run, "answers": _answers, "listening": _listening, "callbacks": _callbacks,
		"permissions": _permissions, "game": _game}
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
	print("Save reading checks: ", checks, ", failures: ", failures)
	quit(int(failures > 0))


# ---- helpers

# The same game after a victory that paid 3.
func _won(data: Dictionary) -> Dictionary:
	var directory := _fresh()
	_put(directory, data)
	var service := _open(directory)
	service.load_profile()
	check(service.settle(data.run.run_id, "victory", 3), "setup: a victory")
	service.free()
	var won := _load(directory)
	won.generation = data.generation + 1
	return won


func _denied(directory: String, deny: Callable) -> Service:
	var service := _open(directory)
	service.store = DeniedStore.new(directory)
	service.store.deny = deny
	return service


# Everything a player or the system can do after a load, whatever it answered.
func _poke(service: Service, id: String) -> void:
	_pause(service)
	service.save_profile()
	service.claim_reward(id, "poke", 5)
	service.select_character("shade")
	service.settle(id, "death", 1)
	service.clear_checkpoint()
	service.finish_quarantine()
	_pause(service)


func _unsure(service: Service) -> bool:
	return service.store.get("uncertain") == true and START_AGAIN in service.store.message


# ---- the three copies

func _copies() -> void:
	var modes := {
		"always": func(_look): return true,
		"first look": func(look): return look == 1,
		"two looks": func(look): return look <= 2,
		"all but the first look": func(look): return look > 1,
		"every other look": func(look): return look % 2 == 0,
	}
	for number in [36, LIMIT - 3, LIMIT - 2, INT64_MAX - 1]:
		var old := _data()
		old.generation = number
		var new := _won(old)
		var id: String = old.run.run_id
		for newest in NAMES:
			for others in ["older", "missing", "damaged"]:
				var files := {newest: _pack(new)}
				for name in NAMES:
					if name != newest and others != "missing":
						files[name] = _pack(old) if others == "older" else _pack(old).slice(0, 900)
				for hidden in NAMES:
					for mode in modes:
						if others != "older" and mode not in ["always", "first look"]:
							continue
						for back in ["before the pause", "after the pause", "before a second load"]:
							var label := "%d, newest is %s, others %s, %s hidden %s, back %s: " % [number, newest, others, hidden, mode, back]
							var directory := _fresh()
							_lay(directory, files)
							var service := _denied(directory, func(name, look): return name == hidden and modes[mode].call(look))
							var loaded := service.load_profile()
							check(loaded or mode not in ["first look", "two looks"], label + "a short hiccup is not noticed")
							if loaded:
								check(service.profile.settled.get(id) == "victory" and not service.has_checkpoint(), label + "only the victory may be loaded")
							elif "repair backup" in service.store.message:
								# All was read. Only the new backup could not be verified.
								check(files[newest] in _bytes(directory).values(), label + "the victory is still on disk")
							else:
								check(_bytes(directory) == files, label + "nothing was touched")
								check(_unsure(service) and not service.has_checkpoint(), label + "the player is told to try again")
							if back != "after the pause":
								service.store.deny = Callable()
							if back == "before a second load":
								check(service.load_profile(), label + "the same session goes on")
							_poke(service, id)
							if not loaded and _unsure(service):
								check(_bytes(directory) == files, label + "nothing was touched later")
							service.free()
							for start in 3:
								service = _open(directory)
								check(service.load_profile() and service.profile.settled.get(id) == "victory" and not service.has_checkpoint(), label + "start %d: the victory is there" % start)
								_whole(service, label, 196)
								check(service.profile.statistics.completed_runs == 1, label + "counted once")
								check(service.save_profile(), label + "saves")
								service.free()
							_clear(directory)
							DirAccess.remove_absolute(directory)


# Missing, damaged, unreadable and intact are four different answers.
func _states() -> void:
	# A new player.
	var directory := _fresh()
	DirAccess.remove_absolute(directory)
	var service := _open(directory)
	check(service.load_profile() and not service.has_checkpoint() and service.store.message.is_empty(), "a new player starts")
	var id := _start(service)
	check(id != "", "and plays")
	service.free()
	service = _open(directory)
	check(service.load_profile() and service.checkpoint.get("run_id") == id, "and comes back")
	service.free()
	# The folder cannot be made for a while.
	var parent := _fresh()
	_write(parent.path_join("x"), PackedByteArray([1]))
	service = _open(parent.path_join("x/save"))
	check(not service.load_profile() and service.store.get("uncertain") == true, "no folder: not loaded, try again")
	DirAccess.remove_absolute(parent.path_join("x"))
	check(service.load_profile() and _start(service) != "", "and then it works")
	service.free()
	_clear(parent.path_join("x/save"))
	DirAccess.remove_absolute(parent.path_join("x/save"))
	DirAccess.remove_absolute(parent.path_join("x"))
	# Damage that is really there never locks a player with another copy out.
	var old := _data()
	var whole := _pack(_newer(old, 1))
	var flipped := whole.duplicate()
	flipped[flipped.size() / 2] ^= 255
	var junk := var_to_bytes(["not", "a save"])
	var damage := {"empty": PackedByteArray(), "one byte": whole.slice(0, 1), "only a digest": whole.slice(0, 32),
		"cut": whole.slice(0, -1), "flipped": flipped, "no save": Store._digest(junk) + junk}
	for what in damage:
		for name in NAMES:
			var files := {"save": _pack(old), "save.pending": _pack(old), "save.bak": _pack(old)}
			files[name] = damage[what]
			_lay(directory, files)
			for start in 2:
				service = _open(directory)
				check(service.load_profile() and service.checkpoint.get("run_id") == old.run.run_id and service.save_profile(), "%s %s: the game goes on" % [what, name])
				_whole(service, what + " " + name + ": ")
				service.free()
		_lay(directory, {"save": damage[what], "save.bak": damage[what]})
		service = _open(directory)
		check(not service.load_profile() and "No valid save copy" in service.store.message, what + ", no other copy: refused as before")
		_poke(service, old.run.run_id)
		check(FileAccess.get_file_as_bytes(directory.path_join("save")) == damage[what], what + ", no other copy: kept")
		service.free()
	# A folder in the place of a file is no save.
	_lay(directory, {"save": _pack(old)})
	DirAccess.make_dir_absolute(directory.path_join("save.pending"))
	service = _open(directory)
	check(service.load_profile() and service.has_checkpoint(), "a folder called save.pending hides nothing")
	service.free()
	_unblock(directory.path_join("save.pending"))
	# A file that is longer than it says was not read to its end.
	if OS.execute("ln", ["-s", "/proc/self/status", ProjectSettings.globalize_path(directory.path_join("save.pending"))]) == 0 and FileAccess.file_exists(directory.path_join("save.pending")):
		service = _open(directory)
		check(not service.load_profile() and _unsure(service), "a file that was not read to its end is not damaged")
		service.free()
		DirAccess.remove_absolute(directory.path_join("save.pending"))
	else:
		print("SKIPPED: a file longer than its length")
	# The folder has it, but it is not there when it is opened.
	if OS.execute("ln", ["-s", "/nowhere/at/all", ProjectSettings.globalize_path(directory.path_join("save.pending"))]) == 0:
		service = _open(directory)
		check(not service.load_profile() and _unsure(service), "a file that only the folder knows is not missing")
		service.free()
		DirAccess.remove_absolute(directory.path_join("save.pending"))
	# Nothing at all can be read: that is no new player.
	_lay(directory, {"save": _pack(old)})
	service = _denied(directory, func(_name, _look): return true)
	check(not service.load_profile() and _unsure(service) and _start(service) == "", "unreadable is not new")
	_poke(service, old.run.run_id)
	check(_bytes(directory) == {"save": _pack(old)}, "and nothing is written")
	service.free()


# ---- kept files

func _kept(number: int, prefix: String, id: String, how := "") -> Array:
	var data := _data()
	data.generation = number
	var body: PackedByteArray
	if prefix == "run-quarantine":
		body = var_to_bytes({"generation": number, "version": 3, "reason": "already settled", "run": data.run})
	else:
		data.profile.progression.version = 99
		if how == "":
			data.profile.settled[id] = "victory"
		data.run = {} if how == "" else _foreign(number).run
		if how == "other run":
			data.run.run_id = "f".repeat(32)
		body = var_to_bytes(data)
	return [Store._kept_name(prefix, body, number), Store._digest(body) + body]


func _evidence_files() -> void:
	var good := _data()
	var id: String = good.run.run_id
	for number in [36, 41, LIMIT - 2, LIMIT - 1, LIMIT, INT64_MAX]:
		for prefix in ["save.refused", "run-quarantine"]:
			var row := _kept(number, prefix, id)
			for looks in [1, 2, 1000]:
				for back in ["before the pause", "after the pause", "never in this session"]:
					var label := "%s.g%d, %d looks denied, back %s: " % [prefix, number, looks, back]
					var directory := _fresh()
					_lay(directory, {"save": _pack(good), "save.bak": _pack(good), row[0]: row[1]})
					var before := _bytes(directory)
					# Three times in a row, so the numbers would pass the file.
					for start in 3:
						var service := _denied(directory, func(name, look): return name == row[0] and look <= looks)
						var loaded := service.load_profile()
						check(not service.has_checkpoint(), label + "the run does not come back")
						if not loaded:
							check(_unsure(service), label + "try again")
						if back == "before the pause":
							service.store.deny = Callable()
						_poke(service, id)
						if not loaded and back == "after the pause":
							service.store.deny = Callable()
							check(_bytes(directory) == before, label + "nothing was touched")
							check(service.load_profile() and not service.has_checkpoint(), label + "the second load knows")
						service.free()
						for name in ["save", "save.bak"]:
							check(not row[0] in _load(directory, name).get("superseded", []) or _load(directory, name).run.is_empty(), label + "not called history while the run is there")
					for start in 3:
						var service := _open(directory)
						check(service.load_profile() and not service.has_checkpoint(), label + "restart %d: still over" % start)
						check(not service.settle(id, "victory", 3), label + "and not paid")
						_whole(service, label)
						check(service.save_profile(), label + "saves")
						service.free()
					check(_bytes(directory).get(row[0]) == row[1], label + "the file is kept")
	# Damaged for sure: it proves nothing and stops nobody.
	for prefix in ["save.refused", "run-quarantine"]:
		for number in [41, LIMIT - 1, INT64_MAX]:
			var row := _kept(number, prefix, id)
			var directory := _fresh()
			_lay(directory, {"save": _pack(good), row[0]: row[1].slice(0, 700)})
			for start in 3:
				var service := _open(directory)
				check(service.load_profile() and service.checkpoint.get("run_id") == id and service.save_profile(), "damaged %s.g%d: the run goes on" % [prefix, number])
				service.free()
			check(_bytes(directory).get(row[0]) == row[1].slice(0, 700), "damaged %s.g%d: and the file is kept" % [prefix, number])
	# A kept file of the same name that cannot be read is not written over.
	for number in [41, INT64_MAX]:
		var row := _kept(number, "save.refused", id)
		var directory := _fresh()
		var files := {"save": _pack(good), "save.bak": row[1], row[0]: PackedByteArray([1, 2, 3])}
		_lay(directory, files)
		var service := _denied(directory, func(name, _look): return name == row[0])
		service.load_profile()
		_poke(service, id)
		check(_bytes(directory) == files, "%d: nothing is written over a file nobody can read" % number)
		service.store.deny = Callable()
		check(service.load_profile() and not service.has_checkpoint() and _bytes(directory)[row[0]] == row[1], "%d: then it is repaired, and the run is over" % number)
		service.free()
	# History for sure: whether it can be read does not matter any more.
	for number in [41, LIMIT - 2, LIMIT - 1, INT64_MAX]:
		var directory := _fresh()
		_lay(directory, {"save": _pack(_idle()), "save.pending": _pack(_foreign(number))})
		var service := _open(directory)
		service.load_profile()
		var run := _start(service)
		service.free()
		for start in 3:
			service = _denied(directory, func(name, _look): return name.begins_with("save.refused"))
			check(service.load_profile() and run != "" and service.checkpoint.get("run_id") == run and service.save_profile(), "history %d: an unreadable old copy stops nobody" % number)
			service.free()


# The evidence starts in a copy. Stopped at every write on its way to a kept file,
# then hidden in every place for a while, and back before the pause.
func _evidence_stops() -> void:
	for pair in [[36, 41], [36, LIMIT - 1], [36, INT64_MAX], [LIMIT - 3, LIMIT - 1], [LIMIT - 2, INT64_MAX]]:
		for cut in [-1, 33, ALL]:
			var stop := 0
			while true:
				var died := false
				for hidden in ["save.pending", "save.bak", "save.refused", "run-quarantine"]:
					var good := _data()
					good.generation = pair[0]
					var id: String = good.run.run_id
					var bad := _foreign(pair[1])
					bad.profile.settled[id] = "victory"
					bad.run = {}
					var directory := _fresh()
					_lay(directory, {"save": _pack(good), "save.bak": _pack(bad)})
					var service := _open(directory)
					service.store = CutStore.new(directory)
					service.store.stop_at = stop
					service.store.cut = cut
					service.load_profile()
					service.save_profile()
					died = service.store.dead
					service.free()
					var label := "%s, stop %d after %d, %s hidden: " % [pair, stop, cut, hidden]
					service = _denied(directory, func(name, _look): return name.begins_with(hidden))
					service.load_profile()
					check(not service.has_checkpoint(), label + "not back while it is hidden")
					service.store.deny = Callable()
					_poke(service, id)
					service.free()
					for start in 3:
						service = _open(directory)
						check(service.load_profile() and not service.has_checkpoint(), label + "start %d: not back" % start)
						check(not service.settle(id, "victory", 3), label + "not paid")
						_whole(service, label)
						service.save_profile()
						service.free()
				stop += 1
				if not died:
					break


# Nothing depends on a hidden kept file when there is no run. The player goes on,
# new runs stay, and the file is never called history before it has been read.
func _without_run() -> void:
	for number in [41, LIMIT - 2, LIMIT - 1, LIMIT, INT64_MAX]:
		for what in ["save.refused", "run-quarantine"]:
			for seen_again in [1, 2, 5, 100]:
				var row := _kept(number, what, "", "other run")
				var directory := _fresh()
				_lay(directory, {"save": _pack(_idle()), "save.bak": _pack(_idle()), row[0]: row[1]})
				var label := "%s.g%d, readable from session %d: " % [what, number, seen_again]
				var balance := 193
				var session := 0
				for cycle in 3:
					var id := ""
					for step in ["start", "play", "end"]:
						var hidden: bool = session < seen_again
						var service := _denied(directory, func(name, _look): return hidden and name == row[0])
						check(service.load_profile(), label + "run %d, %s: loads" % [cycle, step])
						if step == "start":
							id = _start(service)
							check(id != "", label + "starts")
						else:
							check(service.checkpoint.get("run_id") == id, label + "run %d is there to %s" % [cycle, step])
							check(service.save_profile(), label + "saves")
						if step == "end":
							check(service.settle(id, "victory", 3), label + "ends")
							balance += 3
						_whole(service, label, balance)
						service.free()
						if hidden:
							check(not row[0] in _load(directory).get("superseded", []), label + "unread is not history")
						else:
							check(not row[0] in _load(directory).get("unread", []), label + "read is not unread")
						check(session < 3 or _load(directory).generation < 1000, label + "the numbers stay low")
						session += 1
				check(_files(directory, "run-quarantine").size() == int(what == "run-quarantine"), label + "no run was set aside")
				check(_bytes(directory).get(row[0]) == row[1], label + "the file is kept")
	# A run that says itself that it is newer, renumbered and stopped at every write.
	for what in ["save.refused", "run-quarantine"]:
		for key in ["superseded", "unread"]:
			for stop in 8:
				for hidden in [false, true]:
					var row := _kept(INT64_MAX, what, "", "other run")
					var data := _data()
					data.generation = LIMIT - 1
					data[key] = [row[0]]
					var directory := _fresh()
					_lay(directory, {"save": _pack(data), row[0]: row[1]})
					var service := _open(directory)
					service.store = HiddenCutStore.new(directory)
					service.store.hidden = what if hidden else ""
					service.store.stop_at = stop
					service.load_profile()
					service.save_profile()
					service.free()
					for start in 3:
						service = _denied(directory, func(name, _look): return hidden and name == row[0])
						check(service.load_profile() and service.checkpoint.get("run_id") == data.run.run_id and service.save_profile(),
							"%s in %s, stop %d, hidden %s, start %d: the run is there" % [what, key, stop, hidden, start])
						service.free()
	# The same bytes in the backup, as after a mirror that failed.
	for what in ["superseded", "unread"]:
		var row := _kept(LIMIT - 1, "save.refused", "", "other run")
		var data := _data()
		data[what] = [row[0]]
		var directory := _fresh()
		_lay(directory, {"save": _pack(data), "save.bak": row[1]})
		for start in 2:
			var service := _open(directory)
			check(service.load_profile() and service.checkpoint.get("run_id") == data.run.run_id, "%s copy in the backup, start %d: the run is there" % [what, start])
			service.free()
	# Loading again and again adds no files.
	var directory := _fresh()
	var row := _kept(INT64_MAX, "save.refused", "", "other run")
	_lay(directory, {"save": _pack(_idle()), "save.pending": _pack(_foreign(LIMIT - 1)), row[0]: row[1]})
	var counts := []
	for start in 20:
		var service := _denied(directory, func(name, _look): return start % 3 != 0 and name == row[0])
		service.load_profile()
		_pause(service)
		service.free()
		counts.append(DirAccess.get_files_at(directory).size())
	check(counts.slice(2).max() == counts[2] and counts[2] <= 4, "twenty starts keep no more files: %s" % [counts])


# ---- answers

func _answers() -> void:
	# An unknown result stays unknown while the journal cannot be read.
	for what in ["claim", "settle", "save"]:
		var directory := _fresh()
		_put(directory, _data())
		_put(directory, _data(), "save.bak")
		var service := _denied(directory, Callable())
		service.load_profile()
		var id: String = service.checkpoint.run_id
		service.store.deny = func(name, _look): return name == "save.pending"
		check(not _act(service, what, id) and service.store.outcome == 2, what + ": unknown")
		if FileAccess.file_exists(directory.path_join("save.pending")):
			check(false, what + ": an unreadable journal can still be removed")
		for i in 3:
			check(not service.load_profile() and service.store.outcome == 2, what + ": a load that failed decides nothing")
			_poke(service, id)
			check(service.store.outcome == 2, what + ": still unknown")
		service.store.deny = Callable()
		check(service.load_profile() and service.save_profile() and service.store.outcome == 0, what + ": certain again")
		service.free()
	# Wrong bytes once are no damage.
	for name in NAMES:
		var old := _data()
		var files := {"save": _pack(old), "save.pending": _pack(old), "save.bak": _pack(old)}
		files[name] = _pack(_won(old))
		var directory := _fresh()
		_lay(directory, files)
		var service := _denied(directory, Callable())
		service.store.garble = func(file, look): return file == name and look == 1
		check(service.load_profile() and service.profile.settled.get(old.run.run_id) == "victory", name + " read wrongly once: the victory is found")
		service.free()
	# One look at a save is enough to judge it twice, also to repair it.
	var lost := _data()
	lost.profile.relics.owned.erase("echo_blade")
	lost.profile.relics.loadout.erase("echo_blade")
	var place := _fresh()
	_put(place, lost)
	var repaired := _denied(place, func(name, look): return name == "save" and look > 1)
	check(repaired.load_profile() and repaired.relics.owns("echo_blade"), "repaired from what was seen")
	repaired.free()
	# The victory that only the journal has, and everything between two looks at it.
	for look in range(1, 12):
		var old := _data()
		var new := _won(old)
		var directory := _fresh()
		var files := {"save": _pack(old), "save.bak": _pack(old), "save.pending": _pack(new)}
		_lay(directory, files)
		var service := _denied(directory, func(name, now): return name == "save.pending" and now != look)
		service.load_profile()
		service.store.deny = Callable()
		_poke(service, old.run.run_id)
		service.free()
		service = _open(directory)
		check(service.load_profile() and not service.has_checkpoint(), "readable only at look %d: the victory stays" % look)
		_whole(service, "readable only at look %d: " % look, 196)
		service.free()


# ---- listeners during a load

func _listening() -> void:
	var good := _data()
	var bad := _newer(good)
	bad.profile.progression.version = 99
	var broken := _data()
	_bad_seed(broken)
	var layouts := {
		"recovery": {"save": _pack(good), "save.pending": _pack(bad)},
		"ordinary": {"save": _pack(good)},
		"old format": {"save": _pack(_data(2))},
		"backup": {"save.bak": _pack(good)},
		"broken run": {"save": _pack(broken)},
	}
	var actions := {
		"save": func(s): s.save_profile(),
		"load": func(s): s.load_profile(),
		"pause": func(s): _pause(s),
		"character": func(s): s.select_character("vanguard"),
		"retry": func(s): s.finish_quarantine(),
	}
	for layout in layouts:
		for source in ["warning", "changed", "quarantine_finished"]:
			for action in actions:
				var directory := _fresh()
				_lay(directory, layouts[layout])
				var label := "%s, %s calls %s: " % [layout, source, action]
				var service := _open(directory)
				var run = {} if layout == "broken run" else good.run
				var seen := []
				var calls := [0]
				var listener := func(_text = ""):
					seen.append([service.checkpoint.get("run_id") == run.get("run_id"), service.progression.balance() == 193, service.profile.get("ash_shards") == 193])
					calls[0] += 1
					if calls[0] < 5:
						actions[action].call(service)
				(service.progression.changed if source == "changed" else service.get(source)).connect(listener)
				check(service.load_profile(), label + "loads")
				check(seen.all(func(row): return not false in row), label + "nobody sees half an account: %s" % [seen])
				check(service.checkpoint.get("run_id") == run.get("run_id"), label + "the run is there")
				service.free()
				for start in 2:
					service = _open(directory)
					check(service.load_profile() and service.checkpoint.get("run_id") == run.get("run_id"), label + "restart %d: the run is there" % start)
					_whole(service, label)
					service.free()
	# A load that fails tells its reason, and leaves the account in play alone.
	var directory := _fresh()
	_put(directory, good)
	var service := _denied(directory, Callable())
	check(service.load_profile(), "a session")
	var state: Dictionary = service.progression.export_state()
	var owned: Dictionary = service.relics.serialize_profile()
	var told := []
	service.progression.changed.connect(func(): told.append("changed"))
	service.warning.connect(func(text):
		told.append(text)
		service.save_profile()
		service.load_profile())
	service.store.deny = func(name, _look): return name == "save"
	check(not service.load_profile() and told.size() == 1 and START_AGAIN in told[0], "a failed load says why, once: %s" % [told])
	check(service.progression.export_state() == state and service.relics.serialize_profile() == owned and not service.has_checkpoint(), "and changes no service")
	service.store.deny = Callable()
	check(service.load_profile() and service.checkpoint.get("run_id") == good.run.run_id, "and works later")
	service.free()


# The same from inside a service.
func _callbacks() -> void:
	var good := _data()
	var bad := _newer(good)
	bad.profile.progression.version = 99
	var won := _data()
	won.profile.progression.claims.get_or_add(won.run.run_id, {})["victory"] = 10
	won.profile.progression.balance += 10
	won.profile.ash_shards += 10
	var broken := _data()
	_bad_seed(broken)
	var layouts := {"recovery": [{"save": _pack(good), "save.pending": _pack(bad)}, true, 193], "ordinary": [{"save": _pack(good)}, true, 193],
		"old format": [{"save": _pack(_data(2))}, true, 193], "won and paid": [{"save": _pack(won)}, false, 203], "broken run": [{"save": _pack(broken)}, false, 193]}
	for layout in layouts:
		for action in ["save", "load", "pause"]:
			var directory := _fresh()
			_lay(directory, layouts[layout][0])
			var label := "%s, a service calls %s: " % [layout, action]
			var service := _open(directory)
			service.store = AuditStore.new(directory)
			service.progression = NosyAccount.new()
			service.progression.call_back = func():
				if action == "save":
					service.save_profile()
				elif action == "load":
					service.load_profile()
				else:
					_pause(service)
			service.relics = NosyRelics.new()
			service.relics.call_back = service.progression.call_back
			for again in 2:
				check(service.load_profile() and service.has_checkpoint() == layouts[layout][1], label + "loads")
				check(service.save_profile(), label + "saves")
			check(not layouts[layout][1] or service.store.without_run == 0, label + "no save without the run")
			# A payment is one commit, and has all of it or nothing.
			var balance: int = layouts[layout][2]
			if service.has_checkpoint():
				check(service.claim_reward(service.checkpoint.run_id, "nosy", 5), label + "a reward is paid")
				check(service.store.halves == 0, label + "never without its receipt")
				balance += 5
			service.progression.call_back = Callable()
			service.relics.call_back = Callable()
			service.free()
			service = _open(directory)
			check(service.load_profile() and service.has_checkpoint() == layouts[layout][1], label + "restart")
			_whole(service, label, balance)
			check(service.profile.statistics.completed_runs == int(layout == "won and paid"), label + "counted once")
			service.free()


# ---- with the permissions of the system, through the release

func _chmod(path: String, mode: String) -> void:
	check(OS.execute("chmod", [mode, ProjectSettings.globalize_path(path)]) == 0, "chmod " + mode)


# False for root, who may read everything.
func _bound() -> bool:
	var directory := _fresh()
	_write(directory.path_join("x"), PackedByteArray([1]))
	if OS.execute("chmod", ["000", ProjectSettings.globalize_path(directory.path_join("x"))]) != 0:
		return false
	return FileAccess.open(directory.path_join("x"), FileAccess.READ) == null


func _permissions() -> void:
	if not _bound():
		print("SKIPPED: file permissions do not bind this user")
		return
	# Folders: cannot be listed, cannot be entered.
	var good := _data()
	var id: String = good.run.run_id
	var row := _kept(LIMIT - 1, "save.refused", id)
	for mode in ["300", "100", "400", "000"]:
		for files in [{"save": _pack(good)}, {"save": _pack(good), row[0]: row[1]}, {}]:
			var directory := _fresh()
			_lay(directory, files)
			_chmod(directory, mode)
			var service := _open(directory)
			var label := "folder %s, %d files: " % [mode, files.size()]
			check(not service.load_profile() and _unsure(service), label + "not loaded, and not a new player")
			_chmod(directory, "700")
			_poke(service, id)
			check(_bytes(directory) == files, label + "nothing was touched")
			check(service.load_profile() and service.has_checkpoint() == (files.size() == 1), label + "then it loads")
			service.free()
	# Single files.
	for name in NAMES:
		for mode in ["000", "200"]:
			var new := _won(good)
			var files := {"save": _pack(good), "save.pending": _pack(good), "save.bak": _pack(good)}
			files[name] = _pack(new)
			var directory := _fresh()
			_lay(directory, files)
			_chmod(directory.path_join(name), mode)
			var service := _open(directory)
			check(not service.load_profile() and _unsure(service), name + " " + mode + ": not loaded")
			_poke(service, id)
			_chmod(directory.path_join(name), "600")
			_poke(service, id)
			check(_bytes(directory) == files, name + " " + mode + ": nothing was touched")
			service.free()
			service = _open(directory)
			check(service.load_profile() and service.profile.settled.get(id) == "victory", name + " " + mode + ": the victory")
			_whole(service, name + ": ", 196)
			service.free()


func _offered(router: Node) -> bool:
	return router.get_children().any(func(node): return node is AcceptDialog and START_AGAIN in node.dialog_text and node.ok_button_text == "Try again")


func _game() -> void:
	if not _bound():
		print("SKIPPED: file permissions do not bind this user")
		return
	if not _claim_home():
		return
	# The last boss falls, and the journal is the only place that knows.
	for hidden in ["save.pending", "the folder"]:
		for way in ["restart", "pause and restart", "the button", "a new run"]:
			var router = await _resume({"save": FileAccess.get_file_as_bytes(LAST)}, ["none"])
			var id: String = router.saves.checkpoint.run_id
			router.saves.store.faults = ["save.bak", "rename"]
			_win(router)
			check(router.saves.profile.settled.get(id) == "victory" and router.account.balance() == 313, "the victory is confirmed")
			_quit_game(router)
			var before := _bytes(HOME)
			var path: String = HOME if hidden == "the folder" else HOME.path_join(hidden)
			_chmod(path, "000")
			router = await _boot()
			var label := "%s hidden, %s: " % [hidden, way]
			check(not router.adapter.available and not router.saves.has_checkpoint() and _offered(router), label + "the player is asked to try again")
			check(router.adapter.perform("", "healing_flask_2") == "Save unavailable", label + "nothing can be bought")
			router._request_new()
			router._request_resume()
			await process_frame
			await process_frame
			check(router.current.get("playing") == null and _offered(router), label + "no run starts, and the offer stands")
			_chmod(path, "700" if hidden == "the folder" else "600")
			if way == "pause and restart":
				root.propagate_notification(Node.NOTIFICATION_APPLICATION_PAUSED)
			check(_bytes(HOME) == before, label + "nothing was touched")
			if way == "the button" or way == "a new run":
				if way == "the button":
					for node in router.get_children():
						if node is AcceptDialog:
							node.confirmed.emit()
				else:
					router._request_new()
				await process_frame
				await process_frame
				check(router.adapter.available and router.account.balance() == 313 and not _offered(router), label + "the refuge opens")
				router._open_campaign(false)
				check(router.current.get("playing") == true, label + "and a new run starts")
				id = router.saves.checkpoint.get("run_id", "")
				_quit_game(router)
				router = await _boot()
				check(router.saves.checkpoint.get("run_id") == id, label + "and is there after a restart")
			else:
				_quit_game(router)
				router = await _boot()
				check(not router.saves.has_checkpoint() and router.saves.profile.settled.get(id) == "victory", label + "the victory is there")
			check(router.account.balance() == 313 and router.saves.profile.statistics.completed_runs == 1, label + "paid once")
			_quit_game(router)
