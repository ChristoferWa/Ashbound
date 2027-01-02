extends RefCounted

# Keep the fill inside its measured width, even at one remaining HP.
static func capsule(canvas: CanvasItem, box: Rect2, ink: Color) -> void:
	if not box.has_area():
		return
	var radius := minf(box.size.x, box.size.y) * 0.5
	if box.size.x <= box.size.y:
		canvas.draw_circle(box.get_center(), radius, ink)
		return
	var cap := Vector2(radius, radius)
	canvas.draw_rect(Rect2(box.position + Vector2(radius, 0), box.size - Vector2(2 * radius, 0)), ink)
	canvas.draw_circle(box.position + cap, radius, ink)
	canvas.draw_circle(box.end - cap, radius, ink)

static func bar(canvas: CanvasItem, box: Rect2, fraction: float, base: Color, fill: Color) -> void:
	capsule(canvas, box, base)
	var width := box.size.x * clampf(fraction, 0, 1)
	if width > 0:
		box.size.x = maxf(2, width)
		capsule(canvas, box, fill)
