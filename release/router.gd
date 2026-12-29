extends Node

const Account = preload("res://progression/service.gd")
const Relics = preload("res://relics/service.gd")
const Save = preload("res://persistence/save_service.gd")
const Adapter = preload("res://release/refuge_service.gd")
var account := Account.new()
var relics := Relics.new()
var saves: Save
var current: Node
var adapter: Adapter

func _ready() -> void:
	saves = Save.new()
	saves.progression = account
	saves.relics = relics
	add_child(saves)
	var loaded := saves.load_profile()
	adapter = Adapter.new(account,relics,saves)
	adapter.available = loaded
	show_refuge()

func show_refuge() -> void:
	get_tree().paused = false
	relics.end_run()
	if is_instance_valid(current):
		remove_child(current)
		current.queue_free()
	current = preload("res://hub/refuge.tscn").instantiate()
	current.service = adapter
	current.start_run_requested.connect(_request_new)
	current.resume_run_requested.connect(_request_resume)
	add_child(current)

func _request_new() -> void:
	if not adapter.available:
		return
	if saves.has_checkpoint():
		current.show_panel("Continue your saved run first.")
		return
	_open_campaign.call_deferred(false)

func _request_resume() -> void:
	if adapter.available and saves.has_checkpoint():
		_open_campaign.call_deferred(true)

func _open_campaign(resume_run: bool) -> void:
	remove_child(current)
	current.queue_free()
	current = preload("res://persistence/campaign.tscn").instantiate()
	current.external_save = saves
	current.progression_service = account
	current.relic_service = relics
	current.return_requested.connect(func(): show_refuge.call_deferred())
	current.set_progression(adapter.flags())
	current.progression_changed.connect(_discover)
	add_child(current)
	if resume_run:
		current._continue()
	else:
		current._new_run()

func _discover(snapshot: Dictionary) -> void:
	saves.profile.arsenal_discoveries = snapshot.get("discoveries",[])
	if not saves.save_profile():
		adapter.available = false
