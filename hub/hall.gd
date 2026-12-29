extends "res://hub/pixel.gd"

const STATIONS := [151, 349, 559, 769, 979]
const COLORS := [Color("ff743b"), TEAL, VIOLET, GOLD, Color("91caff")]
const STONES := [Color("30293c"), Color("382f41"), Color("292637"), Color("433545")]
var decor := {"forge":0, "flasks":0, "relics":0}
var rng := RandomNumberGenerator.new()

func decorate(values: Dictionary) -> void:
	if decor != values:
		decor = values.duplicate()
		queue_redraw()

func masonry(x: int, y: int, count: int, rows: int, w: int, h: int) -> void:
	block(x, y, w*count, h*rows, INK)
	for j in rows:
		for i in count:
			var left := x + w*i
			var top := y + h*j
			var tint: Color = STONES[rng.randi_range(0,3)]
			block(left+1, top+1, w-2, h-2, tint)
			block(left+2, top+1, w-5, 2, tint.lightened(0.13))
			block(left+2, top+3, 2, h-6, tint.lightened(0.07))
			block(left+w-6, top+h-4, 5, 3, INK)
			for k in 4:
				block(left+rng.randi_range(2,w-7), top+rng.randi_range(3,h-4), 4, 2, Color("140f2338"))

func _draw() -> void:
	rng.seed = 713
	masonry(0, 226, 36, 5, 32, 16)
	for i in 6:
		var x := 105 + i*210
		arch(x)
		pillar(x-105, i)
		for j in 9:
			var left := x-99+j*23
			block(left, 214, 18, 14, INK)
			block(left+2, 215, 15, 8, STONE)
	block(0, 226, 1120, 4, Color("695061"))
	block(0, 230, 1120, 56, Color("140d23aa"))
	for i in 5:
		var x: int = STATIONS[i]-54
		match i:
			0: forge(x-8)
			1: apothecary(x)
			2: shrine(x)
			3: archive(x)
			4: gate(x+112)
		glow(x, 245, 100, COLORS[i], 0.32)
		for dx in [-55, 85]:
			stand(x+dx)
	masonry(0, 300, 41, 1, 28, 12)
	masonry(-19, 312, 28, 3, 42, 18)
	block(0,300,1120,2,Color("c68a66"))
	for y in 12:
		block(0, 307+y*5, 1120, 5, Color(INK, 0.12 + y*0.078))
	for i in 120:
		block(rng.randi_range(0,1120), rng.randi_range(295,299), rng.randi_range(2,8), 3, STONE)

func arch(x: int) -> void:
	# Two stepped lancets framing the open sky.
	for side in [-1,1]:
		for i in 48:
			var height := 44 + int(111 * pow(i / 48.0, 1.9))
			var left: int = x + side*i*2
			block(left,0,2,height,INK)
			block(left,height-22,2,16,STONES[(i/5)%4])
			block(left,height-4,2,2,BRASS)
			block(left,height+1,2,3,INK)
			block(left,height+5,2,2,Color("805963"))
			if i % 5 == 0:
				block(left,height-22,2,18,INK)
		var bar: int = x + side*56
		block(bar,92,4,126,Color("302039"))
		for j in 20:
			block(bar-side*j*2, 94+j*3, 4, 5, Color("302039"))
		block(bar-side*38,152,4,68,Color("302039"))
		for k in 6:
			var chain: int = x + side*(69+k*4)
			for link in rng.randi_range(3,14):
				block(chain,114+link*5,2,4,Color("171329"))
	diamond(x,37,11,BRASS)
	diamond(x,37,8,INK)
	diamond(x,37,4,GOLD)

func pillar(x: int, index: int) -> void:
	masonry(x-19,0,2,17,20,18)
	for dx in [-23,16]:
		block(x+dx,0,7,300,INK)
		block(x+dx+2,0,2,300,STONE)
	for top in [0,130,263]:
		for step in 4:
			var w := 66-step*6
			block(x-w/2,top+step*6,w,6,INK)
			block(x-w/2+1,top+step*6,w-2,4,STONES[3-step])
			block(x-w/2+2,top+step*6,w-4,1,Color("87615a"))
	var cloth: Color = [Color("822f42"), Color("26515b"), Color("573461")][index%3]
	for i in range(-18,19):
		var length := 84 + absi(i)
		block(x+i,22,1,length,cloth.darkened(0.14*(i%3+1)))
		block(x+i,16+length,1,2,BRASS)
	for dx in [-16,15]:
		block(x+dx,22,2,94,BRASS)
	diamond(x,63,12,GOLD)
	diamond(x,63,10,cloth)
	diamond(x,63,5,GOLD)
	block(x-1,39,2,50,GOLD)
	block(x-10,52,21,2,GOLD)
	block(x-23,20,47,3,BRASS)
	for i in 4:
		diamond(x,174+18*i,5,BRASS)
		diamond(x,174+18*i,3,INK)

