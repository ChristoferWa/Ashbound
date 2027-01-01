extends PanelContainer

const Catalog = preload("res://arsenal/catalog.gd")
const Art = preload("res://arsenal/art.gd")
var host
var wallet := Label.new()
var hint := Label.new()
var rows: Array[Button] = []

func mount(game, inventory: Control) -> void:
	host = game
	name = "Blacksmith"
	inventory.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("191425")
	style.border_color = Color("c08c50")
	style.set_border_width_all(2)
	style.set_content_margin_all(10)
	add_theme_stylebox_override("panel", style)
	var body := VBoxContainer.new()
	add_child(body)
	var bar := HBoxContainer.new()
	body.add_child(bar)
	bar.add_child(wallet)
	wallet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wallet.modulate = Color("ffda94")
	var back := Button.new()
	bar.add_child(back)
	back.text = "  Inventory  "
	back.custom_minimum_size.y = 44
	back.pressed.connect(hide)
	hint.add_theme_font_size_override("font_size", 14)
	body.add_child(hint)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(grid)
	for i in Catalog.EXTRA.size():
		var button := Button.new()
		grid.add_child(button)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.size_flags_vertical = Control.SIZE_EXPAND_FILL
		button.add_theme_font_size_override("font_size", 13)
		button.icon = Art.BLADES[i] if i < 6 else Art.GUARDS[i-6]
		button.add_theme_constant_override("icon_max_width", 22)
		button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		button.pressed.connect(discover.bind(i))
		rows.append(button)
	inventory.visibility_changed.connect(func():
		if not inventory.visible:
			hide()
	)

func open() -> void:
	show()
	var ore: int = host.field.run.materials.get("ore", 0)
	wallet.text = "BLACKSMITH     ·     %d ore" % ore
	hint.text = "Discover a design to add it to future loot. Quality still depends on biome." if host.cleared() \
		else "Saved when this room is cleared. If you quit before that, the ore returns."
	for i in rows.size():
		var item = Catalog.EXTRA[i]
		var known := Catalog.unlocked(host.progression, item.visual_id)
		var cost := price(item.visual_id)
		rows[i].text = item.title + "\n" + ("Discovered" if known else "%d ore" % cost)
		rows[i].disabled = known or ore < cost
		rows[i].modulate = Color("a6e2ba") if known else Color.WHITE

func price(id: StringName) -> int:
	return 3 if id in Catalog.DISCOVERY else 5

func discover(index: int) -> void:
	if not is_visible_in_tree() or index < 0 or index >= rows.size():
		return
	var id: StringName = Catalog.EXTRA[index].visual_id
	var snapshot: Dictionary = host.progression.duplicate(true)
	var materials: Dictionary = host.field.run.materials
	if Catalog.unlocked(snapshot, id) or materials.get("ore", 0) < price(id):
		return
	var ids := Array(snapshot.get("discoveries", []), TYPE_STRING, &"", null)
	ids.append(String(id))
	snapshot.discoveries = ids
	materials.ore -= price(id)
	host.set_progression(snapshot)
	open()
