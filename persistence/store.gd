extends RefCounted

# A verified .pending file is a commit, even if Android stops us before rename.
const LIMIT := 8 * 1024 * 1024
# No player saves this often. A higher number is damaged or foreign: its content
# may be fine, but it cannot be counted on from.
const MAX_GENERATION := 1 << 53
# What the last commit did. UNKNOWN: it was refused, but may still be on disk.
enum { SAVED, FAILED, UNKNOWN }
var outcome := FAILED
# Commits that got as far as asking the disk.
var attempts := 0
var root: String
var generation := 0
var writable := false
var message := ""
# Intact copies at least as new as the loaded one that could not be used, as
# stored. Includes those an earlier, interrupted recovery already moved aside.
var newer := []
# File name to [body, generation]. Originals that must be on disk before the
# next commit may replace the save.
var _staged := {}
var _original := PackedByteArray()
var _source := ""
var _backup_stale := false
var _newest := 0
# The same, without numbers that are near the end of the range.
var _newest_low := 0
# Bytes of the current save, as last loaded or committed.
var _latest := PackedByteArray()
# File name to generation of every kept file, on disk or staged.
var _files := {}
# Kept files the loaded save came after, although their numbers are higher.
# After renumbering the numbers alone no longer tell, so each save names them.
var _superseded := []


func _init(directory: String) -> void:
	root = directory


static func _digest(bytes: PackedByteArray) -> PackedByteArray:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(bytes)
	return context.finish()


# Verified bytes without the digest. Empty when missing, short or damaged.
func _body(path: String) -> PackedByteArray:
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() <= 32 or file.get_length() > LIMIT:
		return PackedByteArray()
	var digest := file.get_buffer(32)
	var body := file.get_buffer(file.get_length() - 32)
	return body if digest == _digest(body) else PackedByteArray()


func _read(path: String) -> Dictionary:
	var body := _body(path)
	if body.is_empty():
		return {}
	var data = bytes_to_var(body)
	if not data is Dictionary or not data.get("generation") is int or data.generation < 1:
		return {}
	return data


# Chooses the newest copy that validate accepts. Only reads: the caller decides
# whether the winner is really usable and then calls recover(). An empty result
# with an empty message means that there is no save yet. Validation may migrate
# the returned data, but repairs always write back the original bytes.
# keeps(copy, other) may veto a copy that has lost something an earlier one has.
func find_best(version: int, validate: Callable, keeps := Callable()) -> Dictionary:
	writable = false
	message = ""
	generation = 0
	newer.clear()
	_newest = 0
	_newest_low = 0
	_latest = PackedByteArray()
	_files.clear()
	_superseded = []
	_source = ""
	_backup_stale = false
	_staged.clear()
	_original = PackedByteArray()
	if not root.begins_with("user://") or DirAccess.make_dir_recursive_absolute(root) != OK:
		message = "Save directory unavailable."
		return {}
	var found := false
	var usable := [] # Rows of [data, body, name], newest first.
	var backup_generation := 0
	var refused := []
	for name in ["save", "save.pending", "save.bak"]:
		var path := root.path_join(name)
		if not FileAccess.file_exists(path):
			continue
		found = true
		var candidate := _read(path)
		if candidate.is_empty():
			continue
		if candidate.get("version") is int and candidate.version > version:
			message = "Newer save format. Update Ashbound before continuing."
			return {}
		if not validate.call(candidate):
			refused.append(_body(path))
			continue
		if name == "save.bak":
			backup_generation = candidate.generation
		var at := 0
		while at < usable.size() and usable[at][0].generation >= candidate.generation:
			at += 1
		usable.insert(at, [candidate, _body(path), name])
	# A copy that another one came after is out, even if its number is higher.
	usable = usable.filter(func(row):
		var name := _kept_name("save.refused", row[1], row[0].generation)
		return not usable.any(func(other): return name in _names_in(other[0])))
	while usable.size() > 1 and keeps.is_valid() and not usable.slice(1).all(func(row): return keeps.call(usable[0][0], row[0])):
		refused.append(usable.pop_front()[1])
	if found and usable.is_empty():
		message = "No valid save copy. Files preserved. Saving disabled."
		return {}
	var best := {}
	if not usable.is_empty():
		best = usable[0][0]
		_original = usable[0][1]
		_latest = _original
		_source = usable[0][2]
		generation = best.generation
		_superseded = _names_in(best)
	for row in usable:
		_count(row[0].generation)
	# An intact copy at least as new as the winner holds progress we cannot use.
	# Keep it before recovery reuses its path.
	for body in refused:
		var record: Dictionary = bytes_to_var(body)
		var name := _kept_name("save.refused", body, record.generation)
		if name in _superseded:
			_files[name] = record.generation
			continue
		_count(record.generation)
		if record.generation >= generation:
			_stage("save.refused", body, record.generation)
			newer.append(record)
	_read_kept(found)
	_backup_stale = found and backup_generation != generation
	return best


