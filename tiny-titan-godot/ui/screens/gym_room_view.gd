class_name GymRoomView
extends RefCounted
## Your gyms as rooms you fill (2026-11-30, GymKit): a key a gym, its room in pixels with every piece it has in its
## place, and a tile for every piece there could be. A tap on a tile puts the piece in the room (it drops in and sparks)
## or takes it out (it shrinks away); the day's plan, prep and swaps at that gym then offer only what is there. Pieces a
## workout at the gym added on its own (App._learn_gym_kit) are NEW until the room is looked at. A gym not set up yet
## starts from a guess (what its workouts show; everything for a gym with machines), saved at the first tap.
##
## Metas: sheet `gym_room_sheet` = gym id; keys `room_gym` = id; the room `gym_room` (its pieces `room_item` = id);
## tiles `kit_tile` = id, `kit_on`; the line `kit_count`; `kit_guess` while not set up; `room_details`, `room_add`.

const S = 3
const TILE_W = 120

static var _sheet = null
static var _gym_id: String = ""
static var _room = null
static var _items = {}


static func open(gym_id: String = "") -> void:
	var gyms = App.gyms()
	if gyms.is_empty():
		GymsView.open()
		return
	Sfx.tap()
	_gym_id = gym_id if gym_id != "" and Gyms.by_id(App.settings(), gym_id) != null else str(gyms[0].id)
	_sheet = Kit.sheet("Your gyms")
	_sheet.set_meta("gym_room_sheet", _gym_id)
	# (nothing of the closed sheet is held on to: its room and pieces go with it)
	_sheet.tree_exited.connect(GymRoomView._forget)
	_fill()
	_sheet.open()


static func _forget() -> void:
	_sheet = null
	_room = null
	_items = {}


static func _gym():
	return Gyms.by_id(App.settings(), _gym_id)


## The kit shown: the one set up, else the guess (not saved until a tile is tapped).
static func _kit(g: Dictionary) -> Array:
	var k = GymKit.kit_of(g)
	return k if k != null else GymKit.starting_kit(g, App.sessions(), App.settings())


static func _fill() -> void:
	var sh = _sheet
	if sh == null or not is_instance_valid(sh):
		return
	if sh.box.is_inside_tree():
		sh.box.custom_minimum_size.y = maxf(sh.box.custom_minimum_size.y, sh.box.size.y)
	Kit.clear(sh.box)
	var g = _gym()
	if g == null:
		return
	sh.set_meta("gym_room_sheet", _gym_id)
	# The gyms, one key each.
	var keys = []
	for one in App.gyms():
		var k = Kit.choice(str(one.name), str(one.id) == _gym_id, GymRoomView._pick.bind(str(one.id)), Pal.LIFT, 13)
		k.tooltip_text = "The room at %s" % str(one.name)
		k.set_meta("room_gym", str(one.id))
		keys.append(k)
	var top = Kit.hbox(6)
	top.add_child(Kit.choice_track(keys))
	var add = LogWidgets.mini_chip("+ Gym", false, GymRoomView._add_gym, Pal.LIFT, 8)
	add.tooltip_text = "Add a gym"
	add.set_meta("room_add", true)
	top.add_child(Kit.vcenter(add))
	sh.box.add_child(top)
	var kit = _kit(g)
	var fresh = App.gym_fresh(_gym_id)
	sh.box.add_child(_room_control(g, kit, fresh))
	var used = GymKit.learned(App.sessions(), g, App.settings())
	var cl = Kit.clip("%d of %d pieces%s" % [kit.size(), GymKit.ITEMS.size(), "" if GymKit.kit_of(g) != null else " · a guess from your workouts"], 12, Pal.MUTED, true)
	cl.set_meta("kit_count", kit.size())
	sh.box.add_child(cl)
	# (one row of one height either way: the first tap turns the guess into the gym's own kit, and the tiles under it
	# must not move)
	var guess = GymKit.kit_of(g) == null
	var gb = Kit.row(Callable(), null, Pal.ACCENT2 if guess else null, 8, 2, 0.12 if guess else 0.0)
	gb.custom_minimum_size.y = 64
	if guess:
		gb.set_meta("kit_guess", true)
	gb.add(Kit.para("Not set up yet: a guess from the workouts you logged here. Tap the pieces to make it right; until then every way is offered here." if guess else
		"Tap a piece to put it in or take it out. A day here only offers what's in the room, and lifts you log here add what they need.", 12, Pal.TEXT))
	sh.box.add_child(gb)
	for grp in GymKit.GROUPS:
		sh.box.add_child(Kit.sub_head(str(grp[1]), Pal.LIFT))
		var grid = Kit.grid(3, 6)
		for it in GymKit.ITEMS:
			if str(it[2]) != str(grp[0]):
				continue
			grid.add_child(_tile(str(it[0]), str(it[1]), kit.has(str(it[0])), int(used.get(str(it[0]), 0)), g))
		sh.box.add_child(grid)
		if str(grp[0]) == "free" and kit.has("dumbbells"):
			sh.box.add_child(_db_row(g))
	var det = Kit.button("Name, brand and what it is", "secondary", GymRoomView._details, "md", "edit")
	det.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	det.set_meta("room_details", true)
	sh.box.add_child(det)
	if not fresh.is_empty():
		App.clear_gym_fresh(_gym_id)


