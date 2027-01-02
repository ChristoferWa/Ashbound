extends RefCounted

# Stepped vault, drawn behind the player and loot. The threshold starts at WIDTH - 65.
const ARCH := [Vector2(21, 51), Vector2(18, 57), Vector2(14, 62),
	Vector2(9, 66), Vector2(4, 70)]
const INK := Color("161323")
const GOLD := Color("f5bc63")
const LIGHT := Color("adfff1")

static func paint(c: Node2D, foot: Vector2) -> void:
	var t := Time.get_ticks_msec() * 0.001
	c.draw_set_transform(foot)
	for step in ARCH:
		c.draw_rect(Rect2(-step.x-6, -step.y-7, 2*step.x+12, step.y+7), INK)
	for step in ARCH:
		c.draw_rect(Rect2(-step.x-4, -step.y-5, 2*step.x+8, step.y+5), Color("73637a"))
	for step in ARCH:
		c.draw_rect(Rect2(-step.x-2, -step.y-3, 2*step.x+4, step.y+3), GOLD)
	for step in ARCH:
		c.draw_rect(Rect2(-step.x, -step.y, 2*step.x, step.y), Color("143044"))
	for step in ARCH:
		c.draw_rect(Rect2(-step.x+2, -step.y+2, 2*step.x-4, step.y-2), Color("36c5b7"))
	for step in ARCH:
		c.draw_rect(Rect2(-step.x+4, -step.y+5, 2*step.x-8, step.y-5), Color("113649"))
	for side in [-1, 1]:
		var x: int = side * 25
		for y in range(-48, -5, 9):
			c.draw_rect(Rect2(x-3, y, 7, 8), Color("483b55"))
			c.draw_rect(Rect2(x-3, y, 6, 2), Color("958098"))
		for y in [-54, -9]:
			c.draw_rect(Rect2(x-6, y, 12, 9), INK)
			c.draw_rect(Rect2(x-5, y+1, 10, 2), GOLD)
			c.draw_rect(Rect2(x-4, y+4, 8, 4), Color("875448"))
		c.draw_line(Vector2(side*6,-75), Vector2(0,-82), GOLD, 2)
		c.draw_line(Vector2(side*6,-75), Vector2(0,-68), GOLD, 2)
	c.draw_rect(Rect2(-2,-77,4,5), LIGHT)
	for i in 8:
		c.draw_rect(Rect2(-17,-8*i-8,34,8), Color(0.1,0.95,0.82,(8-i)*0.065))
	for i in 12:
		var y := fposmod(t*14 + i*13, 54)
		var x := sin(i*13.4+t*1.6) * (15-y*0.12)
		c.draw_rect(Rect2(roundf(x), -roundf(y)-3, 1, 2), LIGHT)
	var shift := roundf(2*sin(3*t))
	for x in [-7, 1]:
		var tip := Vector2(x+shift+5, -34)
		c.draw_polyline(PackedVector2Array([tip-Vector2(6,6), tip, tip+Vector2(-6,6)]), LIGHT, 2)
	c.draw_rect(Rect2(-21,-3,42,3), LIGHT)
	c.draw_set_transform(Vector2.ZERO)
