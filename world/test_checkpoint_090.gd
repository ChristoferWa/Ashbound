extends SceneTree

const Save = preload("res://persistence/save_service.gd")
const Account = preload("res://progression/service.gd")
const Relics = preload("res://relics/service.gd")
const Refuge = preload("res://release/refuge_service.gd")
const Campaign = preload("res://persistence/campaign.tscn")
const Loot = preload("res://items/loot.gd")
const Roster = preload("res://enemies/expansion_090/registry.gd")
const Bosses = preload("res://bosses/expansion_090/registry.gd")

var directory := "user://world-090-" + Crypto.new().generate_random_bytes(12).hex_encode()
var saves: Save
var failures := 0

func _initialize() -> void:
	exercise.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func mount(resume: bool):
	saves = Save.new(directory)
	var account := Account.new()
	var relics := Relics.new()
	saves.progression = account
	saves.relics = relics
	root.add_child(saves)
	check(saves.load_profile(), "load profile")
	if not resume:
		saves.profile.statistics.enemies_defeated = 50
		check(saves.select_character("shade"), "select Shade")
		account.grant_reward("fixture", "setup", 500)
		check(account.purchase("relic_slot_1"), "relic slot")
		check(relics.unlock("iron_oath", func(cost): return account.spend_relic("iron_oath", cost)), "relic")
		relics.selected = ["iron_oath"]
	var game = Campaign.instantiate()
	game.external_save = saves
	game.progression_service = account
	game.relic_service = relics
	game.set_progression(Refuge.new(account, relics, saves).flags())
	root.add_child(game)
	game.set_physics_process(false)
	if resume:
		game._continue()
	else:
		game._new_run()
	check(game.playing and not paused, "playable campaign")
	return game

func exercise() -> void:
	var game = mount(false)
	var initial: int = saves.progression.balance()
	var stages := []
	var miniboss_reward := 0
	for step in 29:
		var data: Dictionary = game.campaign.room()
		if step > 0:
			check(game.biome == game.reward_depth() + 4, "alternate branch")
		check(game.field._biome == game.reward_depth(), "economy depth")
		check(saves.run_stats.deepest_biome == game.reward_depth(), "statistics depth")
		var boss_kind := Bosses.room_kind(data)
		if boss_kind != -1:
			check(game.enemies.size() == 1 and game.enemies[0].kind == boss_kind, "boss descriptor")
			if boss_kind >= 44:
				miniboss_reward += 3 + game.reward_depth()
		elif data.biome_id > 4 and not data.enemies.is_empty():
			var sockets: Array = []
			for unit in data.enemies:
				sockets.append({"position":unit.position, "surface":"floor" if unit.position.y >= game.GROUND else "ledge"})
			var expected := Roster.encounter(data.biome_id, sockets, data.room_seed, game.reward_depth(), data.encounter_type == "elite")
			check(not expected.is_empty() and game.enemies.size() == expected.size(), "expanded spawn count")
			for i in mini(expected.size(), game.enemies.size()):
				check(game.enemies[i].kind == expected[i].kind and game.enemies[i].modifier == expected[i].modifier, "deterministic expanded spawn")
		else:
			check(game.enemies.size() == data.enemies.size(), "legacy spawn descriptors")
		for enemy in game.enemies:
			enemy.hp = 0
		game._simulate(0.016)
		if data.encounter_type == "boss":
			stages.append(data.biome_id)
		if game.won:
			break
		check(saves.checkpoint.cleared and not paused, "clear checkpoint")
		if data.encounter_type == "boss":
			game.ability.cooldown = 2.75
			game.field.run.gold = 81
			game.field.run.materials["ore"] = 7
			if stages.size() == 1:
				check(game.gear.collect(Loot.catalog[4].duplicate(true)), "pack")
			check(saves.capture_checkpoint(game), "commit before restart")
			var snapshot := saves.checkpoint.duplicate(true)
			var paid: int = saves.progression.balance()
			game.free()
			saves.free()
			game = mount(true)
			check(game.campaign.history == snapshot.history and game.campaign.current == snapshot.current, "route restore")
			check(game.character.id() == "shade" and game.ability.serialize() == snapshot.ability, "character and cooldown")
			check(game.gear.carried().size() == 1 and game.gear.current(0).visual_id == "daggers", "equipment restore")
			check(game.field.run.gold == 81 and game.field.run.materials.ore == 7, "wallet restore")
			check(saves.relics.serialize_run() == snapshot.relics and saves.relics.loadout() == ["iron_oath"], "relic restore")
			game._simulate(0.016)
			check(saves.progression.balance() == paid and game.campaign.resolved, "no repeat payout")
		var routes: Array = game.campaign.routes()
		if routes.is_empty():
			check(false, "unexpected dead end")
			break
		game._travel(routes.back())
	check(stages == [5,6,7,8] and game.won and not saves.has_checkpoint(), "alternate victory")
	check(saves.progression.balance() == initial + 125 + miniboss_reward, "elite, boss, miniboss and milestone receipts plus first victory")
	game.free()
	saves.free()
	for file in DirAccess.get_files_at(directory):
		DirAccess.remove_absolute(directory.path_join(file))
	DirAccess.remove_absolute(directory)
	print("Alternate campaign, cold restores and payouts: ", failures, " failures")
	quit(int(failures > 0))
