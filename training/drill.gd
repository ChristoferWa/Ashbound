extends RefCounted

const WINDUP := .75
const REACH := 86
var origin: float
var motion := 0.0
var recovery := 0.9
var warning := 0.0
var swing := 0.0
var mode: String

func _init(type: String, x: float):
	mode = type
	origin = x

func tick(game, target: Dictionary, delta: float) -> void:
	motion += delta
	target.x = origin + (sin(motion * 1.65) * 74 if mode == "moving" else 0.0)
	if mode != "sparring" or target.hp <= 0:
		return
	swing = maxf(0, swing - delta)
	var distance: float = game.hero.x - origin
	if warning > 0:
		warning = maxf(0, warning - delta)
		if warning == 0:
			swing = .18
			recovery = 1.2
			if distance * target.dir >= -5 and absf(distance) <= REACH and game.hero.y > game.GROUND - 44:
				game.hurt_player(16)
	else:
		recovery = maxf(0, recovery - delta)
		if recovery == 0 and absf(distance) <= REACH:
			target.dir = 1 if distance > 0 else -1
			warning = WINDUP
