class_name GymRoom
extends RefCounted
## A gym as a little pixel room (2026-11-30, GymKit): the walls and floor (home: warm wood; a gym: rubber floor and a
## stripe in its brand's colour), and every piece of its kit drawn in its own place, each a sprite of its own so the
## screen can drop it in or take it away with a little animation (GymRoomView). The game's own pixel look (Pix),
## lit from the top left and outlined like the gym scene.

const W = 120
const H = 72
const FLOOR_Y = 50

## Where each piece stands in the room: [x, y] of its sprite's top left (the sprites have a 1 px margin for the outline).
## Tall pieces along the back wall, small ones on the floor in front, wall pieces high up.
const SPOTS = {
	"cable": [1, 13], "machines": [17, 15], "smith": [36, 13], "rack": [57, 16], "leg_press": [79, 30], "ghd": [101, 36],
	"pullup": [57, 6], "rings": [100, 3], "bands": [84, 10], "ez_bar": [4, 3], "trap_bar": [20, 2],
	"landmine": [104, 52], "dip": [88, 40], "bench": [60, 50], "box": [79, 55],
	"dumbbells": [2, 52], "barbell": [22, 60], "kettlebells": [44, 57], "med_ball": [92, 61],
	"stability_ball": [104, 56], "foam_roller": [32, 66], "ab_wheel": [79, 66], "slant_board": [88, 64],
}
## The colours of a brand's cables and machines (their frame), by station.
const BRAND = {"LF": "#c8352e", "Nautilus": "#2f6fd0", "Hammer Strength": "#d8772a", "Cybex": "#3a9a5a", "Matrix": "#8a4fc8",
	"Precor": "#2a9aa8", "Technogym": "#7aa83a", "Hoist": "#c8a23a", "Freemotion": "#d04a7a", "Keiser": "#d0c83a",
	"Star Trac": "#4a6ad0", "Home": "#8a6a4a", "Gym": "#6a7280"}


static func brand_color(gym: Dictionary) -> String:
	return str(BRAND.get(str(gym.get("station", "")), "#6a7280"))


static func is_home(gym: Dictionary) -> bool:
	return str(gym.get("station", "")) == "Home" or str(gym.get("name", "")).to_lower().contains("home")


## The empty room: walls, a skirting board, the floor, a window at home and a brand stripe at a gym.
static func background(gym: Dictionary) -> Pix:
	var p = Pix.new(W, H)
	var home = is_home(gym)
	var wall = "#a89070" if home else "#4a4f63"
	var wall_lo = "#957d5f" if home else "#3f4357"
	p.rect(0, 0, W, FLOOR_Y, wall)
	for y in range(0, FLOOR_Y, 6):
		p.hline(0, y, W, wall_lo)
	if home:
		# a window with a bit of sky
		p.rect(46, 4, 18, 12, "#5a4430")
		p.rect(47, 5, 16, 10, "#9fd0f0")
		p.rect(47, 11, 16, 4, "#c8e6f8")
		p.vline(55, 5, 10, "#5a4430")
		p.hline(47, 10, 16, "#5a4430")
	else:
		var bc = brand_color(gym)
		p.rect(0, 30, W, 3, bc)
		p.hline(0, 30, W, Pix.shade(bc, 1.25))
		# lights along the ceiling
		for x in range(8, W, 28):
			p.rect(x, 0, 12, 2, "#f2eec8")
	p.rect(0, FLOOR_Y - 2, W, 2, "#5a4430" if home else "#2a2d3a")
	var floor = "#b0773e" if home else "#2e3140"
	var floor_lo = "#9a6634" if home else "#272a37"
	p.rect(0, FLOOR_Y, W, H - FLOOR_Y, floor)
	if home:
		for y in range(FLOOR_Y + 3, H, 5):
			p.hline(0, y, W, floor_lo)
		for x in range(0, W, 23):
			p.vline(x, FLOOR_Y, H - FLOOR_Y, floor_lo)
	else:
		for x in range(0, W, 12):
			for y in range(FLOOR_Y + 2, H, 6):
				p.set_px(x + (y / 6) % 2 * 6, y, floor_lo)
	return p


## One piece as a sprite, outlined and lit. `gym` gives a brand its colour.
static func item(id: String, gym: Dictionary = {}) -> Pix:
	var p = _draw(id, gym)
	p.light()
	p.outline("#1a1026")
	return p


