extends "res://combat/game.gd"

const EnemyKinds = preload("res://enemies/expansion_090/kinds.gd")

# Opt-in host for the existing three-room prototype. No project autoload.
const Field = preload("res://encounters/field.gd")
@export var run_seed := 601
@export_range(0,25) var room_heal := 5
@export var heal_center := Vector2(0.72, 0.63)
@export var use_center := Vector2(0.38, 0.86)
var field := Field.new()
var _before_transition := 100
var _new_run := false
var _dead := {}

func _ready() -> void:
	add_child(field)
	field.bind(self, $Mobile, heal_center, use_center)
	super._ready()

func reset_game() -> void:
	field.start(run_seed)
	field.run.transition_amount = room_heal
	_new_run = true
	super.reset_game()
	_new_run = false

func load_room() -> void:
	# The prototype applies +25 immediately before calling load_room.
	if not _new_run:
		hp = field.run.transition_hp(_before_transition, field.maximum)
	super.load_room()
	_dead.clear()
	var sites := []
	if room < 2:
		sites.append({kind="chest", id="ledge", point=Vector2(250,225)})
		sites.append({kind="chest", id="vault", point=Vector2(760,228), guards=["1","2"]})
		sites.append({kind="merchant", id="trader", point=Vector2(1010,GROUND)})
	if room == 1:
		sites.append({kind="rest", id="camp", point=Vector2(130,GROUND)})
	field.enter(str(room),room+1,sites)

func _simulate(delta: float) -> void:
	_before_transition = hp
	super._simulate(delta)
	for i in enemies.size():
		if enemies[i].hp <= 0 and not _dead.has(i):
			_dead[i] = true
			field.slain(str(i),Vector2(enemies[i].x,GROUND),EnemyKinds.is_boss(enemies[i].kind))

func hurt_player(amount: int) -> void:
	if invulnerable <= 0 and parry <= 0:
		amount = field.run.absorb(amount)
		field.run.flask.cancel()
		if amount <= 0:
			return
	super.hurt_player(amount)
	_before_transition = hp
