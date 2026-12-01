extends RefCounted
## A gym's equipment, piece by piece (GymKit / GymRoomView, 2026-11-30; year data, also with --fingers after it). Two
## made-up gyms, Home (a home cable) and North Club (Nautilus). The Log tab's YOUR GYMS section shows each as a little
## room; Home's room is a guess until a piece is tapped; a tile tapped puts the piece in the room (and it stays under the
## finger), tapped again takes it out; a day at home then plans no dip; a kettlebell workout logged at home adds
## kettlebells on its own, NEW in the room. Prints CHECK lines.

const GYMS = [
	{"id": "home", "name": "Home", "station": "Home", "gear": ["cable"]},
	{"id": "north", "name": "North Club", "station": "Nautilus", "gear": ["cable", "machine"]},
]

var main: Node
var tree: SceneTree
var fails = 0


func check(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
	print("CHECK %s  %s" % ["ok  " if cond else "FAIL", what])


func _all(meta: String, root = null) -> Array:
	var out = []
	for n in ShotHelper.walk(main if root == null else root):
		if n.has_meta(meta) and n is Control and n.is_visible_in_tree() and not n.is_queued_for_deletion():
			out.append(n)
	return out


func _find(meta: String, root = null, value = null):
	for n in _all(meta, root):
		if value == null or str(n.get_meta(meta)) == str(value):
			return n
	return null


func _sheet():
	var top = null
	for c in Kit.overlay_root.get_children():
		if c is Sheet and not c._closing:
			top = c
	return top


func _close_sheets() -> void:
	for c in Kit.overlay_root.get_children():
		if c is Sheet:
			c.close()
	await ShotHelper.wait(tree, 0.5)


func _dismiss_reels() -> void:
	for k in range(6):
		var b = null
		for i in range(40):
			await ShotHelper.wait(tree, 0.4)
			b = ShotHelper.find_button(main, "Continue")
			if b != null and not b.disabled:
				break
		if b == null:
			return
		ShotHelper.press(b)
		await ShotHelper.wait(tree, 0.5)


func _move_to(pos: Vector2) -> void:
	var mv = InputEventMouseMotion.new()
	mv.position = pos
	mv.global_position = pos
	tree.root.push_input(mv)
	await tree.process_frame


func _click_at(pos: Vector2) -> void:
	for down in [true, false]:
		var ev = InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = down
		ev.position = pos
		ev.global_position = pos
		tree.root.push_input(ev)
		await tree.process_frame


func _tap(c: Control) -> void:
	ShotHelper.reveal(c)
	await ShotHelper.frames(tree, 4)
	var pos = c.get_global_rect().get_center()
	await _move_to(pos)
	await _click_at(pos)


func _room_items() -> Array:
	return _all("room_item", _sheet()).map(func(n): return str(n.get_meta("room_item")))


func run(p_main: Node, p_tree: SceneTree) -> void:
	main = p_main
	tree = p_tree
	await ShotHelper.wait(tree, 1.0)
	App.update_settings({"weightUnit": "lb", "focus": "", "gyms": GYMS.duplicate(true)})
	await ShotHelper.wait(tree, 0.4)

	# --- the Log tab: YOUR GYMS ---------------------------------------------------------------
	App.go("log")
	App.open_log(null)
	await ShotHelper.wait(tree, 0.8)
	var sec = _find("section", null, "log_gyms")
	check(sec != null and _all("gym_tile", sec).size() == 2, "the Log tab has YOUR GYMS, a little room a gym")
	if sec != null:
		ShotHelper.reveal(sec)
		await ShotHelper.frames(tree, 3)
	await ShotHelper.snap(tree, "gymroom_1_section")

	# --- Home's room: a guess, then set up piece by piece ----------------------------------------
	var ht = _find("gym_tile", sec, "home") if sec != null else null
	if ht != null:
		await _tap(ht)
		await ShotHelper.wait(tree, 0.8)
	var sh = _sheet()
	check(sh != null and sh.has_meta("gym_room_sheet") and str(sh.get_meta("gym_room_sheet")) == "home", "a tap opens Home's room")
	check(_find("kit_guess", sh) != null and GymKit.kit_of(App.day_gym("x") if false else Gyms.by_id(App.settings(), "home")) == null, "not set up yet: the room is a guess")
	check(_room_items().has("dumbbells") and _room_items().has("cable") and not _room_items().has("dip"), "the guess: dumbbells and the home cable, no dip bars (%s)" % str(_room_items()))
	await ShotHelper.snap(tree, "gymroom_2_guess")
	var pt = _find("kit_tile", sh, "pullup")
	var at = Vector2.ZERO
	if pt != null:
		ShotHelper.reveal(pt)
		await ShotHelper.frames(tree, 4)
		at = pt.get_global_rect().position
		await _tap(pt)
		await ShotHelper.wait(tree, 0.2)
	await ShotHelper.snap(tree, "gymroom_3_dropping")
	await ShotHelper.wait(tree, 0.6)
	var home = Gyms.by_id(App.settings(), "home")
	check(GymKit.kit_of(home) != null and GymKit.kit_of(home).has("pullup") and GymKit.kit_of(home).has("dumbbells"), "a tap sets Home up: the guess and a pull-up bar (%s)" % str(GymKit.kit_of(home)))
	var pt2 = _find("kit_tile", _sheet(), "pullup")
	check(pt2 != null and bool(pt2.get_meta("kit_on")) and pt2.get_global_rect().position.distance_to(at) < 1.5, "the tile is lit and stayed under the finger")
	check(_room_items().has("pullup") and _find("kit_guess", _sheet()) == null, "the bar is in the room, no longer a guess")
	for id in ["bench", "bands", "kettlebells"]:
		var tl = _find("kit_tile", _sheet(), id)
		if tl != null:
			await _tap(tl)
			await ShotHelper.wait(tree, 0.5)
	var kb = _find("kit_tile", _sheet(), "kettlebells")
	if kb != null:
		await _tap(kb)
		await ShotHelper.wait(tree, 0.6)
	home = Gyms.by_id(App.settings(), "home")
	check(GymKit.kit_of(home).has("bench") and GymKit.kit_of(home).has("bands") and not GymKit.kit_of(home).has("kettlebells"), "a bench and bands in; kettlebells in and out again (%s)" % str(GymKit.kit_of(home)))
	check(not _room_items().has("kettlebells"), "and the kettlebells are gone from the room")
	var cnt = _find("kit_count", _sheet())
	check(cnt != null and int(cnt.get_meta("kit_count")) == GymKit.kit_of(home).size(), "the count says how many pieces (%d)" % GymKit.kit_of(home).size())
	ShotHelper.reveal(_find("gym_room", _sheet()))
	await ShotHelper.frames(tree, 3)
	await ShotHelper.snap(tree, "gymroom_4_home")
	var room_gym = _find("room_gym", _sheet(), "north")
	if room_gym != null:
		await _tap(room_gym)
		await ShotHelper.wait(tree, 0.6)
	check(_sheet() != null and str(_sheet().get_meta("gym_room_sheet")) == "north" and _room_items().size() == GymKit.ITEMS.size(), "North Club: a gym with machines starts with everything")
	ShotHelper.reveal(_find("gym_room", _sheet()))
	await ShotHelper.frames(tree, 3)
	await ShotHelper.snap(tree, "gymroom_5_club")
	await _close_sheets()

	# --- a day at home: no dips ------------------------------------------------------------------
	App.set_day_gym(App.today, "home")
	await ShotHelper.wait(tree, 0.4)
	var plan = App.plan()
	var dips = plan.lifts.filter(func(l): return str(l.name) == "Dip" or l.options.any(func(o): return str(o.name) == "Dip"))
	check(dips.is_empty(), "a day at home plans no dip, not even as a way")
	check(plan.lifts.all(func(l): return l.get("notHere", false) or GymKit.has_all(str(l.name), GymKit.kit_of(Gyms.by_id(App.settings(), "home")))), "every lift planned is one home has what it needs for")

	# --- a kettlebell workout at home adds kettlebells ----------------------------------------------
	App.commit_sessions([App.build_session({"discipline": "lift", "date": App.today, "exercises": [
		{"name": "Swing - Kettlebell", "sets": [{"reps": 15, "weightKg": 16.0}, {"reps": 15, "weightKg": 16.0}]}]})], "Workout")
	await ShotHelper.wait(tree, 0.4)
	home = Gyms.by_id(App.settings(), "home")
	check(GymKit.kit_of(home).has("kettlebells") and App.gym_fresh("home").has("kettlebells"), "logging kettlebell swings at home put kettlebells in its room, marked new")
	await _dismiss_reels()
	App.go("home")
	await ShotHelper.wait(tree, 0.5)
	App.go("log")
	App.open_log(null)
	await ShotHelper.wait(tree, 0.8)
	sec = _find("section", null, "log_gyms")
	check(sec != null and ShotHelper.all_text(sec).contains("1 new"), "Home's tile says 1 new")
	GymRoomView.open("home")
	await ShotHelper.wait(tree, 0.8)
	check(_find("room_new", _sheet(), "kettlebells") != null, "the room shows the kettlebells as NEW")
	ShotHelper.reveal(_find("gym_room", _sheet()))
	await ShotHelper.frames(tree, 3)
	await ShotHelper.snap(tree, "gymroom_6_new")
	check(App.gym_fresh("home").is_empty(), "and once looked at, they are no longer new")
	await _close_sheets()

	# --- the GYM row's Edit opens the room ------------------------------------------------------------
	App.open_log("lift")
	await ShotHelper.wait(tree, 0.8)
	var ed = _find("gym_edit")
	if ed != null:
		await _tap(ed)
		await ShotHelper.wait(tree, 0.8)
	check(_sheet() != null and str(_sheet().get_meta("gym_room_sheet", "")) == "home", "the GYM row's Edit opens today's gym's room")
	await _close_sheets()
	print("GYMROOM WALK %s" % ("ok" if fails == 0 else "%d FAILED" % fails))
