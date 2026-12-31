extends RefCounted

# A verified .pending file is a commit, even if Android stops us before rename.
const LIMIT := 8 * 1024 * 1024
var root: String
var generation := 0
var writable := false
var message := ""
# Intact copies newer than the loaded one that could not be used, as stored.
var newer := []
# File name to [body, generation]. Originals that must be on disk before the
# next commit may replace the save.
var _staged := {}
var _original := PackedByteArray()
var _source := ""
var _backup_stale := false
var _newest := 0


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
func find_best(version: int, validate: Callable) -> Dictionary:
	writable = false
	message = ""
	generation = 0
	newer.clear()
	_newest = 0
	_source = ""
	_backup_stale = false
	_staged.clear()
	_original = PackedByteArray()
	if not root.begins_with("user://") or DirAccess.make_dir_recursive_absolute(root) != OK:
		message = "Save directory unavailable."
		return {}
	var found := false
	var best := {}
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
		_newest = maxi(_newest, candidate.generation)
		if not validate.call(candidate):
			refused.append(_body(path))
			continue
		if name == "save.bak":
			backup_generation = candidate.generation
		if candidate.generation > generation:
			best = candidate
			generation = candidate.generation
			_source = name
			_original = _body(path)
	if found and best.is_empty():
		message = "No valid save copy. Files preserved. Saving disabled."
		return {}
	# An intact copy at least as new as the winner holds progress we cannot use.
	# Keep it before recovery reuses its path.
	for body in refused:
		var record: Dictionary = bytes_to_var(body)
		if record.generation >= generation:
			_stage("save.refused", body, record.generation)
		if record.generation > generation:
			newer.append(record)
	_backup_stale = found and backup_generation != generation
	return best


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
	_staged[_kept_name(prefix, _original, generation)] = [var_to_bytes(record), generation]


func _stage(prefix: String, body: PackedByteArray, number: int) -> void:
	_staged[_kept_name(prefix, body, number)] = [body, number]


static func _kept_name(prefix: String, body: PackedByteArray, number: int) -> String:
	return "%s.g%d.%s" % [prefix, number, _digest(body).hex_encode().left(8)]


func _flush_staged() -> bool:
	for name in _staged.keys():
		if _read(root.path_join(name)).is_empty() and not _write(name, _staged[name][0], _staged[name][1]):
			return false
		_staged.erase(name)
	return true


func commit(data: Dictionary) -> bool:
	if not writable:
		return false
	if not _flush_staged():
		message = "Could not keep a copy of the earlier save. Check free space."
		return false
	# Number past every intact copy, also refused ones, so this one always wins.
	var next := maxi(generation, _newest) + 1
	data.generation = next
	var body := var_to_bytes(data)
	if body.is_empty() or body.size() + 32 > LIMIT:
		message = "Save is too large."
		return false
	if not _write("save.pending", body, next):
		message = "Write failed. Reload before retrying."
		writable = false
		return false
	# Mirror the same transaction so backup recovery cannot resurrect a settled run.
	var mirrored := _write("save.bak", body, next)
	generation = next
	if not _promote():
		message = "Saved to pending file. Reload before writing again."
		writable = false
	elif not mirrored:
		message = "Saved, but backup unavailable. Check storage."
	else:
		message = ""
	return true
