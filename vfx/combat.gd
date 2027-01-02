extends Node2D

const Longsword = preload("res://vfx/longsword.gd")
const Game = preload("res://main.gd")
@onready var game := get_parent() as Game

const Sound = preload("res://audio/combat.gd")
const COLORS := ["afdfff","85eacf","ed92c8","b2eff9","ffc575","ff9564","d1f6ff","71e7ca","f2cd84","ff8763","beacfa","eb6960"]
var sound := Sound.new()
var flashes: Array[Dictionary] = []
const LIFE := 0.58
const LIMIT := 16
var numbers: Array[Dictionary] = []
var hero_hp := -1
var last_room := -1
var previous_attack := 0.0
var previous_hp := {}
var last_invulnerability := 0.0

func _ready() -> void:
	add_child(sound)

func _physics_process(delta: float) -> void:
	# Room loads replace all visual identities, including same-room retries.
	var replaced := not previous_hp.is_empty() and (game.visuals.is_empty() or not previous_hp.has(game.visuals[0]))
	if game.room != last_room or replaced:
		last_room = game.room
		numbers.clear()
		flashes.clear()
		hero_hp = -1
	for i in range(numbers.size()-1,-1,-1):
		numbers[i].age += delta
		if numbers[i].age >= LIFE:
			numbers.remove_at(i)
	if game.hp < hero_hp:
		_number(game.hero, hero_hp-game.hp, true)
	hero_hp = game.hp
	for flash in flashes:
		flash.age += delta
	flashes = flashes.filter(func(f): return f.age < 0.17)
	if game.attack_time > previous_attack:
		sound.cue(Sound.Cue.JAB if game.weapon in [2,3,6] else Sound.Cue.CUT, game.weapon)
	previous_attack = game.attack_time
	# Visual instances are fresh on each room load, even after a reset.
	var current := {}
	for i in game.enemies.size():
		var enemy := game.enemies[i]
		var visual := game.visuals[i]
		current[visual] = enemy.hp
		var before: int = previous_hp.get(visual, enemy.hp)
		if enemy.hp < previous_hp.get(visual, enemy.max_hp):
			var feet := Vector2(enemy.x, enemy.get("y", enemy.get("floor_y",game.GROUND)))
			if enemy.hp < before and (not enemy.has("summoner") or game.enemies[enemy.summoner].hp > 0):
				_number(feet, before-enemy.hp, false)
			_feedback(feet - Vector2(0,30), Sound.Cue.HIT, Color(COLORS[game.weapon]))
	previous_hp = current
	# hurt_player assigns these exact windows after the countdown tick.
	if game.invulnerable != last_invulnerability:
		if is_equal_approx(game.invulnerable, 0.35) and game.freeze > 0:
			_feedback(game.hero + Vector2(game.facing * 18,-28), Sound.Cue.PARRY, Color("ffdc86"))
		elif is_equal_approx(game.invulnerable, 0.65):
			_feedback(game.hero - Vector2(0,25), Sound.Cue.DAMAGE, Color("d45e58"))
	last_invulnerability = game.invulnerable
	queue_redraw()

func _feedback(point: Vector2, event: Sound.Cue, tint: Color) -> void:
	sound.cue(event, game.weapon if event == Sound.Cue.HIT else 1)
	flashes.append({p=point, age=0.0, tint=tint, event=event, id=game.weapon})

func _number(feet: Vector2, amount: int, incoming: bool) -> void:
	if numbers.size() >= LIMIT:
		numbers.pop_front()
	# Leave the name, charge meter and ground lane clear. Stack nearby hits.
	var point := feet - Vector2(0, 130)
	if incoming:
		point.x -= game.facing * 38
	# Near the upper edge, place text beside the actor instead of above the HUD.
	if game.camera.world_to_screen(point).y < 80:
		point = feet + Vector2(48 if feet.x < game.hero.x else -48, -22)
	var origin := point
	for slot in LIMIT:
		point = origin + Vector2([0,48,-48,96][slot / 4], -20 * (slot % 4))
		var occupied := false
		for other in numbers:
			if absf(other.p.x-point.x) < 44 and absf(other.p.y-point.y) < 20:
				occupied = true
				break
		if not occupied:
			break
	numbers.append({p=point, age=0.0, text=("-" if incoming else "") + str(amount), incoming=incoming})

