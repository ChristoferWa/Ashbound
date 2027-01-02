extends RefCounted

# Stepped vault, drawn behind the player and loot. The threshold starts at WIDTH - 65.
const ARCH := [Vector2(21, 51), Vector2(18, 57), Vector2(14, 62),
	Vector2(9, 66), Vector2(4, 70)]
const INK := Color("161323")
const GOLD := Color("f5bc63")
const PALETTES := [
	[Color("adfff1"), Color("36c5b7"), Color("d8fff6")],
	[Color("c4fff8"), Color("2aa9d8"), Color("8fe9ff")],
	[Color("d6fff2"), Color("22c49a"), Color("a6ffd9")],
	[Color("d5f4ff"), Color("4c9fe0"), Color("a9dcff")],
	[Color("e2ffe9"), Color("2fd08c"), Color("a4ffc4")],
	[Color("c9fbff"), Color("2bb6d6"), Color("8ff0ff")],
	[Color("d9fbff"), Color("38b0c8"), Color("a6f1f5")],
	[Color("d2ffea"), Color("2fcf98"), Color("9dffd6")],
]

static func paint(c: Node2D, foot: Vector2, biome: int) -> void:
	var palette: Array = PALETTES[clampi(biome - 1, 0, PALETTES.size() - 1)]
	var light: Color = palette[0]
	var edge: Color = palette[1]
	var spark: Color = palette[2]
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
		c.draw_rect(Rect2(-step.x+2, -step.y+2, 2*step.x-4, step.y-2), edge)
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
	c.draw_rect(Rect2(-2,-77,4,5), light)
	for i in 8:
		c.draw_rect(Rect2(-17,-8*i-8,34,8), Color(edge,(8-i)*0.065))
	for i in 12:
		var y := fposmod(t*14 + i*13, 54)
		var x := sin(i*13.4+t*1.6) * (15-y*0.12)
		c.draw_rect(Rect2(roundf(x), -roundf(y)-3, 1, 2), spark)
	var shift := roundf(2*sin(3*t))
	for x in [-7, 1]:
		var tip := Vector2(x+shift+5, -34)
		c.draw_polyline(PackedVector2Array([tip-Vector2(6,6), tip, tip+Vector2(-6,6)]), light, 2)
	c.draw_rect(Rect2(-21,-3,42,3), light)
	c.draw_set_transform(Vector2.ZERO)
