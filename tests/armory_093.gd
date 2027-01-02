extends SceneTree

const Art = preload("res://arsenal/art.gd")
const Gate = preload("res://visuals/exit_gate.gd")

func _initialize() -> void:
	var failures := 0
	for id in Art.TIERED:
		var masks := []
		for tier in 5:
			var texture := Art.texture(id, tier)
			var pixels := texture.get_image()
			var height: int = [54,42,0,0,46,43][id]
			var mask := BitMap.new()
			mask.create_from_image_alpha(pixels)
			var outline := mask.convert_to_image().get_data()
			if pixels.get_size() != Vector2i(21,height) or not mask.get_bit(10,height-8) or outline in masks:
				push_error("Bad grip, size or duplicate silhouette for %d tier %d" % [id, tier])
				failures += 1
			masks.append(outline)
	var edges := []
	for palette in Gate.PALETTES:
		if palette.size() != 3 or palette[1] in edges:
			failures += 1
		edges.append(palette[1])
	if edges.size() != 8:
		failures += 1
	print("Tiered weapons and exit palettes, failures: ", failures)
	quit(int(failures > 0))
