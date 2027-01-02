extends SceneTree

const Controller = preload("res://visuals/characters/controller.gd")
const View = preload("res://visuals/characters/controller.tscn")
const IDS := ["vanguard", "shade", "ashweaver", "revenant"]
const STATES := ["idle", "run", "jump", "fall", "land", "dodge", "attack",
	"block", "parry", "hurt", "death", "heal", "ability"]
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func run() -> void:
	var actor: Controller = View.instantiate()
	root.add_child(actor)
	check(actor.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "pixel filter")
	var paths := {}
	for id in IDS:
		check(actor.select_character(id) and actor.character_id == id, id)
		var sheet: Texture2D = Controller.SHEETS[StringName(id)]
		check(not paths.has(sheet.resource_path), "unique sprite sheet")
		paths[sheet.resource_path] = true
		check(ResourceLoader.exists(sheet.resource_path), "local texture")
		check(sheet.get_size() == Vector2(640, 832), "atlas dimensions")
		var image := sheet.get_image()
		if image.is_compressed():
			image.decompress()
		var clips := actor.body.sprite_frames
		for row in STATES.size():
			var state := StringName(STATES[row])
			check(clips.has_animation(state) and clips.get_frame_count(state) == 8, state)
			check(clips.get_animation_speed(state) > 0, "positive frame rate")
			var poses := {}
			for frame in 8:
				var cel := clips.get_frame_texture(state, frame) as AtlasTexture
				check(cel.atlas == sheet and cel.region == Rect2(frame * 80, row * 64, 80, 64), "region")
				var pixels := image.get_region(Rect2i(cel.region))
				var bounds := pixels.get_used_rect()
				check(bounds.has_area(), "nonempty frame")
				poses[hash(pixels.get_data())] = true
				if state not in [&"jump", &"fall"]:
					check(bounds.end.y == 64, "%s %s %d feet" % [id, state, frame])
				actor.present(Vector2(111, 300), 1, state, 0, 0, 1)
				actor.body.frame = frame
				var gear := actor.weapon_visual
				if gear.visible:
					for point in [gear.grip, gear.offhand]:
						var pixel := Vector2i(point) + Vector2i(40, 64)
						check(Rect2i(0, 0, 80, 64).has_point(pixel) and pixels.get_pixelv(pixel).a > 0,
							"%s %s %d wrist" % [id, state, frame])
			check(poses.size() >= 3, "%s %s animated" % [id, state])
	check(not actor.select_character("missing") and actor.character_id == "revenant", "invalid ID")
	var outlines := []
	var blade := Controller.Art.Weapons.LONGSWORD
	for tier in 5:
		var pixels := Controller.Art.texture(blade, tier).get_image()
		check(pixels.get_size() == Vector2i(21, 42), "longsword canvas")
		var mask := BitMap.new()
		mask.create_from_image_alpha(pixels)
		var outline := mask.convert_to_image().get_data()
		check(not outlines.has(outline), "distinct longsword silhouette %d" % tier)
		outlines.append(outline)
		check(mask.get_bit(10, 34), "opaque longsword grip")
		for side in [-1, 1]:
			actor.present(Vector2(111, 300), side, &"attack", 0.4, blade, 0, tier, 0)
			var pose := actor.weapon_visual
			check(pose.tier == tier and pose.to_global(pose.grip) == Vector2(111 + 20 * side, 272), "longsword wrist")
			check(pose.guard_sprite.material == null, "independent shield finish")
	for id in 12:
		var texture := Controller.Art.texture(id)
		check(texture != null and texture.get_size().length() > 0, "weapon texture")
		actor.present(Vector2(111, 300), -1, &"attack", 0.4, id, -1, 4)
		check(actor.body.frame == 4 and actor.weapon_visual.weapon == id, "attack contact")
		check(actor.weapon_visual.to_global(actor.weapon_visual.grip) == Vector2(91, 272), "mirrored wrist")
	for id in 5:
		actor.present(Vector2.ZERO, 1, &"block", 0.5, 0, id, 4, id)
		var sprite := actor.weapon_visual.guard_sprite
		check(sprite.visible and sprite.texture == Controller.Art.shield(id), "shield texture")
		check(sprite.position == actor.weapon_visual.offhand, "shield wrist")
		check((sprite.material == null) == (id == 0), "independent shield finish")
	actor.present(Vector2.ZERO, 1, &"ability", 0.5, 1, 4)
	check(not actor.weapon_visual.guard_sprite.visible, "casting hand free")
	for frame in Controller.ECHO:
		check(frame != null and ResourceLoader.exists(frame.resource_path), "ghost texture")
	actor.free()
	_campaign_adapter()
	var preview = preload("res://visuals/characters/preview.tscn").instantiate()
	root.add_child(preview)
	await process_frame
	check(preview.actors.size() == 4, "gallery")
	for i in 4:
		check(preview.actors[i].character_id == IDS[i], "gallery selection")
	preview.free()
	print("Character checks (416 frames) failures: ", failures)
	quit(int(failures > 0))

