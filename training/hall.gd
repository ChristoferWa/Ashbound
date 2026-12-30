extends "res://hub/hall.gd"

const Art = preload("res://arsenal/art.gd")

func _draw() -> void:
	rng.seed = 808
	for x in [110,320,530]:
		arch(x)
	masonry(-10,212,22,6,32,16)
	block(0,212,640,86,Color("140d23aa"))
	for x in [5,215,425,635]:
		pillar(x,1 if x == 215 or x == 425 else 0)
	for x in [110,320,530]:
		block(x-78,209,156,6,INK)
		block(x-77,210,154,2,BRASS)
		for y in [222,287]:
			block(x-78,y,156,3,Color("473046"))
	for x in [215,425]:
		block(x-10,174,20,18,INK)
		block(x-8,175,16,4,BRASS)
		block(x-5,181,10,10,Color("603545"))
		diamond(x,190,4,GOLD)
	# A wall-mounted rack above the mobile guard and strike buttons.
	block(460,133,132,88,INK)
	masonry(464,137,6,5,21,16)
	block(464,137,126,80,Color("190f22a6"))
	draw_set_transform(Vector2(0,-82),0)
	rack(524)
	draw_set_transform(Vector2.ZERO)
	masonry(-4,300,24,1,28,12)
	masonry(-20,312,17,3,42,18)
	block(0,300,640,2,Color("ca8963"))
	for j in 12:
		block(0,307+j*5,640,5,Color(INK,.12+j*.077))
	block(0,0,640,212,Color("130f2a40"))
	for x in range(232,430,16):
		block(x,300,2,5,PALE)
	for x in [230,409]:
		diamond(x,304,4,BRASS)
		diamond(x,304,2,PALE)
	stand(600)
	stand(573)

func rack(x: int) -> void:
	for side in [-41,36]:
		block(x+side-2,223,10,77,INK)
		block(x+side,224,6,75,Color("703739"))
		block(x+side,224,2,75,BRASS)
		diamond(x+side+2,223,5,GOLD)
	for y in [232,271,291]:
		block(x-48,y,96,10,INK)
		block(x-47,y+1,94,7,Color("7d4140"))
		block(x-45,y+1,90,2,BRASS)
		for off in [-39,39]:
			block(x+off,y+3,2,2,PALE)
	for i in 4:
		Art.draw(self,[0,4,7,8][i],Vector2(x-30+i*18,200),.12,0)
	draw_texture(Art.shield(3),Vector2(x+20,171))
