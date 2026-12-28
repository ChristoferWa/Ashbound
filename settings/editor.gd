extends HBoxContainer

signal changed
signal finished
var layout
var selected := ""
var finger := -1
var offset := Vector2.ZERO

func _ready() -> void:
	$Select.item_selected.connect(func(index): select(layout.entries.keys()[index]))
	$Diameter.value_changed.connect(func(value):
		layout.entries[selected].size = value
		changed.emit())
	$Alpha.value_changed.connect(func(value):
		layout.entries[selected].opacity = value / 100.0
		changed.emit())
	$Reset.pressed.connect(func():
		layout.reset()
		select(selected))
	$Done.pressed.connect(func(): finished.emit())

func start(model) -> void:
	layout = model
	finger = -1
	$Select.clear()
	for id in layout.entries:
		$Select.add_item(id.capitalize())
	select(layout.entries.keys()[0])
	show()

func select(id: String) -> void:
	selected = id
	$Select.select(layout.entries.keys().find(id))
	$Diameter.set_value_no_signal(layout.entries[id].size)
	$Alpha.set_value_no_signal(layout.entries[id].opacity * 100)
	changed.emit()

func touch(event, hit: String, area: Rect2) -> void:
	if event is InputEventScreenTouch:
		if not event.pressed or event.canceled:
			if finger == event.index:
				finger = -1
		elif finger == -1 and hit != "":
			select(hit)
			finger = event.index
			var circle: Vector3 = layout.circle(hit, area)
			offset = Vector2(circle.x, circle.y) - event.position
	elif event.index == finger:
		var point: Vector2 = (event.position + offset - area.position) / area.size
		layout.entries[selected].center = point.clamp(Vector2.ZERO, Vector2.ONE)
		changed.emit()
