extends CanvasLayer

const GOLD := Color("f5c27b")
const MINT := Color("8af1dc")
const INK := Color("151021")
const GUIDE := [
	"Strike the wooden target. Watch the damage windows above.",
	"Plate absorbs 35% of direct damage. Status damage still applies.",
	"Time your attacks as the dummy crosses the marked lane.",
	"Three targets. Try a sweep, a slam or chain lightning.",
	"Stand in reach. Guard just before the amber line fills to parry."
]
var game
var mobile
var bar := Control.new()
var modal := Control.new()
var sheet := Control.new()
var values: Array[Label] = []
var status: Label
var draft: Dictionary
var drill: String
const ROOMS := ["Trial Chamber", "Sewers", "Woods", "Crypt", "Citadel", "Frozen Bastion", "Ember Depths", "Forsaken Cathedral", "Hollow Realm"]
var room := 0
var draft_room := 0

func label(parent: Control, text: String, rect: Rect2, pixels := 13, ink := GOLD) -> Label:
	var l := Label.new()
	l.text = text
	l.position = rect.position
	l.size = rect.size
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size",pixels)
	l.add_theme_color_override("font_color",ink)
	l.add_theme_constant_override("outline_size",3)
	l.add_theme_color_override("font_outline_color",INK)
	parent.add_child(l)
	return l

