extends VBoxContainer

const Equipment = preload("res://items/equipment.gd")
const Item = preload("res://items/item.gd")

signal resolved(selected: Item, displaced: Item)

var _equipment: Equipment
var _choices := OptionButton.new()
var _details := Label.new()
var _equip := Button.new()
var _offers: Array[Item] = []


func _init() -> void:
	add_child(_choices)
	add_child(_details)
	add_child(_equip)
	_choices.item_selected.connect(_preview)
	_equip.text = "Equip"
	_equip.pressed.connect(_accept)
	var skip := Button.new()
	skip.text = "Keep current"
	add_child(skip)
	skip.pressed.connect(_finish.bind(null, null))
	hide()


func present(equipment: Equipment, offers: Array[Item]) -> void:
	if _equipment and _equipment.changed.is_connected(_refresh):
		_equipment.changed.disconnect(_refresh)
	_equipment = equipment
	_equipment.changed.connect(_refresh)
	_offers.assign(offers)
	_choices.clear()
	for item in _offers:
		_choices.add_item(item.label())
	visible = not _offers.is_empty()
	if visible:
		_choices.select(0)
		_preview(0)


func _refresh(_slot: Item.Slot, _item: Item) -> void:
	if visible:
		_preview(_choices.selected)


func _preview(index: int) -> void:
	var item := _offers[index]
	var old := _equipment.current(item.slot)
	_details.text = "Current: " + (old.label() if old else "Empty")
	if old and not old.affixes.is_empty():
		_details.text += old.comparison_suffix()
	for id in item.affixes:
		_details.text += "\n" + Item.EFFECTS[id]
	var delta := _equipment.compare(item)
	for key in delta:
		_details.text += "\n%s  %.2f  (%+.2f)" % [key.capitalize(), item.stat(key), delta[key]]


func _accept() -> void:
	var item := _offers[_choices.selected]
	hide()
	_finish(item, _equipment.equip(item))


func _finish(item: Item, displaced: Item) -> void:
	hide()
	_offers.clear()
	resolved.emit(item, displaced)
