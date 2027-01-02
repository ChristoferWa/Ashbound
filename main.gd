extends Node2D

const EnemyVisual = preload("res://visuals/enemy_visual.gd")
const BossVisual = preload("res://visuals/boss_visual.gd")
var visuals: Array[EnemyVisual] = []
const ExitGate = preload("res://visuals/exit_gate.gd")
var art: Node2D
var traversal := preload("res://traversal/room.gd").new()
@onready var player_visual = $PlayerVisual

const GROUND := 300.0
const SPEED := 180.0
const WIDTH := 1120.0
const WEAPONS := ["Greatsword", "Longsword", "Daggers", "Spear", "Warhammer", "Axe"]
var room := 0
var weapon := 0
var rarity := 0
var camera := preload("res://camera/rig.gd").new()
# World x at the left edge of the view. Assigning cuts instead of easing.
var camera_x: float:
	get:
		return camera.position.x
	set(value):
		camera.place(self, value)
var parry := 0.0
var combo_window := 0.0
var attack_duration := 0.4
var pending_hit := false
var won := false
var drops: Array[Dictionary] = []
var arrows: Array[Dictionary] = []
var particles: Array[Dictionary] = []
var platforms: Array[Rect2] = []

var hero := Vector2(90, GROUND)
var velocity := Vector2.ZERO
var facing := 1
var jumps := 0
var hp := 100
var combo := 0
var attack_time := 0.0
var dodge_time := 0.0
var cooldown := 0.0
var invulnerable := 0.0
var enemies: Array[Dictionary] = []
var fingers: Dictionary = {}
var shake := 0.0
var freeze := 0.0
var elapsed := 0.0
var buttons := {"left": Vector2(38, 322), "right": Vector2(104, 322), "jump": Vector2(510, 325), "attack": Vector2(606, 269), "dodge": Vector2(606, 331), "parry": Vector2(545, 255), "loot": Vector2(320, 325)}
var font := ThemeDB.fallback_font

func _ready() -> void:
	reset_game()
	player_visual.sync_from_game(self)

func reset_game() -> void:
	hero = Vector2(90, GROUND)
	velocity = Vector2.ZERO
	hp = 100
	jumps = 0
	combo = 0
	attack_time = 0.0
	dodge_time = 0.0
	cooldown = 0.0
	invulnerable = 0.0
	freeze = 0.0
	fingers.clear()
	room = 0
	weapon = 0
	rarity = 0
	won = false
	load_room()

func load_room() -> void:
	hero = Vector2(65, GROUND)
	velocity = Vector2.ZERO
	camera_x = 0
	jumps = 0
	attack_time = 0
	pending_hit = false
	dodge_time = 0
	parry = 0
	cooldown = 0
	invulnerable = 0
	combo_window = 0
	enemies.clear()
	drops.clear()
	arrows.clear()
	particles.clear()
	platforms.clear()
	if room < 2:
		platforms.append(Rect2(190, 225, 125, 12))
		platforms.append(Rect2(445, 174, 110, 12))
		platforms.append(Rect2(690, 228, 140, 12))
	match room:
		0:
			spawn(310, 0)
			spawn(625, 1)
			spawn(910, 0)
		1:
			spawn(280, 2)
			spawn(550, 1)
			spawn(830, 2)
			spawn(980, 0)
		2:
			spawn(750, 3)
	visuals.clear()
	for enemy in enemies:
		visuals.append(BossVisual.new() if enemy.kind == 3 else EnemyVisual.new(enemy.kind))
	if is_instance_valid(art):
		art.free()
	art = load("res://environment/room_%d.tscn" % room).instantiate()
	art.z_index = -1
	add_child(art)
	art.set_platforms(platforms)
	art.set_camera_x(camera_x)

func spawn(x: float, kind: int) -> void:
	var health: int = [65, 45, 50, 320][kind]
	enemies.append({"x": x, "hp": health, "max_hp": health, "timer": 0.0, "kind": kind, "hurt": 0.0, "dir": -1.0})

func cleared() -> bool:
	return enemies.all(func(e): return e.hp <= 0)

