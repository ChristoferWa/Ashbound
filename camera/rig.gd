extends RefCounted

# The only owner of the world view. World drawing subtracts `position.x`
# (exposed as game.camera_x), and the root node's transform applies zoom and
# vertical scroll exactly once. See docs/CAMERA_091.md.

# --- Tuning. Distances are world pixels, rates are per second.
const ZOOM := 11.0 / 12.0        # 19% more visible world area than 0.9.0.
const FLOOR_LINE := 0.68         # Resting height of the floor on screen.
const HERO_LINE := 0.43          # Height the hero is framed at when climbing.
const LOOKAHEAD := 56.0
const LOOK_RATE := 2.5
const LOOK_SPEED := 40.0         # Slower movement keeps the current lookahead.
const DEAD_ZONE := Vector2(18, 44)  # Half extents. Vertical applies in the air.
const FOLLOW_RATE := Vector2(8, 7)
const HEADROOM := 96.0           # Hero height plus the HUD bar.
const FOOTROOM := 24.0

const REFERENCE := Vector2(640, 360)

var position := Vector2.ZERO     # World point at the view's top left, whole pixels.
var zoom := ZOOM
var bounds := Rect2(0, 0, 1120, 480)
var floor_y := 300.0
var screen := REFERENCE
var _smooth := Vector2.ZERO
var _anchor := Vector2.ZERO
var _look := 0.0
# Simulation uses the unrounded 0.9.0 activation window, independent of framing.
var _activation_x := 0.0
var _activation_y := 0.0


# Start a room or scene. `area` is everything that has art, its top may be
# negative in tall rooms. Always a cut: nothing carries over.
func enter(host: Node2D, area: Rect2, ground := 300.0) -> void:
	_activation_x = 0.0
	_activation_y = 0.0
	bounds = area
	floor_y = ground
	cut(host)


# Jump to the hero without easing, for example after a teleport.
func cut(host: Node2D) -> void:
	_measure(host)
	_anchor = host.hero
	_look = host.facing * LOOKAHEAD
	_smooth = _limit(_anchor + Vector2(_look, 0) - view_size() * Vector2(0.5, HERO_LINE))
	_apply(host)


# Place the left edge by hand. The view returns to its resting height.
func place(host: Node2D, x: float) -> void:
	_activation_x = x
	_measure(host)
	_look = host.facing * LOOKAHEAD
	_anchor = Vector2(x + view_size().x / 2 - _look, floor_y)
	_smooth = _limit(Vector2(x, _rest()))
	_apply(host)


# Once per simulation step, after the hero has moved.
func track(host: Node2D, delta: float) -> void:
	_measure(host)
	var hero: Vector2 = host.hero
	if absf(host.velocity.x) > LOOK_SPEED:
		_look = move_toward(_look, signf(host.velocity.x) * LOOKAHEAD, LOOKAHEAD * LOOK_RATE * delta)
	_anchor.x = clampf(_anchor.x, hero.x - DEAD_ZONE.x, hero.x + DEAD_ZONE.x)
	if host.velocity.y == 0:
		_anchor.y = hero.y
	else:
		_anchor.y = clampf(_anchor.y, hero.y - DEAD_ZONE.y, hero.y + DEAD_ZONE.y)
	var view := view_size()
	var target := _limit(_anchor + Vector2(_look, 0) - view * Vector2(0.5, HERO_LINE))
	_smooth.x = lerpf(_smooth.x, target.x, 1 - exp(-FOLLOW_RATE.x * delta))
	_smooth.y = lerpf(_smooth.y, target.y, 1 - exp(-FOLLOW_RATE.y * delta))
	# Fast climbs and plunges may outrun the easing but never leave the view.
	var safe := _safe_area(host)
	var lowest := hero.y - safe.end.y / zoom + FOOTROOM
	_smooth.y = clampf(_smooth.y, lowest, maxf(lowest, hero.y - safe.position.y / zoom - HEADROOM))
	_smooth = _limit(_smooth)
	_apply(host)


# --- Conversions. Screen means viewport coordinates, as used by touch events,
# CanvasLayers and mobile.safe.

func view_size() -> Vector2:
	return screen / zoom


func view_rect() -> Rect2:
	return Rect2(position, view_size())


func world_to_screen(point: Vector2) -> Vector2:
	return (point - position) * zoom


func screen_to_world(point: Vector2) -> Vector2:
	return point / zoom + position


# For screen-space drawing made by a node inside the world:
# draw_set_transform_matrix(camera.screen_space()), then viewport coordinates.
func screen_space() -> Transform2D:
	return _transform().affine_inverse()


# --- Internals

func _measure(host: Node2D) -> void:
	screen = host.get_viewport_rect().size if host.is_inside_tree() else REFERENCE
	# Rooms smaller than the zoomed view keep their original scale.
	zoom = clampf(maxf(screen.x / bounds.size.x, screen.y / bounds.size.y), ZOOM, 1.0)


func _safe_area(host: Node2D) -> Rect2:
	var mobile = host.get_node_or_null("Mobile")
	var safe = mobile.get("safe") if mobile else null
	return safe if safe is Rect2 and safe.has_area() else Rect2(Vector2.ZERO, screen)


# Highest value the vertical scroll takes: the floor sits on FLOOR_LINE.
func _rest() -> float:
	var view := view_size().y
	return maxf(bounds.position.y, minf(floor_y - view * FLOOR_LINE, bounds.end.y - view))


func _limit(corner: Vector2) -> Vector2:
	var right := maxf(bounds.position.x, bounds.end.x - view_size().x)
	return Vector2(clampf(corner.x, bounds.position.x, right), clampf(corner.y, bounds.position.y, _rest()))


func _transform() -> Transform2D:
	return Transform2D(0, Vector2(zoom, zoom), 0, Vector2(0, -position.y * zoom))


func _apply(host: Node2D) -> void:
	# Whole world pixels, so scenery and actors never round apart.
	position = _smooth.round()
	host.transform = _transform()
	var hud := host.get_node_or_null("HUD") as Node2D
	if hud:
		hud.transform = screen_space()
	var art = host.get("art")
	if is_instance_valid(art) and art.has_method("set_camera_y"):
		art.set_camera_y(minf(0, position.y))

# Called once per traversal step including spawn grace, before trap timers tick.
func hazard_origin(hero: Vector2, delta: float, ceiling: float, safe: Rect2) -> Vector2:
	_activation_x = lerpf(_activation_x, clampf(hero.x - 270, 0, 480), minf(1, delta * 7))
	var target := clampf(hero.y - safe.position.y - 156, ceiling, 0)
	_activation_y = lerpf(_activation_y, target, 1.0 - exp(-7 * delta))
	_activation_y = clampf(_activation_y, hero.y - safe.end.y + 24, hero.y - safe.position.y - 72)
	_activation_y = clampf(_activation_y, ceiling, 0)
	return Vector2(_activation_x, _activation_y)
