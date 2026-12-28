extends RefCounted

const PATH := "user://touch_controls.cfg"
const REFERENCE := Vector2(640, 360)
const DEFAULTS := {
	"left": Vector2(38, 322), "right": Vector2(104, 322),
	"jump": Vector2(510, 325), "attack": Vector2(606, 269),
	"dodge": Vector2(606, 331), "parry": Vector2(545, 255),
	"loot": Vector2(320, 325),
}

var defaults := {}
var entries := {}
var automatic := true
var config := ConfigFile.new()
var path: String

func _init(filename := PATH) -> void:
	path = filename
	var error := config.load(path)
	if error != OK and error != ERR_FILE_NOT_FOUND:
		config.clear()
		push_warning("Unreadable touch settings, using defaults")
	var preference = config.get_value("preferences", "automatic", true)
	if preference is bool:
		automatic = preference
	for id in DEFAULTS:
		register(id, DEFAULTS[id] / REFERENCE)

func register(id: String, center: Vector2, diameter := 52.0, opacity := 0.8) -> void:
	if defaults.has(id):
		return
	defaults[id] = sanitize(center, diameter, opacity)
	var saved = config.get_value("buttons", id, {})
	if not saved is Dictionary:
		saved = {}
	var fallback: Dictionary = defaults[id]
	var point = saved.get("center")
	if not point is Vector2 or not point.is_finite():
		point = fallback.center
	entries[id] = sanitize(point, number(saved.get("size"), fallback.size),
		number(saved.get("opacity"), fallback.opacity))

func number(value, fallback: float) -> float:
	return value if (value is float or value is int) and is_finite(value) else fallback

func sanitize(center: Vector2, diameter: float, opacity: float) -> Dictionary:
	return {"center": center.clamp(Vector2.ZERO, Vector2.ONE),
		"size": clampf(diameter, 36, 96), "opacity": clampf(opacity, 0.2, 1)}

func save() -> Error:
	config.set_value("preferences", "automatic", automatic)
	for id in entries:
		config.set_value("buttons", id, entries[id])
	return config.save(path)

func reset() -> void:
	if config.has_section("buttons"):
		config.erase_section("buttons")
	entries = defaults.duplicate(true)
	automatic = true

# x/y are the rendered center and z is the touch radius in viewport units.
func circle(id: String, area: Rect2) -> Vector3:
	var item: Dictionary = entries[id]
	var radius := minf(item.size, minf(area.size.x, area.size.y)) / 2
	var inset := Vector2.ONE * radius
	var center: Vector2 = area.position + item.center * area.size
	center = center.clamp(area.position + inset, area.end - inset)
	return Vector3(center.x, center.y, radius)
