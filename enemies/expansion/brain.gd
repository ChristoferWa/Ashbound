extends RefCounted

const Pulse = preload("res://hazards/pulse.gd")
enum State { APPROACH, WINDUP, ACTIVE, RECOVER }
# Warning seconds, half-width, damage, effect, active seconds.
const MOVES := {
	"Fang": [0.62, 32, 9, "venom", 0.15],
	"Spit": [0.9, 36, 10, "venom", 0.85],
	"Flood": [1.05, 58, 14, "venom", 1.2],
	"Delta": [1.0, 29, 13, "venom", 1.1],
	"Rush": [0.68, 40, 12, "ember", 0.16],
	"Dive": [0.82, 36, 13, "ember", 0.14],
	"Vault": [0.92, 48, 16, "ember", 0.18],
	"Quake": [0.95, 44, 15, "ember", 0.16],
	"Cleave": [0.78, 40, 15, "bone", 0.16],
	"Thrust": [0.66, 34, 13, "bone", 0.12],
	"Raise": [0.96, 33, 14, "wraith", 0.22],
	"Seal": [1.08, 46, 18, "bone", 0.2],
	"Procession": [1.0, 34, 16, "wraith", 0.18],
}

var spec: Dictionary
var state := State.APPROACH
var phase := 1
var attack := ""
var anticipation := 0.0
var remaining := 0.0
# The adapter draws the name. The visual owns non-directional target markers.
var reach := 0.0
var travel := 0.0
var zones: Array[Pulse] = []
var cycle := 0
var origin := 0.0
var landing := 0.0
var lift := 0.0
var follow_up := false
var elapsed := 0.0

func _init(definition: Dictionary) -> void:
	spec = definition

func _prepare(game, enemy: Dictionary) -> void:
	if phase == 1 and spec.has("late") and enemy.hp * 2 <= enemy.max_hp:
		phase = 2
		cycle = 0
	var pattern: Array = spec.late if phase == 2 else spec.moves
	attack = pattern[cycle % pattern.size()]
	cycle += 1
	var move: Array = MOVES[attack]
	anticipation = move[0]
	remaining = anticipation
	elapsed = 0
	origin = enemy.x
	landing = origin
	var target: float = game.hero.x
	if attack in ["Rush", "Dive", "Vault", "Quake"]:
		landing = clampf(target, 30, game.WIDTH - 30)
	if attack in ["Fang", "Cleave", "Thrust"]:
		target = origin + enemy.dir * move[1]
	zones.clear()
	_add(target, move)
	match attack:
		"Delta": # Three islands of poison with safe gaps.
			for side in [-1, 1]:
				_add(target + side * 106, move)
		"Quake": # Secondary wave moves out from the landing.
			for side in [-1, 1]:
				_add(target + side * 100, move, 0.72)
		"Seal":
			_add(target + 120 * enemy.dir, move)
		"Procession":
			for i in [1, 2]:
				_add(target + i * 92 * enemy.dir, move, i * 0.75)
		"Raise":
			_add(target - 90 * enemy.dir, move, 0.76)
	state = State.WINDUP

func _add(x: float, move: Array, delay := 0.0) -> void:
	zones.append(Pulse.new(x, move[1], move[2], move[3], anticipation + delay, move[4]))

func tick(game, enemy: Dictionary, delta: float) -> void:
	enemy.timer = 0.0
	if enemy.hp <= 0 or enemy.hurt > 0:
		return
	match state:
		State.APPROACH:
			var dx: float = game.hero.x - enemy.x
			if dx != 0:
				enemy.dir = signf(dx)
			if absf(dx) > spec.range:
				enemy.x = move_toward(enemy.x, game.hero.x, spec.speed * delta)
			else:
				_prepare(game, enemy)
		State.WINDUP, State.ACTIVE:
			elapsed += delta
			remaining = maxf(0, anticipation - elapsed)
			var progress := 1.0 - remaining / anticipation
			if state == State.WINDUP:
				if attack in ["Dive", "Vault", "Quake"]:
					lift = 4 * progress * (1 - progress) * 54
					enemy.x = lerpf(origin, landing, progress)
				elif attack == "Rush":
					enemy.x = lerpf(origin, landing, progress ** 4)
				if remaining <= 0:
					state = State.ACTIVE
			var finished := true
			for zone in zones:
				zone.tick(game, delta, enemy.get("floor_y", game.GROUND))
				if not zone.done():
					finished = false
			if finished:
				state = State.RECOVER
				follow_up = enemy.elite and not follow_up
				remaining = 0.22 if follow_up else 1.05
		State.RECOVER:
			remaining -= delta
			if enemy.elite and not follow_up:
				enemy.x = clampf(enemy.x - enemy.dir * 72 * delta, 30, game.WIDTH - 30)
			if remaining <= 0:
				state = State.APPROACH
