extends RefCounted

enum State { APPROACH, WINDUP, ACTIVE, RECOVER }
var state := State.APPROACH
var remaining := 0.0
var attack := ""
var anticipation := 0.0
var recovery := 0.0
var reach := 0.0
var damage := 0
var travel := 0.0
var speed := 0.0
var spent := false
var phase := 1

func prepare(move: String, warning: float, rest: float, length: float, power: int,
		distance := 0.0, velocity := 0.0) -> void:
	attack = move
	anticipation = warning
	remaining = warning
	recovery = rest
	reach = length
	damage = power
	travel = distance
	speed = velocity
	spent = false
	state = State.WINDUP

func decide(_enemy: Dictionary, _distance: float, _delta: float) -> void:
	pass

func tick(game, enemy: Dictionary, delta: float) -> void:
	enemy.timer = 0.0
	if enemy.hp <= 0 or enemy.hurt > 0:
		return
	var dx: float = game.hero.x - enemy.x
	match state:
		State.APPROACH:
			if dx != 0:
				enemy.dir = signf(dx)
			decide(enemy, absf(dx), delta)
			enemy.x = clampf(enemy.x, 30, game.WIDTH - 30)
		State.WINDUP:
			remaining -= delta
			enemy.timer = (1.0 - remaining / anticipation) * game.EnemyVisual.WINDUP[enemy.kind]
			if remaining <= 0:
				state = State.ACTIVE
		State.ACTIVE:
			var step := minf(travel, speed * delta)
			var before: float = enemy.x
			enemy.x = clampf(before + step * enemy.dir, 30, game.WIDTH - 30)
			travel -= step
			var floor_y: float = enemy.get("floor_y", game.GROUND)
			if "traversal" in game:
				enemy.x = game.traversal.limit_x(Vector2(before, floor_y), enemy.x, 30)
			if attack == "Arrow":
				game.arrows.append({"p": Vector2(before, floor_y - 30), "v": enemy.dir * 240.0})
			else:
				var forward: float = dx * enemy.dir
				var height := 24 if attack == "Sweep" else 38
				var clear := true
				if "traversal" in game:
					clear = not game.traversal.blocked(Vector2(enemy.x, floor_y - 20), game.hero - Vector2(0, 20))
				if clear and not spent and forward >= 0 and forward <= reach + absf(enemy.x - before) and game.hero.y > floor_y - height and game.hero.y < floor_y + 36:
					spent = true
					game.hurt_player(damage)
			enemy.timer = -0.55
			if travel <= 0 or enemy.x == before:
				state = State.RECOVER
				remaining = recovery
		State.RECOVER:
			remaining -= delta
			enemy.timer = -0.3 * maxf(0, remaining / recovery)
			if remaining <= 0:
				state = State.APPROACH
