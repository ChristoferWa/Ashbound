extends SceneTree

const Sound = preload("res://audio/combat.gd")
const Armory = preload("res://visuals/armory.gd")

func _initialize():
	run.call_deferred()

func run():
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.enemies.clear()
	game.visuals.clear()
	game.Registry.spawn(game,game.hero.x+30,0)
	var player = game.player_visual
	var fx = game.get_node("CombatEffects")
	fx.set_physics_process(false)
	for id in 6:
		assert(Armory.WEAPONS[id].get_image().get_used_rect().has_area())
		for side in [-1,1]:
			for phase in [0.0,0.2,0.4,0.6,0.9]:
				player.present(Vector2(160,150),side,"attack",phase,id,id%2)
				assert(player.weapon_visual.weapon == id)
				assert(player.weapon_visual.shield == id%2)
				assert(player.get_node("Facing").transform.x.x == side)
				if phase == 0.4:
					assert(player.body.frame == 2 and player.weapon_visual.grip.x == 15)
				game.weapon = id
				game.attack_time = game.attack_duration * (1-phase)
				fx._physics_process(0.016)
				await process_frame
	for stream in Sound.SOUNDS:
		assert(stream.get_length() > 0.1 and stream.get_length() < 0.5)
	game.attack_time = 0
	game.weapon = 0
	game.enemies[0].x = game.hero.x+30
	game.perform("attack")
	game.strike()
	fx._physics_process(0.016)
	assert(fx.flashes.size() == 1 and fx.flashes[0].event == Sound.Cue.HIT)
	game.parry = 0.1
	game.hurt_player(12)
	fx._physics_process(0.016)
	assert(fx.flashes.size() == 2 and fx.flashes[1].event == Sound.Cue.PARRY)
	fx._physics_process(0.016)
	assert(fx.flashes.size() == 2)
	game.invulnerable = 0
	game.hurt_player(12)
	fx._physics_process(0.016)
	assert(fx.flashes.back().event == Sound.Cue.DAMAGE)
	fx._physics_process(0.2)
	assert(fx.flashes.is_empty())
	print("Combat presentation passed")
	quit()
