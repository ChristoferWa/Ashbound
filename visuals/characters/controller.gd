extends Node2D

const Poses = preload("res://visuals/characters/poses.gd")
const Art = preload("res://arsenal/art.gd")
const Gear = preload("res://visuals/characters/equipment.gd")
const Item = preload("res://items/item.gd")
const SHEETS := {
	&"vanguard": preload("res://assets/characters/vanguard.png"),
	&"shade": preload("res://assets/characters/shade.png"),
	&"ashweaver": preload("res://assets/characters/ashweaver.png"),
	&"revenant": preload("res://assets/characters/revenant.png"),
}
const COLORS := {
	&"vanguard": Color("ffd584"), &"shade": Color("be86ff"),
	&"ashweaver": Color("ff8835"), &"revenant": Color("ff3e59"),
}
const GHOST := "res://assets/third_party/gothicvania-cemetery/PNG/Sprites/ghost-halo/"
const ECHO := [preload(GHOST + "ghost-halo-1.png"), preload(GHOST + "ghost-halo-2.png"),
	preload(GHOST + "ghost-halo-3.png"), preload(GHOST + "ghost-halo-4.png")]
const FPS := {&"idle": 7, &"run": 14, &"jump": 24, &"fall": 10, &"land": 42,
	&"dodge": 40, &"attack": 20, &"block": 8, &"parry": 32, &"hurt": 32,
	&"death": 11, &"heal": 12, &"ability": 14}
const LOOPS := [&"idle", &"run", &"fall", &"block"]
const FRAME_SIZE := Vector2i(80, 64)
static var _cache := {}

@export_enum("vanguard", "shade", "ashweaver", "revenant") var character_id := "vanguard"
var body := AnimatedSprite2D.new()
var weapon_visual := Gear.new()
var _facing := Node2D.new()
var _fx := Node2D.new()
var _weapon := 0
var _shield := -1
var _tier := 0
var _guard_tier := 0
var _clock := 0.0
var _tick := 0
var _airborne := false
var _landing := 0.0
var _parrying := 0.0
var _blocked := false

func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	_facing.name = "Facing"
	add_child(_facing)
	body.name = "Body"
	body.offset.y = -32
	_facing.add_child(body)
	weapon_visual.name = "WeaponVisual"
	_facing.add_child(weapon_visual)
	_facing.add_child(_fx)
	_fx.draw.connect(_effects)
	body.frame_changed.connect(_pose)
	if not select_character(character_id):
		select_character("vanguard")

static func frames_for(id: StringName) -> SpriteFrames:
	if not SHEETS.has(id):
		return null
	if _cache.has(id):
		return _cache[id]
	var clips := SpriteFrames.new()
	clips.remove_animation(&"default")
	var row := 0
	for state in Poses.WRISTS:
		clips.add_animation(state)
		clips.set_animation_loop(state, state in LOOPS)
		var rate: float = FPS[state]
		if state == &"run":
			rate *= 1.18 if id == &"shade" else (0.9 if id == &"vanguard" else 1.0)
		clips.set_animation_speed(state, rate)
		for frame in 8:
			var atlas := AtlasTexture.new()
			atlas.atlas = SHEETS[id]
			atlas.region = Rect2i(Vector2i(frame, row) * FRAME_SIZE, FRAME_SIZE)
			atlas.filter_clip = true
			clips.add_frame(state, atlas)
		row += 1
	_cache[id] = clips
	return clips

func select_character(id: StringName) -> bool:
	var clips := frames_for(id)
	if clips == null:
		return false
	character_id = id
	body.sprite_frames = clips
	body.play(&"idle")
	_pose()
	return true

func _pose() -> void:
	if not Poses.WRISTS.has(body.animation):
		return
	var wrists: Vector4i = Poses.WRISTS[body.animation][body.frame]
	weapon_visual.pose(body.animation, body.frame, wrists, _weapon, _shield, _tier, _guard_tier)
	_fx.queue_redraw()

# Negative progress uses the clip clock. Explicit progress uses simulation time.
func present(feet: Vector2, facing: int, state: StringName, progress := -1.0,
		weapon := 0, shield := -1, tier := 0, guard_tier := -1) -> void:
	position = feet.round()
	_facing.scale.x = -1 if facing < 0 else 1
	if not FPS.has(state):
		state = &"idle"
	if guard_tier < 0:
		guard_tier = tier
	var changed := _guard_tier != guard_tier or body.animation != state or weapon != _weapon or shield != _shield or tier != _tier
	_weapon = weapon
	_shield = shield
	_tier = tier
	_guard_tier = guard_tier
	if body.animation != state:
		body.play(state)
	if progress >= 0:
		body.pause()
		var frame := clampi(int(progress * 8), 0, 7)
		# Put full extension at the legacy 40% contact point.
		if state == &"attack":
			frame = clampi(int(progress * 10), 0, 3) if progress < 0.4 else clampi(4 + int((progress - 0.4) * 6.67), 4, 7)
		body.frame = frame
	elif not body.is_playing() and (state in LOOPS or body.frame < 7):
		body.play(state)
	if changed:
		_pose()

