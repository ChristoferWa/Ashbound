extends Node

const CharacterVisual = preload("res://visuals/characters/controller.gd")
const Campaign = preload("res://persistence/campaign.gd")
const Training = preload("res://training/session.gd")
const Refuge = preload("res://hub/refuge.gd")
const Account = preload("res://progression/service.gd")
const Relics = preload("res://relics/service.gd")
const Save = preload("res://persistence/save_service.gd")
const Adapter = preload("res://release/refuge_service.gd")
var account := Account.new()
var relics := Relics.new()
var saves: Save
var current: Node
var adapter: Adapter
var _dialog: AcceptDialog

var exit_prompt: ConfirmationDialog

func _ready() -> void:
	get_tree().quit_on_go_back = false
	exit_prompt = ConfirmationDialog.new()
	exit_prompt.title = "Exit Ashbound?"
	exit_prompt.dialog_text = "Leave Sanctuary and close the game?"
	exit_prompt.ok_button_text = "Exit"
	exit_prompt.process_mode = Node.PROCESS_MODE_ALWAYS
	exit_prompt.confirmed.connect(func(): get_tree().quit())
	exit_prompt.visibility_changed.connect(_exit_visibility_changed)
	# Keep the persistent exit UI separate from transient save notices.
	var navigation := Node.new()
	navigation.name = "Navigation"
	add_child(navigation)
	navigation.add_child(exit_prompt)
	saves = Save.new()
	saves.progression = account
	saves.relics = relics
	add_child(saves)
	var loaded := saves.load_profile()
	adapter = Adapter.new(account,relics,saves)
	adapter.available = loaded
	show_refuge()
	_announce_load()
	saves.quarantine_finished.connect(_announce)

func _announce_load() -> void:
	if saves.can_retry_load():
		_announce(saves.store.message, "Save not read")
		_dialog.ok_button_text = "Try again"
		_dialog.confirmed.connect(_retry_load, CONNECT_DEFERRED)
		return
	var notices := [saves.recovery_notice, saves.quarantine_notice].filter(func(text): return not text.is_empty())
	if not notices.is_empty():
		_announce("\n\n".join(notices), "" if saves.recovery_notice.is_empty() else "Older save loaded")

# The storage did not answer. Nothing was changed then, so the same load can simply
# be done again. Until it works the refuge stays closed.
func _retry_load() -> void:
	if not saves.can_retry_load():
		return
	if is_instance_valid(_dialog):
		_dialog.free()
	adapter.available = saves.load_profile()
	if adapter.available:
		show_refuge()
	_announce_load()

func _announce(message: String, title := "") -> void:
	# A later result replaces the message it answers.
	if is_instance_valid(_dialog):
		_dialog.free()
	var dialog := AcceptDialog.new()
	_dialog = dialog
	dialog.title = title if not title.is_empty() else "Storage needed" if saves.quarantine_pending else "Saved run set aside"
	dialog.dialog_text = message
	dialog.dialog_autowrap = true
	dialog.get_ok_button().custom_minimum_size = Vector2(120, 44)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered(Vector2i(420, 170))

func show_refuge() -> void:
	if saves.get_parent() == null:
		add_child(saves)
	get_tree().paused = false
	relics.end_run()
	if is_instance_valid(current):
		remove_child(current)
		current.queue_free()
	current = load("res://hub/refuge.tscn").instantiate()
	current.service = adapter
	current.ability_picker = preload("res://abilities/picker.gd").new()
	current.ability_picker.set_character(_selected_character())
	_replace_visual(current, _selected_character())
	current.start_run_requested.connect(_request_new)
	current.replace_requested.connect(_replace_run)
	current.resume_run_requested.connect(_request_resume)
	current.training_requested.connect(open_training, CONNECT_DEFERRED)
	add_child(current)

# True if a finished run still had to be saved. Then the request ends here.
func _finish_run() -> bool:
	if not saves.settlement_pending():
		return false
	var message := adapter.perform("", "")
	current.refresh()
	current.show_panel(message)
	return true

func _request_new() -> void:
	if saves.can_retry_load():
		_retry_load.call_deferred()
		return
	if not adapter.available or _finish_run():
		return
	if saves.has_checkpoint():
		current.confirm_replacement(saves.checkpoint.run_id)
		return
	if not saves.finish_quarantine():
		current.show_panel("Free up storage first. Nothing was changed.")
		return
	_open_campaign.call_deferred(false)

func _replace_run(run_id: String) -> void:
	if not adapter.available or _finish_run():
		return
	if not saves.has_checkpoint() or saves.checkpoint.run_id != run_id:
		current.refresh()
		current.show_panel("Saved run changed. Choose again.")
		return
	adapter.confirm_abandon = false
	if not saves.finish_quarantine() or not saves.clear_checkpoint():
		current.refresh()
		current.show_panel("Could not save. No new run started.")
		return
	current.refresh()
	_request_new()

