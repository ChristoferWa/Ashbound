extends Node

const Campaign = preload("campaign.tscn")
const Ledger = preload("res://statistics/ledger.gd")
const Loot = preload("res://items/loot.gd")


class MockState:
	var permanent := {}
	var temporary := {"ember_charges": 2}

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


func _ready() -> void:
	var game = Campaign.instantiate()
	game.save_directory = "user://archivist-demo-070"
	game.progression_service = MockState.new()
	game.relic_service = MockState.new()
	game.reward_for = func(outcome, stats): return stats.bosses_defeated * 3 + int(outcome == "victory") * 10
	add_child(game)
	var service = game.saves
	if not service._ready_to_save or service.store.generation != 0:
		return
	service.progression.permanent.unlocks = ["smith"]
	service.relics.permanent = {"owned": ["ember"], "loadout": ["ember"]}
	service.profile.ash_shards = 84
	service.profile.achievements["first_parry"] = true
	var stats: Dictionary = service.profile.statistics
	stats.total_runs = 3
	stats.deaths = 3
	stats.deepest_biome = 2
	stats.playtime_ms = 1130000
	stats.longest_run_ms = 515000
	stats.perfect_parries = 17
	for kind in 6:
		Ledger.encounter(stats, kind, true)
	game.start_run(70123)
	game.gear.collect(Loot.make_item(Loot.catalog[3], 1, true))
	game.field.run.gold = 83
	game.hp = 74
	if service.begin_run(game):
		game.archive.notice = "Demo profile • separate local saves"
		game.archive.home()