func _process(delta: float) -> void:
	_landing = maxf(0, _landing - delta)
	_parrying = maxf(0, _parrying - delta)
	_clock += delta
	var next := int(_clock * 18)
	if next == _tick:
		return
	_tick = next
	weapon_visual.advance(fmod(_clock, 1.0))
	_fx.queue_redraw()

func _effects() -> void:
	var color: Color = COLORS[StringName(character_id)]
	var state := body.animation
	var center := Vector2(0, -26)
	if state in [&"death", &"dodge"]:
		return
	if state == &"ability":
		var reach := 4 + body.frame * 2
		match character_id:
			"vanguard":
				for side in [-1, 1]:
					for i in 3:
						var edge := Vector2(side * (reach + i * 4), -2)
						_fx.draw_line(edge, edge + Vector2.UP * (30 - 7 * i), Color(color, 0.65), 2)
			"shade":
				for i in [1, 2]:
					var texture: Texture2D = body.sprite_frames.get_frame_texture(state, body.frame)
					_fx.draw_texture(texture, Vector2(-40 - reach * i, -64), Color(color, 0.42 / i))
			"ashweaver":
				for i in 8:
					var direction := Vector2.RIGHT.rotated(TAU * i / 8.0 + _clock)
					var origin := weapon_visual.offhand
					_fx.draw_line(origin + direction * reach, origin + direction * (reach + 6), color, 2)
			"revenant":
				_fx.draw_texture(ECHO[body.frame % 4], Vector2(-42, -70), Color(1.7, 0.3, 0.6, 0.66))
	if state in [&"ability", &"parry", &"heal"]:
		var at := weapon_visual.offhand
		if state == &"heal":
			color = Color("7cffaa")
		if state == &"parry":
			color = Color("fff3b1")
		var radius := 6 + body.frame * 2
		_fx.draw_arc(at, radius, 0, TAU, 20, Color(color, 1.0 - body.frame / 8.0), 2)
		for i in 6:
			var point := at + Vector2.RIGHT.rotated(i * TAU / 6 + _tick * 0.15) * radius
			_fx.draw_rect(Rect2(point.round(), Vector2(2, 2)), color)
	if character_id in ["ashweaver", "revenant"]:
		for i in 5:
			var age := (_tick + i * 7) % 29
			var x := -14 + roundi(sin(i * 2 + age * 0.22) * 6)
			_fx.draw_rect(Rect2(center + Vector2(x, 6 - age), Vector2(1, 2)), Color(color, 1.0 - age / 29.0))
	if weapon_visual.visible and weapon_visual.tier >= 3:
		var tip := weapon_visual.tip()
		var accent: Color = Gear.COLORS[weapon_visual.tier]
		for i in (6 if weapon_visual.tier == 4 else 2):
			var age := (_tick + i * 3) % 16
			var p := tip.lerp(weapon_visual.grip, i * 0.14) + Vector2(sin(i + age) * 3, -age * 0.65)
			_fx.draw_rect(Rect2(p.round(), Vector2(2, 2)), Color(accent, 1.0 - age / 16.0))

func sync_from_game(game: Node, ability_progress := -1.0) -> void:
	var feet: Vector2 = game.hero - Vector2(game.camera_x, 0)
	var airborne: bool = game.velocity.y != 0 or game.jumps > 0
	var blocked: bool = game.freeze > 0 and is_equal_approx(game.invulnerable, 0.35)
	if blocked and not _blocked:
		_parrying = 0.24
	_blocked = blocked
	if not airborne and _airborne:
		_landing = 0.18
	_airborne = airborne
	var shield: int = game.shield_id if "shield_id" in game else -1
	var state := &"idle"
	var progress := -1.0
	if game.hp <= 0:
		state = &"death"
	elif game.dodge_time > 0:
		state = &"dodge"
		progress = 1.0 - game.dodge_time / 0.2
	elif _parrying > 0:
		state = &"parry"
	elif game.invulnerable > 0.50:
		state = &"hurt"
	elif game.attack_time > 0:
		state = &"attack"
		progress = 1.0 - game.attack_time / game.attack_duration
		if game.weapon >= 6:
			progress = Art.phase(game, progress)
	elif ability_progress >= 0:
		state = &"ability"
		progress = ability_progress
	elif "field" in game and game.field.run and game.field.run.flask.remaining > 0:
		state = &"heal"
		progress = 1.0 - game.field.run.flask.remaining / game.field.run.flask.DURATION
	elif game.parry > 0 or game.get("guarding") == true:
		state = &"block"
	elif airborne:
		state = &"jump" if game.velocity.y < 0 else &"fall"
	elif _landing > 0:
		state = &"land"
	elif absf(game.velocity.x) > 5:
		state = &"run"
	var guard_tier := 0
	if "gear" in game and game.gear:
		var guard: Item = game.gear.current(Item.Slot.SHIELD)
		if guard:
			guard_tier = guard.rarity
		else:
			shield = -1
	present(feet, game.facing, state, progress, game.weapon, shield, game.rarity, guard_tier)
