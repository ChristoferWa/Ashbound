extends "res://world/campaign.gd"

# Local fixtures only. Use the four installed environments as backdrops.
const LEDGES := [
	Rect2(142, 240, 120, 12), Rect2(255, 180, 118, 12),
	Rect2(364, 120, 114, 12), Rect2(474, 60, 110, 12),
	Rect2(360, 0, 110, 12), Rect2(477, -60, 132, 12),
	Rect2(625, 10, 118, 12), Rect2(740, 78, 118, 12),
	Rect2(841, 146, 115, 12), Rect2(940, 218, 112, 12),
	Rect2(645, 238, 60, 16)
]
const STATIONS := [
	{0:{"type":"ice"}, 1:{"type":"frozen"}},
	{1:{"type":"moving","path":Vector2(45,0)}},
	{1:{"type":"stone"}},
	{0:{"type":"phase"}, 1:{"type":"floating","path":Vector2(0,-26)}}
]
var station := 0
var selector := Button.new()

func _ready() -> void:
	super._ready()
	map_layer.add_child(selector)
	selector.position = Vector2(224, 43)
	selector.size = Vector2(192, 40)
	selector.focus_mode = Control.FOCUS_NONE
	selector.pressed.connect(next_station)

func next_station() -> void:
	if not get_tree().paused:
		station = (station + 1) % 4
		reset_game()

func load_room() -> void:
	var data: Dictionary = campaign.graph[campaign.current].room
	data.biome_id = station + 1
	data.platforms = LEDGES.duplicate()
	data.enemies = [
		{"archetype":"ash_archer","rank":"normal","position":Vector2(420,120)},
		{"archetype":"hollow_guard","rank":"normal","position":Vector2(963,300)}
	]
	data.hazards = []
	var overrides: Dictionary = STATIONS[station].duplicate(true)
	overrides[10] = {"type":"solid"}
	var zones := []
	for kind in traversal.PATTERNS[station + 5]:
		zones.append({"type":kind,"feet":Vector2(365 + 237 * zones.size(),GROUND)})
	data.traversal = {"overrides":overrides,"hazards":zones}
	selector.text = traversal.BIOMES[station + 5].capitalize() + "   →"
	super.load_room()

func cleared() -> bool:
	return false
