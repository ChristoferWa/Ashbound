extends Node2D

const ART := "res://assets/third_party/gothicvania-cemetery/PNG/Environment/"
const SKY := preload(ART + "background.png")
const RANGE := preload(ART + "mountains.png")
const GRAVES := preload(ART + "graveyard.png")
const TILE := preload(ART + "tileset.png")
const TREE := preload(ART + "sliced-objects/tree-3.png")
const STATUE := preload(ART + "sliced-objects/statue.png")
const CROSS := preload(ART + "sliced-objects/stone-2.png")
const STONE := preload(ART + "sliced-objects/stone-3.png")
const BUSH := preload(ART + "sliced-objects/bush-small.png")
const FLOOR_Y := 300
const SPEEDS := [0.12, 0.26, 0.52, 1.0, 1.0, 1.0]

@export var room: int = 0
@export var pillars: PackedInt32Array
@export var heights: PackedInt32Array
@export var trees: PackedInt32Array
@export var statues: PackedInt32Array
@export var tint := Color.WHITE

var ledges: Array[Rect2] = []
var clock := 0.0
var frame := 0
var layers: Array[Node2D] = []
var glow: GradientTexture2D

func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
	if room < 2:
		ledges = [Rect2(190,225,125,12), Rect2(445,174,110,12), Rect2(690,228,140,12)]
	glow = GradientTexture2D.new()
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(0.5, 0.5)
	glow.fill_to = Vector2(1, 0.5)
	glow.gradient = Gradient.new()
	glow.gradient.offsets = PackedFloat32Array([0, 0.38, 1])
	glow.gradient.colors = PackedColorArray([Color("ffb446aa"), Color("ff521033"), Color("ff521000")])
	# Godot retains each layer's draw commands until explicitly invalidated.
	for paint in [_sky, _mountains, _cemetery, _ruins, _fire, _terrain]:
		var layer := Node2D.new()
		layer.name = paint.get_method()
		layer.draw.connect(paint.bind(layer))
		add_child(layer)
		layers.append(layer)

func set_camera_x(camera_x: float) -> void:
	for i in layers.size():
		layers[i].position.x = -roundf(camera_x * SPEEDS[i])

func set_platforms(rectangles: Array[Rect2]) -> void:
	ledges = rectangles.duplicate()
	if not layers.is_empty():
		layers.back().queue_redraw()

func _process(delta: float) -> void:
	clock += delta
	var tick := int(clock * 12)
	if tick != frame and layers.size() > 4:
		frame = tick
		layers[4].queue_redraw()

func _sky(canvas: Node2D) -> void:
	canvas.draw_texture_rect(SKY, Rect2(-34,-14,768,448), false, tint)

func _mountains(canvas: Node2D) -> void:
	for x in range(0, 768, 384):
		canvas.draw_texture_rect(RANGE, Rect2(x, 114, 384, 358), false, tint)
	canvas.draw_rect(Rect2(0,0,768,300), Color("45286138"))

func _cemetery(canvas: Node2D) -> void:
	for x in range(0, 890, 384):
		canvas.draw_texture(GRAVES, Vector2(x, 192), tint)
	canvas.draw_rect(Rect2(0,0,890,300), Color("51407830"))

func _prop(canvas: Node2D, art: Texture2D, x: int) -> void:
	canvas.draw_texture(art, Vector2(x - floori(art.get_width() * 0.5), FLOOR_Y - art.get_height()), Color("aa98bf"))

# Stepped voussoirs and torn standards frame the distant skyline.
func _pier(canvas: Node2D, x: int, y: int) -> void:
	var top := y - 60
	for row in 6:
		var breadth := 24 + 6*(5-row)
		canvas.draw_rect(Rect2(x-breadth/2,top+row*10,breadth,10), Color("100a21"))
		canvas.draw_rect(Rect2(x-breadth/2+1,top+row*10,breadth-2,8), Color("231532"))
		canvas.draw_rect(Rect2(x+row%2*6-4,top+row*10,2,9), Color("100a21"))

func _arch(canvas: Node2D, x: int, y: int, direction: int, length: int) -> void:
	var rise := 0
	var top := y - 60
	for i in length:
		var step := maxi(2, 14 - 2*i)
		rise += step
		var left := x + direction*(14 + 8*i) - 4
		canvas.draw_rect(Rect2(left, top, 8, 60-rise+step+16), Color("0d0920"))
		canvas.draw_rect(Rect2(left, top, 8, 2), Color("795061"))
		canvas.draw_rect(Rect2(left+1, y-rise+3, 6, step+8), Color("302039"))
		canvas.draw_rect(Rect2(left+1, y-rise+3, 2, step+6), Color("49304b"))

