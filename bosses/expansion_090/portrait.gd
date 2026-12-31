extends "res://visuals/enemy_visual.gd"

const Kinds = preload("classification.gd")
var tint: Color
var sprite: Texture2D
var clock := 0.0

func _init(id: int, color: Color) -> void:
	super(0)
	kind = id
	tint = color
	sprite = load("res://bosses/expansion_090/%d.png" % id)

func advance(e: Dictionary, delta: float) -> void:
	clock += delta
	if e.hp <= 0:
		death_time += delta

func paint(g: Node2D, e: Dictionary, feet: Vector2) -> void:
	var b = e.brain
	var center := feet - Vector2(0,42)
	if e.hp <= 0:
		if death_time < .8 and not e.get("restored",false):
			for i in 8:
				var shard := Rect2(i*7,0,7,48)
				var offset := Vector2((i-3.5)*death_time*16,-death_time*float(50+i%3*45))
				var dest := Rect2(feet+Vector2(i*10-40,-68)+offset,Vector2(10,68))
				g.draw_texture_rect_region(sprite,dest,shard,Color(tint,1-death_time/.8))
			for i in 16:
				var ray := Vector2.RIGHT.rotated(i*TAU/16)
				g.draw_line(center+ray*death_time*90, center+ray*death_time*120,Color(tint,1-death_time/.8),3)
			g.draw_arc(center,death_time*95,0,TAU,48,Color.WHITE,1)
			g.draw_set_transform_matrix(g.camera.screen_space())
			g.draw_string(g.font,Vector2(250,92),"VANQUISHED",1,140,16,tint)
			g.draw_set_transform_matrix(Transform2D.IDENTITY)
		return
	var wind: bool = b.state == b.State.WINDUP
	var active: bool = b.state == b.State.ACTIVE
	var progress: float = 1-b.remaining/b.anticipation if wind else 0.0
	var label: String = b.attack if wind else ""
	if b.state == b.State.RECOVER:
		label = "Broken" if b.interrupted else ("Exposed" if kind == 41 else "")
	# The nameplate belongs to the screen, everything after it to the world.
	g.draw_set_transform_matrix(g.camera.screen_space())
	g.draw_rect(Rect2(137,35,366,29),Color("100e20"))
	g.draw_string(g.font,Vector2(140,50),"The %s   ·   P%d   %s" % [Kinds.IDS[kind].capitalize(),b.phase,label],1,360,13,tint)
	g.draw_line(Vector2(143,58),Vector2(143+354.0*e.hp/e.max_hp,58),tint,5)
	if kind < 44:
		g.draw_line(Vector2(320,54),Vector2(320,62),Color.WHITE,2)
	g.draw_set_transform_matrix(Transform2D.IDENTITY)
	for z in b.zones:
		var base := Vector2(z.x-g.camera_x,g.GROUND)
		var left := base-Vector2(z.radius,0)
		var right := base+Vector2(z.radius,0)
		g.draw_rect(Rect2(left-Vector2(0,z.height),Vector2(z.radius*2,z.height)),Color(tint,.16 if wind else .42))
		g.draw_line(left,right,tint,4)
		g.draw_line(left,left.lerp(right,progress if wind else 1.0),Color.WHITE,2)
		if wind:
			for i in 7:
				var p := left.lerp(right,(i+.5)/7)
				g.draw_line(p,p-Vector2(0,5+progress*9),tint,2)
		else:
			_impact(g,b,base,z.radius,z.height)
	if wind and b.attack == "Shift":
		var portal := Vector2(b.destination-g.camera_x,g.GROUND-44)
		g.draw_arc(portal,44,0,TAU,32,tint,3)
		g.draw_arc(portal,40,0,TAU*progress,32,Color.WHITE,2)
		g.draw_texture_rect(sprite,Rect2(portal-Vector2(42,36),Vector2(84,72)),false,Color(tint,.55))
	if wind and b.attack in ["Rime bolts","Vespers","Nightfall"]:
		for h in ([22,69] if b.attack == "Vespers" else [22]):
			var start := feet-Vector2(0,h)
			g.draw_line(start,start+Vector2(e.dir*g.camera.view_size().x,0),Color(tint,.65),2)
	var size := 1.5 if kind < 44 else 1.18
	var lean := -.22*progress if wind else .0
	if active:
		lean = .2 + .26*sin(clampf(1-b.remaining/.24,0,1)*PI)
	if wind and b.attack == "Ritual":
		for i in 6:
			var rune := center+Vector2.RIGHT.rotated(clock*3+i*TAU/6)*55
			g.draw_arc(rune,6,0,TAU,4,tint,2)
	var bob := sin(clock*5)*1.5
	if b.moving:
		bob = -absf(sin(clock*12))*5
	if b.state == b.State.RECOVER:
		lean = .12
		bob += 4
	if e.hurt > 0:
		lean -= .14
	if wind or b.phase == 2:
		g.draw_arc(center,46,clock,clock+TAU*(progress if wind else .8),32,tint,2)
	var stretch := 1.0-bob/60
	g.draw_set_transform(feet+Vector2(0,minf(bob,0)),lean*e.dir,Vector2(size*e.dir/stretch,size*stretch))
	g.draw_texture(sprite,Vector2(-26,-48),Color(2,2,2) if e.hurt>0 else Color.WHITE)
	g.draw_set_transform(Vector2.ZERO)
	for s in b.shots:
		var pos := Vector2(s.x-g.camera_x,s.y)
		g.draw_line(pos,pos-Vector2(signf(s.v)*22,0),tint,5)
		g.draw_circle(pos,9,tint)
		g.draw_circle(pos,5,Color.WHITE)

func _impact(g: Node2D, b, base: Vector2, radius: float, height: float) -> void:
	var top := base-Vector2(0,height)
	if b.reach > 0:
		# A slashing trail spans precisely the locked forward interval.
		var path := PackedVector2Array()
		for i in 17:
			var u := i/16.0
			path.append(base+Vector2(radius*(2*u-1),-height*(.18+.75*sin(u*PI))))
		g.draw_polyline(path,tint,7)
		g.draw_polyline(path,Color.WHITE,2)
		return
	match b.attack:
		"Anathema":
			g.draw_line(base,top,tint,12)
			g.draw_line(base,top,Color.WHITE,3)
			for r in [14,27]:
				g.draw_arc(top+Vector2(0,27),r,0,TAU,24,tint,3)
		"Eclipse":
			for i in 3:
				var pos := base.lerp(top,(i+1)/4.0)
				g.draw_circle(pos,19,Color("140c28"))
				g.draw_arc(pos,19,clock*5+i,clock*5+i+5.4,24,tint,3)
		_:
			for i in 7:
				var p := base+Vector2(radius*(i-3)/3.6,0)
				var h := height*(.8+.2*sin(clock*20+i))
				var peak := p+Vector2(sin(i)*5,-h)
				if b.attack == "Ice spires":
					g.draw_colored_polygon(PackedVector2Array([p-Vector2(7,0),p+Vector2(7,0),peak]),tint)
					g.draw_line(p,peak,Color.WHITE,2)
				else:
					g.draw_line(p,peak,tint,8)
					g.draw_line(p,p.lerp(peak,.7),Color("fff1a8"),3)
					g.draw_circle(peak,4,tint)
