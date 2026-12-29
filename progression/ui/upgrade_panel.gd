extends PanelContainer

signal close_requested

const Service = preload("res://progression/service.gd")
const GOLD := Color("ffce81")
const MUTED := Color("c2bbd4")
const READY := Color("96efc6")

var _account: Service
var _balance := Label.new()
var _pages := VBoxContainer.new()
var _tabs := HBoxContainer.new()
var _cards := {}

func bind(account: Service) -> void:
	if _account != null:
		_account.changed.disconnect(_refresh)
	_account = account
	_account.changed.connect(_refresh)
	if is_node_ready():
		_refresh()

func _button(title: String) -> Button:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size = Vector2(92, 48)
	button.add_theme_font_size_override("font_size", 16)
	button.add_theme_color_override("font_disabled_color", MUTED)
	return button

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var background := StyleBoxFlat.new()
	background.bg_color = Color("171421")
	background.set_content_margin_all(12)
	add_theme_stylebox_override("panel", background)
	add_child(_pages)
	_pages.add_theme_constant_override("separation", 8)
	var header := HBoxContainer.new()
	_pages.add_child(header)
	_balance.size_flags_horizontal = SIZE_EXPAND_FILL
	_balance.add_theme_font_size_override("font_size", 21)
	_balance.modulate = GOLD
	header.add_child(_balance)
	var close := _button("Close")
	close.pressed.connect(close_requested.emit)
	header.add_child(close)
	_pages.add_child(_tabs)
	var categories := {}
	for upgrade in Service.UPGRADES.values():
		categories[upgrade.category] = true
	for category in categories:
		var tab := _button(category)
		tab.size_flags_horizontal = SIZE_EXPAND_FILL
		tab.toggle_mode = true
		tab.pressed.connect(_select.bind(category))
		_tabs.add_child(tab)
	for id in Service.UPGRADES:
		_add_card(id)
	_select(categories.keys()[0])

func _add_card(id: String) -> void:
	var item: Dictionary = Service.UPGRADES[id]
	var row := HBoxContainer.new()
	row.size_flags_vertical = SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 10)
	_pages.add_child(row)
	var info := VBoxContainer.new()
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(info)
	var title := Label.new()
	title.text = item.name
	title.add_theme_font_size_override("font_size", 18)
	info.add_child(title)
	var description := Label.new()
	description.text = item.description
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.add_theme_font_size_override("font_size", 15)
	description.modulate = MUTED
	info.add_child(description)
	var status := Label.new()
	status.add_theme_font_size_override("font_size", 15)
	info.add_child(status)
	var action := _button("")
	action.name = id
	action.custom_minimum_size = Vector2(146, 56)
	action.size_flags_vertical = SIZE_SHRINK_CENTER
	action.pressed.connect(_buy.bind(id))
	row.add_child(action)
	_cards[id] = {"row": row, "status": status, "action": action}

func _select(category: String) -> void:
	for tab in _tabs.get_children():
		tab.set_pressed_no_signal(tab.text == category)
		tab.modulate = GOLD if tab.button_pressed else Color.WHITE
	for id in _cards:
		_cards[id].row.visible = Service.UPGRADES[id].category == category
	_refresh()

func _buy(id: String) -> void:
	if _account:
		_account.purchase(id)

func _refresh() -> void:
	_balance.text = "Ash Shards   %d" % (_account.balance() if _account else 0)
	for id in _cards:
		var item: Dictionary = Service.UPGRADES[id]
		var card: Dictionary = _cards[id]
		var available := _account != null and _account.can_purchase(id)
		var owned := _account != null and _account.owns(id)
		var requirements := PackedStringArray()
		for prerequisite in item.requires:
			requirements.append(Service.UPGRADES[prerequisite].name)
		var detail := "%d shards" % item.cost
		if not requirements.is_empty():
			detail += "   •   Requires " + ", ".join(requirements)
		card.status.text = detail
		card.status.modulate = READY if owned else GOLD
		card.action.disabled = not available
		card.action.text = "Purchased" if owned else ("Buy" if available else "Locked")
		if _account and not owned and not available and _account.balance() < item.cost:
			card.action.text = "Need %d more" % (item.cost - _account.balance())
		card.action.modulate = READY if available else Color.WHITE
