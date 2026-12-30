extends "res://visuals/enemy_visual.gd"

const INK := Color("180f22")
const BRASS := Color("c28552")
const PALE := Color("ffe6a1")
const WOOD := Color("8c4632")
const METAL := Color("696782")
const RIM := Color("b3c0d0")

func _init() -> void:
	super(0)

func box(c: Node2D, x: int, y: int, w: int, h: int, color: Color):
	c.draw_rect(Rect2(x,y,w,h),color)

func paint(c: Node2D, e: Dictionary, feet: Vector2) -> void:
	var b = e.brain
	var steel: bool = b.mode in ["armored","sparring"]
	var face := METAL if steel else BRASS
	var edge := RIM if steel else PALE
	var shade := Color("39324c") if steel else WOOD
	if e.hurt > .02:
		face = Color("fff3db")
	var base := feet.round()
	c.draw_set_transform(base)
	box(c,-17,-3,34,4,INK)
	box(c,-13,-6,26,4,WOOD)
	box(c,-12,-6,24,1,BRASS)
	if b.mode == "moving":
		for x in [-10,10]:
			c.draw_circle(Vector2(x,-3),4,INK)
			c.draw_circle(Vector2(x,-3),2,BRASS)
	if e.hp <= 0:
		box(c,-4,-16,8,11,WOOD)
		c.draw_set_transform(Vector2.ZERO)
		return
	var angle: float = sin(e.hurt * 39) * e.hurt
	c.draw_set_transform(base,angle)
	box(c,-4,-49,8,44,INK)
	box(c,-2,-49,5,43,WOOD)
	box(c,-2,-45,2,38,BRASS)
	for y in [-12,-9]:
		box(c,-4,y,8,2,Color("d59860"))
	box(c,-22,-40,44,8,INK)
	box(c,-21,-39,42,5,WOOD)
	box(c,-20,-39,40,2,BRASS)
	for side in [-1,1]:
		var x: int = side*16
		box(c,x-4,-44,8,14,INK)
		box(c,x-3,-43,6,11,shade)
		box(c,x-3,-43,6,3,face)
		box(c,x-3,-42,5,1,edge)
		box(c,x-3,-35,6,2,face)
	for row in 13:
		var r := 11 - maxi(0,row-6)/2
		box(c,-r-1,-43+row*2,2*r+2,3,INK)
		box(c,-r,-42+row*2,2*r,2,shade)
		box(c,-r,-42+row*2,r+2,2,face)
		if row%3 == 0:
			box(c,-r,-42+row*2,2*r,1,edge)
	for r in [9,7,5,3,1]:
		c.draw_circle(Vector2(0,-32),r,[INK,Color("bd3d37"),PALE,Color("ad222e"),PALE][(9-r)/2])
	box(c,-8,-57,16,14,INK)
	box(c,-6,-59,12,17,INK)
	box(c,-6,-56,12,12,shade)
	box(c,-5,-58,10,3,face)
	box(c,-6,-55,8,11,face)
	box(c,-6,-55,2,8,edge)
	box(c,-5,-52,11,4,INK)
	box(c,-4,-51,3,1,PALE)
	box(c,3,-51,2,1,PALE)
	if steel:
		box(c,-8,-55,16,2,RIM)
		box(c,-1,-58,2,13,BRASS)
		box(c,-2,-61,4,4,Color("b93846"))
	else:
		for x in [-6,-2,2,5]:
			box(c,x,-60,2,5,Color("e7af65"))
	box(c,-10,-44,20,4,Color("9e293f"))
	box(c,-9,-44,17,1,Color("f45848"))
	box(c,8,-42,4,10,Color("9e293f"))
	if b.mode == "sparring":
		var reach := 1.65 if b.swing > 0 else (-.34 if b.warning > 0 else .44)
		Armory.draw(c,6,base+Vector2(e.dir*19,-35),reach,1.35,e.dir)
		if b.warning > 0:
			var start := base - Vector2(0,5)
			var lane := Vector2(e.dir*b.REACH,0)
			c.draw_line(start,start+lane,Color("b53043"),5)
			c.draw_line(start,start+lane*(1.0-b.warning/b.WINDUP),PALE,3)
			c.draw_string(ThemeDB.fallback_font,base+Vector2(-36,-85),"STRIKE",1,72,13,PALE)
	c.draw_set_transform(Vector2.ZERO)
	c.draw_rect(Rect2(base-Vector2(19,70),Vector2(38,5)),INK)
	c.draw_rect(Rect2(base-Vector2(18,69),Vector2(36.0*e.hp/e.max_hp,3)),Color("e45751"))
