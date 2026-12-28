extends Node2D

const GROUND := 300.0
const SPEED := 180.0
const WIDTH := 1120.0
const WEAPONS := ["Greatsword", "Longsword", "Daggers"]
var room := 0
var weapon := 0
var rarity := 0
var camera_x := 0.0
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
	velocity.x = facing * 350.0 if dodge_time > 0 else move_toward(velocity.x,target,1400*delta)
	velocity.y += 850 * delta
	var old_y := hero.y
	hero += velocity * delta
	hero.x = clampf(hero.x,20,WIDTH-20)
	if velocity.y >= 0:
		for platform in platforms:
			if old_y <= platform.position.y and hero.y >= platform.position.y and hero.x >= platform.position.x and hero.x <= platform.end.x:
				hero.y = platform.position.y
				velocity.y = 0
				jumps = 0
	if hero.y >= GROUND:
		hero.y = GROUND
		velocity.y = 0
		jumps = 0
	camera_x = lerpf(camera_x,clampf(hero.x-270,0,WIDTH-640),minf(1,delta*7))
	for enemy in enemies:
		if enemy.hp <= 0:
			continue
		enemy.hurt = maxf(0,enemy.hurt-delta)
		if enemy.hurt > 0:
			continue
		var distance: float = hero.x-enemy.x
		var kind: int = enemy.kind
		var reach: float = [36.0,235.0,45.0,82.0][kind]
		var pace: float = [56.0,38.0,115.0,48.0][kind]
		var windup: float = [0.75,1.15,0.52,1.05][kind]
		if enemy.timer < 0:
			enemy.timer = minf(0,enemy.timer+delta)
		elif enemy.timer == 0 and absf(distance) > reach:
			enemy.x += signf(distance)*pace*delta
			enemy.dir = signf(distance)
		else:
			if enemy.timer == 0:
				enemy.dir = signf(distance)
			enemy.timer += delta
			if enemy.timer >= windup:
				enemy.timer = -0.55
				if kind == 1:
					arrows.append({"p":Vector2(enemy.x,GROUND-30),"v":enemy.dir*260.0})
				elif absf(distance) < reach+20 and hero.y > GROUND-50 and distance*enemy.dir >= -12:
					hurt_player([12,9,14,25][kind])
	for i in range(arrows.size()-1,-1,-1):
		var shot: Dictionary = arrows[i]
		var pos: Vector2 = shot.p
		pos.x += shot.v*delta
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
	if cleared() and hero.x > WIDTH-65:
		if room == 2:
			won = true
		else:
			room += 1
			hp = mini(100,hp+25)
			load_room()

