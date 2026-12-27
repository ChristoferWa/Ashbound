extends Node2D

const GROUND := 300.0
const SPEED := 155.0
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
var buttons := {"left": Vector2(38, 322), "right": Vector2(104, 322), "jump": Vector2(530, 312), "attack": Vector2(600, 270), "dodge": Vector2(600, 330)}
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
	enemies = [{"x": 355.0, "hp": 60, "timer": 0.0, "kind": 0}, {"x": 510.0, "hp": 85, "timer": 0.0, "kind": 1}]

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
			KEY_R: reset_game()

func button_at(p: Vector2) -> String:
	for key in buttons:
		if p.distance_to(buttons[key]) < 30:
			return key
	return ""

func perform(action: String) -> void:
	if hp <= 0:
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
		"attack":
			if attack_time <= 0:
				combo = combo % 3 + 1
				attack_time = 0.26 if combo < 3 else 0.40
				for enemy in enemies:
					var offset: float = enemy.x - hero.x
					if enemy.hp > 0 and absf(offset) < 76 and offset * facing >= -12 and hero.y > GROUND - 60:
						enemy.hp -= 20 if combo < 3 else 35
						enemy.x += facing * 13
						shake = 4
						freeze = 0.045

func _physics_process(delta: float) -> void:
	elapsed += delta
	queue_redraw()
	if hp <= 0:
		return
	if freeze > 0:
		freeze -= delta
		return
	attack_time = maxf(0, attack_time - delta)
	dodge_time = maxf(0, dodge_time - delta)
	cooldown = maxf(0, cooldown - delta)
	invulnerable = maxf(0, invulnerable - delta)
	shake = maxf(0, shake - delta * 20)
	var direction := int(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT) or fingers.values().has("right")) - int(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT) or fingers.values().has("left"))
	if direction != 0 and dodge_time <= 0:
		facing = direction
	velocity.x = facing * 340.0 if dodge_time > 0 else direction * SPEED
	velocity.y += 850 * delta
	hero += velocity * delta
	hero.x = clampf(hero.x, 20, 620)
	if hero.y >= GROUND:
		hero.y = GROUND
		velocity.y = 0
		jumps = 0
	for enemy in enemies:
		if enemy.hp <= 0:
			continue
		var distance: float = hero.x - enemy.x
		if absf(distance) > 31:
			enemy.x += signf(distance) * (48.0 if enemy.kind == 0 else 28.0) * delta
			enemy.timer = maxf(0, enemy.timer - delta)
		else:
			enemy.timer += delta
			if enemy.timer >= 0.85:
				enemy.timer = 0
				if invulnerable <= 0 and hero.y > GROUND - 48:
					hp = maxi(0, hp - (10 if enemy.kind == 0 else 18))
					invulnerable = 0.7
					shake = 5

