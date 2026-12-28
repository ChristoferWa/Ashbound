extends SceneTree

const Player = preload("res://visuals/player_visual.tscn")
const Enemy = preload("res://visuals/enemy_visual.gd")
const Boss = preload("res://visuals/boss_visual.gd")
var poses := []

func _initialize():
	run.call_deferred()

func run():
	RenderingServer.set_default_clear_color(Color("30253f"))
	var canvas := Node2D.new()
	root.add_child(canvas)
	for row in 2:
		for i in 6:
			var player = Player.instantiate()
			root.add_child(player)
			player.present(Vector2(60+i*102,65+row*75),1,"idle" if row == 0 else "attack",0.42,i,i-4)
			player.body.pause()
	for kind in [0,1,3]:
		var visual = Boss.new() if kind == 3 else Enemy.new(kind)
		poses.append(visual)
	canvas.draw.connect(func():
		for i in 6:
			for j in 3:
				var v = poses[j]
				var enemy = {hp=1,max_hp=1,hurt=0,timer=[0.0,Enemy.WINDUP[v.kind]*0.85,-0.55][i%3]}
				v.facing = 1 if i < 3 else -1
				v.paint(canvas,enemy,Vector2([34,126,207,401,479,609][i],[202,261,356][j]))
	)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://visuals/preview.png")
	for child in root.get_children():
		child.free()
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	var effects = game.get_node("CombatEffects")
	effects.set_physics_process(false)
	game.hero.x = 225
	game.enemies[0].x = 274
	game.perform("attack")
	game.attack_time = game.attack_duration * 0.6
	game.strike()
	game.player_visual.sync_from_game(game)
	effects._physics_process(0.016)
	effects._physics_process(0.045)
	game.queue_redraw()
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://visuals/contact.png")
	quit()
