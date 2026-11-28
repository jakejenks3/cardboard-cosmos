extends RefCounted
## Dumbbell lifts typed per dumbbell (Pairs; run with the "year" data, also with --fingers): a dumbbell bench logged
## as 50 lb (a 50 in each hand). Its workout's weight moved, the lifetime total and the lift's page count both
## dumbbells, the heaviest set stays "50 lb each"; the page's switch turns it off and on in place; the Log tab's ×2
## line is on for a dumbbell bench, off for a hip thrust (one dumbbell), and its key marks the hip thrust when the
## workout is saved. Prints CHECK lines.

const DB = "Bench Press - Dumbbell"
const BB = "Bench Press - Barbell"
const HIP = "Hip Thrust - Dumbbell"

var main: Node
var tree: SceneTree
var fails = 0


func check(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
	print("CHECK %s  %s" % ["ok  " if cond else "FAIL", what])


func _find(meta: String, root = null):
	for n in ShotHelper.walk(main if root == null else root):
		if n.has_meta(meta) and (not (n is Control) or n.is_visible_in_tree()):
			return n
	return null


func _all(meta: String, root = null) -> Array:
	var out = []
	for n in ShotHelper.walk(main if root == null else root):
		if n.has_meta(meta) and (not (n is Control) or n.is_visible_in_tree()):
			out.append(n)
	return out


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


func _log_screen():
	for n in ShotHelper.walk(main):
		if n is LogScreen:
			return n
	return null


func _sets(rows: Array) -> Array:
	var out = []
	for r in rows:
		out.append({"reps": int(r[0]), "weightKg": Fmt.unit_to_kg(float(r[1]), "lb")})
	return out


func _log(date: String, exercises: Dictionary) -> Dictionary:
	var exs = []
	for nm in exercises:
		exs.append({"name": nm, "sets": _sets(exercises[nm])})
	var s = App.build_session({"discipline": "lift", "date": date, "exercises": exs})
	App.commit_sessions([s], "Workout")
	await _dismiss_reels()
	return s


## Weight x reps of these rows, in kg.
func _vol(rows: Array) -> float:
	var v = 0.0
	for one in _sets(rows):
		v += float(one.weightKg) * int(one.reps)
	return v


## The ×2 key of the exercise card that holds this lift.
func _pair_key(form, part: String):
	for c in _all("exercise_card"):
		var i = int(c.get_meta("exercise_card"))
		if i < form.lift.exercises.size() and str(form.lift.exercises[i].name).contains(part):
			return _find("pair_chip", c)
	return null


func run(p_main: Node, p_tree: SceneTree) -> void:
	main = p_main
	tree = p_tree
	await ShotHelper.wait(tree, 1.0)
	App.update_settings({"weightUnit": "lb", "focus": ""})
	await ShotHelper.wait(tree, 0.4)
	check(Pairs.active, "the game counts dumbbells per dumbbell (Pairs is on)")

	# --- a dumbbell bench and a barbell bench, logged ----------------------------------------------
	var db_rows = [[10, 50], [10, 50], [8, 50]]
	var bb_rows = [[5, 185], [5, 185]]
	var before = float(App.state.totals.liftVolumeKg)
	var s1 = await _log(Dates.add_days(App.today, -2), {DB: db_rows, BB: bb_rows})
	var added = float(App.state.totals.liftVolumeKg) - before
	var want = 2.0 * _vol(db_rows) + _vol(bb_rows)
	check(absf(added - want) < 0.5, "the lifetime weight lifted grew by both dumbbells plus the barbell (%.1f kg, want %.1f)" % [added, want])
	var st = Xp.session_stats(s1)
	check(absf(float(st.volumeKg) - want) < 0.5 and absf(float(st.maxSetKg) - Fmt.unit_to_kg(185.0, "lb")) < 0.01, "the workout's weight moved counts both; its heaviest set is the barbell's 185")

	# The workout's sheet: its weight moved.
	SessionView.open(s1)
	await ShotHelper.wait(tree, 0.8)
	var sh = _sheet()
	var moved = JourneyScreen.split_unit(Fmt.fmt_big_kg(want, "lb"))[0]
	check(sh != null and ShotHelper.all_text(sh).contains(moved), "the workout's sheet says %s lb moved" % moved)
	await ShotHelper.snap(tree, "dumbbells_1_session")
	await _close_sheets()

	# --- the lift's page ------------------------------------------------------------------------
	JourneyLifts.open_named(DB, {"view": "compare", "session_id": str(s1.id)})
	await ShotHelper.wait(tree, 0.9)
	sh = _sheet()
	var all = ShotHelper.all_text(sh)
	# (Compare's tiles are drawn in pixel letters, which all_text does not read: the numbers are checked on Progress)
	var card = _find("pairs_card", sh)
	var sw = _find("pairs_switch", sh)
	check(card != null and bool(card.get_meta("pairs_card")) and sw != null, "its page has the dumbbell card, on")
	await ShotHelper.snap(tree, "dumbbells_2_page")
	if sw != null:
		ShotHelper.reveal(sw)
		await ShotHelper.wait(tree, 0.4)
		var at = sw.get_global_rect().position
		var v_on = float(App.state.totals.liftVolumeKg)
		await ShotHelper.click(tree, sw)
		await ShotHelper.wait(tree, 0.6)
		var sw2 = _find("pairs_switch", sh)
		var v_off = float(App.state.totals.liftVolumeKg)
		check(not Pairs.on(App.settings(), DB) and sw2 != null and not bool(sw2.get_meta("pairs_switch")), "switched off: stored")
		check(v_off < v_on - 1.0, "and the hero is worked out again: the lifetime weight lifted drops (%.0f -> %.0f kg)" % [v_on, v_off])
		check(sw2 != null and sw2.get_global_rect().position.distance_to(at) < 1.0, "the switch stayed under the finger (%s -> %s)" % [str(at), str(sw2.get_global_rect().position) if sw2 != null else "-"])
		await ShotHelper.snap(tree, "dumbbells_3_off")
		if sw2 != null:
			await ShotHelper.click(tree, sw2)
			await ShotHelper.wait(tree, 0.6)
		var sw3 = _find("pairs_switch", sh)
		check(Pairs.on(App.settings(), DB) and Pairs.marks(App.settings()).is_empty() and absf(float(App.state.totals.liftVolumeKg) - v_on) < 0.01 and sw3 != null and sw3.get_global_rect().position.distance_to(at) < 1.0, "switched on again, in the same place, nothing left stored, the total back")
	# Progress, "Moved": the day's weight moved counts both.
	var mv = ShotHelper.find_button(sh, "Progress")
	if mv != null:
		ShotHelper.reveal(mv)
		await ShotHelper.frames(tree, 3)
		ShotHelper.press(mv)
		await ShotHelper.wait(tree, 0.6)
	var moved_key = ShotHelper.find_button(sh, "Moved")
	if moved_key != null:
		ShotHelper.reveal(moved_key)
		await ShotHelper.frames(tree, 3)
		ShotHelper.press(moved_key)
		await ShotHelper.wait(tree, 0.6)
	all = ShotHelper.all_text(sh)
	var lifted = "%s lifted in all" % Fmt.fmt_big_kg(2.0 * _vol(db_rows), "lb")
	check(all.contains(lifted), "the lift's records: %s (both dumbbells)" % lifted)
	check(all.contains("lb each × 10"), "and its heaviest set says it is each dumbbell (50 lb each × 10)")
	await ShotHelper.snap(tree, "dumbbells_4_moved")
	await _close_sheets()
	# The barbell bench has no dumbbell card.
	JourneyLifts.open_named(BB, {"view": "compare"})
	await ShotHelper.wait(tree, 0.8)
	check(_find("pairs_card", _sheet()) == null, "a barbell lift has no dumbbell card")
	await _close_sheets()

	# --- the Log tab: the ×2 line ----------------------------------------------------------------
	App.open_log("lift")
	await ShotHelper.wait(tree, 0.7)
	var ls = _log_screen()
	var form = ls.form() if ls != null else null
	check(form != null, "the lift form is open")
	if form != null:
		form.lift.exercises = []
		form.lift.add_exercise(DB)
		form.lift.add_exercise(HIP)
		await ShotHelper.wait(tree, 0.5)
		var k1 = _pair_key(form, "Bench Press")
		var k2 = _pair_key(form, "Hip Thrust")
		check(k1 != null and bool(k1.get_meta("pair_chip")) and k2 != null and not bool(k2.get_meta("pair_chip")), "the dumbbell bench comes with ×2 on, the hip thrust (one dumbbell) with it off")
		check(ShotHelper.all_text(main).contains("Per dumbbell · weight moved counts both"), "the bench's card says what ×2 means")
		var i2 = form.lift.exercises.size() - 1
		form.lift._on_set_text("10", i2, 0, "reps")
		form.lift._on_set_text("60", i2, 0, "weight")
		await ShotHelper.frames(tree, 3)
		k2 = _pair_key(form, "Hip Thrust")
		if k2 != null:
			ShotHelper.reveal(k2)
			await ShotHelper.frames(tree, 4)
			k2 = _pair_key(form, "Hip Thrust")
			var at2 = k2.get_global_rect().position
			await ShotHelper.click(tree, k2)
			await ShotHelper.wait(tree, 0.5)
			var k3 = _pair_key(form, "Hip Thrust")
			check(k3 != null and bool(k3.get_meta("pair_chip")) and bool(form.lift.exercises[i2].get(Pairs.KEY, false)), "tapped: the hip thrust counts both")
			check(k3 != null and k3.get_global_rect().position.distance_to(at2) < 1.0, "the key stayed under the finger (%s -> %s)" % [str(at2), str(k3.get_global_rect().position) if k3 != null else "-"])
		check(not Pairs.on(App.settings(), HIP), "nothing is stored until the workout is saved")
		await ShotHelper.snap(tree, "dumbbells_5_log")
		var fin = ShotHelper.find_button(main, "Finish session")
		if fin != null:
			ShotHelper.press(fin)
		await ShotHelper.wait(tree, 0.6)
		var yes = ShotHelper.find_button(Kit.overlay_root, "Yes, save")
		if yes != null:
			ShotHelper.press(yes)
			await ShotHelper.wait(tree, 0.6)
		await _dismiss_reels()
		var done = App.lift_today()
		check(done != null and done.exercises.size() >= 1, "the workout is saved")
		if done != null:
			check(done.exercises.all(func(ex): return not ex.has(Pairs.KEY) and ex.sets.all(func(one): return not one.has(Pairs.KEY))), "the saved workout has plain exercises and plain sets")
			check(Pairs.on(App.settings(), HIP) and Pairs.marks(App.settings()).size() == 1, "and the hip thrust counts both from now on (%s)" % str(App.settings().get(Pairs.KEY)))
			var hip = done.exercises.filter(func(ex): return str(ex.name) == HIP)
			if not hip.is_empty():
				var hv = 0.0
				for one in hip[0].sets:
					hv += float(one.weightKg) * int(one.reps)
				var dst = Xp.session_stats({"discipline": "lift", "exercises": hip})
				check(absf(float(dst.volumeKg) - 2.0 * hv) < 0.01, "its weight moved counts both")
	print("DUMBBELLS WALK: %d failed" % fails)
