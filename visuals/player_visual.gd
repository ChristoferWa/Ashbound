extends Node2D

const HERO := "res://assets/third_party/gothicvania-cemetery/PNG/Sprites/hero/"
static var frames: SpriteFrames

@onready var body: AnimatedSprite2D = $Facing/Body
@onready var weapon_visual := $Facing/WeaponVisual


static func add_clip(state: StringName, source: String, indices: Array, fps: float, loop := false) -> void:
	frames.add_animation(state)
	frames.set_animation_speed(state, fps)
	frames.set_animation_loop(state, loop)
	for index in indices:
		var suffix := "-%d" % index if index else ""
		var texture: Texture2D = load(HERO + "hero-%s/hero-%s%s.png" % [source, source, suffix])
		frames.add_frame(state, unarmed(texture, state, index))


# Work on the cached frame copy only. Repair coat pixels under the thrust and
# airborne slash, retaining the original silhouettes during rolls and damage.
static func unarmed(texture: Texture2D, state: StringName, index: int) -> Texture2D:
	var img := texture.get_image()
	var clear := Color.TRANSPARENT
	var coat := Color("201043")
	match state:
		&"idle": img.fill_rect(Rect2i(0,37,36,22), clear)
		&"run": img.fill_rect(Rect2i(0,35,32,24), clear)
		&"fall": img.fill_rect(Rect2i(0,18,40,41), clear)
		&"jump":
			if index == 1:
				img.fill_rect(Rect2i(41,22,10,9), coat)
				img.fill_rect(Rect2i(50,26,10,8), coat)
				img.fill_rect(Rect2i(60,29,12,6), clear)
				img.fill_rect(Rect2i(41,30,9,2), clear)
			else:
				for y in range(24,47):
					var left := 39 + maxi(0,y-30)
					img.fill_rect(Rect2i(left,y,9,1), coat)
		&"attack":
			if index == 1:
				img.fill_rect(Rect2i(27,27,10,8), clear)
				img.fill_rect(Rect2i(37,29,10,6), coat)
				img.fill_rect(Rect2i(47,31,10,4), clear)
			elif index == 2:
				img.fill_rect(Rect2i(46,29,12,8), coat)
				img.fill_rect(Rect2i(58,29,30,8), clear)
			else:
				img.fill_rect(Rect2i(67,28,33,9), clear)
		_: return texture
	return ImageTexture.create_from_image(img)


func _ready() -> void:
	if frames == null:
		frames = SpriteFrames.new()
		frames.remove_animation(&"default")
		add_clip(&"idle", "idle", [1, 2, 3, 4], 6, true)
		add_clip(&"run", "run", [1, 2, 3, 4, 5, 6], 12, true)
		add_clip(&"jump", "jump", [1, 2], 10)
		add_clip(&"fall", "jump", [3, 4], 10)
		add_clip(&"attack", "attack", [1, 2, 3, 4, 5], 12)
		add_clip(&"dodge", "crouch", [0], 1)
		add_clip(&"hurt", "hurt", [0], 1)
		add_clip(&"death", "hurt", [0], 1)
	body.sprite_frames = frames
	body.frame_changed.connect(_refresh_carry)
	body.play(&"idle")


# AnimatedSprite2D advances between physics ticks.
func _refresh_carry() -> void:
	var carry := $Facing/Carry
	if carry.visible and body.animation in [&"idle", &"run", &"jump", &"fall"]:
		carry.present(carry.weapon, body.animation, body.frame, carry.shield)


func present(feet: Vector2, facing: int, state: StringName, progress := 0.0, weapon := 0, shield := -1) -> void:
	position = feet.round()
	$Facing.scale.x = -1 if facing < 0 else 1
	progress = clampf(progress, 0, 1)
	if body.animation != state:
		body.play(state)
	body.position = Vector2.ZERO
	body.offset = Vector2(-50, -59)
	body.rotation = 0
	match state:
		&"attack":
			# Drive the thrust from combat time, including hit stop.
			body.pause()
			body.frame = mini(int(progress * 5), 4)
		&"dodge":
			body.position.y = -16
			body.offset.y += 16
			body.rotation = TAU * progress
		&"death":
			body.position = Vector2(-19, -15)
			body.rotation = PI / 2
	weapon_visual.visible = state == &"attack"
	$Facing/Carry.visible = state in [&"idle", &"run", &"jump", &"fall"]
	if weapon_visual.visible:
		weapon_visual.present(weapon, state, body.frame, shield)
	elif $Facing/Carry.visible:
		$Facing/Carry.present(weapon, state, body.frame, shield)


# Optional adapter for the current Ashbound scene. Reads simulation data only.
func sync_from_game(game: Node) -> void:
	var feet: Vector2 = game.hero - Vector2(game.camera_x, 0)
	var state := &"idle"
	var progress := 0.0
	if game.hp <= 0:
		state = &"death"
	elif game.dodge_time > 0:
		state = &"dodge"
		progress = 1.0 - game.dodge_time / 0.20
	else:
		feet.x += sin(game.elapsed * 90) * game.shake
		if game.invulnerable > 0.50:
			state = &"hurt"
		elif game.attack_time > 0:
			state = &"attack"
			progress = 1.0 - game.attack_time / game.attack_duration
		elif game.velocity.y != 0 or game.jumps > 0:
			state = &"jump" if game.velocity.y < 0 else &"fall"
		elif absf(game.velocity.x) > 5:
			state = &"run"
	if state == &"attack" and game.weapon >= 6:
		progress = preload("res://arsenal/art.gd").phase(game, progress)
	var blocked: bool = game.freeze > 0 and is_equal_approx(game.invulnerable, 0.35)
	var shield: int = game.shield_id if "shield_id" in game else -1
	var raised: bool = game.parry > 0 or blocked or game.get("guarding") == true
	if not raised and (shield < 2 or state not in [&"idle", &"run"]):
		shield = -1
	var tier: int = game.rarity if "rarity" in game else 0
	weapon_visual.tier = tier
	$Facing/Carry.tier = tier
	present(feet, game.facing, state, progress, game.weapon, shield)
