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
		frames.add_frame(state, load(HERO + "hero-%s/hero-%s%s.png" % [source, source, suffix]))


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
	body.play(&"idle")


func present(feet: Vector2, facing: int, state: StringName, progress := 0.0, weapon := 0) -> void:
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
	weapon_visual.present(weapon, progress if state == &"attack" else -1.0)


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
	present(feet, game.facing, state, progress, game.weapon)
