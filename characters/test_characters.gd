extends SceneTree

const Characters = preload("service.gd")
const Runtime = preload("runtime.gd")
const Ledger = preload("res://statistics/ledger.gd")
const Save = preload("res://persistence/save_service.gd")
const Pack = preload("res://inventory/pack.gd")
const Effects = preload("res://items/effects.gd")
const Loot = preload("res://items/loot.gd")
const Arsenal = preload("res://arsenal/catalog.gd")
const Account = preload("res://progression/service.gd")
const Relics = preload("res://relics/service.gd")
const Refuge = preload("res://release/refuge_service.gd")
var failures := 0
var checks := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(label)

func gates() -> void:
	var roster := Characters.new()
	var stats := Ledger.fresh()
	roster.read_profile({})
	check(roster.available() == ["vanguard", "shade", "ashweaver", "revenant"], "stable IDs")
	check(roster.unlocked() == ["vanguard"] and roster.selected_id() == "vanguard", "legacy default")
	stats.enemies_defeated = 48
	stats.deepest_biome = 2
	Ledger.encounter(stats, 3)
	Ledger.encounter(stats, 6, true)
	check(roster.evaluate(stats).is_empty(), "another boss and a sighting do not qualify")
	check(roster.progress("shade") == 49 and roster.progress("revenant") == 2, "progress")
	Ledger.encounter(stats, 0, true)
	check(roster.evaluate(stats) == ["shade"], "50 defeats")
	Ledger.encounter(stats, 3, true)
	check(roster.evaluate(stats) == ["ashweaver"], "Executioner kill")
	stats.deepest_biome = 3
	check(roster.evaluate(stats) == ["revenant"], "biome three")
	check(roster.evaluate(Ledger.fresh()).is_empty() and roster.unlocked().size() == 4, "permanent")
	check(not roster.choose("revenant", true), "draft locked")
	check(roster.choose("shade", false), "draft selection")
	var data := roster.serialize()
	var other := Characters.new()
	other.restore(JSON.parse_string(JSON.stringify(data)), {})
	check(other.selected_id() == "shade" and other.starting_equipment().weapon == "daggers", "JSON draft")
	check(other.modifiers().critical == 1.10, "passive query")
	data.unlocked.clear()
	check(roster.unlocked().size() == 4, "independent snapshot")
	roster.restore({"selected": "shade", "unlocked": ["future", "vanguard", "vanguard"]}, {})
	check(roster.selected_id() == "vanguard" and roster.unlocked().size() == 1, "invalid selection")
	roster.read_profile({"statistics": stats})
	check(roster.unlocked().size() == 4 and roster.selected_id() == "vanguard", "returning player")

func build(id: String) -> Runtime:
	var result := Runtime.new()
	result.bind({"characters": {"selected": id, "unlocked": [id]}})
	return result

func passives() -> void:
	var v := build("vanguard")
	check(v.incoming(10, 100, true) == 9 and v.incoming(1, 100, true) == 1, "block")
	check(v.incoming(10, 100, false) == 10 and is_equal_approx(v.parry_cooldown(.65), .55), "parry")
	check(v.parry_cooldown(.05) == 0, "no negative cooldown")
	var shade := build("shade")
	var e := {}
	var effects := Effects.new()
	check(is_equal_approx(shade.dodge_cooldown(.7), .658) and v.dodge_cooldown(.7) == .7, "dodge")
	shade.apply_status(e, 1, effects)
	check(e.is_empty() and shade.impact(e, 100, 25) == 100, "unpoisoned")
	shade.apply_status(e, 2, effects)
	check(e.statuses.poison.ticks == 1 and shade.impact(e, 100, 25) == 110, "poison crit")
	effects._apply(e, "poison")
	shade.apply_status(e, 2, effects)
	check(e.statuses.poison.ticks == 5, "respect full poison")
	var ash := build("ashweaver")
	ash.apply_status(e, 1, effects)
	check(e.statuses.fire.ticks == 1 and ash.impact(e, 100, 100) == 106, "status bonus once")
	check(ash.impact({"statuses":{"bleed":{}}}, 100, 100) == 106, "bleed synergy")
	var rev := build("revenant")
	check(rev.impact({}, 100, 35) == 112 and rev.impact({}, 100, 36) == 100, "risk threshold")
	check(rev.incoming(10, 35, false) == 11 and rev.incoming(10, 36, false) == 10, "risk cost")
	for id in Characters.ROSTER:
		var pack := Pack.new()
		pack.equip(Loot.catalog[0].duplicate(true))
		pack.equip(Loot.catalog[6].duplicate(true))
		build(id).equip_start(pack)
		check(pack.current(0).visual_id == Characters.ROSTER[id].weapon and pack.current(1).visual_id == "shield", id)
		check(pack.carried().is_empty(), "no placeholder")
		for template in Loot.catalog + Arsenal.EXTRA:
			var item = template.duplicate(true)
			var old = pack.equip(item)
			check(old != null and pack.current(item.slot) == item, "all equipment")
			pack.discard(old)

