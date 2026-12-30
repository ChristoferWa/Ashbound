extends Node2D

const Runtime = preload("controller.gd")
const LIGHT := Color("fff5d5")
var game
var mobile

func mount(host) -> void:
	game = host
	mobile = host.get_node("Mobile")
	z_index = 4
	host.add_child(self)
	mobile.register_action("ability", "Ability", Vector2(0.69, 0.87), 52)
	mobile.get_node("Surface").draw.connect(_button)
	mobile.action_pressed.connect(func(id):
		if id == "ability":
			game.use_ability())

func _button() -> void:
	var a: Runtime = game.ability
	if mobile.mode != mobile.Mode.PLAY or not a.locked:
		return
	var surface: Control = mobile.get_node("Surface")
	var circle: Vector3 = mobile.layout.circle("ability", mobile.area)
	var p := Vector2(circle.x, circle.y)
	var tint: Color = a.spec.color
	tint.a = mobile.layout.entries.ability.opacity
	var progress: float = 1.0 - a.cooldown / a.spec.cooldown
	surface.draw_arc(p, circle.z-3, -PI/2, -PI/2 + TAU*progress, 36, tint, 3)
	var label: String = a.spec.glyph if a.cooldown <= 0 else str(ceili(a.cooldown))
	surface.draw_string(ThemeDB.fallback_font, p+Vector2(-circle.z,5), label,
		HORIZONTAL_ALIGNMENT_CENTER, circle.z*2, 15, tint)

func _process(_delta: float) -> void:
	var a: Runtime = game.ability
	if a.age >= 0 or a.buff > 0 or visible:
		visible = game.playing and (a.age >= 0 or a.buff > 0)
		queue_redraw()

func pixel(p: Vector2, c: Color, w := 3, h := 3) -> void:
	draw_rect(Rect2(p.round(), Vector2(w,h)), c)

func stroke(p: Vector2, q: Vector2, c: Color, width := 2.0) -> void:
	draw_line(p.round(), q.round(), c, width)

