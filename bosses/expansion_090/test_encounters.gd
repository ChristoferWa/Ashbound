extends SceneTree

const Registry = preload("registry.gd")
const Ability = preload("res://abilities/controller.gd")
const Catalog = preload("res://abilities/catalog.gd")
const Account = preload("res://progression/service.gd")
const Ledger = preload("res://statistics/ledger.gd")
const Relics = preload("res://relics/adapter.gd")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func run() -> void:
	var game = preload("arena.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	var account := Account.new()
	var stats := Ledger.fresh()
	for kind in Registry.TABLE:
		var template := {biome_id=Registry.TABLE[kind][0],enemies=[{}],
			encounter_type="boss" if kind<44 else "challenge"}
		check(Registry.room_kind(template)==kind,"world descriptor")
		game.selected = kind
		game.reset_game()
		var e: Dictionary = game.enemies[0]
		var b = e.brain
		check(e.kind == kind and game.visuals[0].sprite != null,"sprite and kind")
		game.hero.x = e.x-45
		e.hurt = 10
		b.tick(game,e,.51)
		check(b.state == b.State.WINDUP and b.anticipation >= .65,"resistant windup")
		var first: String = b.attack
		b.tick(game,e,b.anticipation-.01)
		check(game.hp == 100 and b.state == b.State.WINDUP,"no early damage")
		b.tick(game,e,.02)
		check(b.state == b.State.ACTIVE,"release")
		for i in 12:
			b.tick(game,e,.1)
			if b.state == b.State.RECOVER:
				break
		check(b.state == b.State.RECOVER and b.remaining >= .3,"recovery")
		e.hp = e.max_hp/2
		b.tick(game,e,.01)
		check(b.phase == (2 if kind < 44 else 1),"phase")
		game.reset_game()
		e = game.enemies[0]
		b = e.brain
		game.hero.x = e.x-45
		b.tick(game,e,.51)
		check(first == b.attack,"deterministic opening")
		for rotation in [b.row[4],b.row[5]]:
			for move in rotation:
				for x in [20,85,560,1035,1100]:
					game.hero.x = x
					e.x = x+45 if x < 560 else x-45
					e.dir = signf(x-e.x)
					b.phase = 2 if kind < 44 else 1
					b._begin(game,e,move)
					var safe := false
					var travel := int((b.anticipation-.12)*game.SPEED)
					for p in range(maxi(20,x-travel),mini(1100,x+travel)+1):
						if b.zones.all(func(z): return absf(p-z.x)>z.radius+5):
							safe = true
							break
					if not safe:
						# Two jumps, second near the apex, can clear a corner sweep.
						var y := 0.0
						var vy := 0.0
						safe = true
						for frame in ceili((b.anticipation+.21)*60):
							if frame in [roundi((b.anticipation-.52)*60),roundi((b.anticipation-.22)*60)]:
								vy = -270
							vy += 850.0/60
							y += vy/60
							if frame >= floori(b.anticipation*60) and -y < b.MOVES[move][4]:
								safe = false
					check(safe,"safe lane "+move)
					await process_frame
					b._release(game,e)
					await process_frame
					b.shots.clear()
		var a := Ability.new()
		a.selected = "shield_bash"
		var old = b.state
		a._hit(game,e,10)
		check(b.state == old and e.max_hp-e.hp == 7,"bash resistance")
		e.frost_seconds = 3
		check(a.speed_factor(e) == .85,"frost resistance")
		check(Relics.impact({"id":e},"id",90).boss,"relic classification")
		var hp_before: int = e.hp
		game.effects._secondary(game,e,4)
		check(e.hp == hp_before-4,"terminal lightning hit")
		game.effects._apply(e,"poison")
		game.effects._apply(e,"fire")
		game.effects.tick_status_effects(game,1)
		check(e.hp == e.max_hp-17,"elemental ticks")
		e.hp = 0
		Ledger.encounter(stats,kind,true,e.elite)
		check(Registry.reward(account,"run",str(kind),e),"first claim")
		var copy := Account.new()
		check(copy.import_state(account.export_state()),"restore claims")
		check(not Registry.reward(copy,"run",str(kind),e),"repeat claim")
		check(game.drops.is_empty(),"isolated practice")
	check(stats.bestiary.size()==8 and stats.bosses_defeated==4,"major count")
	game.selected = 41
	for defense in ["parry","dodge","none"]:
		game.reset_game()
		var giant: Dictionary = game.enemies[0]
		game.hero.x = giant.x-35
		giant.brain._begin(game,giant,"Sweep")
		giant.brain._release(game,giant)
		if defense != "none":
			game.perform(defense)
		giant.brain.tick(game,giant,.01)
		check((game.hp<100)==(defense=="none"),"defense "+defense)
		check(game.parry==0,"parry consumed")
	game.selected = 42
	game.reset_game()
	var bishop: Dictionary = game.enemies[0]
	var brain = bishop.brain
	brain._begin(game,bishop,"Ritual")
	bishop.hp -= 22
	brain.tick(game,bishop,.1)
	check(brain.interrupted and not bishop.has("call_guard"),"ritual broken")
	for i in 4:
		brain._begin(game,bishop,"Ritual")
		brain.remaining = 0
		game._simulate(.02)
	check(game.enemies.size()==3 and brain.summons==2,"finite attendants")
	bishop.hp = 0
	game._simulate(.02)
	check(game.enemies.all(func(unit): return unit.hp<=0),"attendant cleanup")
	game.free()
	await campaign()
	print("Encounter checks complete. Failures = ",failures)
	quit(int(failures>0))

func campaign() -> void:
	var game = preload("res://persistence/campaign.tscn").instantiate()
	game.save_directory = "user://boss-tests-"+Crypto.new().generate_random_bytes(8).hex_encode()
	root.add_child(game)
	await process_frame
	game._new_run()
	game.set_physics_process(false)
	var checkpoint: Dictionary = game.saves.checkpoint.duplicate(true)
	check(game.saves.restore_checkpoint(game,checkpoint),"legacy checkpoint")
	# Reach a real seeded boss room rather than mutating the saved graph.
	while game.campaign.room().encounter_type != "boss":
		for enemy in game.enemies:
			enemy.hp = 0
		game._simulate(.016)
		var routes: Array = game.campaign.routes()
		if routes.is_empty():
			check(false,"reachable boss")
			game.free()
			return
		game._travel(routes.back())
	check(game.enemies[0].kind == 40 and game.enemies[0].depth == game.reward_depth(),"campaign depth")
	for kind in Registry.TABLE:
		for owner in Catalog.LOADOUTS:
			for id in Catalog.LOADOUTS[owner]:
				game.enemies.clear()
				game.visuals.clear()
				game.hero = Vector2(300,300)
				game.facing = 1
				game._clear_actions()
				Registry.spawn(game,340,kind)
				var a := Ability.new()
				check(a.select(owner,id) and a.begin() and a.activate(game),"activate "+id)
				for i in 60:
					a.update(game,.017)
	game.load_room()
	game.enemies[0].hp = 1
	game.effects._apply(game.enemies[0],"fire")
	game._simulate(.51)
	check(game.saves.checkpoint.cleared and game.drops.size()==1,"campaign clear")
	var serial: int = game.field.run._serial
	game.load_room()
	game._simulate(.02)
	check(game.enemies.is_empty() and serial == game.field.run._serial,"no respawn")
	check(game.saves.restore_checkpoint(game,game.saves.checkpoint),"cleared checkpoint")
	check(game.cleared() and game.field.run._serial==serial,"restore without rewards")
	game.free()
