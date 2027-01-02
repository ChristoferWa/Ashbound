extends SceneTree

const Art = preload("res://arsenal/art.gd")
const Gate = preload("res://visuals/exit_gate.gd")

func _initialize() -> void:
	var failures := 0
	for id in 12:
		if not Art.TIERED.has(id) or Art.TIERED[id].size() != 5:
			failures += 1
			continue
		var masks := []
		for tier in 5:
			var texture := Art.texture(id, tier)
			var pixels := texture.get_image()
			var height: int = [54,42,24,66,46,43,70,73,91,38,62,68][id]
			var width: int = [21,21,21,21,21,21,35,57,35,35,35,35][id]
			var mask := BitMap.new()
			mask.create_from_image_alpha(pixels)
			var outline := mask.convert_to_image().get_data()
			if pixels.get_size() != Vector2i(width,height) or not mask.get_bit(width >> 1,height-8) or outline in masks:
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
