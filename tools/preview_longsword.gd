extends SceneTree

# Run with a fresh XDG_DATA_HOME and --resolution 640x360 --fixed-fps 30
# -s tools/preview_longsword.gd -- /absolute/output/directory
const Art = preload("res://arsenal/art.gd")
const Item = preload("res://items/item.gd")
const Guard = preload("res://visuals/characters/equipment.gd")
var frames: Array[Texture2D] = []
var output: String

func _initialize() -> void:
	if OS.get_cmdline_user_args().size() != 1:
		quit(1)
		return
	output = OS.get_cmdline_user_args()[0]
	run.call_deferred()

func run() -> void:
	var router = preload("res://release/router.tscn").instantiate()
	root.add_child(router)
	if router.saves.has_checkpoint() or not router.adapter.available:
		push_error("Use an isolated, empty user directory.")
		quit(1)
		return
	router._open_campaign(false)
	var game = router.current
	game.set_physics_process(false)
	game.hero = Vector2(180, 300)
	game.facing = 1
	game.camera.cut(game)
	game.attack_duration = 0.4
	game.attack_time = 0.23
	game.invulnerable = 0
	for tier in Item.Tier.size():
		var sword = game.gear.current(Item.Slot.WEAPON).duplicate(true)
		sword.rarity = tier
		game.gear.equip(sword)
		game.player_visual.sync_from_game(game)
		for frame in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		var shot := root.get_texture().get_image()
		if shot.save_png(output.path_join(Item.Tier.keys()[tier].to_lower() + ".png")) != OK:
			quit(1)
			return
		frames.append(ImageTexture.create_from_image(shot))
	var sheet := SubViewport.new()
	sheet.size = Vector2i(720, 1160)
	sheet.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(sheet)
	var board := Node2D.new()
	board.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	board.draw.connect(_comparison.bind(board))
	sheet.add_child(board)
	await process_frame
	await RenderingServer.frame_post_draw
	quit(int(sheet.get_texture().get_image().save_png(output.path_join("Longsword.png")) != OK))

func _comparison(board: Node2D) -> void:
	var font := ThemeDB.fallback_font
	var gold := Color("f6ce8c")
	board.draw_rect(Rect2(0,0,720,1160), Color("100f18"))
	board.draw_string(font, Vector2(26,45), "ASHBOUND", 0,-1,30,gold)
	board.draw_string(font, Vector2(398,45), "LONGSWORD    /    0.9.3", 2,296,19,gold)
	board.draw_string(font, Vector2(26,85), "VANGUARD    ×4", 0,-1,16,Color("c4b8cb"))
	board.draw_string(font, Vector2(444,85), "21 × 42 PX    /    ×6", 0,-1,16,Color("c4b8cb"))
	for i in frames.size():
		var y := 100 + 208 * i
		var color: Color = Guard.COLORS[i]
		board.draw_texture_rect_region(frames[i], Rect2(24,y,392,200), Rect2(134,196,98,50))
		board.draw_rect(Rect2(416,y,280,200), Color("201c2b"))
		board.draw_rect(Rect2(416,y,3,200), color)
		board.draw_string(font, Vector2(440,y+42), Item.Tier.keys()[i].capitalize(), 0,-1,26,color)
		board.draw_set_transform(Vector2(484,y+124), PI/2, Vector2(6,6))
		board.draw_texture(Art.texture(Art.Weapons.LONGSWORD,i), Vector2(-10,-34))
		board.draw_set_transform(Vector2.ZERO)
