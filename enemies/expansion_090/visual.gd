extends "res://visuals/monster_pack.gd"

const Art = preload("sprites.gd")
const PACK := {13:"skeleton", 18:"slime", 19:"mushroom", 22:"bat", 24:"goblin", 26:"flying_eye", 28:"mimic"}
const GOTHIC := {14:["skeleton",8], 15:["ghost",4], 17:["hell-gato",4],
	21:["skeleton-clothed",8], 23:["ghost-halo",4]}
const CUSTOM := {16:"glacier", 20:"furnace", 25:"stalker", 27:"sentinel"}
const BADGES := {"armored":["▣","a7d8ff"], "swift":[">>","78ffd8"],
	"empowered":["+","ff955a"], "regenerating":["+","8deb65"],
	"volatile":["!","ff678e"], "relentless":["II","d4a3ff"]}
var palette: int
var pose := "idle"
var body_height: int


func _init(id: int) -> void:
	super(id, PACK.get(id, ""))
	palette = (id - 13) / 4
	body_height = [43, 48, 47, 49, 35, 29, 45, 54, 51, 33, 54, 40, 41, 35, 57, 48][id - 13]
	if GOTHIC.has(kind):
		frames = sequence(GOTHIC[id][0], GOTHIC[id][1])


func advance(enemy: Dictionary, delta: float) -> void:
	super.advance(enemy, delta)
	var ai = enemy.brain
	pose = "idle"
	if enemy.hp <= 0:
		pose = "death"
	elif ai.state == ai.State.WINDUP:
		pose = "windup"
	elif ai.state == ai.State.ACTIVE:
		pose = "attack"
	elif enemy.hurt > 0 or ai.stagger > 0:
		pose = "hurt"
	elif ai.state == ai.State.RECOVER:
		pose = "recovery"
	elif moving or ai.travel_time > 0:
		pose = "move"
	if pose != previous:
		state_clock = 0
		previous = pose


func _pack(c: Node2D, progress: float, color: Color) -> void:
	var clip_name: String = "idle_transformed" if kind == 28 else spec.defaultAnimation
	match pose:
		"move":
			for candidate in ["walk", "run", "flight", "fly"]:
				if clips.has(candidate):
					clip_name = candidate
					break
		"windup", "attack":
			clip_name = "attack" if clips.has("attack") else "attack_1"
			if kind in [19,26]:
				clip_name = "throw"
		"hurt":
			clip_name = "hurt" if clips.has("hurt") else "take_hit"
		"death":
			clip_name = "death"
	var clip: Dictionary = spec.animations[clip_name]
	var sheet: Texture2D = clips[clip_name]
	var size := Vector2(spec.frame.width, spec.frame.height)
	var n := int(clip.frames)
	var frame := int(state_clock * float(clip.frameRate))
	if pose == "windup":
		frame = int(progress * n * .55)
	elif pose == "attack":
		frame += int(n * .55)
	elif pose == "death" and frame >= n:
		return
	elif clip.repeat == -1:
		frame %= n
	frame = mini(frame, n - 1)
	var cols := maxi(1, int(sheet.get_width() / size.x))
	var src := Rect2(Vector2(frame % cols, floori(float(frame) / cols)) * size, size)
	var extent: Vector2 = size * spec.render.scale * (1.7 if kind in [18,22] else (1.25 if kind == 26 else 1.4))
	var pivot := Vector2(spec.render.origin.x, spec.render.origin.y)
	c.draw_texture_rect_region(sheet, Rect2((-extent * pivot).round(), extent), src, color)


func _part(c: Node2D, key: String, x: float, y: float, ink: Color, scale_px := 2) -> void:
	var sprite := Art.texture(key, palette)
	var extent := sprite.get_size() * scale_px
	c.draw_texture_rect(sprite, Rect2((Vector2(x,y) - extent * .5).round(), extent), false, ink)


func _body(c: Node2D, ink: Color, swing: float, stride_px: float) -> void:
	if CUSTOM.has(kind):
		for side in [-1,1]:
			_part(c, "boot", side * 8 + side * stride_px, -4 - maxf(0, side * stride_px), ink)
		_part(c, CUSTOM[kind], 0, -body_height * .55, ink, 2 if kind == 25 else 3)
		_part(c, "fist", -18, -16 + stride_px, ink)
		_part(c, "fist", 17 + swing, -17 + swing, ink, 3 if kind == 16 else 2)
	elif GOTHIC.has(kind):
		var i := int(clock * (11 if pose == "move" else 4)) % frames.size()
		var size := frames[i].get_size()
		var offset := 22 if kind == 17 else 0
		c.draw_texture_rect(frames[i], Rect2(Vector2(-size.x * .5 - offset, -size.y), Vector2(-size.x, size.y)), false, ink)


