extends RefCounted

<<<<<<< 3
======= 3
const BossKinds = preload("res://bosses/expansion_090/classification.gd")
const SPECIES := ["hollow_guard", "ash_archer", "ash_stalker", "executioner",
	"blight_rat", "gutter_toad", "cistern_hydra", "cinder_wolf", "coalwing",
	"briar_stag", "oathless_knight", "bone_caller", "sepulchral_king"]
======= 2
const EnemyKinds = preload("res://enemies/expansion_090/kinds.gd")

const SPECIES := EnemyKinds.SPECIES
>>>>>>>
const COUNTERS := ["total_runs", "completed_runs", "deaths", "deepest_biome",
	"enemies_defeated", "elite_kills", "bosses_defeated", "perfect_parries",
	"playtime_ms", "longest_run_ms", "damage_dealt", "damage_taken"]
const MAPS := ["weapon_usage", "discovered_items", "bestiary"]


static func fresh() -> Dictionary:
	var data := {}
	for key in COUNTERS:
		data[key] = 0
	for key in MAPS:
		data[key] = {}
	return data


static func valid(data) -> bool:
	if not data is Dictionary:
		return false
	for key in ["secrets_found", "trials_won"]:
		if data.has(key) and (not data[key] is int or data[key] < 0):
			return false
	if not data.get("secret_categories", {}) is Dictionary:
		return false
	for category in data.get("secret_categories", {}):
		if not category is String or data.secret_categories[category] != true:
			return false
	for key in COUNTERS:
		if not data.get(key) is int or data[key] < 0:
			return false
	for key in MAPS:
		if not data.get(key) is Dictionary:
			return false
		for id in data[key]:
			if not id is String or id.is_empty() or not data[key][id] is int or data[key][id] < 0:
				return false
	return true


static func encounter(data: Dictionary, kind: int, killed := false, elite := false) -> void:
<<<<<<< 37
======= 3
	if not BossKinds.IDS.has(kind) and (kind < 0 or kind >= SPECIES.size()):
		return
	var id: String = BossKinds.IDS[kind] if BossKinds.IDS.has(kind) else SPECIES[kind]
	data.bestiary[id] = data.bestiary.get(id, 0) + int(killed)
======= 2
	if kind >= 0 and kind < SPECIES.size():
		var id: String = SPECIES[kind]
		data.bestiary[id] = data.bestiary.get(id, 0) + int(killed)
	elif not EnemyKinds.is_boss(kind):
		return
>>>>>>>
	if killed:
		data.enemies_defeated += 1
		data.elite_kills += int(elite)
<<<<<<< 42
======= 2
		data.bosses_defeated += int(EnemyKinds.is_boss(kind))
======= 3
		data.bosses_defeated += int(BossKinds.is_major(kind))
>>>>>>>


static func discover(data: Dictionary, item, used := false) -> void:
	var id := str(item.visual_id)
	data.discovered_items[id] = 1
	if used:
		data.weapon_usage[id] = data.weapon_usage.get(id, 0) + 1


static func merge(total: Dictionary, run: Dictionary, result: String) -> void:
	for key in COUNTERS:
		if key in ["deepest_biome", "longest_run_ms"]:
			total[key] = maxi(total[key], run[key])
		elif key not in ["total_runs", "completed_runs", "deaths"]:
			total[key] += run[key]
	total.longest_run_ms = maxi(total.longest_run_ms, run.playtime_ms)
	total.completed_runs += int(result == "victory")
	total.deaths += int(result == "death")
	for key in MAPS:
		for id in run[key]:
			total[key][id] = 1 if key == "discovered_items" else total[key].get(id, 0) + run[key][id]
