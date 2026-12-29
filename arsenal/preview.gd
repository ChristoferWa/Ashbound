extends SceneTree
const GameScene = preload("res://main.tscn")

const Player = preload("res://visuals/player_visual.tscn")
const Accents = preload("res://ui/equipment_accents.gd")
const Catalog = preload("res://arsenal/catalog.gd")
const Equipment = preload("res://items/equipment.gd")
const Loot = preload("res://items/loot.gd")
var sheet: Node2D

func _initialize():
	build.call_deferred()

func page(title: String):
	sheet = Node2D.new()
	root.add_child(sheet)
	caption(title,320,4,15)
	sheet.draw.connect(func():
		for i in 3:
			sheet.draw_rect(Rect2(10,31+i*107,620,99), Color("30263f") if i%2 == 0 else Color("251f36"))
	)

func caption(title: String, x: int, y: int, pixels := 13):
	var label := Label.new()
	label.text = title
	label.add_theme_font_size_override("font_size",pixels)
	label.modulate = Color("ffda94")
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.position = Vector2(x-140,y)
	label.size.x = 280
	sheet.add_child(label)

func actor(x: int, y: int, side: int, id: int, state: String, tier: int, guard := -1, phase := .4):
	var player = Player.instantiate()
	sheet.add_child(player)
	player.present(Vector2(x,y),side,state,phase,id,guard)
	player.body.pause()
	var pose = player.weapon_visual if state == "attack" else player.get_node("Facing/Carry")
	var accent := Accents.new()
	var gear := Equipment.new()
	if guard >= 2:
		gear.equip(Loot.make_item(Catalog.EXTRA[guard+4],tier,true))
	accent.game = {rarity=tier, gear=gear}
	accent.pose = pose
	pose.add_child(accent)
	accent.set_process(false)
	accent.clock = .25

func capture(path: String):
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://arsenal/" + path + ".png")
	sheet.free()

func build():
	RenderingServer.set_default_clear_color(Color("161222"))
	page("ASHBOUND    /    BLACKSMITH     ·     01    WEAPONS")
	for i in 6:
		var x := 165 + i%2*310
		var y := 110 + floori(i/2.0)*107
		caption(Catalog.EXTRA[i].title,x,y-77)
		actor(x-56,y,1,i+6,"idle",0)
		actor(x+110,y,-1,i+6,"attack",0)
	await capture("weapons")
	page("ASHBOUND    /    BLACKSMITH     ·     02    TEMPERING")
	for row in 3:
		var y := 111 + row*107
		for tier in 5:
			var x := 72 + 124*tier
			if row == 0:
				caption(["Common","Uncommon","Rare","Epic","Legendary"][tier],x,35)
			actor(x+13,y,1,[6,9,11][row],"idle",tier,row+2)
		caption(Catalog.EXTRA[row+6].title,320,y-1,12)
	await capture("tiers")
	var game = GameScene.instantiate()
	root.add_child(game)
	game.set_physics_process(false)
	game.start_run(45)
	game.field.run.materials.ore = 9
	var mobile = game.get_node("Mobile")
	mobile.pause_game()
	game.inventory_ui.open()
	game.inventory_ui.get_node("Blacksmith").open()
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://arsenal/forge.png")
	mobile.resume()
	game.enemies.clear()
	game.visuals.clear()
	game.hero = Vector2(275,game.GROUND)
	var foe = game.Registry.spawn(game,game.hero.x+63,10)
	game.visuals[0] = game.MonsterArt.new(10,"skeleton")
	foe.brain.tick(game,foe,.01)
	foe.brain.tick(game,foe,.28)
	game.gear.equip(Loot.make_item(Catalog.EXTRA[5],4,true))
	game.perform("attack")
	game.attack_time = game.attack_duration - game.move.x * .45
	game.player_visual.sync_from_game(game)
	game.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://arsenal/windup.png")
	game.free()
	await process_frame
	await process_frame
	quit()
