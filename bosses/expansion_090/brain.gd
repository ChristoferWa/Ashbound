extends "res://enemies/combatant.gd"

# Warning, recovery, forward length (zero for spells), power, height.
const MOVES := {
	"Great axe":[.92,.88,132,18,65], "Ice spires":[.95,.74,0,13,60], "Rime bolts":[.82,.8,0,11,0],
	"Crater":[1.05,1.22,0,18,44], "Lava vents":[1.1,1.05,0,15,38], "Sweep":[1.18,1.1,166,19,32],
	"Vespers":[.85,.78,0,12,0], "Ritual":[1.65,1.0,0,0,0], "Anathema":[1,.77,0,15,100],
	"Crozier":[.72,.7,94,15,55], "Shift":[.86,.34,0,0,0], "Void lance":[.84,.77,190,17,50],
	"Eclipse":[.94,.76,0,16,85], "Nightfall":[.76,.73,0,13,0],
	"Pike":[.78,.74,125,13,42], "Pounce":[.8,.82,172,14,46],
	"Bash":[.69,.75,83,15,64], "Bite":[.73,.8,114,15,60],
}
var lift := 0.0
var zones := []
var shots := []
var row: Array
var depth: int
var cursor := 0
var summons := 0
var ritual_hp := 0
var destination := 0.0
var anchor := 0.0
var moving := false
var follow := ""
var interrupted := false

func _init(spec: Array, level: int) -> void:
	row = spec
	depth = level
	remaining = .5

func _zone(x: float, radius: float, height: float, duration := .2) -> void:
	zones.append({x=x, radius=radius, height=height, life=duration, hit=false})

func _begin(game, e: Dictionary, move: String) -> void:
	if move == "Ritual" and summons >= 2:
		move = "Anathema"
	var m: Array = MOVES[move]
	var haste := .84 if phase > 1 and e.kind == 40 else 1.0
	prepare(move, m[0]*haste, m[1]*haste, m[2], m[3]+depth-1)
	anchor = e.x
	ritual_hp = e.hp
	interrupted = false
	moving = false
	var target: float = game.hero.x
	zones.clear()
	match move:
		"Shift":
			destination = target + (114 if target < game.WIDTH/2 else -114)
		"Crater":
			_zone(anchor, 88, m[4])
		"Ice spires","Lava vents","Anathema","Eclipse":
			_zone(target, 37, m[4], 1.42 if move in ["Ice spires","Lava vents"] else .32)
			var gap := 185 if move == "Eclipse" else 208
			_zone(target + gap*e.dir, 35, m[4])
			if phase > 1:
				_zone(target - gap*e.dir, 35, m[4])
		_:
			if reach > 0:
				_zone(anchor + e.dir*reach*.5, reach*.5, m[4])

func _release(game, e: Dictionary) -> void:
	state = State.ACTIVE
	remaining = .24
	match attack:
		"Shift":
			e.x = destination
			if e.kind == 43:
				follow = "Void lance"
		"Ritual":
			summons += 1
			e.call_guard = true
		"Rime bolts","Vespers","Nightfall":
			var count := 2 if attack == "Rime bolts" else 3
			for i in count:
				var high := attack == "Vespers" and i == 1
				shots.append({power=damage, x=anchor, y=game.GROUND-(69 if high else 22),
					v=e.dir*(250 if attack == "Nightfall" else 196), delay=i*.34})
			remaining = .34*count
		"Pounce":
			e.x = clampf(anchor + reach*e.dir, 40, game.WIDTH-40)
		"Eclipse":
			if phase == 2:
				follow = "Nightfall"
	if e.kind == 41 and phase == 2 and attack == "Crater":
		follow = "Lava vents"

func _resolve(game, delta: float) -> void:
	if state != State.WINDUP:
		_resolve_zones(game,delta)
	for s in shots.duplicate():
		s.delay -= delta
		if s.delay > 0:
			continue
		s.x += s.v*delta
		if absf(s.x-game.hero.x) < 14 and absf(s.y-game.hero.y+24) < 24:
			game.hurt_player(s.power)
			shots.erase(s)
		elif s.x < 0 or s.x > game.WIDTH:
			shots.erase(s)

func _resolve_zones(game, delta: float) -> void:
	for z in zones.duplicate():
		if not z.hit and absf(game.hero.x-z.x) <= z.radius and game.hero.y > game.GROUND-z.height:
			z.hit = true
			game.hurt_player(damage)
		z.life -= delta
		if z.life <= 0:
			zones.erase(z)

func tick(game, e: Dictionary, delta: float) -> void:
	if e.hp <= 0:
		return
	if phase == 1 and not row[5].is_empty() and e.hp*2 <= e.max_hp:
		phase = 2
		cursor = 0
		follow = ""
		zones.clear()
		shots.clear()
		state = State.RECOVER
		remaining = .92
		attack = "Ascension"
		game.burst(Vector2(e.x,game.GROUND-40),Color(row[3]))
	_resolve(game, delta)
	remaining -= delta
	match state:
		State.APPROACH:
			var dx: float = game.hero.x-e.x
			if dx != 0:
				e.dir = signf(dx)
			var rotation: Array = row[3+phase]
			var next: String = rotation[cursor % rotation.size()] if follow == "" else follow
			var distance := float(MOVES[next][2])
			moving = absf(dx) > (distance*.81 if distance > 0 else (72 if next == "Crater" else 210))
			if moving:
				e.x = move_toward(e.x,game.hero.x,row[2]*delta)
			if remaining <= 0 and not moving:
				if follow == "":
					cursor += 1
				follow = ""
				_begin(game,e,next)
		State.WINDUP:
			if attack == "Ritual" and ritual_hp-e.hp >= 22:
				interrupted = true
				state = State.RECOVER
				remaining = 1.2
			elif remaining <= 0:
				_release(game,e)
		State.ACTIVE:
			if remaining <= 0:
				state = State.RECOVER
				remaining = recovery
		State.RECOVER:
			if remaining <= 0:
				state = State.APPROACH
				remaining = .12
