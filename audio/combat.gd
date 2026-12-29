extends Node

enum Cue { CUT, JAB, HIT, PARRY, DAMAGE }
const SOUNDS := [
	preload("res://audio/cut.wav"), preload("res://audio/jab.wav"),
	preload("res://audio/thump.wav"), preload("res://audio/clang.wav"),
	preload("res://audio/hurt.wav")
]
const PITCH := [0.78, 1.0, 1.34, 0.94, 0.69, 0.88, 1.20, .84, .74, 1.12, .80, .62]

var voices: Array[AudioStreamPlayer] = []
var next := 0

func _ready() -> void:
	for i in 8:
		var voice := AudioStreamPlayer.new()
		voice.volume_db = -6
		add_child(voice)
		voices.append(voice)

func cue(event: Cue, weapon := 1) -> void:
	var voice := voices[next]
	next = (next + 1) % voices.size()
	voice.stream = SOUNDS[event]
	voice.pitch_scale = PITCH[weapon]
	if AudioServer.get_driver_name() != "Dummy":
		voice.play()
