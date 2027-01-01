extends RefCounted

const RunFlask = preload("res://progression/run_flask.gd")
const Run = preload("res://economy/run.gd")
const CLAIMS := ["_rested", "_slain"]
const TABLES := ["_shops", "_chests", "_drops"]


static func capture(run: Run, codec) -> Dictionary:
	var data := {"gold": run.gold, "materials": run.materials.duplicate(), "ward": run.ward,
		"serial": run._serial, "bag": [], "transition": run.transition_amount,
		"progression": run.progression.duplicate(true),
		"flask": {"capacity": int(run.flask.get("max_charges")) if run.flask is RunFlask else 2, "charges": run.flask.charges, "remaining": run.flask.remaining,
			"cooldown": run.flask.cooldown, "start_hp": run.flask._start_hp}}
	for item in run.bag:
		data.bag.append(codec.encode(item))
	for key in CLAIMS + TABLES:
		data[key] = run.get(key).duplicate(true)
	for rows in data._shops.values():
		for row in rows:
			if row.kind == "gear":
				row.item = codec.encode(row.item)
	for chest in data._chests.values():
		# Opened chests can alias a delivered item. Only its new owner saves it.
		if chest.loot.item:
			chest.loot.item = null if chest.opened else codec.encode(chest.loot.item)
	for drop in data._drops.values():
		if drop.item:
			drop.item = codec.encode(drop.item)
	return data


static func _pair(key) -> bool:
	return key is Array and key.size() == 2 and key[0] is String and key[1] is String


static var validation_error := ""

static func restore(source, seed_value: int, codec) -> Run:
	validation_error = ""
	if not source is Dictionary:
		validation_error = "if not source is Dictionary:"
		return null
	var data: Dictionary = source.duplicate(true)
	for key in CLAIMS + TABLES + ["materials", "flask"]:
		if not data.get(key) is Dictionary:
			validation_error = "if not data.get(key) is Dictionary:"
			return null
	for key in ["gold", "serial", "transition"]:
		if not data.get(key) is int or data[key] < 0:
			validation_error = "if not data.get(key) is int or data[key] < 0:"
			return null
	if not data.get("ward") is bool or not data.get("bag") is Array:
		validation_error = "if not data.get(\"ward\") is bool or not data.get(\"bag\") is Array:"
		return null
	var run := Run.new(seed_value)
	run.gold = data.gold
	for id in data.materials:
		var amount = data.materials[id]
		if not (id is String or id is StringName) or not amount is int or amount < 0:
			validation_error = "Invalid material %s (key type %s, amount type %s)" % [str(id), type_string(typeof(id)), type_string(typeof(amount))]
			return null
		run.materials[String(id)] = amount
	run.ward = data.ward
	run._serial = data.serial
	run.transition_amount = data.transition
	var f: Dictionary = data.flask
	if not f.get("capacity", 2) is int or not data.get("progression", {}) is Dictionary:
		validation_error = "flask capacity or progression"
		return null
	run.flask = RunFlask.new({"max_flask_charges":f.get("capacity",2)})
	run.progression = data.get("progression",{})
	if not f.get("charges") is int or f.charges < 0 or f.charges > run.flask.max_charges:
		validation_error = "if not f.get(\"charges\") is int or f.charges < 0 or f.charges > run.flask.max_charges:"
		return null
	if not f.get("start_hp") is int:
		validation_error = "if not f.get(\"start_hp\") is int:"
		return null
	for key in ["remaining", "cooldown"]:
		if not f.get(key) is float or not is_finite(f[key]) or f[key] < 0:
			validation_error = "if not f.get(key) is float or not is_finite(f[key]) or f[key] < 0:"
			return null
		run.flask.set(key, f[key])
	run.flask.charges = f.charges
	run.flask._start_hp = f.start_hp
	for row in data.bag:
		var item = codec.decode(row)
		if not item:
			validation_error = "if not item:"
			return null
		run.bag.append(item)
	for key in data._rested:
		if not key is String or not data._rested[key] is bool or not data._rested[key]:
			validation_error = "if not key is String or data._rested[key] != true:"
			return null
	for key in data._slain:
		if not _pair(key) or not data._slain[key] is bool or not data._slain[key]:
			validation_error = "if not _pair(key) or data._slain[key] != true:"
			return null
	for key in data._shops:
		var rows = data._shops[key]
		if not key is String or not rows is Array or rows.size() != 5:
			validation_error = "if not key is String or not rows is Array or rows.size() != 5:"
			return null
		for row in rows:
			if not row is Dictionary or not row.get("sold") is bool or not row.get("price") is int or row.price < 0:
				validation_error = "if not row is Dictionary or not row.get(\"sold\") is bool or not row.get(\"price\") is int or row.price < 0:"
				return null
			if row.get("kind") in ["gear"]:
				row.item = codec.decode(row.get("item"))
				if not row.item:
					validation_error = "if not row.item:"
					return null
			elif row.get("kind") not in ["ward", "refill"]:
				validation_error = "elif row.get(\"kind\") not in [\"ward\", \"refill\"]:"
				return null
	for key in data._chests:
		var chest = data._chests[key]
		if not _pair(key) or not chest is Dictionary or not chest.get("loot") is Dictionary:
			validation_error = "if not _pair(key) or not chest is Dictionary or not chest.get(\"loot\") is Dictionary:"
			return null
		if not chest.get("guards") is Array or not chest.get("opened") is bool or not chest.get("point") is Vector2:
			validation_error = "if not chest.get(\"guards\") is Array or not chest.get(\"opened\") is bool or not chest.get(\"point\") is Vector2:"
			return null
		for field in ["gold", "ore"]:
			if not chest.loot.get(field) is int or chest.loot[field] < 0:
				validation_error = "if not chest.loot.get(field) is int or chest.loot[field] < 0:"
				return null
		if not chest.loot.has("item"):
			validation_error = "if not chest.loot.has(\"item\"):"
			return null
		if chest.loot.item != null:
			chest.loot.item = codec.decode(chest.loot.item)
			if not chest.loot.item:
				validation_error = "if not chest.loot.item:"
				return null
	for id in data._drops:
		var drop = data._drops[id]
		if not id is int or id < 1 or id > run._serial or not drop is Dictionary:
			validation_error = "if not id is int or id < 1 or id > run._serial or not drop is Dictionary:"
			return null
		if not drop.get("point") is Vector2 or not drop.get("room") is String or not drop.get("count") is int or drop.count < 1:
			validation_error = "if not drop.get(\"point\") is Vector2 or not drop.get(\"room\") is String or not drop.get(\"count\") is int or drop.count < 1:"
			return null
		if drop.get("kind") in ["gear"]:
			drop.item = codec.decode(drop.get("item"))
			if not drop.item:
				validation_error = "if not drop.item:"
				return null
		elif drop.get("kind") not in ["material", "currency"]:
			validation_error = "elif drop.get(\"kind\") not in [\"material\", \"currency\"]:"
			return null
	for key in CLAIMS + TABLES:
		run.set(key, data[key])
	return run