func burst(pos: Vector2, tint: Color) -> void:
	for i in range(12):
		particles.append({"p": pos, "v": Vector2(randf_range(-100,100),randf_range(-110,20)), "life": randf_range(0.15,0.4), "color": tint})

func hurt_player(amount: int) -> void:
	if parry > 0:
		parry = 0
		invulnerable = 0.35
		freeze = 0.06
		burst(hero + Vector2(0,-30), Color("#f5d580"))
		return
	if invulnerable > 0:
		return
	hp = maxi(0,hp-amount)
	invulnerable = 0.65
	shake = 6
	burst(hero + Vector2(0,-25),Color("#d45e58"))

func strike() -> void:
	var reach: float = [85.0,63.0,43.0][weapon]
	var power: int = [29,21,13][weapon] + rarity * 4
	if combo == 3:
		power = int(power * 1.5)
	for enemy in enemies:
		var offset: float = enemy.x - hero.x
		if enemy.hp > 0 and absf(offset) < reach and offset * facing >= -15 and hero.y > GROUND - 58:
			enemy.hp -= power
			enemy.hurt = 0.16
			enemy.timer = maxf(0, enemy.timer - 0.18)
			enemy.x = clampf(enemy.x + facing * (9 if enemy.kind == 3 else 20),30,WIDTH-30)
			burst(Vector2(enemy.x,GROUND-30),Color("#f0c77e"))
			shake = 5 if weapon == 0 else 3
			freeze = 0.065 if weapon == 0 else 0.035
			if enemy.hp <= 0:
				drops.append({"x": enemy.x,"weapon": (weapon + randi_range(1,2)) % 3,"rarity": int(room > 0 and randf() < 0.3)})


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			var action := button_at(event.position)
			fingers[event.index] = action
			perform(action)
		else:
			fingers.erase(event.index)
	elif event is InputEventScreenDrag:
		var action := button_at(event.position)
		if fingers.get(event.index, "") != action:
			fingers[event.index] = action
			perform(action)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_SPACE: perform("jump")
			KEY_J: perform("attack")
			KEY_K: perform("dodge")
			KEY_L: perform("parry")
			KEY_E: perform("loot")
			KEY_R: reset_game()

func button_at(p: Vector2) -> String:
	for key in buttons:
		if p.distance_to(buttons[key]) < 26:
			return key
	return ""

func perform(action: String) -> void:
	if hp <= 0 or won:
		if action != "":
			reset_game()
		return
	match action:
		"jump":
			var mobile = get_node_or_null("Mobile")
			var down := Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)
			if (down or (mobile and mobile.get("joystick_down") == true)) and traversal.drop(self):
				return
			if jumps < 2:
				velocity.y = -270
				jumps += 1
		"dodge":
			if cooldown <= 0:
				dodge_time = 0.20
				cooldown = 0.7
				invulnerable = 0.24
		"parry":
			if cooldown <= 0:
				parry = 0.22
				cooldown = 0.65
		"loot":
			for i in range(drops.size()-1,-1,-1):
				if absf(drops[i].x - hero.x) < 70:
					weapon = drops[i].weapon
					rarity = drops[i].rarity
					drops.remove_at(i)
					break
		"attack":
			if attack_time <= 0 and dodge_time <= 0:
				combo = combo % 3 + 1 if combo_window > 0 else 1
				combo_window = 1.0
				attack_duration = [0.46,0.32,0.23][weapon]
				if combo == 3:
					attack_duration *= 1.25
				attack_time = attack_duration
				pending_hit = true

func _physics_process(delta: float) -> void:
	var paused := freeze > 0 or hp <= 0 or won
	_simulate(delta)
	for i in enemies.size():
		if not paused or enemies[i].hp <= 0:
			visuals[i].advance(enemies[i], delta)
	player_visual.sync_from_game(self)
	if is_instance_valid(art):
		art.set_camera_x(camera_x)

