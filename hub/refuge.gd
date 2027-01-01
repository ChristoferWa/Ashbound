extends "res://main.gd"

signal replace_requested(run_id: String)
signal start_run_requested
signal training_requested
signal resume_run_requested
signal npc_interaction_requested(npc_id: String)

const IDS := ["blacksmith", "alchemist", "relic_keeper", "archivist", "gatekeeper"]
const HINTS := ["Weapons & shields", "Healing flask", "Passive relics", "Discoveries & records", "Begin or continue"]
const Hall = preload("res://hub/hall.gd")
var ability_picker
var service
var active := ""
var _replace_id := ""
var state: Dictionary
var guarding := false

func _ready() -> void:
	if service == null:
		service = preload("res://hub/preview_service.gd").new()
	hero = Vector2(Hall.STATIONS[0] + 47, GROUND)
	camera.enter(self, Rect2(0, 0, WIDTH, Hall.DEPTH))
	facing = -1
	$Mobile.register_action("interact", "USE", Vector2(0.50, 0.91), 64)
	$Mobile.register_action("heal", "HEAL", Vector2(0.30, 0.03), 40)
	$Interface/Panel.dismiss.connect(close_panel)
	$Interface/Panel.chosen.connect(select)
	get_viewport().size_changed.connect(reflow)
	refresh()
	reflow()
	player_visual.sync_from_game(self)

func reflow() -> void:
	var safe: Rect2 = $Mobile.safe
	$Interface/Title.position = safe.position + Vector2(14, 8)
	$Interface/Notice.position = safe.position + Vector2(14, 32)
	$Interface/Panel.fit(safe)

func refresh() -> void:
	state = service.snapshot()
	if ability_picker and state.has("characters"):
		ability_picker.set_character(state.characters.get("id", "vanguard"))
	if is_instance_valid(player_visual) and player_visual.has_method("select_character") and ability_picker:
		player_visual.select_character(ability_picker.character)
	$Hall.decorate(state.decor)
	$Interface/Notice.text = "PREVIEW   ·   Changes are temporary" if state.preview else state.balance

# The base simulation supplies locomotion, gravity, dodge and camera follow.
# Never enter its legacy clear/exit branch or accept combat commands.
func cleared() -> bool:
	return false

func hurt_player(_amount: int) -> void:
	pass

func perform(action: String) -> void:
	if active == "" and action in ["jump", "dodge"]:
		super.perform(action)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_SPACE: perform("jump")
			KEY_K: perform("dodge")
			KEY_E: talk()

func _unhandled_key_input(event: InputEvent) -> void:
	if active != "" and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_panel()

func _physics_process(delta: float) -> void:
	if active != "":
		return
	super._physics_process(delta)
	$Hall.position.x = -roundf(camera_x)
	$Sky.position.x = -roundf(camera_x * 0.22)
	var id := nearby_npc()
	var prompt := $Interface/Prompt
	prompt.visible = id != ""
	if id != "":
		var index := IDS.find(id)
		prompt.text = id.capitalize() if OS.has_feature("mobile") else "%s   ·   E" % id.capitalize()
		prompt.position = camera.world_to_screen(Vector2(Hall.STATIONS[index], 176)) - Vector2(78, 0)

func nearby_npc() -> String:
	for i in IDS.size():
		if hero.distance_to(Vector2(Hall.STATIONS[i], GROUND)) <= 67:
			return IDS[i]
	return ""

func talk() -> void:
	if active != "" or nearby_npc() == "":
		return
	active = nearby_npc()
	velocity.x = 0
	$Mobile.clear_input()
	$Mobile.hide()
	$Mobile.set_process_input(false)
	$Interface/Prompt.hide()
	$Interface/Title.hide()
	$Interface/Notice.hide()
	$Interface/Shade.show()
	npc_interaction_requested.emit(active)
	refresh()
	show_panel("")

func confirm_replacement(run_id: String) -> void:
	_replace_id = run_id
	active = "replace"
	show_panel("")

func show_panel(message: String) -> void:
	if active == "replace":
		# Keep the destructive choice away from the original Start button.
		var choices := [
			{"id":"warning", "title":"If you abandon", "detail":"This run is lost", "enabled":false},
			{"id":"cancel", "title":"Cancel", "detail":"Keep saved run", "enabled":true},
			{"id":"replace", "title":"Abandon and start", "detail":"Lose run gear and gold", "enabled":true},
		]
		$Interface/Panel.present("New run?", "Delete this run? Permanent progress stays.", choices, state, "")
		return
	if active == "characters":
		var hint := "Finish the saved run to change characters" if state.has_save else "Choose a character for your next run"
		$Interface/Panel.present("Characters", hint, state.characters.rows, state, message)
		return
	var rows: Array = state.get(active, [])
	if active == "gatekeeper":
		rows = [{"id":"start", "title":"Begin a new run", "detail":"Depart", "enabled":true}]
		if state.has_save:
			rows.append({"id":"resume", "title":"Continue saved run", "detail":"Resume", "enabled":true})
		if state.has("characters"):
			rows.append({"id":"characters", "title":"Characters", "detail":state.characters.name, "enabled":true})
		if ability_picker and not state.has_save:
			rows.append_array(ability_picker.rows())
	if active in ["blacksmith","gatekeeper"] and training_requested.has_connections():
		rows = rows.duplicate()
		rows.push_front({"id":"training","title":"The Trial Chamber","detail":"Practice","enabled":true})
	$Interface/Panel.present(active.capitalize(), HINTS[IDS.find(active)], rows, state, message)

func select(id: String) -> void:
	if active == "replace":
		var previous := _replace_id
		close_panel()
		if id == "replace" and not previous.is_empty():
			replace_requested.emit(previous)
		return
	if id == "training" and active in ["blacksmith","gatekeeper"]:
		training_requested.emit()
		return
	if active == "":
		return
	if active == "gatekeeper":
		if ability_picker and not state.has_save and ability_picker.cycle(id):
			show_panel("")
			return
		if id == "characters" and state.has("characters"):
			active = "characters"
			show_panel("")
			return
		if id == "start":
			start_run_requested.emit()
		elif id == "resume" and state.has_save:
			resume_run_requested.emit()
		if state.preview:
			show_panel("Preview only   ·   No campaign attached")
		return
	var message: String = service.perform(active, id)
	refresh()
	show_panel(message)

func close_panel() -> void:
	if active in ["characters", "replace"]:
		_replace_id = ""
		active = "gatekeeper"
		show_panel("")
		return
	active = ""
	$Interface/Panel.hide()
	$Interface/Shade.hide()
	$Interface/Title.show()
	$Interface/Notice.show()
	$Mobile.show()
	$Mobile.set_process_input(true)