func compatibility() -> void:
	var saves := Save.new("user://characters-legacy-" + str(Time.get_ticks_usec()))
	check(saves.load_profile(), "open store")
	var p := Save.defaults()
	p.ash_shards = 71
	p.progression.unlocks = ["forge"]
	p.statistics.enemies_defeated = 50
	p.claims["old/run"] = true
	p.unknown_future_section = {"record": 333}
	check(saves.store.commit({"version": 2, "profile": p, "run": {}}), "write 0.7.2 fixture")
	check(saves.load_profile() and not saves.profile.has("characters"), "no migration on read")
	check(not saves.select_character("revenant") and not saves.select_character("missing"), "locked or unknown")
	saves.progression = Account.new()
	saves.relics = Relics.new()
	check(saves.select_character("shade"), "selection committed")
	saves.progression = null
	saves.relics = null
	check(saves.load_profile(), "reload")
	for key in p:
		check(saves.profile[key] == p[key], "preserve " + key)
	check(saves.profile.characters.selected == "shade", "selection persisted")
	saves.store.writable = false
	check(not saves.select_character("vanguard") and saves.profile.characters.selected == "shade", "write failure rollback")
	saves.free()

func sanctuary() -> void:
	var saves := Save.new("user://characters-hub-" + str(Time.get_ticks_usec()))
	var account := Account.new()
	var relics := Relics.new()
	saves.progression = account
	saves.relics = relics
	check(saves.load_profile(), "fresh profile")
	saves.profile.statistics.enemies_defeated = 50
	var adapter := Refuge.new(account, relics, saves)
	var hub = load("res://hub/refuge.tscn").instantiate()
	hub.service = adapter
	root.add_child(hub)
	hub.hero = Vector2(hub.Hall.STATIONS[4], 300)
	hub.talk()
	hub.select("characters")
	await process_frame
	await process_frame
	var list = hub.get_node("Interface/Panel/Body/Scroll/List")
	check(hub.active == "characters" and list.get_child_count() == 4, "sanctuary roster")
	check(list.get_child(0).disabled and not list.get_child(1).disabled and list.get_child(2).disabled, "unlock UI")
	for button in list.get_children():
		check(button.size.y >= 46 and button.get_child(0).size.y <= button.size.y, "row fits")
	list.get_child(1).pressed.emit()
	check(saves.profile.characters.selected == "shade", "tap selection")
	hub.close_panel()
	check(hub.active == "gatekeeper" and hub.state.characters.name == "The Shade", "return to gate")
	hub.free()
	var game = load("res://persistence/campaign.tscn").instantiate()
	game.external_save = saves
	game.progression_service = account
	game.relic_service = relics
	root.add_child(game)
	game.set_physics_process(false)
	game._new_run()
	check(game.playing and game.character.id() == "shade" and saves.checkpoint.weapon.family == "daggers", "starter checkpoint")
	check(not saves.select_character("vanguard") and saves.profile.characters.selected == "shade", "locked while playing")
	for row in adapter.snapshot().characters.rows:
		check(not row.enabled, "locked with checkpoint")
	game.perform("dodge")
	check(is_equal_approx(game.cooldown, .658), "real dodge")
	game.gear.equip(Loot.catalog[4].duplicate(true))
	check(saves.capture_checkpoint(game), "save changed weapon")
	relics.end_run()
	check(saves.load_profile() and not saves.select_character("vanguard"), "locked after reload")
	game._continue()
	check(game.character.id() == "shade" and game.gear.current(0).visual_id == "warhammer", "resume preserves equipment")
	Ledger.encounter(saves.run_stats, 3, true)
	saves.run_stats.deepest_biome = 3
	relics.end_run()
	check(saves.clear_checkpoint() and saves.load_profile(), "settle")
	check(saves.profile.characters.unlocked.size() == 4 and saves.profile.statistics.enemies_defeated == 51, "merge once")
	for id in ["ashweaver", "revenant"]:
		check(saves.select_character(id), "post-settlement choice")
		game._new_run()
		check(game.character.id() == id and game.gear.current(0).visual_id == Characters.ROSTER[id].weapon, "live starter " + id)
		game.combo = 1
		var target: Dictionary = game.enemies[0]
		target.hp = 100
		if id == "ashweaver":
			check(game.relic_impact(target, 20) == 20 and target.statuses.fire.ticks == 1, "live ignition")
			check(game.relic_impact(target, 20) == 21, "live fire synergy")
		else:
			game.hp = 30
			check(game.relic_impact(target, 20) == 22 and game.relic_damage(20, false) == 22, "live risk")
		relics.end_run()
		check(saves.clear_checkpoint(), "abandon test run")
	check(saves.select_character("vanguard"), "selection opens after settlement")
	game._new_run()
	check(game.gear.current(0).visual_id == "longsword", "Vanguard starter")
	game.gear.equip(Loot.catalog[0].duplicate(true))
	check(saves.capture_checkpoint(game), "legacy equipment")
	# Simulate a 0.7.2 checkpoint with no character section and existing gear.
	var legacy := saves.profile.duplicate(true)
	legacy.erase("characters")
	check(saves.store.commit({"version": 2, "profile": legacy, "run": saves.checkpoint}), "legacy active run fixture")
	relics.end_run()
	check(saves.load_profile(), "restore old active profile")
	game._continue()
	check(game.character.id() == "vanguard" and game.gear.current(0).visual_id == "greatsword", "legacy active run preserves gear")
	game.perform("parry")
	game.hurt_player(12)
	check(game.hp == 100 and is_equal_approx(game.cooldown, .55), "live parry refund")
	game.free()
	saves.free()

func run() -> void:
	gates()
	passives()
	compatibility()
	await sanctuary()
	print("Character checks: ", checks, ", failures: ", failures)
	quit(int(failures > 0))