func _count(number: int) -> void:
	if number < MAX_GENERATION:
		_newest = maxi(_newest, number)
	if number < MAX_GENERATION / 2:
		_newest_low = maxi(_newest_low, number)


# Past every known number. Near the end of the range it starts over after the
# highest ordinary one, and commit() renumbers the files first.
func _next() -> int:
	return _newest + 1 if _newest + 1 < MAX_GENERATION else _newest_low + 1


# An interrupted recovery may have reused the path of a refused copy already.
# Then the kept file is the only one that still tells how far the player got.
# Files older than the loaded save are history and are not even opened.
func _read_kept(found: bool) -> void:
	for name in DirAccess.get_files_at(root):
		var parts := name.split(".g")
		if parts.size() != 2 or not parts[1].get_slice(".", 0).is_valid_int():
			continue
		var number := parts[1].get_slice(".", 0).to_int()
		_files[name] = number
		if name in _superseded:
			continue
		_count(number)
		if found and parts[0] == "save.refused" and number >= generation and not _staged.has(name):
			var record := _read(root.path_join(name))
			if not record.is_empty():
				newer.append(record)


static func _names_in(data: Dictionary) -> Array:
	var names = data.get("superseded")
	return names if names is Array else []


# Names the kept files that data comes after, if its number does not show it.
func _supersede(data: Dictionary, names: Array) -> void:
	data.erase("superseded")
	names = names.filter(func(name): return _files[name] >= data.generation)
	if not names.is_empty():
		data["superseded"] = names


# Every intact kept file of one kind that the loaded save did not come after.
func kept(prefix: String) -> Array:
	var records := []
	for name in _files:
		if name.begins_with(prefix + ".g") and _files[name] >= generation and name not in _superseded:
			var record := _read(root.path_join(name))
			if not record.is_empty():
				records.append(record)
	return records


# Repairs the files around the copy that find_best returned and allows commits.
# Call it only after everything that copy contains has been accepted.
func recover() -> bool:
	if not message.is_empty():
		return false
	if not _flush_staged():
		message = "Recovery needs free storage. Files preserved."
		return false
	if _source not in ["", "save"]:
		message = "Recovered from " + _source + "."
		# Protect the only valid pending copy before reusing its path.
		if _source == "save.pending" and not _promote():
			message = "Recovery needs free storage. Files preserved."
			return false
	if _backup_stale and not _write("save.bak", _original, generation):
		message = "Could not repair backup. Check free space."
		return false
	writable = true
	return true


func _promote() -> bool:
	return DirAccess.rename_absolute(root.path_join("save.pending"), root.path_join("save")) == OK


func _write(name: String, body: PackedByteArray, expected: int) -> bool:
	var path := root.path_join(name)
	var file := FileAccess.open(path, FileAccess.WRITE)
	if not file:
		return false
	file.store_buffer(_digest(body))
	file.store_buffer(body)
	file.flush()
	var ok := file.get_error() == OK
	file.close()
	return ok and _read(path).get("generation") == expected


