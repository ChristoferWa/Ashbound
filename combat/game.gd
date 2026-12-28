extends "res://main.gd"

const Weapons = preload("res://combat/weapons.gd")
const Hits = preload("res://combat/hits.gd")
const BUFFER := .14
var equipped := 0
var move := Vector4.ZERO
var aerial := false
var plunging := false
var guarding := false
var queued := false
var key_guard := false

func reset_game() -> void:
	equipped = 0
	super.reset_game()

func load_room() -> void:
	_clear_actions()
	super.load_room()

func _clear_actions() -> void:
	guarding = false
	parry = 0
	queued = false
	plunging = false
	pending_hit = false
	attack_time = 0
	combo_window = 0
	combo = 0

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.physical_keycode == KEY_L:
		key_guard = event.pressed
	super._input(event)
	if not key_guard and not fingers.values().has("parry"):
		guarding = false

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		fingers.clear()
		key_guard = false
		guarding = false
		parry = 0
		queued = false

func _airborne() -> bool:
	return velocity.y != 0 or jumps > 0

func perform(action: String) -> void:
	if hp <= 0 or won:
		super.perform(action)
		return
	if action == "dodge":
		if cooldown <= 0 and not plunging and attack_time <= Weapons.ROLL_WINDOW[equipped]:
			_clear_actions()
			super.perform(action)
		return
	if (dodge_time > 0 and action != "loot") or plunging:
		return
	if action == "attack":
		if attack_time > 0:
			queued = attack_time <= BUFFER
		elif _airborne() and (guarding or Input.is_physical_key_pressed(KEY_S)):
			_clear_actions()
			plunging = true
			velocity.y = maxf(velocity.y, 430)
			attack_duration = .85
			attack_time = attack_duration
		else:
			_start_attack()
	elif action == "jump" and attack_time <= 0:
		super.perform(action)
	elif action == "parry" and attack_time <= 0 and cooldown <= 0 and not guarding:
		guarding = true
		parry = .13
		cooldown = .65
	elif action == "loot" and not pending_hit:
		var count := drops.size()
		super.perform(action)
		if drops.size() < count:
			equipped = weapon
			weapon = Weapons.VISUAL[equipped]
			combo_window = 0

func _start_attack() -> void:
	guarding = false
	parry = 0
	aerial = _airborne()
	var index := 0
	if not aerial and combo_window > 0:
		index = combo % Weapons.CHAINS[equipped].size()
	combo = index + 1
	move = Weapons.step(equipped, index, aerial)
	attack_duration = move.x + move.y
	attack_time = attack_duration
	combo_window = 0 if aerial else attack_duration + .36
	pending_hit = true

func hurt_player(amount: int) -> void:
	if invulnerable > 0:
		return
	if guarding and parry <= 0:
		amount = ceili(amount * .30)
	super.hurt_player(amount)

func _simulate(delta: float) -> void:
	if freeze > 0 or hp <= 0 or won:
		super._simulate(delta)
		return
	# Own the hit frame. Suppress the base game's fixed 40% trigger.
	if pending_hit and attack_time - delta <= move.y:
		pending_hit = false
		strike()
	var waiting := pending_hit
	pending_hit = false
	var previous_room := room
	super._simulate(delta)
	if room != previous_room or hp <= 0 or won:
		return
	pending_hit = waiting
	if plunging and not _airborne():
		plunging = false
		attack_time = .38
		if hero.y == GROUND:
			Hits.resolve(self, 96, 34, true)
	if queued and attack_time <= 0:
		queued = false
		_start_attack()

func strike() -> void:
	if hero.y >= GROUND - (78 if aerial else 58):
		Hits.resolve(self, move.z, int(move.w), false)
