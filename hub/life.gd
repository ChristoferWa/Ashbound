extends "res://hub/pixel.gd"

const Hall = preload("res://hub/hall.gd")
var time := 0.0
var frame := 0

func _process(delta: float) -> void:
	time += delta
	if int(time*12) != frame:
		frame = int(time*12)
		queue_redraw()

func _draw() -> void:
	for i in 5:
		var x: int = Hall.STATIONS[i]
		var accent: Color = Hall.COLORS[i]
		for dx in [-109,31]:
			var cx: int = x+dx
			glow(cx,244,56,Color("ff7c37"),0.54+sin(time*6+cx)*0.12)
			for j in range(-1,2):
				var top := 243+absi(j)*7
				block(cx+j*5-2,top-3,4,6,GOLD)
				block(cx+j*5-1,top-4+sin(time*9+j)*2,2,7,PALE)
		for j in 17:
			var p := fmod(j*0.618+time*(0.07+j*0.004),1.0)
			block(x-154+(j*73)%211+9*sin(time+j),284-p*202,2,2,Color(GOLD,sin(p*PI)*0.8))
		match i:
			0: fire(x-62)
			1:
				glow(x-68,238,48,TEAL,0.65)
				for k in 6:
					var f := fmod(time*0.55+k*0.37,1.0)
					block(x-68+sin(f*9+k)*12,242-f*46,3,3,Color(TEAL,1-f))
			2:
				var y := 205+int(sin(time*2)*4)
				glow(x-54,y,66,VIOLET)
				diamond(x-54,y,16,BRASS)
				diamond(x-54,y,14,INK)
				diamond(x-54,y,9,VIOLET)
				diamond(x-54,y,4,PALE)
				for k in 8:
					var a := time+k*TAU/8
					diamond(x-54+int(cos(a)*26),y+int(sin(a)*26),2,VIOLET)
			3:
				for side in [-1,1]:
					for k in 10:
						block(x-54+side*k*3,263-k/2,4,10,Color("eac28a"))
						block(x-54+side*k*3,266-k/2,3,1,BRASS)
				block(x-54,263,cos(time*3)*25,8,PALE)
			4:
				glow(x+58,231,74,Color("605dfb"))
				for k in 28:
					var a := time*0.7+k*TAU/28
					diamond(x+58+int(cos(a)*30),231+int(sin(a)*54),2,accent)
				diamond(x+58,231,16,accent)
				diamond(x+58,231,13,INK)
				block(x+57,194,3,76,TEAL)
		npc(i,x,accent)

func fire(x: int) -> void:
	glow(x,233,112,Color("ff4511"),1.1+sin(time*11)*0.12)
	for i in 14:
		var h := 13+int(9*sin(i+time*8)+9*cos(time*6+i*3))+29-absi(i-7)*3
		var left := x-28+i*4
		block(left,261-h,5,h,Color("fa4923"))
		block(left,261-h*0.7,5,h*0.7,GOLD)
		block(left,261-h*0.4,5,h*0.4,PALE)
	for i in 16:
		var f := fmod(i*0.57+time*0.65,1.0)
		block(x+sin(i+f*4)*26,250-f*103,2,3,Color(GOLD,1-f))

func npc(i: int, x: int, accent: Color) -> void:
	var bob := roundi(sin(time*2+i)*1.4)
	var y := 247+bob
	var cloth := accent.darkened(0.55)
	var shadow := cloth.darkened(0.5)
	block(x-17,296,34,4,INK)
	for side in [-1,1]:
		block(x+side*6-4,279,9,20,INK)
		block(x+side*6-3,281,6,11,shadow)
		block(x+side*6-3,289,6,2,BRASS)
	for j in 14:
		var w := 10+j/3 if i != 0 else 13
		block(x-w-2,y+15+j*2,w*2+4,3,INK)
		block(x-w,y+15+j*2,w*2,2,shadow)
		block(x-w,y+15+j*2,w-1,2,cloth)
		block(x-3,y+15+j*2,2,2,accent)
	block(x-12,y+29,24,4,INK)
	diamond(x-2,y+30,3,GOLD)
	block(x-10,y+3,19,15,INK)
	block(x-8,y+5,14,10,Color("ba7151"))
	block(x-8,y+6,10,7,Color("f5b77b"))
	if i == 0:
		# Braided beard, leather apron and a swinging smith's hammer.
		block(x-11,y+2,20,4,Color("7d392c"))
		for j in 5:
			block(x-10+j*3,y+11,3,10+j%3*3,Color("853728"))
			block(x-10+j*3,y+12,2,6,GOLD)
		block(x-9,y+23,17,17,Color("643033"))
		block(x+9,y+18,7,15,Color("ef9864"))
		var lift := int(11+11*sin(time*4))
		block(x-19,y+18,9,8,Color("e38e63"))
		block(x-23,y+24-lift,5,lift+5,BRASS)
		block(x-30,y+18-lift,18,9,STONE)
		block(x-30,y+18-lift,18,3,PALE)
	elif i == 1:
		for j in 11:
			block(x-14+j*2,y+2-j*2,24-j*2,3,cloth)
		block(x-19,y+3,36,4,shadow)
		block(x-18,y+4,30,1,TEAL)
		block(x+6,y+7,4,21,Color("e2dcc4"))
		block(x-16,y+21,13,7,shadow)
		diamond(x-15,y+20,5,TEAL)
	elif i == 2:
		diamond(x,y+6,15,cloth)
		diamond(x-1,y+8,10,INK)
		diamond(x-1,y,4,GOLD)
		for j in 5:
			diamond(x-10+j*5,y+17+mini(j,4-j)*2,2,GOLD)
		block(x+16,y+5,3,49,BRASS)
		diamond(x+17,y+2,5,VIOLET)
	elif i == 3:
		block(x-10,y,19,6,Color("ece0c9"))
		block(x+6,y+2,5,17,Color("c4b9b5"))
		block(x-9,y+12,12,10,Color("ece0c9"))
		block(x-16,y+21,18,14,Color("9d4432"))
		block(x-14,y+22,15,3,PALE)
		diamond(x-8,y+29,3,GOLD)
		block(x-12,y+6,17,5,BRASS)
	else:
		block(x-11,y,22,17,Color("657292"))
		block(x-11,y+6,21,8,INK)
		block(x-2,y-3,4,19,GOLD)
		block(x-1,y-12,9,10,Color("b44145"))
		block(x+6,y-9,11,4,Color("e66752"))
		block(x-16,y+16,31,6,Color("8996a9"))
		block(x-18,y-9,3,62,BRASS)
		diamond(x-17,y-11,6,PALE)
		diamond(x+8,y+30,13,INK)
		diamond(x+8,y+30,11,BRASS)
		diamond(x+8,y+30,9,shadow)
		diamond(x+8,y+30,5,accent)
	# Edge light, stitching and a clasp keep the silhouettes readable at 1x.
	for k in 4:
		block(x-10+k*6,y+39,3,2,GOLD)
	block(x-12,y+17,3,9,accent)
	block(x-10,y+16,4,2,PALE)
	block(x+9,y+20,2,8,cloth)
	diamond(x-1,y+18,2,PALE)
	if (frame+i*7)%41 > 1:
		for dx in [-8,-2]:
			block(x+dx,y+8,3,2,accent if i in [2,4] else INK)
