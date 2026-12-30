extends RefCounted

const EnemyKinds = preload("res://enemies/expansion_090/kinds.gd")

const Catalog = preload("catalog.gd")
<<<<<<< 4
======= 2
======= 3
const BOSS_KINDS := preload("res://bosses/expansion_090/classification.gd").ALL
>>>>>>>
const WINDUP := 0.48
const FLIGHT := 0.34
const JUMP_RANGE := 116.0

var character := ""
var selected := ""
var spec := {}
var cooldown := 0.0
var buff := 0.0
var locked := false
var age := -1.0
var origin := Vector2.ZERO
var direction := 1
var hits := []
var endpoint := Vector2.ZERO
var _room := -1
var _resolved := false
var _previous_front := 0.0
var _struck := []
var spent_lanes := []

func select(owner: String, id: String) -> bool:
	if locked or not Catalog.valid(owner, id):
		return false
	character = owner
	selected = id
	spec = Catalog.entry(id)
	return true

func begin() -> bool:
	if selected == "" or locked:
		return false
	locked = true
	return true

func serialize() -> Dictionary:
	return {"character":character, "id":selected, "cooldown":cooldown, "buff":buff}

static func valid_state(data) -> bool:
	if not data is Dictionary or not data.get("character") is String or not data.get("id") is String:
		return false
	if not Catalog.valid(data.character, data.id):
		return false
	var info := Catalog.entry(data.id)
	for key in ["cooldown", "buff"]:
		var value = data.get(key)
		if not (value is int or value is float) or not is_finite(value) or value < 0:
			return false
	return data.cooldown <= info.cooldown and data.buff <= info.duration and data.buff <= data.cooldown

# Restore only into a fresh controller. Never replace a live clock with an older one.
func restore(data: Dictionary) -> bool:
	if locked or not valid_state(data):
		return false
	select(data.character, data.id)
	cooldown = data.cooldown
	buff = data.buff
	return begin()

func _running(game) -> bool:
	return game.playing and game.hp > 0 and not game.won and game.freeze <= 0 and not game.get_tree().paused

func can_activate(game) -> bool:
	if not locked or cooldown > 0 or not _running(game) or game.cleared():
		return false
	if game.attack_time > 0 or game.dodge_time > 0 or game.guarding or game.plunging:
		return false
	if game.field.run.flask.remaining > 0:
		return false
	if selected == "shadowstep":
		return _destination(game) != game.hero.x
	if selected == "arc_lightning":
		return not _nearest(game, game.hero, spec.reach).is_empty()
	return true

func _destination(game) -> float:
	# Current rooms have a continuous floor and one-way horizontal ledges.
	# Maintain feet height and vertical velocity so base landing checks still run.
	var target: float = game.hero.x + game.facing * spec.reach
	if "traversal" in game:
		return game.traversal.shadowstep(game.hero, target)
	return clampf(target, 20, game.WIDTH - 20)

func activate(game, reserve: Callable = Callable()) -> bool:
	if not can_activate(game):
		return false
	cooldown = spec.cooldown
	# Persist the cost before granting effects. Failed writes cancel the cast.
	if reserve.is_valid() and not reserve.call(serialize()):
		cooldown = 0
		return false
	_room = game.room
	age = 0
	origin = game.hero
	direction = game.facing
	endpoint = origin
	buff = spec.duration
	_resolved = false
	_previous_front = 0
	_struck.clear()
	spent_lanes.clear()
	hits.clear()
	if selected == "shadowstep":
		endpoint.x = _destination(game)
		game.hero.x = endpoint.x
		game.velocity.x = 0
	return true

func incoming(amount: int) -> int:
	if buff > 0 and selected == "iron_fortress" and amount > 0:
		return maxi(1, roundi(amount * 0.6))
	return amount

func modify_attack(game) -> void:
	if buff <= 0:
		return
	if selected == "blood_rush":
		game.move.x /= 1.3
		game.move.y /= 1.3
		game.attack_duration = game.move.x + game.move.y
		game.attack_time = game.attack_duration
		game.combo_window = 0 if game.aerial else game.attack_duration + 0.36
	elif selected == "last_stand":
		game.move.w = roundf(game.move.w * (1.45 if game.hp <= 30 else 1.22))

func speed_factor(enemy: Dictionary) -> float:
	if enemy.get("frost_seconds", 0.0) <= 0:
		return 1.0
	return 0.85 if EnemyKinds.is_boss(enemy.kind) else 0.5

