extends "res://hub/pixel.gd"

var t := 0.0

func _process(delta: float) -> void:
	t += delta
	queue_redraw()

func _draw() -> void:
	for x in [215,425]:
		glow(x,161,67,Color("ff681f"),.86+.15*sin(t*9+x))
		for j in range(-3,4):
			var h := 22-absi(j)*4+roundi(sin(j*2+t*10+x)*4)
			block(x+j*2,174-h,2,h,Color("ef4925"))
			block(x+j*2,174-h*.68,2,h*.68,GOLD)
			block(x+j*2,174-h*.36,2,h*.36,PALE)
		for k in 8:
			var a := fmod(k*.73+t*.47,1.0)
			block(x+sin(a*8+k)*12,158-a*65,2,2,Color(GOLD,1-a))
	for i in 24:
		var f := fmod(i*.31+t*.12,1.0)
		block((i*97)%640 + sin(f*8)*13,293-f*155,2,1,Color(PALE,sin(f*PI)*.5))
