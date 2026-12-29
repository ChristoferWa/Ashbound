extends "res://world/campaign.gd"

const Service = preload("save_service.gd")
const Archivist = preload("res://ui/archivist.gd")
const Ledger = preload("res://statistics/ledger.gd")
@export var save_directory := "user://ashbound"
var saves: Service
var archive := Archivist.new()
var playing := false
var elapsed_fraction := 0.0
var reward_for: Callable
var boss_reward_for: Callable
var progression_service
var relic_service
var _last_transaction := []


func _ready() -> void:
	super._ready()
	saves = Service.new(save_directory)
	saves.progression = progression_service
	saves.relics = relic_service
	add_child(saves)
	archive.service = saves
	add_child(archive)
	archive.abandoned.connect(_stop)
	archive.new_run.connect(_new_run)
	archive.continue_run.connect(_continue)
	archive.dismissed.connect(_dismiss)
	saves.warning.connect(_warn)
	saves.load_profile()
	get_tree().process_frame.connect(_check_transaction)
	var button := Button.new()
	button.text = "Archivist"
	button.custom_minimum_size.y = 44
	$Mobile/Menu.add_child(button)
	button.pressed.connect(_open)
	_open()


func _warn(message: String) -> void:
	archive.notice = message
	push_warning(message)


func _open() -> void:
	$Mobile.clear_input()
	$Mobile.set_process_input(false)
	get_tree().paused = true
	archive.in_run = playing and saves.has_checkpoint()
	archive.home()


func _dismiss() -> void:
	archive.hide()
	$Mobile.set_process_input(true)


func _play() -> void:
	playing = true
	elapsed_fraction = 0
	_last_transaction = _transaction()
	_dismiss()
	$Mobile._switch($Mobile.Mode.PLAY)


func _stop() -> void:
	playing = false


func _new_run() -> void:
	if saves.has_checkpoint():
		return
	super.reset_game()
	if relic_service and relic_service.has_method("begin_run"):
		relic_service.begin_run(campaign.run_seed)
	if saves.begin_run(self):
		_play()
	else:
		_open()


func _continue() -> void:
	if saves.restore_checkpoint(self, saves.checkpoint):
		_play()
	else:
		_warn("Could not restore checkpoint. Save retained.")
		_open()


func reset_game() -> void:
	if not saves:
		super.reset_game()
	elif not playing:
		_open()


func _travel(destination: int) -> void:
	var old: int = campaign.current
	super._travel(destination)
	if old != campaign.current:
		_checkpoint()


func _checkpoint() -> void:
	if saves.capture_checkpoint(self):
		_last_transaction = _transaction()
	else:
		_open()


func _transaction() -> Array:
	var wallet = field.run
	return [wallet.gold, wallet.materials.get("ore", 0), wallet.bag.size(), wallet.ward,
		wallet._serial, wallet._rested.size(), wallet.flask.charges, drops.size(),
		gear.current(0), gear.current(1), gear.carried()]


# The market and inventory transact while physics is paused.
func _check_transaction() -> void:
	if playing and not archive.visible and cleared() and not won and hp > 0:
		if _last_transaction != _transaction():
			_checkpoint()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and playing and not archive.visible:
		if cleared() and hp > 0 and not won and _last_transaction != _transaction():
			_checkpoint()


func _start_attack() -> void:
	super._start_attack()
	if playing:
		Ledger.discover(saves.run_stats, gear.current(0), true)


func hurt_player(amount: int) -> void:
	var before := hp
	var perfect := parry > 0 and invulnerable <= 0
	super.hurt_player(amount)
	if playing:
		saves.run_stats.damage_taken += maxi(0, before - hp)
		saves.run_stats.perfect_parries += int(perfect and parry == 0)


func _simulate(delta: float) -> void:
	if not playing:
		return
	var stats := saves.run_stats
	elapsed_fraction += delta * 1000
	stats.playtime_ms += int(elapsed_fraction)
	elapsed_fraction -= int(elapsed_fraction)
	var before: Array[int] = []
	for enemy in enemies:
		before.append(enemy.hp)
	super._simulate(delta)
	for i in enemies.size():
		var enemy: Dictionary = enemies[i]
		stats.damage_dealt += maxi(0, before[i] - maxi(0, enemy.hp))
		if before[i] > 0 and enemy.hp <= 0:
			var elite: bool = enemy.get("elite", false) or (i == 0 and campaign.room().encounter_type == "elite")
			Ledger.encounter(stats, enemy.kind, true, elite)
	if hp > 0 and cleared() and not saves.checkpoint.cleared and boss_reward_for.is_valid():
		var room_data := campaign.room()
		if room_data.encounter_type == "boss":
			var amount: int = boss_reward_for.call(room_data.room_id, biome)
			saves.claim_reward(saves.checkpoint.run_id, "boss/" + room_data.room_id, amount)
	if hp <= 0 or won:
		var result := "victory" if won else "death"
		var award: int = reward_for.call(result, stats.duplicate(true)) if reward_for.is_valid() else 0
		playing = false
		if not saves.settle(saves.checkpoint.run_id, result, award):
			_open()
	elif cleared() and not saves.checkpoint.cleared:
		_checkpoint()
