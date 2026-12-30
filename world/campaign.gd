extends "res://inventory/run.gd"

const Encounters = preload("res://bosses/expansion_090/registry.gd")
const World = preload("res://world/run.gd")
const Registry = preload("res://enemies/expansion/registry.gd")
const MonsterArt = preload("res://visuals/monster_pack.gd")
const Trap = preload("res://hazards/trap.gd")
const EnvironmentArt = preload("res://environment/biome.gd")

var campaign: World
var field = load("res://encounters/field.gd").new()
var traps: Array[Trap] = []
var map_layer := CanvasLayer.new()
var route_map = preload("res://world/run_map.tscn").instantiate()
var dead := {}

func _ready() -> void:
	add_child(field)
	field.bind(self, $Mobile, Vector2(0.72,0.63), Vector2(0.38,0.86))
	map_layer.layer = 20
	map_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(map_layer)
	map_layer.add_child(route_map)
	route_map.hide()
	route_map.route_selected.connect(_travel)
	super._ready()

func start_run(run_seed: int) -> void:
	campaign = World.new(run_seed)
	field.start(run_seed)
	route_map.hide()
	super.start_run(run_seed)
	route_map.bind(campaign)
	campaign.completed.connect(func(): won = true)
	campaign.enter()

func reward_depth() -> int:
	if not enemies.is_empty() and Encounters.TABLE.has(enemies[0].kind):
		return enemies[0].depth
	return super.reward_depth()

func load_room() -> void:
	_clear_actions()
	var data: Dictionary = campaign.room()
	biome = data.biome_id
	room = campaign.history.size()-1
	hero = data.spawn_points.player
	velocity = Vector2.ZERO
	camera_x = 0
	jumps = 0
	dodge_time = 0
	cooldown = 0
	invulnerable = 0
	enemies.clear()
	visuals.clear()
	drops.clear()
	arrows.clear()
	particles.clear()
	platforms.assign(data.platforms)
	traps.clear()
	dead.clear()
	var encounter := Encounters.room_kind(data)
	if encounter != -1:
		if not field.run._slain.has([data.room_id, "0"]):
			Encounters.spawn(self,data.enemies[0].position.x,encounter,data.get("progression_depth",0))
		# The encounter owns its entire floor and the original slot zero.
		data.enemies = []
		data.hazards = []
	for unit in data.enemies:
		var id: int = {"hollow_guard":0,"ash_archer":1,"ash_stalker":2,"executioner":3}[unit.archetype]
		if biome > 1:
			id = [4,7,10][biome-2] + (2 if unit.rank == "boss" else int(id == 1))
		if data.encounter_type == "boss" and unit.rank != "boss":
			continue
		Registry.spawn(self, unit.position.x, id, unit.rank == "elite")
		var family: String = {0:"goblin",4:"rat",5:"slime",7:"mushroom",8:"bat",10:"skeleton",11:"flying_eye"}.get(id,"")
		if id == 5 and unit.rank == "elite":
			family = "mimic"
		if not family.is_empty():
			var sprite := MonsterArt.new(id,family)
			if not sprite.spec.is_empty():
				visuals[visuals.size()-1] = sprite
	for hazard in data.hazards:
		if data.encounter_type != "boss":
			traps.append(Trap.new(["spikes","toxic_pool","falling_debris","timed_blades"][biome-1],hazard.bounds.get_center().x,1.5))
	if is_instance_valid(art):
		art.free()
	art = EnvironmentArt.new()
	art.z_index = -1
	art.configure(mini(biome-1,EnvironmentArt.NAMES.size()-1),data.width,data.ground_y,platforms,camera_x)
	add_child(art)
	var sites := []
	if data.encounter_type in ["treasure","merchant"]:
		sites.append({id="supply",kind="chest" if data.encounter_type == "treasure" else "merchant",point=data.spawn_points.interaction})
		if data.encounter_type == "merchant":
			sites.append({id="rest",kind="rest",point=Vector2(350,GROUND)})
	field.enter(data.room_id,biome,sites)

func _travel(destination: int) -> void:
	if campaign.travel(destination):
		route_map.hide()
		get_tree().paused = false
		hp = field.run.transition_hp(hp,100)
		load_room()

func _simulate(delta: float) -> void:
	var active := freeze <= 0 and hp > 0 and not won
	super._simulate(delta)
	if not active or hp <= 0 or won:
		return
	for i in enemies.size():
		if enemies[i].hp <= 0 and not dead.has(i):
			dead[i] = true
			var foe := enemies[i]
			if foe.has("summoner"):
				continue
			if Encounters.TABLE.has(foe.kind):
				field.run.defeat(campaign.room().room_id,str(i),foe.depth,Vector2(foe.x,GROUND),true)
			else:
				field.slain(str(i),Vector2(foe.x,GROUND),foe.get("elite",false))
	for trap in traps:
		trap.tick(self,delta)
	if cleared():
		campaign.resolve(campaign.current)
		if not won and hero.x > WIDTH-65 and not route_map.visible:
			$Mobile.clear_input()
			get_tree().paused = true
			route_map.show()

func hurt_player(amount: int) -> void:
	if field.run and invulnerable <= 0 and parry <= 0:
		amount = field.run.absorb(amount)
		field.run.flask.cancel()
		if amount <= 0:
			return
	super.hurt_player(amount)

func _draw() -> void:
	super._draw()
	for trap in traps:
		trap.paint(self)
