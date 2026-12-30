extends SceneTree

const Chamber = preload("res://training/chamber.tscn")
const Loot = preload("res://items/loot.gd")
const Layout = preload("res://settings/layout.gd")

# Use the release routing methods with a disposable profile, never a player's directory.
class TestRouter extends "res://release/router.gd":
	func _ready() -> void:
		saves = Save.new("user://trial-%d-%d" % [OS.get_process_id(),Time.get_ticks_usec()])
		saves.progression = account
		saves.relics = relics
		add_child(saves)
		adapter = Adapter.new(account,relics,saves)
		adapter.available = saves.load_profile()
		show_refuge()

func _initialize():
	run.call_deferred()

func run():
	if not combat() or not await controls() or not await checkpoint():
		quit(1)
		return
	print("PASS Trial Chamber combat, meters, targets, kit isolation, input and checkpoint round-trip")
	quit()

func spawn_session():
	var game = Chamber.instantiate()
	game.get_node("Mobile").layout = Layout.new("user://trial-layout-%d.cfg" % OS.get_process_id())
	root.add_child(game)
	game.set_physics_process(false)
	return game

func frames(game, count: int):
	for i in count:
		game._physics_process(1.0/60)

func combat() -> bool:
	var game = spawn_session()
	var catalog_damage: float = Loot.catalog[0].damage
	game.perform("attack")
	frames(game,5)
	assert(game.meter.hits == 0)
	frames(game,12)
	var m = game.meter
	assert(m.total == 29 and m.highest == 29 and m.hits == 1)
	assert(game.enemies[0].hp == 471 and game.enemies[0].x == 343)
	assert(m.dps(1) == 29 and is_equal_approx(m.dps(5),5.8))
	frames(game,65)
	assert(m.dps(1) == 0 and m.total == 29)
	frames(game,250)
	assert(m.dps(5) == 0)
	game.reset_statistics()
	assert(game.meter.total == 0 and game.enemies[0].hp == 471)
	assert(game.configure_targets("armored"))
	game.perform("attack")
	frames(game,18)
	assert(game.meter.total == 19)
	assert(game.configure_targets("group"))
	game.perform("attack")
	frames(game,18)
	assert(game.meter.total == 58 and game.meter.hits == 2 and game.meter.highest == 29)
	game.configure_targets("standard")
	game.impact_modifier = func(_target, amount): return {damage=amount*2, critical=true}
	game.perform("attack")
	frames(game,18)
	assert(game.meter.criticals == 1 and game.meter.total == 58)
	game.impact_modifier = Callable()
	game.configure_targets("moving")
	frames(game,25)
	assert(game.enemies[0].x > 360)
	game.configure_targets("standard")
	assert(game.select_equipment("greatsword","tower",0,true,"fire","riposte"))
	game.perform("attack")
	frames(game,120)
	assert(game.meter.total == 35 and game.meter.hits == 1 and game.meter.highest == 29)
	game.enemies[0].hp = 1
	game.perform("attack")
	frames(game,25)
	assert(game.enemies[0].hp <= 0 and game.drops.is_empty())
	frames(game,60)
	assert(game.enemies[0].hp == 500 and game.drops.is_empty())
	assert(not game.select_equipment("tower","shield",0))
	assert(not game.select_equipment("axe","shield",5))
	assert(not game.select_equipment("axe","shield",1,true,"unknown"))
	for item in Loot.catalog + Loot.Arsenal.EXTRA:
		if item.slot == 0:
			assert(game.select_equipment(item.visual_id,"buckler",4))
			assert(game.gear.current(0) != item and game.gear.current(0).rarity == 4)
			assert(game.equipped == game.Weapons.NAMES.find(item.title))
			assert(item.rarity == 0 and item.affixes.is_empty())
	game.select_equipment("greatsword","shield",0)
	game.gear.current(0).damage = 999
	assert(Loot.catalog[0].damage == catalog_damage)
	game.configure_targets("sparring")
	frames(game,95)
	game.perform("parry")
	frames(game,8)
	assert(game.meter.parries == 1 and game.hp == 100)
	game.reset_session()
	frames(game,95)
	game.perform("dodge")
	frames(game,8)
	assert(game.hp == 100 and game.meter.parries == 0)
	game.reset_session()
	game.key_guard = true
	frames(game,70)
	game.perform("parry")
	frames(game,33)
	assert(game.hp == 87)
	game.reset_session()
	assert(game.hp == 100 and game.cooldown == 0 and game.meter.parries == 0)
	assert(game.attack_time == 0 and game.invulnerable == 0 and not game.guarding)
	game.free()
	return true

