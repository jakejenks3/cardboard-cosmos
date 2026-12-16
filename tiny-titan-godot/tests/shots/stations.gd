extends RefCounted
## A cable or machine lift at different gyms (2026-11-30; year data, also with --fingers after it). A chest fly done at
## Nautilus (30 lb) and at LF (25 lb) a few days ago, a dumbbell bench too. In the Log tab's lift form the fly's card
## has the AT line (Home, LF, Nautilus, + Gym) with Nautilus lit; a real click on LF makes it the LF fly with LF's last
## sets, the key staying under the finger; the bench (dumbbells) has no AT line; "+ Gym" opens the brands, Cybex is
## picked (new there: the sets stay); back to LF; saved as "Chest Fly - LF cable". The fly's page lists its variations
## by gym. Prints CHECK lines.

const NAUT = "Chest Fly - Nautilus cable"
const LF = "Chest Fly - LF cable"
const BENCH = "Bench Press - Dumbbell"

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


func _card(i: int):
	return _find("exercise_card", null, i)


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
	# (2026-12-15: the AT line is off, LogLiftEditor.STATION_LINE; a gym's brand is picked on the wheels, which the slim
	# walkthrough drives)
	if not LogLiftEditor.STATION_LINE:
		print("STATIONS: the AT line is off (LiftDial picks the brand); see tests/shots/slim.gd")
		return
	var clean = App.saved.duplicate(true)
	var this_wd = Dates.weekday_index(App.today)
	clean.sessions = clean.sessions.filter(func(s): return Dates.weekday_index(str(s.date)) != this_wd)
	App.replace_all(clean)
	App.update_settings({"weightUnit": "lb", "focus": ""})
	await ShotHelper.wait(tree, 0.4)
	App.commit_sessions([App.build_session({"discipline": "lift", "date": Dates.add_days(App.today, -6), "exercises": [
		{"name": NAUT, "sets": [{"reps": 12, "weightKg": _lb(30)}, {"reps": 12, "weightKg": _lb(30)}, {"reps": 10, "weightKg": _lb(30)}]},
		{"name": "Lateral Raise - Nautilus cable", "sets": [{"reps": 15, "weightKg": _lb(10)}]}]})], "Workout")
	await _dismiss_reels()
	App.commit_sessions([App.build_session({"discipline": "lift", "date": Dates.add_days(App.today, -3), "exercises": [
		{"name": LF, "sets": [{"reps": 10, "weightKg": _lb(25)}, {"reps": 10, "weightKg": _lb(25)}, {"reps": 9, "weightKg": _lb(25)}]},
		{"name": "Lat Pulldown - Single arm home", "sets": [{"reps": 12, "weightKg": _lb(40)}]}]})], "Workout")
	await _dismiss_reels()
	var st = App.stations()
	check(st.has("Home") and st.has("LF") and st.has("Nautilus") and st.find("Home") < st.find("LF") and st.find("LF") < st.find("Nautilus"), "the gyms are found in the log, Home first (%s)" % str(st))

	App.open_log("lift")
	await ShotHelper.wait(tree, 0.7)
	var form = _form()
	check(form != null, "the lift form is open")
	if form == null:
		print("STATIONS WALK: %d failed" % fails)
		return
	form.lift.exercises = []
	form.lift.add_exercise(NAUT)
	form.lift.add_exercise(BENCH)
	await ShotHelper.wait(tree, 0.6)
	var fi = _index(form, "Chest Fly")
	var bi = _index(form, "Bench Press")
	var line = _find("station_line", _card(fi))
	check(line != null and str(line.get_meta("station_line")) == "Nautilus", "the fly's card has the AT line, Nautilus lit")
	var keys = _all("station_key", _card(fi))
	check(keys.size() == st.size() and keys.filter(func(k): return bool(k.get_meta("station_on"))).size() == 1, "a key a gym, one lit (%d keys)" % keys.size())
	check(_find("station_line", _card(bi)) == null, "the dumbbell bench has no AT line")
	check(str(form.lift.exercises[fi].sets[0].weight) == "30", "the Nautilus fly starts with Nautilus's 30 lb (%s)" % str(form.lift.exercises[fi].sets[0].weight))
	if _card(fi) != null:
		ShotHelper.reveal(_card(fi))
		await ShotHelper.frames(tree, 3)
	await ShotHelper.snap(tree, "stations_1_card")

	# A real click on LF (the fly as a plan would have put it in: "planned").
	form.lift.exercises[fi]["planned"] = true
	var lfk = _find("station_key", _card(fi), "LF")
	if lfk != null:
		ShotHelper.reveal(lfk)
		await ShotHelper.frames(tree, 4)
		var at = lfk.get_global_rect().position
		await _tap(lfk)
		await ShotHelper.wait(tree, 0.6)
		fi = _index(form, "Chest Fly")
		var lfk2 = _find("station_key", _card(fi), "LF")
		check(str(form.lift.exercises[fi].name) == LF, "LF: the exercise is the LF fly (%s)" % str(form.lift.exercises[fi].name))
		check(str(form.lift.exercises[fi].sets[0].weight) == "25", "with LF's last sets: 25 lb (%s)" % str(form.lift.exercises[fi].sets[0].weight))
		check(lfk2 != null and bool(lfk2.get_meta("station_on")) and lfk2.get_global_rect().position.distance_to(at) < 1.5, "the LF key is lit and stayed under the finger")
		check(_find("name_title", _card(fi)) != null, "the card still has its title (no name box)")
		check(not bool(form.lift.exercises[fi].get("planned", false)), "a gym picked is the player's own: no longer planned, so today's prep cannot put it back")
	await ShotHelper.snap(tree, "stations_2_lf")
	# (the toast it said sits over the top of the screen for a moment)
	await ShotHelper.wait(tree, 3.0)
	if _card(fi) != null:
		ShotHelper.reveal(_card(fi))
		await ShotHelper.frames(tree, 3)

	# "+ Gym": the brands; Cybex is new there, so the sets stay.
	var plus = _find("station_add", _card(fi))
	if plus != null:
		await _tap(plus)
		await ShotHelper.wait(tree, 0.7)
	var sh = _sheet()
	check(sh != null and sh.has_meta("stations_sheet"), "+ Gym opens the list of gyms and brands")
	check(sh != null and _find("station_pick", sh, "Cybex") != null and _find("station_pick", sh, "LF") != null, "your gyms and the brands to add are listed")
	await ShotHelper.snap(tree, "stations_3_sheet")
	var cy = _find("station_pick", sh, "Cybex") if sh != null else null
	if cy != null:
		await _tap(cy)
		await ShotHelper.wait(tree, 0.8)
	fi = _index(form, "Chest Fly")
	check(str(form.lift.exercises[fi].name) == "Chest Fly - Cybex cable" and App.stations().has("Cybex"), "Cybex picked: on the list, and the fly is the Cybex fly (%s)" % str(form.lift.exercises[fi].name))
	check(str(form.lift.exercises[fi].sets[0].weight) == "25", "new there: the sets stay as they were")
	check(_find("station_key", _card(fi), "Cybex") != null, "Cybex has a key of its own now")
	# Back to LF, and save.
	lfk = _find("station_key", _card(fi), "LF")
	if lfk != null:
		await _tap(lfk)
		await ShotHelper.wait(tree, 0.6)
	var fin = ShotHelper.find_button(main, "Finish session")
	if fin != null:
		ShotHelper.press(fin)
	await ShotHelper.wait(tree, 0.6)
	for w in ["Yes, save", "Save as shown"]:
		var yes = ShotHelper.find_button(Kit.overlay_root, w)
		if yes != null:
			ShotHelper.press(yes)
			await ShotHelper.wait(tree, 0.6)
	await _dismiss_reels()
	var done = App.lift_today()
	check(done != null and done.exercises.any(func(ex): return str(ex.name) == LF) and not done.exercises.any(func(ex): return ex.has("_station")), "saved as the LF fly, nothing extra on the exercise")

	# The fly's page: its variations by gym.
	JourneyLifts.open_named(LF, {"view": "compare"})
	await ShotHelper.wait(tree, 0.9)
	sh = _sheet()
	var gyms = _all("variation_gym", sh) if sh != null else []
	check(gyms.size() == 2 and str(gyms[0].get_meta("variation_gym")) == "LF" and str(gyms[1].get_meta("variation_gym")) == "Nautilus", "the page lists the fly's variations by gym, in the AT keys' order (%d)" % gyms.size())
	if not gyms.is_empty():
		ShotHelper.reveal(gyms[0])
		await ShotHelper.frames(tree, 3)
	await ShotHelper.snap(tree, "stations_4_page")
	if _sheet() != null:
		_sheet().close()
	await ShotHelper.wait(tree, 0.4)
	print("STATIONS WALK %s" % ("ok" if fails == 0 else "%d FAILED" % fails))
