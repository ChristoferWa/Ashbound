extends "res://inventory/run.gd"

const Encounters = preload("res://bosses/expansion_090/registry.gd")
const World = preload("res://world/run.gd")
const Registry = preload("res://enemies/expansion/registry.gd")
const MonsterArt = preload("res://visuals/monster_pack.gd")
const Trap = preload("res://hazards/trap.gd")
const EnvironmentArt = preload("res://visuals/biomes/environment.gd")

# First four rows preserve 0.8.0. Additional rows use existing assets until
# the corresponding content registries ship. Columns are guard, archer,
# stalker and boss, independent of reward depth.
const ROSTERS := [
	[0,1,2,3], [4,5,4,6], [7,8,7,9], [10,11,10,12],
	[0,1,4,6], [7,8,2,9], [10,1,7,12], [10,11,8,3],
]
const ART_FALLBACK := [0,1,2,3,3,1,0,2]
const TRAP_FALLBACK := ["spikes","toxic_pool","falling_debris","timed_blades",
	"falling_debris","toxic_pool","timed_blades","spikes"]

var chamber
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
	start_world(World.new(run_seed))

func reward_depth() -> int:
	return campaign.progression_depth()

func start_world(world: World) -> void:
	campaign = world
	var run_seed := world.run_seed
	field.start(run_seed)
	route_map.hide()
	super.start_run(run_seed)
	route_map.bind(campaign)
	campaign.completed.connect(func(): won = true)
	campaign.enter()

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
	if biome > 4 and encounter == -1 and not data.enemies.is_empty():
		var sockets: Array = []
		for unit in data.enemies:
			sockets.append({"position":unit.position, "surface":"floor" if unit.position.y >= GROUND else "ledge"})
		data.enemies = Registry.Expansion.encounter(biome, sockets, data.get("room_seed", data.room_id.hash()), reward_depth(), data.encounter_type == "elite")
	for unit in data.enemies:
		var expansion_kind: int = unit.get("kind", Registry.EnemyKinds.SPECIES.find(unit.get("archetype", "")))
		if Registry.EnemyKinds.ordinary(expansion_kind):
			Registry.Expansion.spawn_unit(self, unit, reward_depth())
			continue
		var id: int = {"hollow_guard":0,"ash_archer":1,"ash_stalker":2,"executioner":3}[unit.archetype]
		id = ROSTERS[biome - 1][id]
		if Registry.BIOMES.has(biome) and biome > 4:
			var roster: Dictionary = Registry.BIOMES[biome]
			if unit.rank == "boss":
				id = roster.boss
			elif roster.has("archetypes"):
				id = roster.archetypes.get(unit.archetype, id)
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
			var kind: String = TRAP_FALLBACK[biome - 1]
			if campaign.world_version == World.EXPANDED and Trap.DEFINITIONS.has(hazard.type):
				kind = hazard.type
			traps.append(Trap.new(kind,hazard.bounds.get_center().x,1.5))
	if is_instance_valid(art):
		art.free()
	art = EnvironmentArt.new()
	art.z_index = -1
	art.configure_room(data, data.get("room_seed", data.room_id.hash()), camera_x)
	add_child(art)
	traversal.configure(self, data)
	camera.enter(self, Rect2(0, traversal.ceiling, data.width, data.ground_y + 180 - traversal.ceiling), data.ground_y)
	if data.has("traversal") or traversal.BIOMES.has(biome):
		traps.clear()
	if traversal.enabled:
		art.set_platforms(traversal.static_ledges(platforms))
	var sites := []
	if data.encounter_type in ["treasure","merchant"]:
		sites.append({id="supply",kind="chest" if data.encounter_type == "treasure" else "merchant",point=data.spawn_points.interaction})
		if data.encounter_type == "merchant":
			sites.append({id="rest",kind="rest",point=Vector2(350,GROUND)})
	elif data.encounter_type == "rest":
		sites.append({id="rest",kind="rest",point=data.spawn_points.interaction})
	field.enter(data.room_id,reward_depth(),sites)

func _travel(destination: int) -> void:
	if campaign.travel(destination):
		route_map.hide()
		get_tree().paused = false
		hp = field.run.transition_hp(hp,100)
		load_room()

# Land flying enemies' rewards on the first surface below their drawn feet.
# Grounded hoppers retain the platform they jumped from.
func reward_point(foe: Dictionary) -> Vector2:
	var point := Vector2(foe.x, foe.get("floor_y", GROUND))
	if foe.has("y"):
		point.y = traversal.landing(foe.y, Vector2(foe.x, foe.y), platforms)
	return point

func _simulate(delta: float) -> void:
	var active := freeze <= 0 and hp > 0 and not won
	super._simulate(delta)
	if not active or hp <= 0 or won:
		return
	if chamber and chamber.active:
		return
	for i in enemies.size():
		if enemies[i].hp <= 0 and not dead.has(i):
			dead[i] = true
			var foe: Dictionary = enemies[i]
			if foe.has("summoner"):
				continue
			var feet := reward_point(foe)
			if Encounters.TABLE.has(foe.kind):
				field.run.defeat(campaign.room().room_id,str(i),reward_depth(),feet,true)
			else:
				field.slain(str(i),feet,foe.get("elite",false))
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