# Tick within the combat ledger's damage sample and before normal weapon impacts.
func update(game, delta: float) -> void:
	if not locked or not is_finite(delta) or delta <= 0 or not _running(game):
		return
	cooldown = maxf(0, cooldown - delta)
	buff = maxf(0, buff - delta)
	for enemy in game.enemies:
		if enemy.has("frost_seconds"):
			enemy.frost_seconds = maxf(0, enemy.frost_seconds - delta)
	if game.room != _room:
		age = -1
		_struck.clear()
		hits.clear()
	if age < 0:
		return
	age += delta
	if not _resolved:
		match selected:
			"crushing_strike":
				if age >= WINDUP:
					_area(game)
					game.shake = 5
					_resolved = true
			"arc_lightning":
				_chain(game)
				_resolved = true
			"fan_of_blades", "flame_wave":
				_sweep(game)
				_resolved = age >= FLIGHT
			_:
				if spec.damage > 0:
					_area(game)
				_resolved = true
	if age >= 0.95:
		age = -1
		_struck.clear()
		hits.clear()

func _point(enemy: Dictionary, game) -> Vector2:
	var lift := 0.0
	if enemy.kind >= 4:
		lift = enemy.brain.lift
	return Vector2(enemy.x, enemy.get("floor_y", game.GROUND) - lift)

func _hit(game, enemy: Dictionary, damage: int) -> void:
	if enemy.hp <= 0:
		return
	var boss: bool = EnemyKinds.is_boss(enemy.kind)
	enemy.hp -= roundi(damage * 0.65) if boss else damage
	hits.append({"point":_point(enemy, game), "time":age})
	if enemy.hp <= 0:
		game.effects.on_kill(game, enemy)
		return
	match selected:
		"shield_bash":
			if not boss:
				var brain = enemy.brain
				if brain.state != brain.State.ACTIVE:
					brain.state = brain.State.RECOVER
					brain.remaining = 0.24
					enemy.hurt = 0.30
					if enemy.kind >= 4:
						brain.zones.clear()
						brain.lift = 0
		"flame_wave":
			game.effects._apply(enemy, "fire")
		"venom_burst":
			game.effects._apply(enemy, "poison")
		"frost_nova":
			enemy.frost_seconds = 1.5 if boss else 3.0

func _area(game) -> void:
	for enemy in game.enemies:
		if "traversal" in game and game.traversal.blocked(origin - Vector2(0, 22), _point(enemy, game) - Vector2(0, 22)):
			continue
		var offset := _point(enemy, game) - origin
		if enemy.hp <= 0 or offset.length() > spec.reach:
			continue
		if selected in ["shield_bash", "soul_cleave"] and offset.x * direction < 0:
			continue
		_hit(game, enemy, spec.damage)
	if selected == "soul_cleave" and not hits.is_empty():
		game.hp = mini(100, game.hp + 6)

func _sweep(game) -> void:
	var front: float = spec.reach * minf(age / FLIGHT, 1)
	for i in game.enemies.size():
		var enemy: Dictionary = game.enemies[i]
		if "traversal" in game and game.traversal.blocked(origin - Vector2(0, 22), _point(enemy, game) - Vector2(0, 22)):
			continue
		var offset := _point(enemy, game) - origin
		var distance := offset.x * direction
		if i in _struck or enemy.hp <= 0 or distance < 0 or distance > spec.reach:
			continue
		if distance < _previous_front - 10 or distance > front:
			continue
		if selected == "fan_of_blades":
			# One blade per lane, at most one hit per enemy.
			var best := 22.0
			var lane := 2
			for candidate in [0,-1,1]:
				var gap := absf(offset.y - candidate * blade_spread(distance))
				if candidate not in spent_lanes and gap <= best:
					best = gap
					lane = candidate
			if lane == 2:
				continue
			spent_lanes.append(lane)
		elif absf(offset.y) > 40:
			continue
		_struck.append(i)
		_hit(game, enemy, spec.damage)
	_previous_front = front

func _nearest(game, from: Vector2, radius: float) -> Dictionary:
	var result := {}
	for enemy in game.enemies:
		if enemy.hp <= 0 or _struck.any(func(other): return is_same(enemy, other)):
			continue
		if "traversal" in game and game.traversal.blocked(from - Vector2(0, 22), _point(enemy, game) - Vector2(0, 22)):
			continue
		var distance := from.distance_to(_point(enemy, game))
		if distance <= radius:
			radius = distance
			result = enemy
	return result

func _chain(game) -> void:
	var anchor := origin
	for hop in 3:
		var enemy := _nearest(game, anchor, spec.reach if hop == 0 else JUMP_RANGE)
		if enemy.is_empty():
			break
		_struck.append(enemy)
		anchor = _point(enemy, game)
		_hit(game, enemy, spec.damage - hop * 6)

func blade_spread(distance: float) -> float:
	return minf(20, distance * 0.22)