## The room: its walls and floor, and every piece as a picture of its own (so one can come or go with a move of its own).
static func _room_control(g: Dictionary, kit: Array, fresh: Array) -> Control:
	var frame = PanelContainer.new()
	frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	frame.add_theme_stylebox_override("panel", PixBox.well(4, 4))
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var room = Control.new()
	room.custom_minimum_size = Vector2(GymRoom.W * S, GymRoom.H * S)
	room.clip_contents = true
	room.mouse_filter = Control.MOUSE_FILTER_IGNORE
	room.set_meta("gym_room", str(g.id))
	var bg = TextureRect.new()
	bg.texture = GymRoom.background(g).to_texture()
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.size = Vector2(GymRoom.W * S, GymRoom.H * S)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	room.add_child(bg)
	_items = {}
	for id in GymRoom.draw_order(kit):
		_add_piece(room, g, str(id), false, fresh.has(str(id)))
	_room = room
	frame.add_child(room)
	return frame


## One piece in the room. `drop`: it falls in from above with a bounce and sparks (just tapped on); `fresh`: a NEW tag
## over it (a workout added it).
static func _add_piece(room: Control, g: Dictionary, id: String, drop: bool, fresh: bool = false) -> void:
	var spr = GymRoom.item(id, g)
	var t = TextureRect.new()
	t.texture = spr.to_texture()
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.size = Vector2(spr.w * S, spr.h * S)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.set_meta("room_item", id)
	var at = GymRoom.SPOTS.get(id, [0, 0])
	var dest = Vector2(int(at[0]) * S, int(at[1]) * S)
	t.position = dest
	room.add_child(t)
	_items[id] = t
	# (keep the draw order: a piece behind another stays behind it)
	var order = GymRoom.draw_order(GymRoom.SPOTS.keys())
	var mine = order.find(id)
	var idx = 1
	for c in room.get_children():
		if c != t and c.has_meta("room_item") and order.find(str(c.get_meta("room_item"))) < mine:
			idx = maxi(idx, c.get_index() + 1)
	room.move_child(t, mini(idx, room.get_child_count() - 1))
	if drop:
		t.position = dest - Vector2(0, 30 * S)
		t.modulate.a = 0.0
		var tw = t.create_tween()
		tw.tween_property(t, "modulate:a", 1.0, 0.12)
		tw.parallel().tween_property(t, "position", dest, 0.45).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		tw.tween_callback(func():
			if is_instance_valid(t) and t.is_inside_tree():
				Kit.burst(t, Pal.ACCENT, 12))
	if fresh:
		var tag = Kit.tag("NEW", Pal.GOOD, true, 10)
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag.position = dest + Vector2(0, -16)
		tag.set_meta("room_new", id)
		room.add_child(tag)
		Fx.twinkle(t, Pal.GOLD_TEXT, 2)