func _request_resume() -> void:
	if adapter.available and _finish_run():
		return
	if adapter.available and saves.has_checkpoint():
		_open_campaign.call_deferred(true)

func _open_campaign(resume_run: bool) -> void:
	var scene := load("res://persistence/campaign.tscn") as PackedScene
	if scene == null:
		current.show_panel("Could not load campaign. Please try again.")
		return
	var candidate := scene.instantiate()
	if candidate == null or not candidate.has_method("_new_run"):
		if candidate != null:
			candidate.free()
		current.show_panel("Campaign script failed to load.")
		return
	var refuge := current
	_replace_visual(candidate, _selected_character())
	if not resume_run:
		candidate.ability.select(_selected_character(), refuge.ability_picker.selected)
	candidate.external_save = saves
	candidate.progression_service = account
	candidate.relic_service = relics
	candidate.return_requested.connect(func(): show_refuge.call_deferred())
	candidate.set_progression(adapter.flags())
	candidate.progression_changed.connect(_discover)
	add_child(candidate)
	if resume_run:
		candidate._continue()
	else:
		candidate._new_run()
	if not candidate.playing:
		remove_child(candidate)
		candidate.queue_free()
		relics.end_run()
		get_tree().paused = false
		refuge.refresh()
		refuge.show_panel("Could not start run. Save retained.")
		return
	current = candidate
	remove_child(refuge)
	refuge.queue_free()


func _discover(snapshot: Dictionary) -> void:
	saves.discover(snapshot.get("discoveries",[]))

func open_training() -> void:
	if not is_instance_valid(current) or not current.has_signal("training_requested"):
		return
	var session = load("res://training/chamber.tscn").instantiate()
	session.return_requested.connect(show_refuge, CONNECT_DEFERRED | CONNECT_ONE_SHOT)
	remove_child(current)
	current.queue_free()
	# Keep application-pause autosaves out of the isolated session.
	remove_child(saves)
	current = session
	add_child(current)
	# Alpha preview preset, local to this practice session.
	session.select_equipment("greatsword", "shield", 3)


func _exit_tree() -> void:
	if is_instance_valid(saves) and saves.get_parent() == null:
		saves.free()

func _selected_character() -> String:
	var roster = preload("res://characters/service.gd").new()
	roster.read_profile(saves.profile)
	return roster.selected_id()

func _replace_visual(game: Node, id: String) -> void:
	# Install before @onready caches PlayerVisual. The packed rig owns its
	# entire visual subtree. replace_by would transplant its drawing nodes.
	var old = game.get_node_or_null("PlayerVisual")
	if old is CharacterVisual:
		if old.is_node_ready():
			old.select_character(id)
		else:
			old.character_id = id
		return
	if not old or game.is_inside_tree() or old.get_script() != preload("res://visuals/player_visual.gd"):
		push_error("Expected the packed legacy rig before scene entry")
		return
	var index: int = old.get_index()
	var view = load("res://visuals/characters/controller.tscn").instantiate()
	view.name = "PlayerVisual"
	view.character_id = id
	old.free()
	game.add_child(view)
	game.move_child(view, index)

func _exit_visibility_changed() -> void:
	if is_instance_valid(current):
		current.get_node("Mobile").set_process_input(not exit_prompt.visible)
		get_tree().paused = exit_prompt.visible


func _notification(what: int) -> void:
	if not is_node_ready() or not is_instance_valid(current):
		return
	match what:
		NOTIFICATION_WM_GO_BACK_REQUEST:
			_back()
		NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT:
			# Mobile clears interrupted touches independently, including in menus.
			if current is Campaign and current.playing and not get_tree().paused:
				current.get_node("Mobile").pause_game()


func _back() -> void:
	var mobile = current.get_node("Mobile")
	mobile.clear_input()
	if is_instance_valid(_dialog) and _dialog.visible:
		_dialog.hide()
		_dialog.canceled.emit()
	elif exit_prompt.visible:
		exit_prompt.hide()
	elif current is Refuge:
		if current.active != "":
			current.close_panel()
		elif mobile.mode != mobile.Mode.PLAY:
			mobile.navigate_back()
		else:
			exit_prompt.popup_centered()
	elif current is Training and current.get_node("Display").modal.visible:
		current.get_node("Display").close()
	elif current is Campaign and current.archive.visible:
		current.archive.navigate_back()
	elif current is Campaign and current.field.market.visible:
		current.field.market.close()
	elif current.inventory_ui.visible:
		current.inventory_ui.close()
	elif mobile.mode != mobile.Mode.PLAY or not get_tree().paused:
		# A mandatory route choice owns its pause until a route is selected.
		mobile.navigate_back()