func _draw() -> void:
	draw_rect(Rect2(0, 0, 640, 360), Color("#131b2b"))
	for i in range(13):
		var x := float(i * 57) - hero.x * 0.06
		var h := float(85 + (i * 43) % 120)
		draw_rect(Rect2(x, 270 - h, 42, h), Color("#202b3e"))
		draw_rect(Rect2(x + 8, 278 - h, 5, h - 8), Color("#2d394b"))
	for i in range(9):
		var x := float(i * 84) - hero.x * 0.12
		draw_rect(Rect2(x, 90, 12, 210), Color("#334050"))
		draw_rect(Rect2(x - 5, 87, 22, 8), Color("#485469"))
		draw_rect(Rect2(x - 4, 161, 8, 16), Color("#a56c43"))
	draw_rect(Rect2(0, 300, 640, 60), Color("#272a35"))
	for i in range(32):
		draw_rect(Rect2(i * 20, 300, 19, 5), Color("#69717d"))
		draw_rect(Rect2(i * 20, 307, 19, 12), Color("#3d424e"))
	draw_set_transform(Vector2(roundf(hero.x + sin(elapsed * 90) * shake), roundf(hero.y)), 0, Vector2(facing, 1))
	var bob := roundf(sin(elapsed * 17) * 2) if absf(velocity.x) > 0 else 0.0
	var body := Color("#343d55") if invulnerable <= 0 else Color("#76899c")
	draw_rect(Rect2(-9, -35, 18, 19), body)
	draw_rect(Rect2(-10, -38, 10, 7), Color("#8992a1"))
	draw_rect(Rect2(-7, -47, 14, 12), Color("#e1ac79"))
	draw_colored_polygon(PackedVector2Array([Vector2(-10,-43),Vector2(-11,-55),Vector2(-4,-52),Vector2(1,-59),Vector2(4,-51),Vector2(11,-53),Vector2(8,-43)]), Color("#eac477"))
	draw_rect(Rect2(3,-44,3,2), Color("#284e72"))
	draw_rect(Rect2(-9,-17,7,17-bob), Color("#414a60"))
	draw_rect(Rect2(2,-17,7,17+bob), Color("#414a60"))
	draw_rect(Rect2(-10,-4-bob,10,4), Color("#1c202c"))
	draw_rect(Rect2(2,-4+bob,11,4), Color("#1c202c"))
	draw_rect(Rect2(-10,-25,20,4), Color("#9c674b"))
	if attack_time > 0:
		var a := -1.6 + (1.0 - attack_time / (0.40 if combo == 3 else 0.26)) * 3.2
		draw_line(Vector2(7,-29), Vector2(7,-29) + Vector2(cos(a),sin(a))*53, Color("#cddbe6"), 8)
		draw_arc(Vector2(7,-29), 58, a-0.65, a, 16, Color("#8be4f3"), 5)
	else:
		draw_line(Vector2(8,-30),Vector2(-36,-58),Color("#8b9aac"),10)
		draw_line(Vector2(8,-30),Vector2(16,-25),Color("#97664c"),5)
	draw_set_transform(Vector2.ZERO)
	for enemy in enemies:
		if enemy.hp <= 0:
			continue
		var x: float = enemy.x
		var h := 38 if enemy.kind == 0 else 54
		var tint := Color("#d78757") if enemy.timer > 0.5 else Color("#657e77")
		draw_rect(Rect2(x-12,GROUND-h,24,h),tint)
		draw_rect(Rect2(x-8,GROUND-h-8,16,14),Color("#374743"))
		draw_rect(Rect2(x-5,GROUND-h-4,10,3),Color("#ecb16a"))
		draw_rect(Rect2(x-16,GROUND-h-15,32,3),Color("#3a2831"))
		draw_rect(Rect2(x-16,GROUND-h-15,32*maxf(0,enemy.hp)/(60.0 if enemy.kind==0 else 85.0),3),Color("#c25858"))
	draw_rect(Rect2(18,18,124,10),Color("#432c38"))
	draw_rect(Rect2(20,20,120*hp/100.0,6),Color("#d96464"))
	draw_string(font,Vector2(18,15),"ASHBOUND  0.1.0",HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("#dce4ef"))
	for key in buttons:
		var p: Vector2 = buttons[key]
		draw_circle(p,25,Color(0.10,0.14,0.20,0.72))
		draw_arc(p,25,0,TAU,32,Color("#7e8ba0"),1.5)
		var label: String = {"left":"<","right":">","jump":"JUMP","attack":"HIT","dodge":"ROLL"}[key]
		draw_string(font,p+Vector2(-font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,11).x/2,4),label,HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color.WHITE)
	if hp <= 0 or enemies.all(func(e): return e.hp <= 0):
		draw_rect(Rect2(150,120,340,90),Color(0.06,0.08,0.13,0.92))
		draw_string(font,Vector2(215,155),"DEFEATED" if hp <= 0 else "AREA CLEARED",HORIZONTAL_ALIGNMENT_LEFT,-1,24,Color.WHITE)
		draw_string(font,Vector2(185,185),"R to restart / tap after defeat",HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color.WHITE)