static func _draw(id: String, gym: Dictionary) -> Pix:
	var steel = "#9aa6b4"
	var dark = "#3a3f4c"
	var bc = brand_color(gym) if not gym.is_empty() else "#6a7280"
	match id:
		"dumbbells":
			var p = Pix.new(18, 13)
			p.rect(1, 9, 16, 2, "#4a3a2a")
			p.vline(2, 4, 7, "#4a3a2a")
			p.vline(15, 4, 7, "#4a3a2a")
			for i in range(3):
				var y = 2 + i * 3
				p.hline(5, y + 1, 8, steel)
				p.rect(3, y, 3, 3, ["#c8352e", "#2f6fd0", "#3a9a5a"][i])
				p.rect(12, y, 3, 3, ["#c8352e", "#2f6fd0", "#3a9a5a"][i])
			return p
		"barbell":
			var p = Pix.new(30, 9)
			p.hline(1, 4, 28, steel)
			for x in [4, 7, 21, 24]:
				p.rect(x, 1, 3, 7, "#2a2a32")
				p.vline(x, 1, 7, "#4a4a58")
			p.rect(9, 3, 2, 3, steel)
			p.rect(19, 3, 2, 3, steel)
			return p
		"kettlebells":
			var p = Pix.new(16, 9)
			for k in [[3, "#2a2a32"], [9, "#c8352e"]]:
				var x = int(k[0])
				p.ellipse(x + 2, 6, 3, 2, str(k[1]))
				p.rect(x, 1, 1, 3, str(k[1]))
				p.rect(x + 4, 1, 1, 3, str(k[1]))
				p.hline(x, 1, 5, str(k[1]))
			return p
		"ez_bar":
			var p = Pix.new(18, 7)
			p.rect(1, 4, 16, 1, steel)
			p.set_px(6, 3, steel)
			p.set_px(7, 5, steel)
			p.set_px(10, 3, steel)
			p.set_px(11, 5, steel)
			p.vline(3, 1, 3, "#5a4430")
			p.vline(14, 1, 3, "#5a4430")
			return p
		"trap_bar":
			var p = Pix.new(18, 10)
			p.hline(4, 2, 10, steel)
			p.hline(4, 7, 10, steel)
			p.vline(3, 3, 4, steel)
			p.vline(14, 3, 4, steel)
			p.hline(1, 4, 3, steel)
			p.hline(14, 4, 3, steel)
			p.vline(7, 2, 6, dark)
			p.vline(10, 2, 6, dark)
			return p
		"bench":
			var p = Pix.new(18, 9)
			p.rect(1, 1, 16, 2, "#b0342c")
			p.hline(1, 1, 16, "#d95a4f")
			p.rect(2, 3, 14, 1, dark)
			p.rect(3, 4, 1, 4, dark)
			p.rect(14, 4, 1, 4, dark)
			return p
		"rack":
			var p = Pix.new(22, 35)
			p.rect(2, 1, 2, 33, "#2a2d36")
			p.rect(18, 1, 2, 33, "#2a2d36")
			p.hline(2, 1, 18, "#2a2d36")
			for y in range(5, 32, 3):
				p.set_px(3, y, steel)
				p.set_px(19, y, steel)
			p.rect(1, 15, 3, 2, "#c8a23a")
			p.rect(18, 15, 3, 2, "#c8a23a")
			p.rect(0, 33, 22, 2, "#2a2d36")
			return p
		"pullup":
			var p = Pix.new(24, 6)
			p.hline(1, 3, 22, steel)
			p.rect(1, 1, 2, 4, dark)
			p.rect(21, 1, 2, 4, dark)
			return p
		"dip":
			var p = Pix.new(16, 18)
			p.rect(2, 2, 2, 15, "#2a2d36")
			p.rect(12, 2, 2, 15, "#2a2d36")
			p.hline(1, 2, 4, steel)
			p.hline(11, 2, 4, steel)
			p.rect(1, 15, 14, 2, "#2a2d36")
			p.hline(4, 9, 8, dark)
			return p
		"landmine":
			var p = Pix.new(15, 14)
			for i in range(11):
				p.set_px(2 + i, 11 - i, steel)
				p.set_px(3 + i, 11 - i, steel)
			p.rect(1, 10, 4, 3, "#2a2d36")
			p.rect(10, 0, 3, 4, "#2a2a32")
			return p
		"box":
			var p = Pix.new(12, 10)
			p.rect(1, 1, 10, 8, "#b07a3a")
			p.hline(1, 1, 10, "#d09a5a")
			p.rect(4, 3, 4, 2, "#7a5228")
			return p
		"cable":
			var p = Pix.new(16, 38)
			p.rect(1, 1, 3, 36, bc)
			p.rect(12, 1, 3, 36, bc)
			p.hline(1, 1, 14, bc)
			p.rect(5, 18, 6, 14, "#2a2a32")
			for y in range(19, 32, 2):
				p.hline(5, y, 6, "#4a4a58")
			p.vline(8, 4, 14, "#d8d8d8")
			p.rect(7, 2, 3, 2, steel)
			p.rect(0, 36, 16, 2, dark)
			p.vline(2, 22, 8, "#d8d8d8")
			p.rect(1, 30, 3, 2, steel)
			return p
		"machines":
			var p = Pix.new(18, 36)
			p.rect(1, 2, 3, 33, bc)
			p.hline(1, 2, 16, bc)
			p.rect(13, 2, 3, 33, bc)
			p.rect(5, 20, 8, 4, "#2a2a32")
			p.rect(6, 25, 6, 2, "#b0342c")
			p.rect(4, 8, 10, 1, steel)
			p.vline(9, 3, 5, "#d8d8d8")
			p.rect(0, 34, 18, 2, dark)
			return p
		"smith":
			var p = Pix.new(22, 38)
			p.rect(1, 1, 2, 36, steel)
			p.rect(19, 1, 2, 36, steel)
			p.hline(1, 1, 20, steel)
			p.hline(0, 16, 22, "#c3ccd6")
			p.rect(2, 13, 2, 7, "#2a2a32")
			p.rect(18, 13, 2, 7, "#2a2a32")
			p.rect(0, 36, 22, 2, dark)
			return p
		"leg_press":
			var p = Pix.new(24, 22)
			for i in range(18):
				p.rect(2 + i, 18 - i, 2, 2, bc)
			p.rect(14, 2, 7, 6, "#2a2a32")
			p.rect(2, 14, 7, 4, "#b0342c")
			p.rect(0, 19, 24, 2, dark)
			return p
		"ghd":
			var p = Pix.new(18, 14)
			p.rect(1, 11, 16, 2, dark)
			p.vline(3, 5, 6, dark)
			p.vline(14, 5, 6, dark)
			p.rect(1, 3, 8, 3, "#b0342c")
			p.rect(12, 6, 4, 3, "#b0342c")
			return p
		"bands":
			var p = Pix.new(16, 14)
			p.hline(1, 1, 14, "#5a4430")
			var cols = ["#3a9a5a", "#2f6fd0", "#c8352e", "#2a2a32"]
			for i in range(4):
				var x = 2 + i * 3
				p.vline(x, 2, 9 - i, str(cols[i]))
				p.vline(x + 1, 2, 9 - i, str(cols[i]))
				p.set_px(x, 11 - i, str(cols[i]))
			return p
		"rings":
			var p = Pix.new(14, 22)
			p.vline(3, 1, 13, "#d8c890")
			p.vline(10, 1, 13, "#d8c890")
			for x in [1, 8]:
				p.rect(x, 14, 5, 1, "#c89a5a")
				p.rect(x, 19, 5, 1, "#c89a5a")
				p.vline(x, 15, 4, "#c89a5a")
				p.vline(x + 4, 15, 4, "#c89a5a")
			return p
		"ab_wheel":
			var p = Pix.new(10, 6)
			p.ellipse(5, 3, 2, 2, "#2a2a32")
			p.hline(1, 3, 8, steel)
			return p
		"med_ball":
			var p = Pix.new(8, 8)
			p.ellipse(4, 4, 3, 3, "#6a4a8a")
			p.hline(1, 4, 6, "#c8a23a")
			return p
		"stability_ball":
			var p = Pix.new(14, 14)
			p.ellipse(7, 7, 6, 6, "#4a9ad0")
			p.ellipse(5, 5, 2, 2, "#8ac8f0")
			return p
		"foam_roller":
			var p = Pix.new(14, 6)
			p.rect(1, 1, 12, 4, "#3a9ad0")
			for x in range(2, 13, 3):
				p.vline(x, 1, 4, "#2a7ab0")
			return p
		"slant_board":
			var p = Pix.new(12, 7)
			for i in range(10):
				p.vline(1 + i, 5 - i / 2, 1 + i / 2, "#b07a3a")
			p.hline(1, 5, 10, "#7a5228")
			return p
	return Pix.new(4, 4)


## The whole room with these pieces in it, as one picture (the Log tab's small rooms).
static func full(gym: Dictionary, kit: Array) -> Pix:
	var p = background(gym)
	for id in draw_order(kit):
		var s = item(str(id), gym)
		var at = SPOTS.get(str(id), [0, 0])
		p.blit(s, int(at[0]), int(at[1]))
	return p


## The pieces back to front: tall ones along the wall first, the floor's last.
static func draw_order(kit: Array) -> Array:
	var order = ["ez_bar", "trap_bar", "pullup", "rings", "bands", "cable", "machines", "smith", "rack", "leg_press", "ghd",
		"dip", "landmine", "bench", "box", "dumbbells", "kettlebells", "barbell", "med_ball", "stability_ball", "foam_roller",
		"ab_wheel", "slant_board"]
	return order.filter(func(k): return kit.has(k))
