extends RefCounted
## The gym batch of 2026-11-30 evening (year data, also with --fingers after it): the Today card's GYM row; a gym's
## heaviest dumbbells (the room's stepper) and the aim at that gym asking for reps, not a heavier pair; the exercise
## library's AT keys (only what a gym has: no dip at a home without dip bars); a swap remembered and offered first
## next time; the first time at another gym's cable, weights guessed from the one done before; LAST WEEK on the Hero
## tab, and Got it. Made-up gyms. Prints CHECK lines.

const GYMS = [
	{"id": "home", "name": "Home", "station": "Home", "gear": ["cable"], "kit": ["dumbbells", "bench", "cable", "pullup"]},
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
	App.update_settings({"weightUnit": "lb", "focus": "", "gyms": GYMS.duplicate(true)})
	await ShotHelper.wait(tree, 0.4)

	# --- the Today card's GYM row ------------------------------------------------------------------
	App.go("home")
	await ShotHelper.wait(tree, 0.8)
	var tg = _find("today_gym")
	check(tg != null and _all("gym_key", tg).size() == 3, "the Today card has the GYM row")
	var hk = _find("gym_key", tg, "home") if tg != null else null
	if hk != null:
		await _tap(hk)
		await ShotHelper.wait(tree, 0.8)
	check(App.day_gym(App.today) != null and str(App.day_gym(App.today).id) == "home", "a tap on Home makes today a day at home")
	var home_g = Gyms.by_id(App.settings(), "home")
	var bad_ways = []
	for w in _all("lift_option"):
		if Gyms.here(str(w.get_meta("lift_option")), home_g) == "":
			bad_ways.append(str(w.get_meta("lift_option")))
	check(bad_ways.is_empty(), "every way the Today card offers is one Home has (%s)" % str(bad_ways))
	tg = _find("today_gym")
	if tg != null:
		ShotHelper.reveal(tg)
		await ShotHelper.frames(tree, 3)
	await ShotHelper.snap(tree, "gymplus_1_today")

	# --- the heaviest dumbbells at home -----------------------------------------------------------------
	GymRoomView.open("home")
	await ShotHelper.wait(tree, 0.8)
	var plus = _find("db_plus", _sheet())
	check(plus != null and float(_find("db_value", _sheet()).get_meta("db_value")) == 0.0, "the room has a heaviest-dumbbells row, any weight at first")
	for i in range(6):
		plus = _find("db_plus", _sheet())
		if plus != null:
			await _tap(plus)
			await ShotHelper.wait(tree, 0.3)
	var cap = Gyms.db_max(Gyms.by_id(App.settings(), "home"))
	check(absf(Fmt.kg_to_unit(cap, "lb") - 50.0) < 0.1, "six taps: up to 50 lb (%s)" % Fmt.fmt_weight(cap, "lb"))
	ShotHelper.reveal(_find("db_max_row", _sheet()))
	await ShotHelper.frames(tree, 3)
	await ShotHelper.snap(tree, "gymplus_2_dumbbells")
	await _close_sheets()
	# A dumbbell bench at 50 lb for 15 every set: no heavier pair at home, a rep more instead.
	var sets = [{"reps": 15, "weightKg": _lb(50)}, {"reps": 15, "weightKg": _lb(50)}, {"reps": 15, "weightKg": _lb(50)}]
	var free_t = LiftTrend.next_target(sets, _lb(5))
	var home_t = LiftTrend.next_target(App.step_tagged("Bench Press - Dumbbell", sets), _lb(5))
	check(str(free_t.kind) == "weight" and str(home_t.kind) == "reps" and bool(home_t.get("capped", false)), "at home the aim is a 16th rep, not 55 lb (%s / %s)" % [str(free_t.kind), str(home_t.kind)])

	# --- the library at home: no dip ------------------------------------------------------------------
	App.set_journey_tab("lifts")
	App.go("journey")
	await ShotHelper.wait(tree, 1.0)
	var all_rows = ShotHelper.all_text(main).count("\n")
	var lg = _find("library_gym", null, "home")
	check(lg != null, "the library has AT keys for the gyms")
	if lg != null:
		await _tap(lg)
		await ShotHelper.wait(tree, 0.8)
	var said = ShotHelper.all_text(main)
	check(not said.contains("\nDip\n") and said.contains("Push-up") and said.contains("Pull-up"), "at Home: no dip (no dip bars), push-ups and pull-ups (a bar)")
	lg = _find("library_gym", null, "home")
	if lg != null:
		ShotHelper.reveal(lg)
		await ShotHelper.frames(tree, 3)
	await ShotHelper.snap(tree, "gymplus_3_library")
	lg = _find("library_gym", null, "home")
	if lg != null:
		await _tap(lg)
		await ShotHelper.wait(tree, 0.6)

	# --- a swap remembered -----------------------------------------------------------------------------
	App.set_day_gym(App.today, "")
	await ShotHelper.wait(tree, 0.3)
	SwapView.open_pick("Bench Press - Barbell", "", [], func(_to): pass)
	await ShotHelper.wait(tree, 0.7)
	check(_find("swap_usual", _sheet()) == null, "no usual swaps yet")
	# (the first lift the sheet offers: one not already in today's plan)
	var rows = _all("swap_to", _sheet())
	var picked = str(rows[0].get_meta("swap_to")) if not rows.is_empty() else ""
	var key = _find("swap_key", rows[0]) if not rows.is_empty() else null
	if key != null:
		await _tap(key)
	elif picked != "":
		SwapView._swap(picked)
	await ShotHelper.wait(tree, 0.6)
	var usual = App.usual_swaps("Bench Press - Dumbbell")
	check(picked != "" and usual.size() == 1 and str(usual[0][0]) == picked, "the swap is remembered for the movement (%s)" % str(usual))
	await _close_sheets()
	SwapView.open_pick("Bench Press - Barbell", "", [], func(_to): pass)
	await ShotHelper.wait(tree, 0.7)
	var us = _find("swap_usual", _sheet())
	var first = _all("swap_to", _sheet())
	check(us != null and not first.is_empty() and str(first[0].get_meta("swap_to")) == picked, "next time: YOUR USUAL SWAPS first, with %s" % picked)
	await ShotHelper.snap(tree, "gymplus_4_usual_swap")
	await _close_sheets()

	# --- the first time at another gym's cable: a guess ---------------------------------------------------
	App.commit_sessions([App.build_session({"discipline": "lift", "date": Dates.add_days(App.today, -5), "exercises": [
		{"name": "Chest Fly - Nautilus cable", "sets": [{"reps": 12, "weightKg": _lb(40)}, {"reps": 10, "weightKg": _lb(40)}]},
		{"name": "Lateral Raise - Nautilus cable", "sets": [{"reps": 15, "weightKg": _lb(20)}]}]})], "Workout")
	await _dismiss_reels()
	App.commit_sessions([App.build_session({"discipline": "lift", "date": Dates.add_days(App.today, -3), "exercises": [
		{"name": "Lateral Raise - LF cable", "sets": [{"reps": 15, "weightKg": _lb(15)}]}]})], "Workout")
	await _dismiss_reels()
	var g = App.first_guess("Chest Fly - LF cable")
	check(g != null and str(g.from) == "Nautilus" and absf(Fmt.kg_to_unit(float(g.sets[0].weightKg), "lb") - 30.0) < 0.1, "the LF fly, never done: Nautilus's 40 lb × 0.75 = 30 lb (%s)" % str(g))
	App.open_log("lift")
	await ShotHelper.wait(tree, 0.7)
	var form = null
	for n in ShotHelper.walk(main):
		if n is LogScreen:
			form = n.form()
	if form != null:
		form.lift.exercises = []
		form.lift.add_exercise("Chest Fly - Nautilus cable")
		await ShotHelper.wait(tree, 0.6)
	var lf = _find("station_key", null, "LF")
	if lf != null:
		await _tap(lf)
		await ShotHelper.wait(tree, 0.6)
	elif form != null:
		# (2026-12-15: no AT line; the wheels' pick goes the same way, LogLiftEditor.set_name_of)
		form.lift.set_name_of("Chest Fly - LF cable", 0)
		await ShotHelper.wait(tree, 0.6)
	var gl = _find("guess_line")
	check(form != null and str(form.lift.exercises[0].name) == "Chest Fly - LF cable" and str(form.lift.exercises[0].sets[0].weight) == "30" and gl != null, "switched to South Gym's cable: 30 lb, and a line says it is a guess")
	if gl != null:
		ShotHelper.reveal(gl)
		await ShotHelper.frames(tree, 3)
	await ShotHelper.snap(tree, "gymplus_5_guess")
	if form != null:
		form.lift.exercises = []
		form.lift._changed(true)
	App.draft_store("lift", null)

	# --- LAST WEEK on the Hero tab ------------------------------------------------------------------------
	App.update_settings({"focus": "upper"})
	App.go("home")
	await ShotHelper.wait(tree, 0.9)
	var wr = _find("section", null, "week_review")
	var d = WeekReview.data(App.sessions(), App.pt(), App.settings(), App.today, "lb")
	check(d == null or wr != null, "LAST WEEK shows when last week had lifting (%s)" % ("none" if d == null else "%d days" % int(d.days)))
	if wr != null:
		check(_all("review_part", wr).size() > 0, "each muscle's sets against its target (%d)" % _all("review_part", wr).size())
		ShotHelper.reveal(wr)
		await ShotHelper.frames(tree, 3)
		await ShotHelper.snap(tree, "gymplus_6_review")
		var ok = _find("review_ok", wr)
		if ok != null:
			await _tap(ok)
			await ShotHelper.wait(tree, 0.8)
		check(_find("section", null, "week_review") == null, "Got it: gone until next week")
	# (a lambda of this script kept in a static var would outlive the script at exit)
	SwapView._on_pick = Callable()
	print("GYMPLUS WALK %s" % ("ok" if fails == 0 else "%d FAILED" % fails))