# The loaded save exactly as the file had it, before any migration.
func original() -> Dictionary:
	return {} if _original.is_empty() else bytes_to_var(_original)


# Hold back every later commit until this is safely stored. The name identifies
# the save it came from, so repeating the same load adds no file. Without a
# record the original save itself is kept, byte for byte.
func preserve(prefix: String, record := {}) -> void:
	if record.is_empty():
		_stage(prefix, _original, generation)
		return
	record = record.duplicate(true)
	record.generation = generation
	_hold(_kept_name(prefix, _original, generation), var_to_bytes(record), generation)


func _stage(prefix: String, body: PackedByteArray, number: int) -> void:
	_hold(_kept_name(prefix, body, number), body, number)


func _hold(name: String, body: PackedByteArray, number: int) -> void:
	_staged[name] = [body, number]
	_files[name] = number


static func _kept_name(prefix: String, body: PackedByteArray, number: int) -> String:
	return "%s.g%d.%s" % [prefix, number, _digest(body).hex_encode().left(8)]


func _flush_staged() -> bool:
	for name in _staged.keys():
		if _read(root.path_join(name)).is_empty() and not _write(name, _staged[name][0], _staged[name][1]):
			return false
		_staged.erase(name)
	return true


# Gives the current save a lower number without changing anything else. Old and
# new copies say the same, so it does not matter which one wins if this stops
# halfway. Every path must be done before new content may use the low numbers:
# a copy that kept the high one would win over it.
func _renumber(number: int) -> bool:
	var data: Dictionary = bytes_to_var(_latest)
	data.generation = number
	# Only what was history already. Newer evidence stays newer until a commit.
	_supersede(data, _files.keys().filter(func(name): return _files[name] < generation or name in _superseded))
	var body := var_to_bytes(data)
	for name in ["save.pending", "save.bak"]:
		if not _write(name, body, number):
			return false
	if not _promote():
		return false
	generation = number
	_latest = body
	_superseded = _names_in(data)
	_count(number)
	return true


# Removes a journal that could not be verified. False if it may still count: a
# file that cannot be read now may be readable at the next start.
func _discard() -> bool:
	var path := root.path_join("save.pending")
	if FileAccess.file_exists(path):
		_remove(path)
	return not FileAccess.file_exists(path)


func _remove(path: String) -> bool:
	return DirAccess.remove_absolute(path) == OK


# True: this data is the save now, whatever happens next. False: it is not and
# never will be, unless outcome is UNKNOWN. Then only a reload can tell, and
# outcome stays UNKNOWN until then.
# The commit point is a complete, verified save.pending.
func commit(data: Dictionary) -> bool:
	attempts += 1
	if outcome != UNKNOWN or writable:
		outcome = FAILED
	if not writable:
		return false
	if not _flush_staged():
		message = "Could not keep a copy of the earlier save. Check free space."
		return false
	# Number past every intact copy, also refused ones, so this one always wins.
	var next := _next()
	if next <= generation:
		if not _renumber(next):
			message = "Could not prepare the save. Check free space."
			return false
		next = _next()
	data.generation = next
	_supersede(data, _files.keys())
	var body := var_to_bytes(data)
	if body.is_empty() or body.size() + 32 > LIMIT:
		message = "Save is too large."
		return false
	if not _write("save.pending", body, next):
		message = "Write failed. Reload before retrying."
		writable = false
		if not _discard():
			outcome = UNKNOWN
			message = "The last save could not be confirmed. Restart before continuing."
		return false
	outcome = SAVED
	# Mirror the same transaction so backup recovery cannot resurrect a settled run.
	var mirrored := _write("save.bak", body, next)
	generation = next
	_latest = body
	_superseded = _names_in(data)
	_count(next)
	if not _promote():
		message = "Saved to pending file. Reload before writing again."
		writable = false
	elif not mirrored:
		message = "Saved, but backup unavailable. Check storage."
	else:
		message = ""
	return true
