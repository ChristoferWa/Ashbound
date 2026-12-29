extends PanelContainer

const Service = preload("res://relics/service.gd")
const Icons = preload("res://assets/relics/icons.gd")
const GOLD := Color("f5cd80")
const MINT := Color("93e1bf")

signal confirmed(ids: Array)
signal cancelled
signal purchased(id: String)

var _service: Service
var _spend: Callable
var _affixes := []
var _draft := []
var _id := "ember_heart"
var _cells := {}
var _slots := Label.new()
var _title := Label.new()
var _trigger := Label.new()
var _copy := Label.new()
var _links := Label.new()
var _action := Button.new()
var _accept := Button.new()
var _notice := Label.new()

func _style(fill: String, edge: String) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(fill)
	style.border_color = Color(edge)
	style.set_border_width_all(2)
	style.set_corner_radius_all(4)
	return style

func _label(parent: Control, label: Label, size: int, tint: Color) -> void:
	parent.add_child(label)
	label.add_theme_font_size_override("font_size", size)
	label.modulate = tint
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL

func _button(parent: Control, button: Button, title: String, callback: Callable) -> void:
	parent.add_child(button)
	button.text = title
	button.custom_minimum_size = Vector2(94, 46)
	button.add_theme_font_size_override("font_size", 15)
	button.add_theme_stylebox_override("normal", _style("39283f", "ac7347"))
	button.pressed.connect(callback)

func _init() -> void:
	hide()
	process_mode = Node.PROCESS_MODE_ALWAYS
	var frame := _style("261d33", "ac7347")
	frame.set_content_margin_all(6)
	add_theme_stylebox_override("panel", frame)
	var body := VBoxContainer.new()
	add_child(body)
	var top := HBoxContainer.new()
	body.add_child(top)
	_label(top, _slots, 17, GOLD)
	_button(top, Button.new(), "Back", func(): hide(); cancelled.emit())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	body.add_child(row)
	var grid := GridContainer.new()
	grid.columns = 5
	row.add_child(grid)
	for id in Service.DATA:
		var cell := Button.new()
		_button(grid, cell, "", _select.bind(id))
		cell.custom_minimum_size = Vector2(54, 60)
		cell.icon = Icons.texture(id)
		cell.expand_icon = true
		cell.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cell.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		cell.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		cell.add_theme_font_size_override("font_size", 12)
		cell.tooltip_text = Service.DATA[id].name
		_cells[id] = cell
	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(details)
	_label(details, _title, 19, GOLD)
	_label(details, _trigger, 14, MINT)
	_label(details, _copy, 15, Color.WHITE)
	_copy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_copy.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_label(details, _notice, 13, GOLD)
	_button(details, _action, "", _change)
	_label(body, _links, 14, MINT)
	_links.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_button(body, _accept, "Confirm loadout", _confirm)

func open(service: Service, spend: Callable, affixes := [], initial := []) -> void:
	_service = service
	_spend = spend
	_affixes = affixes.duplicate()
	_draft = initial.duplicate() if service.valid_loadout(initial) else []
	if service.running():
		_draft = service.loadout()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_select(_id)
	show()

func _select(id: String) -> void:
	_id = id
	_notice.text = ""
	_refresh()

func _refresh() -> void:
	var locked := _service.running()
	_slots.text = "RELICS    %d / %d slots   ·   %s" % [_draft.size(), _service.capacity(),
		"Run locked" if locked else ("Unlock slots in progression" if _service.capacity() == 0 else "Before run")]
	for id in _cells:
		var cell: Button = _cells[id]
		cell.text = "Slotted" if id in _draft else ("Owned" if _service.owns(id) else "%d ◆" % Service.DATA[id].cost)
		cell.self_modulate = Color.WHITE if _service.owns(id) or id == _id else Color("b7a5bc")
		cell.add_theme_stylebox_override("normal", _style("254144" if id in _draft else "191426",
			"f5cd80" if id == _id else ("74cda3" if id in _draft else "654663")))
	var info: Dictionary = Service.DATA[_id]
	_title.text = info.name
	_trigger.text = info.trigger
	_copy.text = info.description
	_action.disabled = locked
	if not _service.owns(_id):
		_action.text = "Unlock  ·  %d shards" % info.cost
		_action.disabled = locked or not _spend.is_valid()
	elif _id in _draft:
		_action.text = "Remove"
	else:
		_action.text = "Equip"
		_action.disabled = locked or _draft.size() >= _service.capacity()
	_accept.disabled = locked or not _service.valid_loadout(_draft)
	var active := PackedStringArray()
	for id in _draft:
		for tag in Service.DATA[id].synergy.split(" · "):
			if tag.to_lower() in _affixes and tag not in active:
				active.append(tag)
			for other in _draft:
				if Service.DATA[other].name == tag:
					var pair := PackedStringArray([Service.DATA[id].name, tag])
					pair.sort()
					var text := " + ".join(pair)
					if text not in active:
						active.append(text)
	_links.text = "Pairs with " + info.synergy + "\nActive synergies  ·  " + (", ".join(active) if active.size() else "None")

func _change() -> void:
	if _service.running():
		return
	_notice.text = ""
	if not _service.owns(_id):
		if _service.unlock(_id, _spend):
			_notice.text = "Unlocked"
			purchased.emit(_id)
		else:
			_notice.text = "Purchase declined"
	elif _id in _draft:
		_draft.erase(_id)
	elif _service.valid_loadout(_draft + [_id]):
		_draft.append(_id)
	_refresh()

func _confirm() -> void:
	if not _service.running() and _service.valid_loadout(_draft):
		hide()
		confirmed.emit(_draft.duplicate())
