extends AnimatedSprite2D

@export var sheet: Texture2D
@export var fps := 6.0

func _ready() -> void:
	var frames := SpriteFrames.new()
	frames.set_animation_speed(&"default", fps)
	for i in 8:
		var cel := AtlasTexture.new()
		cel.atlas = sheet
		cel.region = Rect2(i * 40, 0, 40, 48)
		cel.filter_clip = true
		frames.add_frame(&"default", cel)
	sprite_frames = frames
	play(&"default")