func button(parent: Control, text: String, rect: Rect2, action: Callable, active := false) -> Button:
	var btn := Button.new()
	btn.text = text
	if parent == bar:
		btn.focus_mode = Control.FOCUS_NONE
	btn.position = rect.position
	btn.size = rect.size
	btn.add_theme_font_size_override("font_size",13)
	btn.add_theme_color_override("font_color", MINT if active else Color("ffe6bc"))
	for state in ["normal","hover","pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("184346") if active else Color("302339" if state == "normal" else "54334a")
		style.border_color = MINT if active else Color("966546")
		style.set_border_width_all(1)
		style.set_corner_radius_all(3)
		btn.add_theme_stylebox_override(state,style)
	btn.pressed.connect(action)
	parent.add_child(btn)
	return btn

func plate(parent: Control, rect: Rect2, color: Color):
	var p := ColorRect.new()
	p.color = color
	p.position = rect.position
	p.size = rect.size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(p)

func mount(host) -> void:
	game = host
	mobile = game.get_node("Mobile")
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(bar)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate(bar, Rect2(0,0,594,44),INK)
	button(bar,"‹ Refuge",Rect2(4,1,86,42),game.return_to_sanctuary)
	label(bar,"THE TRIAL CHAMBER",Rect2(92,0,150,44),13)
	button(bar,"Training setup",Rect2(244,1,128,42),setup,true)
	button(bar,"Clear stats",Rect2(378,1,102,42),game.reset_statistics)
	button(bar,"Reset all",Rect2(486,1,104,42),game.reset_session)
	plate(bar,Rect2(0,44,640,45),Color("120f21ef"))
	var names := ["DPS · 1s","AVG · 5s","TOTAL","BEST","HITS","CRITS","PARRIES","HP"]
	for i in names.size():
		var x := 80*i
		label(bar,names[i],Rect2(x,45,80,17),11)
		values.append(label(bar,"0",Rect2(x,60,80,25),16,MINT if i<2 else Color("ffefe0")))
	plate(bar,Rect2(0,88,640,1),Color("976740"))
	status = label(bar,"",Rect2(0,91,640,20),13)
	label(bar,"‹ REFUGE",Rect2(30,151,94,22),12,MINT)
	label(bar,"Instructor",Rect2(123,195,96,20),12)
	add_child(modal)
	modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	plate(modal,Rect2(0,0,640,360),Color("0c091bdc"))
	modal.add_child(sheet)
	modal.hide()
	get_viewport().size_changed.connect(fit)
	fit()

func fit() -> void:
	var safe: Rect2 = mobile.safe
	bar.scale = Vector2.ONE * minf(1,safe.size.x/640)
	bar.position = safe.position
	var scale_factor := minf(1,minf(safe.size.x/620,safe.size.y/342))
	sheet.scale = Vector2.ONE * scale_factor
	sheet.position = (safe.get_center() - Vector2(310,171)*scale_factor).round()

func _process(_delta: float) -> void:
	if not game:
		return
	bar.visible = not modal.visible and mobile.mode == mobile.Mode.PLAY
	if not bar.visible:
		return
	var m = game.meter
	var numbers := ["%.1f"%m.dps(1),"%.1f"%m.dps(5),str(m.total),str(m.highest),str(m.hits),
		str(m.criticals) if game.impact_modifier.is_valid() or m.criticals else "–",str(m.parries),str(game.hp)]
	for i in values.size():
		values[i].text = numbers[i]
	status.text = "%s   ·   %s   ·   %s" % [game.mode.capitalize(),game.gear.current(0).label(),game.gear.current(1).title]

func setup() -> void:
	if modal.visible or mobile.mode != mobile.Mode.PLAY:
		return
	draft = game.selection.duplicate()
	draft_room = room
	drill = game.mode
	mobile.clear_input()
	game.key_guard = false
	mobile.hide()
	mobile.set_process_input(false)
	get_tree().paused = true
	modal.show()
	form()

func close() -> void:
	modal.hide()
	mobile.show()
	mobile.set_process_input(true)
	get_tree().paused = false

func _input(event: InputEvent) -> void:
	if modal.visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()

func page(title: String) -> void:
	for child in sheet.get_children():
		sheet.remove_child(child)
		child.queue_free()
	plate(sheet,Rect2(0,0,620,342),Color("b37a50"))
	plate(sheet,Rect2(2,2,616,338),INK)
	label(sheet,title,Rect2(10,6,600,30),17)

func form() -> void:
	page("THE TRIAL CHAMBER   /   Training setup")
	for i in game.MODES.size():
		var mode: String = game.MODES[i]
		button(sheet,mode.capitalize(),Rect2(12+i*120,41,116,43),target.bind(mode),mode==drill)
	label(sheet,GUIDE[game.MODES.find(drill)],Rect2(8,85,604,24),13,MINT)
	var kit: Array = game.build_kit(draft)
	var captions := ["Weapon    " + kit[0].title,"Shield    " + kit[1].title,
		"Rarity    " + game.Item.Tier.keys()[draft.tier].capitalize(),
		"Style    " + ("Heavy" if draft.heavy else "Swift"),
		"Weapon effect    " + effect_name(draft.blade,kit[0]),
		"Shield effect    " + effect_name(draft.guard,kit[1])]
	for i in captions.size():
		var key: String = ["weapon","shield","tier","heavy","blade","guard"][i]
		button(sheet,captions[i]+"   ›",Rect2(12+i%2*300,112+(i/2)*47,296,43),picker.bind(key))
	var stats := "%.1f dmg  ·  %.2f/s  ·  %.0f reach     |     %.0f%% block  ·  %+.1f%% mobility  ·  %.2fs recovery"
	label(sheet,stats % [kit[0].stat("damage"),kit[0].stat("speed"),kit[0].stat("reach"),
		kit[1].stat("block"),kit[1].stat("mobility"),game.Arsenal.recovery(kit[1])],Rect2(6,253,608,24),13,MINT)
	button(sheet,"Cancel",Rect2(12,284,135,46),close)
	button(sheet,"Room    " + ROOMS[draft_room] + "   ›",Rect2(154,284,255,46),cycle_room)
	button(sheet,"Begin drill",Rect2(416,284,192,46),apply,true)

func effect_name(id: String, item) -> String:
	if id != "":
		return id.capitalize()
	return "Auto" if item.affixes.is_empty() else " + ".join(item.affixes).capitalize()

func target(id: String) -> void:
	drill = id
	form()

func picker(key: String, page_index := 0) -> void:
	page("Choose " + {"blade":"weapon effect","guard":"shield effect","heavy":"style","tier":"rarity"}.get(key,key))
	var choices := {}
	match key:
		"weapon","shield":
			for item in game.Loot.catalog + game.Arsenal.EXTRA:
				if (item.slot == 0) == (key == "weapon"):
					choices[String(item.visual_id)] = item.title
		"tier":
			for tier in 5:
				choices[tier] = game.Item.Tier.keys()[tier].capitalize()
		"heavy":
			choices = {true:"Heavy / Reinforced",false:"Swift / Light"}
		_:
			choices[""] = "Automatic"
			# Keep legacy effects on the first page and expose every new affix.
			for id in ["fire","poison","bleed","lightning","riposte","fury","harvest","wildfire","tempest","sanctuary"]:
				if game.Item.EFFECTS.has(id):
					choices[id] = id.capitalize()
			for id in game.Item.EFFECTS:
				if not choices.has(id):
					choices[id] = id.capitalize()
	var page_size := 12
	var last_page := maxi(0, ceili(float(choices.size()) / page_size) - 1)
	page_index = clampi(page_index, 0, last_page)
	var first := page_index * page_size
	for i in mini(page_size, choices.size() - first):
		var value = choices.keys()[first + i]
		var btn := button(sheet,choices[value],Rect2(12+i%3*200,46+(i/3)*52,196,47),choose.bind(key,value),draft[key]==value)
		if key in ["blade","guard"] and value != "":
			btn.tooltip_text = game.Item.EFFECTS[value]
	label(sheet,"Automatic uses the normal rarity roll. A selected effect replaces that item's affixes." if key in ["blade","guard"] else "Only this practice session changes.",Rect2(8,255,604,26))
	button(sheet,"Back",Rect2(205,285,210,44),form)
	if page_index > 0:
		button(sheet,"‹ Previous",Rect2(12,285,185,44),picker.bind(key,page_index-1))
	if page_index < last_page:
		button(sheet,"Next ›",Rect2(423,285,185,44),picker.bind(key,page_index+1))

func choose(key: String, value) -> void:
	draft[key] = value
	form()

func cycle_room() -> void:
	draft_room = (draft_room + 1) % ROOMS.size()
	form()

func apply() -> void:
	if room != draft_room:
		room = draft_room
		for child in ["Sky", "Hall", "Embers"]:
			game.get_node(child).visible = room == 0
		if is_instance_valid(game.art):
			game.art.free()
			game.art = null
		if room >= 5:
			var biome = preload("res://visuals/biomes/environment.gd").new()
			biome.z_index = -3
			biome.configure_room({"biome_id": room, "width": 640, "ground_y": game.GROUND}, 0)
			game.art = biome
			game.add_child(biome)
		elif room != 0:
			var backdrop = preload("res://environment/biome.gd").new()
			backdrop.z_index = -3
			backdrop.configure(room % 4, 640, game.GROUND, [])
			game.art = backdrop
			game.add_child(backdrop)
	game.mode = drill
	game.select_equipment(draft.weapon,draft.shield,draft.tier,draft.heavy,draft.blade,draft.guard)
	close()
