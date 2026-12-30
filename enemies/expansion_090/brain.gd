extends "res://enemies/expansion/brain.gd"

const Warning = preload("warning.gd")
const COLORS := [Color("82eeff"), Color("ff8044"), Color("ffe6a4"), Color("d995ff")]
var idle := true
var dead := false
var guarding := false
var stagger := 0.0
var poise := 0.0
var regen_left := 0
var regen_time := 0.0
var last_hp := 0
var clock := 0.0
var travel_from := Vector2.ZERO
var travel_to := Vector2.ZERO
var travel_time := 0.0
var travel_length := 0.0
var anchor := Vector2.ZERO
var destination := Vector2.ZERO
var recovery := 0.0
var chained := false


func _init(info: Dictionary) -> void:
	super(info)
	last_hp = info.hp
	regen_left = 12
	attack = info.move


func tint(kind: int) -> Color:
	return COLORS[(kind - 13) / 4]


func _front(game, enemy: Dictionary) -> bool:
	return (game.hero.x - enemy.x) * enemy.dir >= 0


func mitigate(game, enemy: Dictionary, damage: int, slam: bool) -> int:
	if slam or state == State.RECOVER or stagger > 0:
		return damage
	var reduction := .15 if enemy.modifier == "armored" else 0.0
	if _front(game, enemy):
		if guarding:
			reduction = .45
		elif enemy.kind in [13, 27]:
			reduction = maxf(reduction, .20)
	return maxi(1, roundi(damage * (1.0 - reduction)))


func _available(game, enemy: Dictionary) -> bool:
	var busy := 0
	for other in game.enemies:
		if is_same(enemy, other) or other.hp <= 0 or not other.has("brain"):
			continue
		var ai = other.brain
		if ai.state == State.WINDUP:
			if ai.anticipation - ai.remaining < .45:
				return false
			busy += 1
		elif ai.state == State.ACTIVE:
			busy += 1
	return busy < 2


func _surface(game, point: Vector2) -> float:
	var floor_y: float = game.GROUND
	for platform in game.platforms:
		if point.x >= platform.position.x and point.x <= platform.end.x and platform.position.y >= point.y - 2:
			floor_y = minf(floor_y, platform.position.y)
	return floor_y


func _place(game, enemy: Dictionary, point: Vector2) -> void:
	enemy.x = clampf(point.x, 30, game.WIDTH - 30)
	enemy.y = point.y
	lift = game.GROUND - point.y


func _approach_step(game, enemy: Dictionary, delta: float) -> void:
	var here := Vector2(enemy.x, enemy.y)
	var dx: float = game.hero.x - enemy.x
	if idle and here.distance_to(game.hero) > 375:
		return
	idle = false
	if dx != 0:
		enemy.dir = signf(dx)
	var speed: float = spec.speed * (1.22 if enemy.modifier == "swift" else 1.0)
	var flying: bool = "air" in spec.surfaces
	var ranged: bool = spec.role in ["ranged", "caster"]
	var floor_y := _surface(game, game.hero)
	if flying:
		var altitude := 35.0 if enemy.kind == 22 else 22.0
		here.y = move_toward(here.y, floor_y - altitude, speed * delta)
		_place(game, enemy, here)
	elif _surface(game, here) > here.y + 2:
		here.y = move_toward(here.y, _surface(game, here), 220 * delta)
		_place(game, enemy, here)
		return
	elif not ranged and absf(here.y - floor_y) > 12 and absf(dx) < 225:
		# A visible, harmless transfer to a fixed landing. Never chase airborne feet.
		travel_from = here
		travel_to = Vector2(game.hero.x, floor_y)
		travel_length = .66 + absf(dx) / 800.0
		travel_time = travel_length
		return
	guarding = enemy.kind == 21 and fmod(clock, 2.4) < 1.2
	if absf(dx) > spec.range or (flying and not ranged and absf(here.y - floor_y) > 45):
		here.x = move_toward(here.x, game.hero.x, speed * delta)
		_place(game, enemy, here)
	elif _available(game, enemy):
		_windup(game, enemy, false)


func _zone(at: Vector2, radius: float, power: int, ink: Color, delay := 0.0, lifetime := .16, height := 35.0) -> void:
	zones.append(Warning.new(at, radius, power, ink, anticipation + delay, lifetime, height))