func _draw() -> void:
	var a: Runtime = game.ability
	if not a.locked or not game.playing:
		return
	var offset := Vector2(roundf(game.camera_x), 25)
	var hero: Vector2 = game.hero - offset
	var c: Color = a.spec.color
	if a.buff > 0:
		_aura(a, hero, c)
	if a.age < 0:
		return
	var p := a.origin - offset
	var r: float = a.spec.reach
	var t := minf(1, a.age / 0.35)
	var f := Vector2(a.direction,0)
	var up := Vector2.UP
	var end := p + f*r
	match a.selected:
		"shield_bash":
			if t < 1:
				var edge := p + f*r*minf(1,t*3)
				for i in range(-4,5):
					pixel(edge - f*absi(i)*2 + up*i*5,c,5,6)
				for i in range(-1,2):
					stroke(p+up*i*13,edge+up*i*13,LIGHT)
		"crushing_strike":
			var charge := minf(1, a.age / Runtime.WINDUP)
			if a.age < Runtime.WINDUP:
				stroke(p-up*22-f*r,p-up*22+f*r,Color(c,0.5))
				for side in [-1,1]:
					stroke(p-up*22,p-up*22+f*r*charge*side,c,4)
				var head := p+up*(60-55*pow(charge,6))
				pixel(head-Vector2(14,7),Color("4b293a"),29,15)
				pixel(head-Vector2(12,5),c,26,12)
				pixel(head-Vector2(8,3),Color("863939"),17,8)
				pixel(head-Vector2(12,5),LIGHT,26,2)
				pixel(head,LIGHT,3,23)
			elif a.age < Runtime.WINDUP+0.28:
				for i in range(-8,9):
					var h := 12+int(absf(sin(i*3.7))*30)
					pixel(p+f*i*r/8+up*(h-22),c,5,h)
		"shadowstep":
			if t < 1:
				var path := a.endpoint - a.origin
				for i in 7:
					var ghost := p+path*i/7
					pixel(ghost-up*18,Color(c,(1-t)*0.55),10,33)
					pixel(ghost+up*16,c,9,7)
				stroke(p,p+path,LIGHT)
		"venom_burst", "frost_nova":
			if t < 1:
				for i in 32:
					var ray := Vector2.RIGHT.rotated(TAU*i/32)
					var tip := p+ray*r*sqrt(t)
					if a.selected == "venom_burst":
						pixel(tip,c,6,6)
						pixel(tip+up*3,LIGHT,2,2)
					else:
						stroke(tip-ray*18,tip,c,3)
						stroke(tip-ray.rotated(0.6)*8,tip,LIGHT)
						stroke(tip-ray.rotated(-0.6)*8,tip,LIGHT)
		"fan_of_blades", "flame_wave":
			var travel := a.age / Runtime.FLIGHT
			if travel < 1:
				var tip := p.lerp(end,travel)
				if a.selected == "fan_of_blades":
					for lane in range(-1,2):
						if lane in a.spent_lanes:
							continue
						var ray := f+Vector2.DOWN*lane*0.1
						var blade := p+f*r*travel+Vector2.DOWN*lane*a.blade_spread(r*travel)
						stroke(blade-ray*40,blade,Color(c,0.42),3)
						stroke(blade-ray*19,blade,Color("263455"),7)
						stroke(blade-ray*17,blade,c,4)
						stroke(blade-ray*16-up,blade-up,LIGHT)
						pixel(blade-ray*17-up*5,LIGHT,3,10)
						pixel(blade,LIGHT)
				else:
					for i in 12:
						var height := 12+int((42-i*2)*absf(sin(i*0.68+travel*6)))
						var base := tip-f*i*4-up*22
						pixel(base+up*height,c,6,height)
						pixel(base+up*(height+5)-f*3,c,4,8)
						pixel(base+up*height*0.74,Color("ffb52e"),6,int(height*0.74))
						pixel(base+up*height*0.42,LIGHT,5,int(height*0.42))
						if i%3 == 0:
							pixel(base+up*(height+12)-f*6,LIGHT)
		"arc_lightning":
			if t < 1:
				var last := p
				for hit in a.hits:
					var target: Vector2 = hit.point-offset
					for i in range(1,9):
						var next := p.lerp(target,i/8.0)
						if i < 8:
							next.y += sin(i*14+t*31)*10
						stroke(last,next,c,5)
						stroke(last,next,LIGHT)
						last = next
					p = target
	for hit in a.hits:
		var age: float = a.age-hit.time
		if age > 0.22:
			continue
		var point: Vector2 = hit.point-offset
		for i in 6:
			var ray := Vector2.RIGHT.rotated(TAU*i/6)
			stroke(point+ray*age*80,point+ray*(age*80+7),c,3)
			pixel(point+ray*age*80,LIGHT)
	if a.selected == "soul_cleave" and t < 1:
		for i in 13:
			var theta := (i/12.0-0.5)*PI
			var tip := p+f*cos(theta)*r+up*sin(theta)*45
			var inner := p+f*cos(theta)*(r-12)+up*sin(theta)*39
			stroke(inner,tip,c,5)
			pixel(tip,LIGHT,4,4)
		if a.hits:
			var soul := (a.hits[0].point as Vector2).lerp(game.hero,t)-offset
			pixel(soul-up*4,LIGHT,3,11)
			pixel(soul-f*4,LIGHT,11,3)

func _aura(a: Runtime, p: Vector2, c: Color) -> void:
	var x := p.x-16
	pixel(Vector2(x,p.y-40), c, ceili(32*a.buff/a.spec.duration), 2)
	for side in [-1,1]:
		var edge := p+Vector2(side*21,0)
		match a.selected:
			"iron_fortress":
				pixel(edge-Vector2(0,20),c,4,36)
				pixel(edge-Vector2(3,24),LIGHT,10,5)
				stroke(edge+Vector2(1,16),p+Vector2.DOWN*26,c,3)
			"blood_rush":
				for i in 3:
					var tip := edge+Vector2(0,18-i*12-fmod(a.buff*52,12))
					stroke(tip,tip+Vector2(side*7,8),c,3)
			"last_stand":
				var count := 6 if game.hp <= 30 else 3
				for i in count:
					var base := edge+Vector2(side*i*3,20-i*4)
					stroke(base,base+Vector2(side*6,-15),c,3)
					pixel(base,LIGHT)