func _campaign_adapter() -> void:
	var router = preload("res://release/router.gd").new()
	for id in IDS:
		var game = preload("res://main.tscn").instantiate()
		var old = game.get_node("PlayerVisual")
		var carry = old.get_node("Facing/Carry")
		var blade = old.get_node("Facing/WeaponVisual")
		router._replace_visual(game, id)
		check(not is_instance_valid(old) and not is_instance_valid(carry)
			and not is_instance_valid(blade), "retired rig")
		var view: Controller = game.get_node("PlayerVisual")
		router._replace_visual(game, id)
		root.add_child(game)
		router._replace_visual(game, id)
		check(view.get_child_count() == 1 and view.get_node("Facing/WeaponVisual") == view.weapon_visual, "single equipment rig")
		game.set_physics_process(false)
		check(game.player_visual == view and view.character_id == id, "campaign " + id)
		_check_equipment(game, view)
		var hp: int = game.hp
		var feet: Vector2 = game.hero
		game.velocity.y = -10
		view.sync_from_game(game)
		check(view.body.animation == &"jump", "jump")
		game.velocity.y = 5
		view.sync_from_game(game)
		check(view.body.animation == &"fall", "fall")
		game.velocity.y = 0
		view.sync_from_game(game)
		check(view.body.animation == &"land", "landing")
		game.field.run.flask.remaining = 0.3
		view.sync_from_game(game)
		check(view.body.animation == &"heal", "flask")
		game.field.run.flask.remaining = 0
		view.sync_from_game(game, 0.4)
		check(view.body.animation == &"ability", "active ability")
		game.guarding = true
		view.sync_from_game(game)
		check(view.body.animation == &"block", "guard")
		game.freeze = 0.06
		game.invulnerable = 0.35
		view.sync_from_game(game)
		check(view.body.animation == &"parry", "perfect parry")
		check(game.hp == hp and game.hero == feet, "visuals leave actor unchanged")
		game.free()
	router.free()

func _check_equipment(game, view: Controller) -> void:
	const Loot = preload("res://items/loot.gd")
	const Arsenal = preload("res://arsenal/catalog.gd")
	var pose = view.weapon_visual
	var guard = pose.guard_sprite
	for tier in [0, 4, 2, 1, 3, 0]:
		var weapon = Loot.make_item(Loot.catalog[tier + 1], tier, true)
		var shield = Loot.make_item(Arsenal.EXTRA[6 + tier % 3], tier, true)
		var drop = {"item": weapon, "x": game.hero.x, "rarity": tier, "weapon": tier + 1}
		game.drops.append(drop)
		game.equip_drop(drop)
		check(game.gear.current(0) == weapon and not game.drops.has(drop), "pickup")
		game.gear.equip(shield)
		view.sync_from_game(game)
		check(pose.is_visible_in_tree() and pose.weapon == tier + 1 and pose.tier == tier,
			"equipped weapon and rarity")
		check(guard.is_visible_in_tree() and pose.shield == 2 + tier % 3
			and guard.position == pose.offhand, "equipped shield at wrist")
		check((pose.material != null) == (tier > 0) and (guard.material != null) == (tier > 0),
			"active rarity finishes")
		check(pose.get_child_count() == 1 and guard.get_parent() == pose,
			"one shield and no legacy accents")