func _gear(c: Node2D, ai, swing: float, glow: Color) -> void:
	var hand := Vector2(14 + swing, -19 + swing)
	match kind:
		13:
			_part(c, "crystal", -3, -37, Color.WHITE)
			_part(c, "shield", -10, -16, Color.WHITE)
		14:
			var bow := Vector2(17, -23)
			c.draw_arc(bow, 15, -1.5, 1.5, 6, glow, 2)
			c.draw_polyline(PackedVector2Array([bow + Vector2.UP * 15, bow + Vector2(swing,0), bow + Vector2.DOWN * 15]), Color.WHITE, 1)
		15:
			for i in 3:
				_part(c, "crystal", -16 - 6*i, -14 + 4*sin(clock*5+i), glow, 1)
		16:
			_part(c, "crystal", 21+swing, -18+swing, Color.WHITE)
		17:
			for i in 4:
				c.draw_rect(Rect2(-16+i*5, -24-4*sin(clock*9+i), 4, 8), glow)
		18:
			for i in [-1, 0, 1]:
				_part(c, "crystal", i*8, -15 - absf(i)*2, Color.WHITE)
		19, 23:
			var tip := hand + Vector2(0,-29)
			c.draw_line(hand + Vector2(0,17), tip, Color("cb9460"), 3)
			_part(c, "crystal", tip.x, tip.y, Color.WHITE)
			if kind == 23:
				c.draw_line(tip - Vector2(9,0), tip + Vector2(9,0), glow, 3)
		20:
			c.draw_line(hand, hand + Vector2(swing,-20), Color("755348"), 4)
			_part(c, "hammer", hand.x+swing, hand.y-20, Color.WHITE, 3)
		21:
			_part(c, "shield", 14+swing, -21, Color.WHITE, 4 if ai.guarding else 3)
		22:
			_part(c, "mask", 3, -9, Color.WHITE)
		24:
			var head := hand + Vector2(10, 10 * sin(clock * 5) + swing)
			c.draw_dashed_line(hand, head, Color("d9b685"), 2, 3)
			_part(c, "fist", head.x, head.y, Color.WHITE)
		25:
			for i in 3:
				c.draw_line(hand + Vector2(0,i*3), hand + Vector2(12+swing,i*3-5), glow, 2)
		26:
			c.draw_arc(Vector2(0,-11), 16, clock, clock+4.5, 14, glow, 1)
		27:
			var tip := hand + Vector2(29+swing, -6)
			c.draw_line(hand-Vector2(22,0), tip, Color("a392cc"), 3)
			_part(c, "crystal", tip.x, tip.y, Color.WHITE)
		28:
			for side in [-1,1]:
				for i in 6:
					c.draw_rect(Rect2(side*(16+3*i), -14-3*i+sin(i+clock*5)*4, 5, 6), glow)


func paint(c: Node2D, enemy: Dictionary, feet: Vector2) -> void:
	var ai = enemy.brain
	var at := Vector2(feet.x, enemy.y).round()
	if pose == "death" or enemy.hp <= 0:
		if PACK.has(kind):
			c.draw_set_transform(at, 0, Vector2(facing, 1))
			_pack(c, 0, Color.WHITE)
			c.draw_set_transform(Vector2.ZERO)
		elif int(death_time * 12) < death.size():
			c.draw_texture_rect(death[int(death_time * 12)], Rect2(at - Vector2(22,52), Vector2(44,52)), false)
		return
	for zone in ai.zones:
		zone.paint(c, feet.y, enemy.x - feet.x)
	var glow: Color = ai.tint(kind)
	var progress := clampf(1 - ai.remaining / maxf(ai.anticipation, .01), 0, 1)
	var swing := 0.0
	var bounce := sin(clock * 4)
	var stride_px := 0.0
	match pose:
		"windup": swing = -9 * progress
		"attack": swing = 12 * maxf(0, 1 - state_clock * 3)
		"recovery": bounce = 5 * maxf(0, 1 - state_clock * 2)
		"hurt": swing = -6
		"move":
			stride_px = sin(clock*11)*4
			bounce = -absf(stride_px)
	var ink := Color(1.7,1.3,1.3) if enemy.hurt > 0 else Color.WHITE
	c.draw_set_transform((at + Vector2(facing*swing*.4, bounce)).round(), 0, Vector2(facing, 1))
	if PACK.has(kind):
		_pack(c, progress, ink)
	else:
		_body(c, ink, swing, stride_px)
	_gear(c, ai, swing, glow)
	c.draw_set_transform(Vector2.ZERO)
	var bar := at - Vector2(17,body_height + 6)
	c.draw_rect(Rect2(bar,Vector2(34,3)),Color("331d32"))
	c.draw_rect(Rect2(bar,Vector2(34.0*enemy.hp/enemy.max_hp,3)),glow)
	if enemy.elite:
		var badge: Array = BADGES[enemy.modifier]
		var title: String = badge[0] + " " + enemy.modifier.capitalize()
		c.draw_string(ThemeDB.fallback_font,bar-Vector2(38,4),title,HORIZONTAL_ALIGNMENT_CENTER,110,10,Color(badge[1]))
	warning(c, ai, bar + Vector2(17,5))
	if ai.state == ai.State.WINDUP or ai.guarding:
		var title: String = ai.attack if ai.state == ai.State.WINDUP else "BLOCK"
		c.draw_string_outline(ThemeDB.fallback_font,bar-Vector2(38,18 if enemy.elite else 5),title,HORIZONTAL_ALIGNMENT_CENTER,110,11,4,Color("100e20"))
		c.draw_string(ThemeDB.fallback_font,bar-Vector2(38,18 if enemy.elite else 5),title,HORIZONTAL_ALIGNMENT_CENTER,110,11,Color("ffe07d"))