func _simulate(delta: float) -> void:
	elapsed += delta
	queue_redraw()
	if hp <= 0 or won:
		return
	if freeze > 0:
		freeze -= delta
		return
	attack_time = maxf(0,attack_time-delta)
	combo_window = maxf(0,combo_window-delta)
	parry = maxf(0,parry-delta)
	dodge_time = maxf(0,dodge_time-delta)
	cooldown = maxf(0,cooldown-delta)
	invulnerable = maxf(0,invulnerable-delta)
	shake = maxf(0,shake-delta*20)
	if pending_hit and attack_time <= attack_duration * 0.6:
		pending_hit = false
		strike()
	var direction := int(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT) or fingers.values().has("right")) - int(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT) or fingers.values().has("left"))
	if direction != 0 and dodge_time <= 0 and attack_time <= 0:
		facing = direction
	var target := direction * SPEED * (0.5 if attack_time > 0 else 1.0)
	traversal.advance(self, delta)
	var traction := 480.0 if traversal.slippery(hero) else 1400.0
	velocity.x = facing * 350.0 if dodge_time > 0 else move_toward(velocity.x,target,traction*delta)
	velocity.y += 850 * traversal.gravity(hero) * delta
	var old := hero
	hero += velocity * delta
	hero.x = traversal.limit_x(old, hero.x)
	if velocity.y >= 0:
		var floor_at := traversal.landing(old.y, hero, platforms)
		if hero.y >= floor_at:
			hero.y = floor_at
			velocity.y = 0
			jumps = 0
	else:
		var clipped := traversal.ceiling_hit(old, hero)
		if clipped > hero.y:
			hero.y = clipped
			velocity.y = 0
	camera.track(self, delta)
	traversal.finish(self, delta)
	if hp <= 0:
		return
	for enemy in enemies:
		enemy.hurt = maxf(0, enemy.hurt-delta)
	for i in range(arrows.size()-1,-1,-1):
		var shot: Dictionary = arrows[i]
		var pos: Vector2 = shot.p
		pos.x += shot.v*delta
		if traversal.blocked(shot.p, pos):
			arrows.remove_at(i)
			continue
		shot.p = pos
		if pos.x < 0 or pos.x > WIDTH:
			arrows.remove_at(i)
		elif pos.distance_to(hero+Vector2(0,-28)) < 19:
			hurt_player(10)
			arrows.remove_at(i)
	for i in range(particles.size()-1,-1,-1):
		var p: Dictionary = particles[i]
		p.life -= delta
		p.p += p.v*delta
		p.v += Vector2(0,260*delta)
		if p.life <= 0:
			particles.remove_at(i)
	if not has_method("_travel") and cleared() and hero.x > WIDTH-65:
		if room == 2:
			won = true
		else:
			room += 1
			hp = mini(100,hp+25)
			load_room()

func _draw() -> void:
	if cleared() and not won and WIDTH - camera_x < camera.view_size().x + 90:
		ExitGate.paint(self, Vector2(roundf(WIDTH - camera_x - 44), GROUND), art.biome if is_instance_valid(art) and "biome" in art else 1)
	traversal.paint(self, camera_x)
	for drop in drops:
		var x: float = drop.x-camera_x
		var y: float = drop.get("y", GROUND)
		draw_line(Vector2(x-8,y-8),Vector2(x+8,y-30),Color("#8fe5ac") if drop.rarity else Color("#d5d9de"),4)
	for shot in arrows:
		var p: Vector2 = shot.p-Vector2(camera_x,0)
		draw_line(p,p-Vector2(signf(shot.v)*15,0),Color("#e4b56b"),3)
	for particle in particles:
		draw_rect(Rect2(particle.p-Vector2(camera_x,0),Vector2(3,3)),particle.color)
	if parry > 0:
		draw_set_transform(Vector2(roundf(hero.x-camera_x), roundf(hero.y)), 0, Vector2(facing, 1))
		draw_arc(Vector2(0,-29),32,-1.5,1.5,24,Color("#f2d483"),3)
		draw_set_transform(Vector2.ZERO)
	for i in enemies.size():
		visuals[i].paint(self, enemies[i], Vector2(enemies[i].x - camera_x, enemies[i].get("floor_y", GROUND)))
