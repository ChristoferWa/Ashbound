extends Control

@export var run_seed := 601
@onready var model := preload("res://world/run.gd").new(run_seed)

func _ready() -> void:
	$Map.bind(model)
	$Map.route_selected.connect(model.travel)
	$Resolve.pressed.connect(func(): model.resolve(model.current))
	model.routes_changed.connect(func(): $Resolve.visible = not model.resolved)
	model.enter()
