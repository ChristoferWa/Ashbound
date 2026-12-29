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
		for dx in ([-109] if i == 4 else [-109, 31]):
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
