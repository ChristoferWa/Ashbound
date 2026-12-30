extends RefCounted

const COLORS := {"ice":"a7f3ff", "moving":"ffbc62", "floating":"91acff",
	"frozen":"7ddcff", "stone":"e7b996", "phase":"e399ff", "solid":"a8a2b9"}
var kind: String
var start: Rect2
var rect: Rect2
var previous: Rect2
var path: Vector2
var period: float
var elapsed := 0.0
var available := true
var breaking := false
var timer := 0.0

func _init(data: Dictionary) -> void:
	kind = data.get("type", "one_way")
	start = data.rect
	rect = start
	previous = rect
	path = data.get("path", Vector2.ZERO)
	period = maxf(2.4, data.get("period", 4.0))

func supports(feet: Vector2) -> bool:
	return available and absf(feet.y - rect.position.y) < .1 and feet.x >= rect.position.x and feet.x <= rect.end.x

func tick(delta: float, occupied: bool) -> void:
	previous = rect
	elapsed += delta
	if kind in ["moving", "floating"]:
		rect.position = start.position + (path * (0.5 - 0.5 * cos(TAU * elapsed / period))).round()
	elif kind == "phase":
		timer = period * 0.7 - fmod(elapsed, period)
		available = timer > 0
		breaking = available and timer < 0.7
	elif kind in ["frozen", "stone"]:
		if not available:
			timer -= delta
			if timer <= 0:
				available = true
		elif breaking:
			timer -= delta
			if timer <= 0:
				available = false
				breaking = false
				timer = 2.3
		elif occupied:
			breaking = true
			timer = 0.82

func paint(canvas: Node2D, camera_x: float) -> void:
	if kind == "one_way":
		return
	var box := Rect2(rect.position - Vector2(roundf(camera_x), 0), rect.size)
	var tint := Color(COLORS[kind])
	if not available:
		canvas.draw_dashed_line(box.position, box.position + Vector2(box.size.x, 0), Color(tint,.55), 2, 5)
		return
	if not path.is_zero_approx():
		var a := start.get_center() - Vector2(roundf(camera_x), 0)
		canvas.draw_dashed_line(a, a + path, Color(tint,.42), 2, 5)
	canvas.draw_rect(box, Color("161427"))
	canvas.draw_rect(box.grow(-2), tint.darkened(.58))
	canvas.draw_rect(Rect2(box.position, Vector2(box.size.x, 3)), Color.WHITE if breaking and int(timer * 12) % 2 else tint)
	for x in range(6, int(box.size.x) - 6, 13):
		var point := box.position + Vector2(x, 4)
		if kind in ["stone", "frozen"] or breaking:
			canvas.draw_line(point, point + Vector2(4, 4), Color("22172b"), 2)
			if breaking:
				canvas.draw_line(point + Vector2(4, 4), point + Vector2(0, 8), tint, 2)
		elif kind == "ice":
			canvas.draw_line(point, point + Vector2(-4, 4), tint, 2)
		else:
			canvas.draw_rect(Rect2(point, Vector2(3, 3)), tint)