func _draw() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color("#131b2b"))
	for i in range(13):
		var x := float(i * 57) - camera_x * 0.12
		var h := float(85 + (i * 43) % 120)
		draw_rect(Rect2(x, 270 - h, 42, h), Color("#202b3e"))
		draw_rect(Rect2(x + 8, 278 - h, 5, h - 8), Color("#2d394b"))
	for i in range(9):
		var x := float(i * 84) - camera_x * 0.23
		draw_rect(Rect2(x, 90, 12, 210), Color("#334050"))
		draw_rect(Rect2(x - 5, 87, 22, 8), Color("#485469"))
		draw_rect(Rect2(x-4,161,8,16),Color("#a56c43"))
		var flame := 3.0+sin(elapsed*10+i)*2.0
		draw_circle(Vector2(x,156),26,Color(0.9,0.42,0.13,0.055))
		draw_circle(Vector2(x,156),15,Color(0.9,0.42,0.13,0.085))
		draw_rect(Rect2(x-3,150-flame,6,9+flame),Color("#df8548"))
		draw_rect(Rect2(x-1,154-flame,2,7+flame),Color("#ffe3a2"))
	for i in range(18):
		var bx := fposmod(float(i*41)-camera_x*0.4,740)-40
		var by := float(110+(i*29)%170)
		draw_line(Vector2(bx,by),Vector2(bx+28,by),Color("#394151"),1)
	draw_rect(Rect2(0, 300, 640, 60), Color("#272a35"))
	for i in range(32):
		draw_rect(Rect2(i * 20, 300, 19, 5), Color("#69717d"))
		draw_rect(Rect2(i * 20, 307, 19, 12), Color("#3d424e"))
	for platform in platforms:
		draw_rect(Rect2(platform.position-Vector2(camera_x,0),platform.size),Color("#53566a"))
		draw_rect(Rect2(platform.position-Vector2(camera_x,0),Vector2(platform.size.x,3)),Color("#8b8b94"))
	for drop in drops:
		var x: float = drop.x-camera_x
		draw_line(Vector2(x-8,292),Vector2(x+8,270),Color("#8fe5ac") if drop.rarity else Color("#d5d9de"),4)
	for shot in arrows:
		var p: Vector2 = shot.p-Vector2(camera_x,0)
		draw_line(p,p-Vector2(signf(shot.v)*15,0),Color("#e4b56b"),3)
	for particle in particles:
		draw_rect(Rect2(particle.p-Vector2(camera_x,0),Vector2(3,3)),particle.color)
	if cleared():
		draw_rect(Rect2(WIDTH-camera_x-48,235,26,65),Color("#53a987"))
	draw_set_transform(Vector2(roundf(hero.x - camera_x + sin(elapsed * 90) * shake), roundf(hero.y)), 0, Vector2(facing, 1))
	var bob := roundf(sin(elapsed * 17) * 4) if absf(velocity.x) > 5 else roundf(sin(elapsed * 3))
	if dodge_time > 0:
		draw_set_transform(Vector2(roundf(hero.x-camera_x),roundf(hero.y-18)),facing * TAU * (1.0-dodge_time/0.20),Vector2(facing,1))
	elif hp <= 0:
		draw_set_transform(Vector2(roundf(hero.x-camera_x),roundf(hero.y-12)),PI/2,Vector2(facing,1))
	if parry > 0:
		draw_arc(Vector2(0,-29),32,-1.5,1.5,24,Color("#f2d483"),3)
	draw_colored_polygon(PackedVector2Array([Vector2(-5,-38),Vector2(-21,-37),Vector2(-32,-22+bob),Vector2(-19,-26+bob),Vector2(-9,-16)]),Color("#843e49"))
	var body := Color("#343d55") if invulnerable <= 0 else Color("#76899c")
	draw_rect(Rect2(-11,-37,22,23),Color("#181d2b"))
	draw_rect(Rect2(-9,-35,18,19),body)
	draw_rect(Rect2(-7,-34,3,14),Color("#53647b"))
	draw_line(Vector2(-6,-34),Vector2(7,-20),Color("#9a7958"),2)
	draw_rect(Rect2(1,-29,5,3),Color("#59c3cf"))
	draw_rect(Rect2(-12,-38,10,9),Color("#586777"))
	draw_rect(Rect2(-12,-38,10,2),Color("#a3b2bb"))
	draw_rect(Rect2(-10, -38, 10, 7), Color("#8992a1"))
	draw_rect(Rect2(-8,-48,15,13),Color("#6b4a40"))
	draw_rect(Rect2(-6,-47,13,10),Color("#dca579"))
	draw_rect(Rect2(5,-40,3,2),Color("#f1c79b"))
	draw_rect(Rect2(-7,-49,3,10),Color("#a97549"))
	draw_colored_polygon(PackedVector2Array([Vector2(-10,-43),Vector2(-11,-55),Vector2(-4,-52),Vector2(1,-59),Vector2(4,-51),Vector2(11,-53),Vector2(8,-43)]), Color("#eac477"))
	draw_line(Vector2(-8,-51),Vector2(-4,-55),Color("#fff0b0"),2)
	draw_line(Vector2(-2,-51),Vector2(1,-56),Color("#fff0b0"),2)
	draw_rect(Rect2(3,-44,3,2),Color("#284e72"))
	draw_rect(Rect2(5,-44,1,1),Color("#adf6ff"))
	draw_rect(Rect2(-9,-17,7,17-bob), Color("#414a60"))
	draw_rect(Rect2(2,-17,7,17+bob), Color("#414a60"))
	draw_rect(Rect2(-10,-4-bob,10,4), Color("#1c202c"))
	draw_rect(Rect2(2,-4+bob,11,4), Color("#1c202c"))
	draw_rect(Rect2(-10,-25,20,4),Color("#9c674b"))
	draw_rect(Rect2(-1,-26,5,5),Color("#c1b09a"))
	draw_rect(Rect2(-9,-20,4,7),Color("#675245"))
	draw_rect(Rect2(7,-35,5,13),Color("#b48769"))
	draw_rect(Rect2(8,-25,5,6),Color("#313b4b"))
	draw_rect(Rect2(-8,-13,4,6),Color("#71808c"))
	draw_rect(Rect2(4,-13,4,6),Color("#71808c"))
	if attack_time > 0:
		var a := -1.6 + (1.0 - attack_time / (attack_duration)) * 3.2
		draw_line(Vector2(7,-29), Vector2(7,-29) + Vector2(cos(a),sin(a))*[68.0,48.0,30.0][weapon], Color("#cddbe6"), [10.0,6.0,4.0][weapon])
		draw_arc(Vector2(7,-29), [72.0,52.0,34.0][weapon], a-0.65, a, 16, Color("#8be4f3"), 5)
	else:
		var blade_end: Vector2 = [Vector2(-40,-63),Vector2(-25,-55),Vector2(-10,-46)][weapon]
		draw_line(Vector2(8,-30),blade_end,Color("#293342"),[13.0,8.0,5.0][weapon])
		draw_line(Vector2(8,-32),blade_end+Vector2(0,-2),Color("#9eafbf"),[8.0,5.0,3.0][weapon])
		draw_line(Vector2(7,-31),Vector2(-2,-36),Color("#68c3cf"),2)
		draw_line(Vector2(8,-30),Vector2(16,-25),Color("#97664c"),5)
	draw_set_transform(Vector2.ZERO)
	for enemy in enemies:
		if enemy.hp <= 0:
			continue
		var x: float = enemy.x-camera_x
		var h: int = [44,40,32,88][enemy.kind]
		var tint: Color = Color("#f9e5d4") if enemy.hurt > 0 else (Color("#d78757") if enemy.timer > 0.25 else [Color("#657e77"),Color("#74628b"),Color("#9a5c55"),Color("#7b8296")][enemy.kind])
		var half_width: float = 23.0 if enemy.kind == 3 else 12.0
		draw_rect(Rect2(x-half_width-2,GROUND-h,half_width*2+4,h),Color("#19202b"))
		draw_rect(Rect2(x-half_width,GROUND-h,half_width*2,h-5),tint)
		draw_rect(Rect2(x-half_width,GROUND-h,half_width*2,5),Color("#a0a6ad"))
		draw_rect(Rect2(x-9,GROUND-7,7,7),Color("#20242c"))
		draw_rect(Rect2(x+2,GROUND-7,7,7),Color("#20242c"))
		var arm: Vector2 = Vector2(enemy.dir*(half_width+10),GROUND-h+14)
		draw_line(Vector2(x,GROUND-h+12),Vector2(x,0)+arm,Color("#414c59"),7)
		if enemy.kind == 1:
			draw_arc(Vector2(x+enemy.dir*14,GROUND-h+18),16,-1.5,1.5,12,Color("#b48b60"),2)
		elif enemy.kind == 3:
			draw_line(Vector2(x,GROUND-h+15),Vector2(x+enemy.dir*42,GROUND-h-12),Color("#888a93"),5)
			draw_rect(Rect2(x+enemy.dir*42-12,GROUND-h-22,24,20),Color("#666e7b"))
		else:
			draw_line(Vector2(x+enemy.dir*10,GROUND-h+18),Vector2(x+enemy.dir*26,GROUND-h-3),Color("#a9b5b8"),4)
		if enemy.timer > 0.25:
			draw_arc(Vector2(x,GROUND-h-22),5,0,TAU,12,Color("#f4b35e"),2)
		draw_rect(Rect2(x-8,GROUND-h-8,16,14),Color("#374743"))
		draw_rect(Rect2(x-5,GROUND-h-4,10,3),Color("#ecb16a"))
		draw_rect(Rect2(x-16,GROUND-h-15,32,3),Color("#3a2831"))
		draw_rect(Rect2(x-16,GROUND-h-15,32*maxf(0,enemy.hp)/float(enemy.max_hp),3),Color("#c25858"))
	draw_rect(Rect2(18,18,124,10),Color("#432c38"))
	draw_rect(Rect2(20,20,120*hp/100.0,6),Color("#d96464"))
	draw_string(font,Vector2(18,15),"ASHBOUND  0.3.0",HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("#dce4ef"))
	draw_string(font,Vector2(180,20),"FALLEN CITADEL  %d/3  |  %s" % [room+1,WEAPONS[weapon]],HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("#dce4ef"))
	if cleared() and not won:
		draw_string(font,Vector2(260,42),"EXIT  >>",HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("#8fe5ac"))
	for key in buttons:
		var p: Vector2 = buttons[key]
		draw_circle(p,25,Color(0.10,0.14,0.20,0.72))
		draw_arc(p,25,0,TAU,32,Color("#7e8ba0"),1.5)
		var label: String = {"left":"<","right":">","jump":"JUMP","attack":"HIT","dodge":"ROLL","parry":"PARRY","loot":"LOOT"}[key]
		draw_string(font,p+Vector2(-font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,11).x/2,4),label,HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color.WHITE)
	if hp <= 0 or won:
		draw_rect(Rect2(150,120,340,90),Color(0.06,0.08,0.13,0.92))
		draw_string(font,Vector2(215,155),"DEFEATED" if hp <= 0 else "CITADEL CLEARED",HORIZONTAL_ALIGNMENT_LEFT,-1,24,Color.WHITE)
		draw_string(font,Vector2(185,185),"R to restart / tap to restart",HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color.WHITE)
