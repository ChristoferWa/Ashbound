extends CanvasLayer

const Run = preload("res://economy/run.gd")
const Equipment = preload("res://items/equipment.gd")
const GOLD := Color("f5cd80")

var _run: Run
var _equipment: Equipment
var _shop: String
var _biome: int
var _selected := 0
var _rows: Array[Button] = []
var _wallet := Label.new()
var _details: RichTextLabel
var _buy: Button
var _panel := PanelContainer.new()
var _owns_pause := false

func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	var veil := ColorRect.new()
	veil.color = Color("100c1adb")
	add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_panel)
	var style := StyleBoxFlat.new()
	style.bg_color = Color("261d33")
	style.border_color = Color("ac7347")
	style.set_border_width_all(2)
	style.set_content_margin_all(9)
	_panel.add_theme_stylebox_override("panel", style)
	var body := VBoxContainer.new()
	_panel.add_child(body)
	var header := HBoxContainer.new()
	body.add_child(header)
	header.add_child(_wallet)
	_wallet.modulate = GOLD
	_wallet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(header, " Leave ").pressed.connect(close)
	var columns := HBoxContainer.new()
	body.add_child(columns)
	var offers := VBoxContainer.new()
	columns.add_child(offers)
	for i in 5:
		var button := _button(offers, "")
		button.custom_minimum_size.x = 244
		button.clip_text = true
		button.pressed.connect(_show_offer.bind(i))
		_rows.append(button)
	var comparison := VBoxContainer.new()
	columns.add_child(comparison)
	comparison.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_details = RichTextLabel.new()
	_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_details.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_details.add_theme_font_size_override("normal_font_size", 14)
	comparison.add_child(_details)
	_buy = _button(comparison, "")
	_buy.pressed.connect(_purchase)

func _button(parent: Control, caption: String) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.y = 44
	button.add_theme_font_size_override("font_size", 14)
	parent.add_child(button)
	return button

func present(run: Run, equipment: Equipment, shop: String, biome: int, safe: Rect2) -> void:
	_run = run
	_equipment = equipment
	_shop = shop
	_biome = biome
	_panel.size = Vector2(620, 330)
	var fit := minf(1, minf(safe.size.x / 620, safe.size.y / 330))
	_panel.scale = Vector2.ONE * fit
	_panel.position = safe.get_center() - _panel.size * fit / 2
	if not visible:
		_owns_pause = not get_tree().paused
		get_tree().paused = true
	show()
	_show_offer(0)

func _show_offer(index: int) -> void:
	_selected = index
	var stock := _run.stock(_shop, _biome)
	_wallet.text = "  ASH MARKET     %d gold   ·   Flask %d/2" % [_run.gold, _run.flask.charges]
	for i in stock.size():
		var entry: Dictionary = stock[i]
		var title: String = entry.item.title if entry.kind == "gear" else (
			"Flask refill" if entry.kind == "refill" else "Iron ward")
		if entry.kind == "gear":
			title = "%s %s" % [entry.item.Tier.keys()[entry.item.rarity].capitalize(), title]
		var price := "Sold" if entry.sold else "%d g" % entry.price
		_rows[i].text = "%s   ·   %s" % [title, price]
		_rows[i].modulate = GOLD if i == index else Color.WHITE
	var row: Dictionary = stock[index]
	var usable := true
	match row.kind:
		"gear":
			var old := _equipment.current(row.item.slot)
			_details.text = "%s\nWorn: %s\n" % [row.item.label(), old.label() if old else "Empty"]
			var diff := _equipment.compare(row.item)
			for key in diff:
				_details.text += "\n%s  %.2f   (%+.2f)" % [key.capitalize(), row.item.stat(key), diff[key]]
			for id in row.item.affixes:
				_details.text += "\n" + Equipment.Item.EFFECTS[id]
			if old and not old.affixes.is_empty():
				_details.text += "\nWorn effects: " + old.affix_names()
			_details.text += "\nGoes to your bag."
		"refill":
			_details.text = "Restore one flask charge.\nOne refill per merchant."
			usable = _run.flask.charges < 2 and _run.flask.remaining <= 0
		"ward":
			_details.text = "Absorb up to 12 damage on the next hit. Wards do not stack."
			usable = not _run.ward
	_details.scroll_to_line(0)
	_buy.disabled = row.sold or not usable or row.price > _run.gold
	_buy.text = "Buy   ·   %d gold" % row.price
	if row.sold:
		_buy.text = "Sold"
	elif not usable:
		_buy.text = "Unavailable"
	elif row.price > _run.gold:
		_buy.text = "Need %d more gold" % (row.price - _run.gold)

func _purchase() -> void:
	if visible:
		_run.buy(_shop, _selected)
		_show_offer(_selected)

func close() -> void:
	hide()
	if _owns_pause:
		get_tree().paused = false
	_owns_pause = false

func _exit_tree() -> void:
	close()