func stand(x: int) -> void:
	block(x-4,263,8,37,INK)
	block(x-1,263,2,37,BRASS)
	for y in [263,269,290,295]:
		block(x-8,y,16,4,INK)
		block(x-6,y,12,1,BRASS)
	for i in range(-1,2):
		var h := 17 - absi(i)*7
		block(x+i*5-2,263-h,4,h,Color("d19a68"))
		block(x+i*5-2,263-h,2,h-2,PALE)

func forge(x: int) -> void:
	masonry(x-22,0,2,13,22,14)
	for y in [65, 98, 144]:
		block(x-25,y,50,6,INK)
		block(x-23,y,46,2,BRASS)
		for dx in [-19,17]:
			block(x+dx,y+2,3,3,GOLD)
	diamond(x,122,16,BRASS)
	diamond(x,122,14,INK)
	diamond(x,122,9,GOLD)
	diamond(x,122,6,Color("be482c"))
	block(x-1,107,3,26,PALE)
	for i in 10:
		block(x-22-i*3,165+i*4,44+i*6,5,Color("4c3139"))
		block(x-20-i*3,165+i*4,3,4,BRASS)
	masonry(x-51,204,6,6,17,16)
	block(x-55,199,110,7,INK)
	block(x-53,200,106,2,BRASS)
	for i in 15:
		block(x-17-i,204+i*2,34+i*2,62-i*2,Color("3e1727"))
	block(x-32,261,64,5,GOLD)
	block(x-55,267,110,6,INK)
	block(x-55,266,110,2,BRASS)
	for i in 3:
		block(x-35+i*26,279,18,16,INK)
		for j in 3:
			block(x-34+i*26,282+j*4,16,2,Color("c24423"))
	for i in decor.forge:
		var left: int = x-36+i*72
		block(left-2,157,5,37,PALE)
		block(left-9,185,19,3,GOLD)
		block(left,187,2,11,BRASS)
	# Anvil and oak stump.
	block(x+21,281,24,19,Color("5c3130"))
	for y in [284,295]:
		block(x+20,y,26,3,INK)
	for i in 6:
		block(x+10+i*3,268+i*2,41-i*4,3,Color("282337"))
	block(x+10,268,42,3,Color("ca9682"))

func table(x: int, y: int) -> void:
	for dx in [-40,32]:
		block(x+dx,y,10,300-y,INK)
		block(x+dx+2,y,3,300-y,BRASS)
	block(x-48,y,96,10,INK)
	block(x-46,y,92,4,Color("895041"))
	block(x-46,y,92,1,GOLD)

func bottle(x: int, y: int, tint: Color) -> void:
	block(x-3,y-17,6,10,INK)
	block(x-7,y-11,14,11,INK)
	block(x-5,y-9,10,7,tint)
	block(x-2,y-14,4,6,tint.darkened(0.3))
	block(x-4,y-8,2,4,PALE)
	block(x-4,y-18,8,3,BRASS)

func apothecary(x: int) -> void:
	table(x,266)
	table(x,220)
	for i in 4:
		bottle(x-32+i*21,220,COLORS[i])
	for i in decor.flasks:
		bottle(x+9+i*19,266,TEAL)
	for i in 10:
		block(x-35+i,243+i*2,40-i*2,4,INK)
	block(x-37,242,44,4,TEAL)
	block(x-29,259,27,2,BRASS)

func shrine(x: int) -> void:
	for i in 4:
		masonry(x-48+i*7,284-i*14,2,1,48-i*7,14)
	for dx in [-42,42]:
		block(x+dx-4,205,8,85,INK)
		diamond(x+dx,199,9,BRASS)
		diamond(x+dx,199,6,VIOLET)
	for i in decor.relics:
		diamond(x-12+24*i,267,8,VIOLET)

func archive(x: int) -> void:
	block(x-45,154,90,146,INK)
	for shelf in 5:
		var y := 181+shelf*27
		block(x-48,y,96,5,Color("85463b"))
		block(x-48,y,96,1,GOLD)
		for i in 11:
			var h := rng.randi_range(10,21)
			var left := x-40+i*7
			block(left,y-h,6,h,COLORS[rng.randi_range(0,4)].darkened(0.6))
			block(left,y-h+3,5,2,BRASS)
			block(left,y-3,5,1,GOLD)
	table(x,273)

func gate(x: int) -> void:
	for i in range(-51,52):
		var y := 134 + int(67*pow(absf(i)/51,2))
		block(x+i,y,1,300-y,INK)
		block(x+i,y+4,1,8,BRASS)
		block(x+i,y+14,1,4,Color("8777c6"))
	for dx in [-56,40]:
		masonry(x+dx,193,1,6,16,18)
	diamond(x,136,14,GOLD)
	diamond(x,136,10,INK)
	diamond(x,136,6,TEAL)