func _windup(game, enemy: Dictionary, second: bool) -> void:
	chained = second
	guarding = false
	state = State.WINDUP
	anticipation = maxf(.60, spec.warning - .05) if second else spec.warning
	remaining = anticipation
	elapsed = 0
	anchor = Vector2(enemy.x, enemy.y)
	destination = anchor
	var ink := tint(enemy.kind)
	var power: int = spec.damage + (3 if enemy.modifier == "empowered" else 0)
	var radius: float = spec.radius
	if second and enemy.kind == 24 and enemy.modifier == "relentless":
		radius += 12
	var lane := Vector2(enemy.dir, 0)
	var target := Vector2(game.hero.x, _surface(game, game.hero))
	var mark := anchor + lane * radius
	zones.clear()
	match enemy.kind:
		14, 26:
			var muzzle := anchor - Vector2(0, 23)
			var bolt := Warning.new(muzzle, radius, power, ink, anticipation, 1, 0)
			bolt.launch(muzzle, game.hero - Vector2(0, 23), 265 if enemy.kind == 14 else 185)
			zones.append(bolt)
		15, 22, 25:
			mark = target
			if enemy.kind == 25:
				destination = target + lane * 26
			elif enemy.kind == 22:
				destination = target
			else:
				destination = anchor - lane * 30
			destination.x = clampf(destination.x, 30, game.WIDTH - 30)
			_zone(mark, radius, power, ink, .24 if enemy.kind == 15 else 0.0)
		16:
			_zone(anchor, radius, power, ink, 0, .22, 20)
		17:
			destination = target
			mark = target
			_zone(mark, radius, power, ink, 0, .14, 27)
		18:
			_zone(mark, radius, power, ink, 0, .55, 22)
		19:
			mark = target
			_zone(mark, radius, power, ink, 0, 1.25, 20)
		23:
			mark = target
			_zone(mark, radius, power, ink)
			_zone(mark - lane * 88, radius, power, ink, .76)
		28:
			mark = target
			_zone(mark, radius, power, ink, .24)
			for side in [-1, 1]:
				_zone(mark + Vector2(118 * side, 0), 27, power - 3, ink, 1.1)
		_:
			_zone(mark, radius, power, ink, 0, .20, 46 if enemy.kind == 20 else 35)
	if enemy.modifier == "volatile":
		_zone(anchor, 40, 8, Color("ff5481"), .85, .18, 19)


func _act(game, enemy: Dictionary, delta: float) -> void:
	elapsed += delta
	remaining = maxf(0, anticipation - elapsed)
	var t := minf(1, elapsed / anticipation)
	if destination != anchor:
		var path := anchor.lerp(destination, t ** 3 if enemy.kind == 17 else t)
		if enemy.kind in [22, 25]:
			path.y -= 4 * t * (1 - t) * (65 if enemy.kind == 22 else 26)
		_place(game, enemy, path)
	if remaining <= 0:
		state = State.ACTIVE
	var finished := true
	for zone in zones:
		zone.tick(game, delta)
		if not zone.done():
			finished = false
	if not finished:
		return
	zones.clear()
	if not chained and (enemy.kind == 24 or enemy.modifier == "relentless") and absf(game.hero.x - enemy.x) <= spec.range:
		enemy.dir = 1.0 if game.hero.x >= enemy.x else -1.0
		_windup(game, enemy, true)
		return
	state = State.RECOVER
	recovery = spec.recovery + (.25 if chained else 0.0)
	remaining = recovery


func tick(game, enemy: Dictionary, delta: float) -> void:
	if enemy.hp <= 0:
		dead = true
		zones.clear()
		return
	clock += delta
	lift = game.GROUND - enemy.y
	poise = maxf(0, poise - delta)
	if enemy.hp < last_hp:
		regen_time = 0
		if enemy.hurt > 0 and poise <= 0 and state != State.ACTIVE and travel_time <= 0:
			stagger = .17
			poise = 2.6 if enemy.modifier == "armored" else 1.9
			if state == State.WINDUP:
				state = State.APPROACH
				zones.clear()
	last_hp = enemy.hp
	if stagger > 0:
		stagger = maxf(0, stagger - delta)
		return
	if enemy.modifier == "regenerating" and regen_left > 0 and enemy.hp < enemy.max_hp:
		regen_time += delta
		if regen_time >= 3:
			var gain := mini(4, mini(regen_left, enemy.max_hp - enemy.hp))
			enemy.hp += gain
			regen_left -= gain
			regen_time = 0
	if travel_time > 0:
		travel_time = maxf(0, travel_time - delta)
		var t := 1.0 - travel_time / travel_length
		_place(game, enemy, travel_from.lerp(travel_to, t) - Vector2(0, 128 * t * (1 - t)))
		return
	match state:
		State.APPROACH:
			_approach_step(game, enemy, delta)
		State.WINDUP, State.ACTIVE:
			_act(game, enemy, delta)
		State.RECOVER:
			remaining -= delta
			if remaining <= 0:
				state = State.APPROACH
