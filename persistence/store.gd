extends RefCounted

# A verified .pending file is a commit, even if Android stops us before rename.
const LIMIT := 8 * 1024 * 1024
var root: String
var generation := 0
var writable := false
var message := ""


func _init(directory: String) -> void:
	root = directory


static func _digest(bytes: PackedByteArray) -> PackedByteArray:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(bytes)
	return context.finish()


func _read(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() <= 32 or file.get_length() > LIMIT:
		return {}
	var digest := file.get_buffer(32)
	var body := file.get_buffer(file.get_length() - 32)
	if digest != _digest(body):
		return {}
	var data = bytes_to_var(body)
	if not data is Dictionary or not data.get("generation") is int or data.generation < 1:
		return {}
	return data


func load_best(version: int, validate: Callable) -> Dictionary:
	writable = false
	message = ""
	generation = 0
	if not root.begins_with("user://") or DirAccess.make_dir_recursive_absolute(root) != OK:
		message = "Save directory unavailable."
		return {}
	var found := false
	var best := {}
	var source := ""
	var backup_generation := 0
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
			continue
		if name == "save.bak":
			backup_generation = candidate.generation
		if candidate.generation > generation:
			best = candidate
			generation = candidate.generation
			source = name
	if found and best.is_empty():
		message = "No valid save copy. Files preserved. Saving disabled."
		return {}
	if found and source != "save":
		message = "Recovered from " + source + "."
		# Protect the only valid pending copy before reusing its path.
		if source == "save.pending" and not _promote():
			message = "Recovery needs free storage. Files preserved."
			return {}
	if found and backup_generation != generation:
		if not _write("save.bak", var_to_bytes(best), generation):
			message = "Could not repair backup. Check free space."
			return {}
	writable = true
	return best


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


func commit(data: Dictionary) -> bool:
	if not writable:
		return false
	data.generation = generation + 1
	var body := var_to_bytes(data)
	if body.is_empty() or body.size() + 32 > LIMIT:
		message = "Save is too large."
		return false
	if not _write("save.pending", body, generation + 1):
		message = "Write failed. Reload before retrying."
		writable = false
		return false
	# Mirror the same transaction so backup recovery cannot resurrect a settled run.
	var mirrored := _write("save.bak", body, generation + 1)
	generation += 1
	if not _promote():
		message = "Saved to pending file. Reload before writing again."
		writable = false
	elif not mirrored:
		message = "Saved, but backup unavailable. Check storage."
	else:
		message = ""
	return true