func touch(point: Vector2):
	for down in [true,false]:
		var event := InputEventScreenTouch.new()
		event.index = 3
		event.position = point
		event.pressed = down
		root.push_input(event,true)

func click(button: Button):
	for down in [true,false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = button.get_global_rect().get_center()
		e.pressed = down
		root.push_input(e,true)

func press_named(panel: Control, text: String) -> void:
	for child in panel.get_children():
		if child is Button and child.text.begins_with(text):
			click(child)
			return
	assert(false, "Missing button " + text)

func controls() -> bool:
	var game = spawn_session()
	var mobile = game.get_node("Mobile")
	var display = game.get_node("Display")
	await process_frame
	mobile.layout.entries.attack.center = Vector2(.51,.49)
	var hit: Vector3 = mobile.layout.circle("attack",mobile.area)
	touch(Vector2(hit.x,hit.y))
	assert(game.pending_hit)
	frames(game,18)
	assert(game.meter.hits == 1)
	click(display.bar.get_child(4))
	assert(game.meter.total == 0)
	click(display.bar.get_child(3))
	assert(display.modal.visible and paused)
	for text in ["Group","Weapon    ","Halberd","Rarity","Legendary","Shield effect","Sanctuary","Begin drill"]:
		await process_frame
		press_named(display.sheet, text)
	assert(not paused and game.enemies.size() == 3 and game.rarity == 4)
	assert(game.gear.current(0).visual_id == &"halberd")
	assert(game.gear.current(1).affixes == ["sanctuary"])
	game.free()
	return true

func checkpoint() -> bool:
	var router := TestRouter.new()
	root.add_child(router)
	router._open_campaign(false)
	await process_frame
	assert(router.saves.has_checkpoint())
	var original_weapon: StringName = router.current.gear.current(0).visual_id
	var original_shield: StringName = router.current.gear.current(1).visual_id
	router.show_refuge()
	await process_frame
	var saves = router.saves
	var path: String = saves.store.root.path_join("save")
	var bytes := FileAccess.get_file_as_bytes(path)
	var generation: int = saves.store.generation
	var profile: Dictionary = saves.profile.duplicate(true)
	var snapshot: Dictionary = saves.checkpoint.duplicate(true)
	var stats: Dictionary = saves.run_stats.duplicate(true)
	assert(bytes.size() > 0)
	var hub = router.current
	hub.talk()
	await process_frame
	await process_frame
	click(hub.get_node("Interface/Panel/Body/Scroll/List").get_child(0))
	await process_frame
	await process_frame
	var game = router.current
	assert(game.scene_file_path == "res://training/chamber.tscn" and not paused)
	game.set_physics_process(false)
	game.select_equipment("executioner","tower",4,true,"lightning","sanctuary")
	game.configure_targets("group")
	game.enemies[0].hp = 1
	game.perform("attack")
	frames(game,90)
	assert(game.meter.hits > 0 and game.drops.is_empty())
	assert(not saves.is_inside_tree())
	router.propagate_notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	game.hero.x = 76
	var mobile = game.get_node("Mobile")
	mobile._process(.01)
	var point: Vector3 = mobile.layout.circle("interact",mobile.area)
	touch(Vector2(point.x,point.y))
	await process_frame
	await process_frame
	assert(router.current.scene_file_path == "res://hub/refuge.tscn" and not paused)
	assert(saves.is_inside_tree() and saves.checkpoint == snapshot)
	assert(saves.profile == profile and saves.run_stats == stats)
	assert(saves.store.generation == generation and FileAccess.get_file_as_bytes(path) == bytes)
	router._open_campaign(true)
	assert(router.current.playing, "Campaign must resume after training")
	assert(router.current.gear.current(0).visual_id == original_weapon, "Original weapon must survive training")
	assert(router.current.gear.current(1).visual_id == original_shield, "Original shield must survive training")
	router.free()
	await process_frame
	return true
