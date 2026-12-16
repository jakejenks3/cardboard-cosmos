extends RefCounted
## Named gyms and the gym of a day (2026-11-30; year data, also with --fingers after it). Three made-up gyms: Home (a
## home cable), North Club (Nautilus cables and machines), South Gym (LF). A fly done at North (30 lb) and at South
## (25 lb), a pulldown on North's machine. In the Log tab's lift form: the GYM row; South picked by a real click turns
## the North fly into the South fly with South's sets (a dumbbell bench stays), the key staying under the finger; a
## machine pulldown added there is South's. The prep sheet for tomorrow has the row too; Home picked: no machines, the
## cables are the home ones, and every way offered is there. "Edit" opens the gyms sheet; a gym is added. Prints
## CHECK lines.

const NORTH_FLY = "Chest Fly - Nautilus cable"
const SOUTH_FLY = "Chest Fly - LF cable"
const BENCH = "Bench Press - Dumbbell"
const GYMS = [
	{"id": "home", "name": "Home", "station": "Home", "gear": ["cable"]},
	{"id": "north", "name": "North Club", "station": "Nautilus", "gear": ["cable", "machine"]},
	{"id": "south", "name": "South Gym", "station": "LF", "gear": ["cable", "machine"]},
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


func _form():
	for n in ShotHelper.walk(main):
		if n is LogScreen:
			return n.form()
	return null


func _index(form, part: String) -> int:
	for i in range(form.lift.exercises.size()):
		if str(form.lift.exercises[i].name).contains(part):
			return i
	return -1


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


func _lb(x: float) -> float:
	return Fmt.unit_to_kg(x, "lb")


func run(p_main: Node, p_tree: SceneTree) -> void:
	main = p_main
	tree = p_tree
	await ShotHelper.wait(tree, 1.0)
	var clean = App.saved.duplicate(true)
	var this_wd = Dates.weekday_index(App.today)
	clean.sessions = clean.sessions.filter(func(s): return Dates.weekday_index(str(s.date)) != this_wd)
	App.replace_all(clean)
	App.update_settings({"weightUnit": "lb", "focus": "", "gyms": GYMS.duplicate(true)})
	await ShotHelper.wait(tree, 0.4)
	App.commit_sessions([App.build_session({"discipline": "lift", "date": Dates.add_days(App.today, -6), "exercises": [
		{"name": NORTH_FLY, "sets": [{"reps": 12, "weightKg": _lb(30)}, {"reps": 12, "weightKg": _lb(30)}]},
		{"name": "Lat Pulldown - Nautilus machine", "sets": [{"reps": 10, "weightKg": _lb(90)}]}]})], "Workout")
	await _dismiss_reels()
	App.commit_sessions([App.build_session({"discipline": "lift", "date": Dates.add_days(App.today, -3), "exercises": [
		{"name": SOUTH_FLY, "sets": [{"reps": 10, "weightKg": _lb(25)}, {"reps": 10, "weightKg": _lb(25)}]},
		{"name": "Chest Fly - Home cable", "sets": [{"reps": 15, "weightKg": _lb(10)}]}]})], "Workout")
	await _dismiss_reels()
	check(App.gyms().size() == 3 and App.day_gym(App.today) == null, "three gyms, none picked for today")

	App.open_log("lift")
	await ShotHelper.wait(tree, 0.7)
	var form = _form()
	check(form != null, "the lift form is open")
	if form == null:
		print("GYMS WALK: %d failed" % fails)
		return
	form.lift.exercises = []
	form.lift.add_exercise(NORTH_FLY)
	form.lift.add_exercise(BENCH)
	await ShotHelper.wait(tree, 0.6)
	var row = _find("gym_picker")
	check(row != null and _all("gym_key", row).size() == 3 and _find("gym_words", row, "") != null, "the lift form has the GYM row, a key a gym, none lit")
	if row != null:
		ShotHelper.reveal(row)
		await ShotHelper.frames(tree, 3)
	await ShotHelper.snap(tree, "gyms_1_row")

	# South picked by a real click.
	var sk = _find("gym_key", row, "south")
	var at = Vector2.ZERO
	if sk != null:
		ShotHelper.reveal(sk)
		await ShotHelper.frames(tree, 4)
		at = sk.get_global_rect().position
		await _tap(sk)
		await ShotHelper.wait(tree, 0.7)
	var fi = _index(form, "Chest Fly")
	var bi = _index(form, "Bench Press")
	check(App.day_gym(App.today) != null and str(App.day_gym(App.today).id) == "south", "today's gym is South Gym")
	check(fi >= 0 and str(form.lift.exercises[fi].name) == SOUTH_FLY and str(form.lift.exercises[fi].sets[0].weight) == "25", "the fly is South's, with its 25 lb (%s)" % (str(form.lift.exercises[fi].name) if fi >= 0 else "none"))
	check(bi >= 0 and str(form.lift.exercises[bi].name) == BENCH, "the dumbbell bench stays as it is")
	var sk2 = _find("gym_key", _find("gym_picker"), "south")
	check(sk2 != null and bool(sk2.get_meta("gym_on")) and sk2.get_global_rect().position.distance_to(at) < 1.5, "the key is lit and stayed under the finger")
	check(_find("gym_words", null, "south") != null and str(_find("gym_words", null, "south").text).contains("South Gym"), "a line says what South Gym has")
	var at_line = _find("station_line")
	if LogLiftEditor.STATION_LINE:
		check(at_line != null and _find("station_key", at_line, "LF") != null and str(_find("station_key", at_line, "LF").text) == "South Gym", "the fly's AT keys are named by gym")
	else:
		check(at_line == null, "no AT line (2026-12-15: the exercise's title opens the wheels, LiftDial)")
	await ShotHelper.wait(tree, 2.5)
	await ShotHelper.snap(tree, "gyms_2_south")
	form.lift.add_exercise("Lat Pulldown - Nautilus machine")
	await ShotHelper.wait(tree, 0.5)
	check(_index(form, "Lat Pulldown - LF machine") >= 0, "a machine pulldown added there is South's")

	# The prep sheet of tomorrow: Home.
	var tmr = Dates.add_days(App.today, 1)
	PrepView.open(tmr)
	await ShotHelper.wait(tree, 0.9)
	var sh = _sheet()
	var prow = _find("gym_picker", sh) if sh != null else null
	check(prow != null and str(prow.get_meta("gym_picker")) == tmr, "the prep sheet has the GYM row for its day")
	PrepView._lifts = []
	for n in [NORTH_FLY, "Lat Pulldown - Nautilus machine", BENCH]:
		PrepView._quiet_until = 0
		PrepView._add_lift(n)
	await ShotHelper.wait(tree, 0.6)
	var hk = _find("gym_key", _find("gym_picker", _sheet()), "home")
	if hk != null:
		await _tap(hk)
		await ShotHelper.wait(tree, 0.8)
	var names = PrepView._lifts.map(func(x): return str(x.name))
	var home = GYMS[0]
	check(App.day_gym(tmr) != null and str(App.day_gym(tmr).id) == "home", "tomorrow's gym is Home")
	check(names.has("Chest Fly - Home cable") and names.has("Lat Pulldown - Home") and names.has(BENCH) and not names.any(func(n): return str(n).contains("Nautilus")), "at Home: the home fly, the pulldown on the home cable, the bench, nothing of North's (%s)" % str(names))
	var ways_ok = true
	for x in PrepView._lifts:
		for w in PrepView._ways(str(x.name)).slice(1):
			if Gyms.here(str(w), home) != str(w):
				ways_ok = false
	check(ways_ok, "every way offered in the prep is at Home")
	var pl = _find("gym_picker", _sheet())
	if pl != null:
		ShotHelper.reveal(pl)
		await ShotHelper.frames(tree, 3)
	await ShotHelper.snap(tree, "gyms_3_prep_home")

	# Edit: the day's gym's room (GymRoomView); its + Gym opens the gyms sheet, where a gym is added.
	var ed = _find("gym_edit", _sheet())
	if ed != null:
		await _tap(ed)
		await ShotHelper.wait(tree, 0.8)
	check(_sheet() != null and str(_sheet().get_meta("gym_room_sheet", "")) == "home", "Edit opens the day's gym's room (Home)")
	var ga = _find("room_add", _sheet())
	if ga != null:
		await _tap(ga)
		await ShotHelper.wait(tree, 0.8)
	sh = _sheet()
	check(sh != null and sh.has_meta("gyms_sheet") and _all("gym_row", sh).size() == 3, "its + Gym opens the gyms sheet with the three gyms")
	var nb = _find("gym_name_box", sh) if sh != null else null
	if nb != null:
		nb.text = "Garage"
		nb.text_changed.emit("Garage")
	var cy = _find("gym_brand", sh, "Cybex") if sh != null else null
	if cy != null:
		await _tap(cy)
		await ShotHelper.wait(tree, 0.4)
	await ShotHelper.snap(tree, "gyms_4_sheet")
	var save = _find("gym_save", _sheet())
	if save != null:
		await _tap(save)
		await ShotHelper.wait(tree, 0.6)
	check(App.gyms().size() == 4 and App.gyms().any(func(g): return str(g.name) == "Garage" and str(g.station) == "Cybex"), "a gym is added: Garage, Cybex")
	await _close_sheets()
	print("GYMS WALK %s" % ("ok" if fails == 0 else "%d FAILED" % fails))