func _draw() -> void:
	if game.hp > 0 and not game.won:
		var marker: Vector2 = game.player_visual.position - Vector2(0,60)
		for side in [-1,1]:
			var end := marker + Vector2(6*side,-5)
			draw_line(marker,end,Color("14111d"),5)
			draw_line(marker,end,Color("9effdd"),2)
	if game.attack_time > 0 and game.hp > 0 and game.dodge_time <= 0 and game.invulnerable <= 0.50:
		_trail()
	for flash in flashes:
		_impact(flash)
	for spark in game.particles:
		var head: Vector2 = (spark.p - Vector2(game.camera_x, 0)).round()
		var tint: Color = spark.color
		var strength := minf(1, spark.life * 6)
		var tail: Vector2 = (spark.v * 0.065 * strength).round()
		draw_line(head - tail, head, Color(tint, strength * 0.6), 2)
		draw_rect(Rect2(head - Vector2.ONE, Vector2(5, 5)), Color(tint, strength * 0.23))
		draw_rect(Rect2(head, Vector2(2, 2)), tint.lightened(strength * 0.8))

	for n in numbers:
		var alpha := minf(1, (LIFE-n.age)*6)
		var tint := Color("ff8882") if n.incoming else Color("fff3bf")
		var point: Vector2 = (n.p - Vector2(game.camera_x + 32, n.age*28)).round()
		draw_string_outline(game.font,point,n.text,HORIZONTAL_ALIGNMENT_CENTER,64,15,4,Color(Color.BLACK,alpha))
		draw_string(game.font,point,n.text,HORIZONTAL_ALIGNMENT_CENTER,64,15,Color(tint,alpha))

func _impact(f: Dictionary) -> void:
	var center: Vector2 = (f.p - Vector2(game.camera_x,0)).round()
	var t: float = f.age / 0.17
	var heavy: bool = f.id in [0,4,5,8,11]
	var guard: bool = f.event == Sound.Cue.PARRY
	var count := 12 if guard else (9 if heavy else 6)
	var tint := Color(f.tint,1-t)
	for i in count:
		var ray := Vector2.from_angle(TAU * i / count + 0.35)
		if f.id in [3,6] and not guard:
			ray.y *= 0.42
		var length := (26 if guard or heavy else 17) - i % 3 * 3
		var head := center + (ray * length * sqrt(t)).round()
		draw_line(center + (ray * length * t).round(), head, tint, 2)
		draw_rect(Rect2(head,Vector2(2,2)),tint.lightened(0.65))
	if t < 0.35:
		draw_rect(Rect2(center - Vector2(2,7),Vector2(4,14)),Color.WHITE)
		draw_rect(Rect2(center - Vector2(7,2),Vector2(14,4)),Color.WHITE)

func _trail() -> void:
	var phase := 1.0 - game.attack_time / game.attack_duration
	phase = preload("res://arsenal/art.gd").phase(game, phase)
	if phase < 0.16 or phase > 0.84:
		return
	var id := game.weapon
	var tint := Color(COLORS[id])
	if game.rarity:
		tint = tint.lerp(Color("78ffb4"),0.4)
	if game.combo == 3:
		tint = tint.lerp(Color("ffae57"),0.6)
	var pivot: Vector2 = game.player_visual.position
	draw_set_transform(pivot,0,Vector2(game.facing,1))
	if Longsword.enabled(id, game.rarity):
		Longsword.draw(self, phase, game.rarity)
		draw_set_transform(Vector2.ZERO)
		return
	var etched := preload("res://arsenal/art.gd").TIERED.has(id) and game.rarity in [3, 4]
	if etched:
		tint = Color("ac46ff") if game.rarity == 3 else Color("ffac2d")
	var extent: float = [60,49,32,74,49,49,77,80,98,45,68,75][id]
	var width: float = [9,5,3,3,11,7,2,7,5,4,7,10][id]
	var fade := clampf((0.84-phase)*3,0,1)
	var angle := (phase - 0.4) * (3.4 if phase < 0.4 else 0.91)
	for i in 12:
		var w := (i+1)/12.0
		var tail: float = angle - (1-w)*[0.95,0.75,0.6,0.0,0.52,0.81,0.,1.4,.48,.8,.93,.97][id]
		var color := Color(tint.lightened(w*0.55),fade*w*0.74)
		if id in [3,6]:
			var x := lerpf(-18,10,minf(phase/0.4,1)) + w*64
			draw_rect(Rect2(roundf(x),-30,6,2),color)
		else:
			var origin := Vector2(0,-27)
			draw_arc(origin,extent,tail-0.085,tail,3,color,maxf(1,width*w))
			if etched:
				var radius := extent + (3 if i % 2 else -3)
				var p := origin + Vector2.from_angle(tail) * radius
				if game.rarity == 3:
					var q := origin + Vector2.from_angle(tail-0.085) * (2*extent-radius)
					draw_line(p, q, Color("f5c5ff", fade*w), 1.5)
				else:
					draw_arc(origin,extent-5,tail-0.085,tail,3,Color("fff1a0",fade*w),2)
					if i % 3 == 0:
						draw_rect(Rect2(p.round(),Vector2(2,2)),Color("ffde60",fade))
			if id in [2,9]:
				draw_arc(origin,23,tail-0.67,tail-0.6,3,color,2)
	draw_set_transform(Vector2.ZERO)
