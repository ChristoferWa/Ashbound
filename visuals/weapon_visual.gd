extends Node2D

# The source art includes a blade. Keep equipment feedback on its own layer.
const RADII := [72.0, 52.0, 34.0]
var radius := 0.0
var swing := -1.0


func present(weapon: int, progress: float) -> void:
	visible = progress >= 0
	if visible:
		radius = RADII[weapon]
		swing = lerpf(-1.6, 1.6, progress)
		queue_redraw()


func _draw() -> void:
	draw_arc(Vector2.ZERO, radius, swing - 0.65, swing, 16, Color("#8be4f3"), 5)
