extends RefCounted

# Original 11x11 stamps. Dots are transparent. Each row is centered on x=5.
const STAMPS := {
	"ember_heart": ["....+","...+x..+","..+xx.+x",".+###x###","+#++###++#","#++++#+++x#","#+++++++xx#",".#+++++xx#","..#+++xx#","...#+xx#","....###"],
	"iron_oath": [".....+","....+#x","....+#x","....+#x","....+#x","....+#x",".x..+#x..x",".+#######+","....x+x","....x+x","....###"],
	"venom_fang": ["..+++++++","..x#####+","...x###+","....x##+","....x#+","....x#+..+","....#+..+#+","...#+...x#x","..#+.....x",".++","..+"],
	"blood_pact": [".....+","....+#+","....+#x","...+###x","..+#+###x",".+#+#####x",".+#+##xxxx",".+####xxxx","..+##xxxx","...+xxxx","....xxx"],
	"phantom_feather": [".......++++",".....++###+","....+###+#x","...+###+#x","..+xx#+#x","+.+##+#xx",".+##+xx",".+#+#xx","..+xx",".+","+"],
	"frost_sigil": [".....+","..+..#..+",".+#x.#.x#+","..x#+#+#x","....+++","+###+++###+","....+++","..x#+#+#x",".+#x.#.x#+","..+..#..+",".....+"],
	"ash_collector": [".....+","..+..#..+","..#..x..#",".x.......x",".++#####++","..x#####x","...x###x","...x###x","....x#x","..++###++","..xxxxxxx"],
	"last_ember": [".....+","....+#","....+#x","..+.+##x","..#+###+x",".+##++##x+",".+#+..+#xx",".x#+..+##x","..x#++##x","...x###x","....xxx"],
	"thunder_rune": ["......++++",".....+##x","....+##x","...+##x","..+######x",".++++###x","....+##x","...+##x","..+##x",".+#x",".+"],
	"hunters_mark": [".....+","...xx#xx","..#..#..#",".#.......#",".#...+...#","+##.+#+.##+",".#...+...#",".#.......#","..#..#..#","...xx#xx",".....+"],
	"guardian_stone": [".....+","..+++#+++",".+###x###+",".+#xx+xxx#",".+#x+++xx#",".+#xx+xxx#",".x#xx+xxx#","..x#xxxx#","...x#xx#","....x##",".....x"],
	"crimson_chalice": ["..+..+..+",".+#######+",".+xxxxxxx+",".+#+++++xx","..x####xx","...x###x","....x#x","....x#x","....x#x","..++###++","..xxxxxxx"],
	"echo_blade": ["......+...+",".....+#..+#","....+#x.+#x","...+#x.+#x","..+#x.+#x",".+#x.+#x","x#x.x#x",".+#..+#","x..x..x"],
	"wanderers_charm": [".....+","...xx#xx","..#.....++",".#....+##x",".#..++##.#","+..+#++...+",".#.##++..#",".x##+....#",".++.....#","...xx#xx",".....+"],
	"glass_crown": [".....+","....+#+","+...x#x...+","+#..x#x..#+","+#x+###+x#+",".+#++#++#+",".x########x","..x##+##x","..+#####+","..xxxxxxx"],
}
const TINT := ["ff783a","ced8ed","91d95b","dc374d","b290ff","65d6ff","efb447","ff9c34",
	"ffda50","f09559","87b3dc","e34c68","78ece0","77c791","d2adff"]

static func texture(id: String) -> Texture2D:
	var pixels := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	var tint := Color(TINT[STAMPS.keys().find(id)])
	var colors := {"+": tint.lightened(0.55), "#": tint, "x": tint.darkened(0.38)}
	var art: Array = STAMPS[id]
	for y in art.size():
		for x in art[y].length():
			var symbol: String = art[y][x]
			if colors.has(symbol):
				pixels.set_pixel(x + 2, y + 3, Color("0d0915"))
				pixels.set_pixel(x + 2, y + 2, colors[symbol])
	return ImageTexture.create_from_image(pixels)