func _standard(canvas: Node2D, x: int, y: int) -> void:
	canvas.draw_rect(Rect2(x-12,y,24,3), Color("ab6750"))
	for i in 9:
		var depth := 48 - absi(i-4)*4 - (i*13)%7
		canvas.draw_rect(Rect2(x-9+2*i,y+3,2,depth), Color("762441") if i%3 else Color("521931"))
	for i in 7:
		var dx := 6 - 2*absi(3-i)
		for side in [-1,1]:
			canvas.draw_rect(Rect2(x+side*dx-1,y+10+i*2,2,2), Color("df965e"))

func _ruins(canvas: Node2D) -> void:
	for x in trees:
		_prop(canvas, TREE, x)
	for x in statues:
		_prop(canvas, STATUE, x)
	for i in pillars.size():
		var x := pillars[i]
		var y := FLOOR_Y - heights[i]
		_pier(canvas, x, y)
		_arch(canvas, x, y, -1, 2+i%4)
		_arch(canvas, x, y, 1, 7-i%4)
		if heights[i] >= 190:
			_standard(canvas, x+24, y-44)
		for row in range(y, FLOOR_Y, 32):
			canvas.draw_texture_rect_region(TILE, Rect2(x-16,row,32,32), Rect2(224,64,32,32))
		canvas.draw_texture_rect_region(TILE, Rect2(x-16,y,32,16), Rect2(224,48,32,16))
		canvas.draw_texture_rect_region(TILE, Rect2(x-16,280,32,24), Rect2(224,96,32,24))
		if i % 2 == 0:
			_prop(canvas, CROSS, x+29)
			_prop(canvas, STONE, x+49)
		_prop(canvas, BUSH, x-17)

func _fire(canvas: Node2D) -> void:
	for i in pillars.size():
		var x := pillars[i]
		var y := FLOOR_Y - mini(heights[i]-30, 106)
		var phase := frame + i * 7
		var radius := 48 + (phase * 3) % 7
		canvas.draw_texture_rect(glow, Rect2(x-radius,y-radius,2*radius,2*radius), false)
		canvas.draw_rect(Rect2(x-2,y+4,4,16), Color("713547"))
		canvas.draw_rect(Rect2(x-6,y+4,12,4), Color("d57b49"))
		canvas.draw_rect(Rect2(x-4,y+8,8,2), Color("422238"))
		canvas.draw_rect(Rect2(x-4,y-4,8,8), Color("ff5720"))
		canvas.draw_rect(Rect2(x-2,y-8,4,10), Color("ffae30"))
		canvas.draw_rect(Rect2(x-2+phase%3*2,y-10-phase%4,2,7), Color("ff8322"))
		canvas.draw_rect(Rect2(x-2,y-2,4,6), Color("fff7a4"))
		for j in 3:
			var age := (phase+j*7)%21
			canvas.draw_rect(Rect2(x+roundi(sin(age*0.4+j)*5),y-12-age,2,2), Color("ffb455"))
	for i in 48:
		var px := (i*173 + frame) % 1120
		var py := 42 + (i*97 + frame*(1+i%2)) % 254
		canvas.draw_rect(Rect2(px,py,2,2), Color("fbd7cf77"))

func _terrain(canvas: Node2D) -> void:
	canvas.draw_rect(Rect2(0,300,1120,60), Color("100c21"))
	for x in range(0,1120,64):
		var width := mini(64,1120-x)
		canvas.draw_texture_rect_region(TILE, Rect2(x,332,width,28), Rect2(304,112,width,28))
		canvas.draw_texture_rect_region(TILE, Rect2(x,292,width,48), Rect2(64,56,width,48))
	for rect in ledges:
		canvas.draw_rect(rect, Color("20152c"))
		for dx in range(0, int(rect.size.x), 64):
			var width := minf(64, rect.size.x-dx)
			var strip := Rect2(rect.position+Vector2(dx,0), Vector2(width,rect.size.y))
			canvas.draw_texture_rect_region(TILE, strip, Rect2(Vector2(64,64),strip.size))
		canvas.draw_rect(Rect2(rect.position, Vector2(rect.size.x,2)), Color("c2bf73"))
