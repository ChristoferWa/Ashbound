extends Node2D

const Art = preload("res://arsenal/art.gd")
const FINISH = preload("res://visuals/characters/finish.gdshader")
const COLORS := [Color.WHITE, Color("46ef8f"), Color("46baff"), Color("ce63ff"), Color("ffac2b")]
const SWING := [-0.75, -1.02, -0.5, 0.5, 1.57, 1.82, 2.15, 2.5]
var weapon := 0
var shield := -1
var grip := Vector2.ZERO
var offhand := Vector2.ZERO
var angle := 0.0
var lag := 0.0
var tier := 0
var guard_sprite := Sprite2D.new()
var _guard_finish := ShaderMaterial.new()
var _finish := ShaderMaterial.new()
var _casting := false

func _init() -> void:
	_finish.shader = FINISH
	_guard_finish.shader = FINISH
	guard_sprite.show_behind_parent = true
	guard_sprite.visible = false
	add_child(guard_sprite)

func pose(state: StringName, frame: int, wrists: Vector4i, blade: int, guard: int, rarity: int, guard_tier: int) -> void:
	weapon = clampi(blade, 0, 11)
	shield = clampi(guard, -1, 4)
	grip = Vector2(wrists.x, wrists.y)
	offhand = Vector2(wrists.z, wrists.w)
	_casting = state == &"ability"
	guard_sprite.visible = shield >= 0 and not _casting
	if guard_sprite.visible:
		guard_sprite.texture = Art.shield(shield)
		guard_sprite.position = offhand
		guard_tier = clampi(guard_tier, 0, 4)
		guard_sprite.material = _guard_finish if guard_tier > 0 else null
		_guard_finish.set_shader_parameter("tier", guard_tier)
		_guard_finish.set_shader_parameter("accent", COLORS[guard_tier])
	tier = clampi(rarity, 0, 4)
	material = _finish if tier > 0 else null
	_finish.set_shader_parameter("tier", tier)
	_finish.set_shader_parameter("intensity", 0.32 if weapon == Art.Weapons.LONGSWORD else 1.0)
	_finish.set_shader_parameter("accent", COLORS[tier])
	angle = -1.68 if weapon in [3, 7, 8, 11] else -1.94
	lag = 0.0
	match state:
		&"attack":
			var index: int = [0, 0, 1, 1, 2, 3, 4, 4][frame]
			angle = Art.ANGLES[weapon - 6][index] if weapon >= 6 else SWING[frame]
			if weapon == 3:
				angle = PI / 2
			lag = [-1.12, -0.91, 0.0, 0.26, 0.58][index]
		&"block", &"parry":
			angle = -0.52 if shield >= 0 else 0.68
		&"land", &"run", &"hurt":
			angle = -1.61
		&"ability":
			angle = -1.6 + frame * 0.16
	visible = state not in [&"dodge", &"death", &"heal"]
	queue_redraw()

func advance(phase: float) -> void:
	if visible and guard_sprite.visible and guard_sprite.material:
		_guard_finish.set_shader_parameter("phase", phase)
	if visible and tier >= 2:
		_finish.set_shader_parameter("phase", phase)

func _draw() -> void:
	if shield < 0 and not _casting and weapon in [2, 9]:
		Art.draw(self, weapon, offhand, 1.94 if angle < 0 else angle + 0.48, 0)
	Art.draw(self, weapon, grip, angle, lag, tier)

func tip() -> Vector2:
	var length := Art.texture(weapon, tier).get_height() - 10
	if weapon == 10:
		return grip + Vector2.UP.rotated(angle) * 20 + Vector2.UP.rotated(angle + lag) * 30
	return grip + Vector2.UP.rotated(angle) * length
