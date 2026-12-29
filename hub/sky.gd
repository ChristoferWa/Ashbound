extends "res://hub/pixel.gd"

func _draw() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 701
	for y in 80:
		var dusk := Color("272448").lerp(Color("b27990"), y / 58.0)
		block(0, y * 4, 800, 4, dusk)
	for i in 200:
		block(rng.randi_range(0,800), rng.randi_range(0,180), 1, 1, Color("d5bdc9"))
	glow(312, 102, 110, Color("ffcbb1"), 0.9)
	draw_circle(Vector2(312,102), 34, Color("ffe3bc"))
	for i in 45:
		block(rng.randi_range(0,760), rng.randi_range(95,180), rng.randi_range(16,130), 3, Color("dc9d9940"))
	for layer in 3:
		var tone: Color = [Color("785774"), Color("493c60"), Color("292641")][layer]
		for i in 30:
			var x := i * 29 + rng.randi_range(-12,10)
			var y := 178 + layer * 34 + rng.randi_range(-25,22)
			var h := rng.randi_range(10,44)
			block(x, y, 42, 300-y, tone)
			block(x+6, y-h, 16, h, tone)
			for k in 9:
				block(x+5+k, y-h-k*3, 18-2*k, 3, tone)
			block(x+13, y-h-32, 2, 15, tone)
			for j in 4:
				block(x+7+j*5, y-h+6, 2, 5, Color("f5ac7566"))
