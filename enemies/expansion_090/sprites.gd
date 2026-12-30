extends RefCounted

# Original pixel art. Torso, boots, gauntlets and weapons are separate joints.
const STAMPS := {
	"glacier": [
		"    h          h   ",
		"   hwh    h   hwh  ",
		"  shwhs  hwh shwhs ",
		"  shlshhhhhhhslhls ",
		" shllsswwwwhssllhs ",
		" shhlslssssslshhls ",
		"shwwhssleeeelshwwhs",
		"shhhllshhhhhsllhhhs",
		"slllslhwwwwwhlsllls",
		" ssslshhhehhhslsss ",
		"    slhhewehhls    ",
		"    slhhhehhhls    ",
		"     slhhhhlls     ",
		"      sllllls      "],
	"furnace": [
		" ss            ss   ",
		" shs  sssss   shs   ",
		" shlsslhhhls sslhs  ",
		" shllshwwwhssllhs   ",
		" slllsseeeessllls   ",
		" shhhslhhhlshhhhs   ",
		"shwwwhssssshwwwwhs  ",
		"shhhlshhhhhhslhhhs  ",
		"slllsheeeeeehlssls  ",
		" ssshessesseshlss   ",
		"   shessesseshs     ",
		"   slheeeeeehls     ",
		"    slhhhhhhls      ",
		"    shwllwlwhs      ",
		"    slllllllls      "],
	"stalker": [
		"        ss     ",
		"      sshhs    ",
		"    sshhllhs   ",
		"   shllssssss  ",
		"   slllsseees  ",
		"    shllssls   ",
		"  sshhhhhhhs   ",
		" shhllwwllhhs  ",
		"shllsshwehlshs ",
		"slls slhhls ss ",
		" ss shllhlls   ",
		"   shlshsslls  ",
		"  shls s  sls  ",
		"  sls      ss  "],
	"sentinel": [
		"    s    w    s  ",
		"    sh  hwh  hs  ",
		"    slhhhhhhlhs  ",
		"    shhwwwwwhhs  ",
		"     slssessls   ",
		"     slsseesls   ",
		"  sshhhhhhhhhhs  ",
		" shwwhllwllhwwhs ",
		" shhlllhehlllhhs ",
		" slllhlhehlhllls ",
		"  ssslhhwhhlsss  ",
		"    shhhlhhhs    ",
		"    slhhwhhls    ",
		"   shllhwhllhs   ",
		"   slllhwhllls   ",
		"  shhllhwhllhhs  ",
		"  sssssssssssss  "],
	"boot": ["slls ", "shhs ", "slhhs", "sssss"],
	"fist": [" shhs ", "shwwhs", "shhhhs", "slllls", " ssss "],
	"shield": ["  whw  ", " whhhw ", "whhlhhw", "whlelhw", "whlehlw", " whlhw ", "  whw  ", "   w   "],
	"crystal": ["  e  ", " heh ", "hewlh", " heh ", "  h  "],
	"mask": ["h     h", "hhssshh", " shhhs ", " seses ", "  shs  ", "   h   "],
	"hammer": [" ssssssss ", "shwwwwwwhs", "shhhhehhhs", "sllllhllls", " ssssssss "],
}
const PALETTE := [
	["1d344c", "406584", "79bcce", "d0fcff", "66faff"],
	["251922", "562b2b", "b45b35", "ffd17b", "ff6722"],
	["211d30", "493952", "967468", "ffe3ab", "fff37e"],
	["191526", "392d58", "7856a7", "cba1ff", "ff77df"]]
static var textures := {}


static func texture(key: String, palette: int) -> Texture2D:
	var id := key + str(palette)
	if not textures.has(id):
		var rows: Array = STAMPS[key]
		var width := 0
		for row in rows:
			width = maxi(width, row.length())
		var image := Image.create(width, rows.size(), false, Image.FORMAT_RGBA8)
		for y in rows.size():
			for x in rows[y].length():
				var color := "slhwe".find(rows[y][x])
				if color >= 0:
					image.set_pixel(x, y, Color(PALETTE[palette][color]))
		textures[id] = ImageTexture.create_from_image(image)
	return textures[id]
