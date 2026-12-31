extends SceneTree

const Service = preload("save_service.gd")
const Store = preload("store.gd")
const Checkpoint = preload("checkpoint.gd")
const Ledger = preload("res://statistics/ledger.gd")
const Loot = preload("res://items/loot.gd")
var directory := "user://test-070-" + Crypto.new().generate_random_bytes(12).hex_encode()


class Mock:
	var permanent := {}
	var temporary := {"charges": 3}

	func serialize_profile() -> Dictionary:
		return permanent.duplicate(true)

	func restore_profile(data: Dictionary) -> bool:
		permanent = data
		return true

	func serialize_run() -> Dictionary:
		return temporary.duplicate(true)

	func restore_run(data: Dictionary) -> bool:
		temporary = data
		return true


func _initialize() -> void:
	_run.call_deferred()


func _damage(name: String) -> void:
	var file := FileAccess.open(directory.path_join(name), FileAccess.WRITE)
	file.store_string("incomplete")
	file.close()


func _run() -> void:
	var service := Service.new(directory)
	root.add_child(service)
	assert(service.load_profile())
	assert(not service.has_checkpoint())
	var old := {"version": 1, "profile": {"shards": 47}}
	assert(service.store.commit(old))
	assert(service.load_profile() and service.profile.ash_shards == 47)
	service.relics = Mock.new()
	service.progression = Mock.new()
	service.progression.permanent = {"unlocks": ["forge"]}
	service.relics.permanent = {"loadout": ["echo"], "owned": ["echo"]}
	assert(service.save_profile())
	_damage("save")
	assert(service.load_profile() and service.profile.ash_shards == 47)
	assert(service.store.message.contains("bak"))
	assert(service.save_profile())
	_damage("save.pending")
	assert(service.load_profile() and service.profile.ash_shards == 47)
	var host = preload("res://main.tscn").instantiate()
	root.add_child(host)
	host.set_physics_process(false)
	host.start_run(9223372036854775789)
	assert(service.begin_run(host))
	var id: String = service.checkpoint.run_id
	assert(not service.begin_run(host))
	for i in 7:
		assert(host.campaign.resolve(host.campaign.current))
		assert(host.campaign.travel(host.campaign.routes().back()))
	host.load_room()
	var route: Array = host.campaign.history.duplicate()
	host.hp = 63
	var wallet = host.field.run
	wallet.gold = 500
	wallet.materials = {"ore": 3}
	wallet.flask.charges = 1
	wallet.flask.cooldown = 2.5
	wallet.stock("merchant", 2)
	assert(wallet.buy("merchant", 0))
	var remaining: int = wallet.gold
	wallet.defeat("a", "enemy", 1, Vector2.ZERO)
	wallet.chest("a", "chest", 1, Vector2.ZERO)
	assert(wallet.open("a", "chest", Vector2.ZERO))
	var drop_count: int = wallet._drops.size()
	var item := Loot.make_item(Loot.catalog[3], 4, false)
	assert(host.gear.collect(item) and host.gear.equip_carried(item))
	host.spawn_drop(110.0)
	var stats := service.run_stats
	for kind in 13:
		Ledger.encounter(stats, kind, true, kind == 4)
	var expected_bestiary: Dictionary = stats.bestiary.duplicate()
	# Checkpoint capture also records living room species with zero kills.
	for enemy in host.enemies:
		var observed := Ledger.fresh()
		Ledger.encounter(observed, enemy.kind)
		expected_bestiary.merge(observed.bestiary)
	for kind in 13:
		assert(expected_bestiary[Ledger.SPECIES[kind]] == 1)
	Ledger.discover(stats, item, true)
	stats.playtime_ms = 68000
	assert(service.capture_checkpoint(host))
	var identity: String = item.get_meta("save_id")
	var upcoming = host.loot.roll(4)
	assert(service.claim_reward(id, "boss/1", 5))
	assert(not service.claim_reward(id, "boss/1", 5))
	host.hp = 1
	wallet.gold += 100
	service.relics.temporary.clear()
	service.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	assert(service.load_profile())
	assert(service.profile.progression.unlocks == ["forge"])
	var bad := service.checkpoint.duplicate(true)
	bad.history[1] = 31
	assert(Checkpoint.prepare(bad).is_empty())
	bad = service.checkpoint.duplicate(true)
	bad.inventory.append(bad.weapon)
	assert(Checkpoint.prepare(bad).is_empty())
	assert(service.restore_checkpoint(host, service.checkpoint))
	assert(host.hp == 63 and host.campaign.history == route and host.biome == service.checkpoint.biome)
	assert(host.gear.current(0).get_meta("save_id") == identity)
	assert(host.gear.current(0).affixes == item.affixes and host.gear.carried().size() == 1)
	assert(host.drops.size() == 1 and service.relics.temporary.charges == 3)
	var actual = host.loot.roll(4)
	assert(actual.label() == upcoming.label() and actual.affixes == upcoming.affixes)
	wallet = host.field.run
	assert(wallet.gold == remaining and wallet.materials.ore == 3)
	assert(wallet.flask.cooldown == 2.5 and wallet.flask.charges == 1)
	assert(wallet.bag.size() == 1 and not wallet.buy("merchant", 0))
	assert(not wallet.open("a", "chest", Vector2.ZERO))
	wallet.defeat("a", "enemy", 1, Vector2.ZERO)
	assert(wallet._drops.size() == drop_count)
	assert(not service.claim_reward(id, "boss/1", 5))
	# Model a stop after a complete journal write but before backup or rename.
	var before := FileAccess.get_file_as_bytes(directory.path_join("save"))
	assert(service.settle(id, "victory", 10))
	var after := FileAccess.get_file_as_bytes(directory.path_join("save"))
	for name in ["save", "save.bak", "save.pending"]:
		var file := FileAccess.open(directory.path_join(name), FileAccess.WRITE)
		file.store_buffer(after if name == "save.pending" else before)
		file.close()
	assert(service.load_profile() and not service.has_checkpoint())
	assert(not service.settle(id, "victory", 10) and service.profile.ash_shards == 62)
	assert(service.profile.statistics.enemies_defeated == 13)
	assert(service.profile.statistics.bosses_defeated == 4 and service.profile.statistics.bestiary == expected_bestiary)
	assert(service.profile.statistics.completed_runs == 1 and service.profile.statistics.longest_run_ms == 68000)
	assert(service.profile.statistics.weapon_usage.spear == 1 and service.profile.weapon_discoveries.spear)
	# Recovery itself repairs the backup, before another save is attempted.
	_damage("save")
	assert(service.load_profile() and not service.has_checkpoint())
	assert(service.begin_run(host) and service.clear_checkpoint() and not service.clear_checkpoint())
	assert(service.begin_run(host))
	assert(service.settle(service.checkpoint.run_id, "death", 0))
	assert(service.load_profile() and service.profile.statistics.deaths == 1)
	assert(service.store.commit({"version": 99, "profile": Service.defaults(), "run": {}}))
	assert(not service.load_profile() and not service.save_profile())
	_damage("save")
	_damage("save.bak")
	assert(not service.load_profile() and not service.save_profile())
	assert(FileAccess.get_file_as_string(directory.path_join("save")) == "incomplete")
	for name in DirAccess.get_files_at(directory):
		DirAccess.remove_absolute(directory.path_join(name))
	DirAccess.remove_absolute(directory)
	print("PASS isolated save recovery, migration, route, economy, statistics and settlement")
	quit()