static func _remove_piece(id: String) -> void:
	var t = _items.get(id)
	_items.erase(id)
	if t == null or not is_instance_valid(t):
		return
	t.remove_meta("room_item")
	t.pivot_offset = t.size / 2.0
	var tw = t.create_tween()
	tw.tween_property(t, "scale", Vector2(1.15, 1.15), 0.06)
	tw.tween_property(t, "scale", Vector2(0.2, 0.2), 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(t, "modulate:a", 0.0, 0.22)
	tw.tween_callback(t.queue_free)


## A tile: the piece's picture, its name, lit when the gym has it; "used ×N" when workouts here needed it.
static func _tile(id: String, name: String, on: bool, used: int, g: Dictionary) -> Control:
	var c = Kit.card(2, GymRoomView._toggle.bind(id), 6)
	c.custom_minimum_size = Vector2(0, 84)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.set_meta("kit_tile", id)
	c.set_meta("kit_on", on)
	c.tooltip_text = name
	if on:
		c.accent(Pal.GOOD)
	var spr = GymRoom.item(id, g)
	var pic = TextureRect.new()
	pic.texture = spr.to_texture()
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var sc = maxi(1, mini(3, int(floor(40.0 / maxf(1.0, float(spr.h))))))
	pic.custom_minimum_size = Vector2(0, mini(spr.h * sc, 40))
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not on:
		pic.modulate = Color(1, 1, 1, 0.35)
	c.add(pic)
	var nl = Kit.label(name, 11, Pal.TEXT if on else Pal.MUTED, true)
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add(nl)
	var foot = Kit.hbox(4)
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if on:
		foot.add_child(Kit.tick_box(true, 14))
	if used > 0:
		var ul = Kit.label("used ×%d" % used, 10, Pal.LIFT, true)
		ul.mouse_filter = Control.MOUSE_FILTER_IGNORE
		foot.add_child(ul)
	c.add(foot)
	return c


static func _toggle(id: String) -> void:
	var g = _gym()
	if g == null:
		return
	var kit = _kit(g)
	var on = not kit.has(id)
	var now = GymKit.with_item(kit, id, on)
	if on:
		Sfx.pop()
	else:
		Sfx.unpop()
	App.set_gym_kit(_gym_id, now)
	# The room changes by itself, the tiles are drawn again (in place: a sheet keeps its height, and the tile is where
	# it was).
	_fill()
	if on:
		var t = _items.get(id)
		if t != null and is_instance_valid(t):
			var dest = t.position
			t.position = dest - Vector2(0, 30 * S)
			t.modulate.a = 0.0
			var tw = t.create_tween()
			tw.tween_property(t, "modulate:a", 1.0, 0.12)
			tw.parallel().tween_property(t, "position", dest, 0.45).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
			tw.tween_callback(func():
				if is_instance_valid(t) and t.is_inside_tree():
					Kit.burst(t, Pal.ACCENT, 12))
	else:
		# (the piece shrinks away in the room just drawn: put it back for a moment and take it out)
		var r = _room
		if r != null and is_instance_valid(r):
			_add_piece(r, g, id, false)
			_remove_piece(id)


static func _pick(id: String) -> void:
	if id == _gym_id:
		return
	Sfx.tick()
	_gym_id = id
	_fill()


static func _details() -> void:
	GymsView.open(func(): GymRoomView._fill())
	GymsView._edit(_gym_id)


static func _add_gym() -> void:
	GymsView.open(func(): GymRoomView._fill())


## The Log tab's YOUR GYMS section (meta `section` = log_gyms): a tile a gym, its room in small with what is in it,
## its name and how many pieces (metas `gym_tile` = id); a tap opens its room. With no gyms, one key to set them up.
static func section() -> Control:
	var sec = Kit.section("log_gyms", "YOUR GYMS", "home", Pal.LIFT, null, Callable(), 8, 10)
	var gyms = App.gyms()
	if gyms.is_empty():
		var r = Kit.row(GymsView.open.bind(Callable()), null, null, 8, 2, 0.0)
		r.set_meta("gym_setup", true)
		r.add(Kit.para("Name the places you train and what each has: a day there then only offers what's there.", 12, Pal.TEXT))
		sec.add(r)
		return sec
	var grid = Kit.grid(mini(3, gyms.size()), 6)
	for g in gyms:
		var kit = _kit(g)
		var c = Kit.card(2, GymRoomView.open.bind(str(g.id)), 4)
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.set_meta("gym_tile", str(g.id))
		c.tooltip_text = "What %s has" % str(g.name)
		var pic = TextureRect.new()
		pic.texture = GymRoom.full(g, kit).to_texture()
		pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.custom_minimum_size = Vector2(0, GymRoom.H)
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add(pic)
		var nl = Kit.clip(str(g.name), 13, Pal.TEXT, true)
		nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add(nl)
		var fresh = App.gym_fresh(str(g.id)).size()
		var sub = ("%d pieces" % kit.size()) if GymKit.kit_of(g) != null else "not set up"
		var sl = Kit.clip(sub + (" · %d new" % fresh if fresh > 0 else ""), 11, Pal.GOOD if fresh > 0 else Pal.MUTED, fresh > 0)
		sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add(sl)
		grid.add_child(c)
	sec.add(grid)
	return sec


## How heavy the dumbbells go at this gym (meta `db_max_row`; keys `db_minus`, `db_plus`; the value `db_value` = kg,
## 0 = any): an aim or a record to beat there never asks for a heavier pair, it asks for more reps.
static func _db_row(g: Dictionary) -> Control:
	var wu = App.weight_unit()
	var cap = Gyms.db_max(g)
	var r = Kit.row(Callable(), null, Pal.LIFT, 8, 2, 0.08)
	r.set_meta("db_max_row", cap)
	var h = Kit.hbox(6)
	var cl = Kit.label("HEAVIEST DUMBBELLS", 11, Pal.MUTED, true)
	cl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(Kit.vcenter(cl))
	var minus = LogWidgets.mini_chip("−", false, GymRoomView._db_step.bind(-1), Pal.LIFT, 10)
	minus.tooltip_text = "Lighter"
	minus.set_meta("db_minus", true)
	h.add_child(Kit.vcenter(minus))
	var v = Kit.label(Fmt.fmt_weight(cap, wu) + " each" if cap > 0.0 else "any weight", 14, Pal.TEXT, true)
	v.custom_minimum_size.x = 96
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.set_meta("db_value", cap)
	h.add_child(Kit.vcenter(v))
	var plus = LogWidgets.mini_chip("+", false, GymRoomView._db_step.bind(1), Pal.LIFT, 10)
	plus.tooltip_text = "Heavier"
	plus.set_meta("db_plus", true)
	h.add_child(Kit.vcenter(plus))
	r.add(h)
	r.add(Kit.clip("Aims and records here stop there and ask for more reps." if cap > 0.0 else "Tap + if the dumbbells here stop at a weight.", 11, Pal.MUTED))
	return r


static func _db_step(d: int) -> void:
	var g = _gym()
	if g == null:
		return
	var wu = App.weight_unit()
	var step = Fmt.unit_to_kg(5.0, wu) if wu == "lb" else 2.5
	var cap = Gyms.db_max(g)
	var now = cap
	if cap <= 0.0:
		now = Fmt.unit_to_kg(25.0, wu) if d > 0 and wu == "lb" else (10.0 if d > 0 else 0.0)
	else:
		now = cap + d * step
		if now < step - 1e-6:
			now = 0.0
	Sfx.tick()
	App.set_gym_db_max(_gym_id, now)
	_fill()
