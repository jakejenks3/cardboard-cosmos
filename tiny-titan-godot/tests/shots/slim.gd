extends RefCounted
## The app slimmed to training, and lifts picked on dials (2026-12-15; year data, also with --fingers after it).
## A made-up log of pull, push and leg days (a split), two made-up gyms (Home: a home cable; Y Club: LF cables and
## Hammer Strength machines). The Hero tab: TODAY'S WORKOUT first with the last pull day as the suggestion, BODY, no
## missions, challenges, boss or goals; the Adventure tab has Trophies and Games only. The Log tab: an exercise's title
## opens the three dials (variation, equipment, brand); a mouse drag turns a wheel, the wheel steps it, "Use this"
## renames the exercise; a movement found by the search opens the dials and adds what is picked. The prep sheet: a dial
## key a lift; a lift taken out of the suggestion is remembered, and taken out twice it is no longer suggested. The gyms
## sheet: brands for cables and machines. A session's variation tags coloured by equipment. Last, a finger drag turns
## a wheel without scrolling the sheet. Prints CHECK lines.

const GYMS = [
	{"id": "home", "name": "Home", "station": "Home", "gear": ["cable"]},
	{"id": "yc", "name": "Y Club", "station": "LF", "gear": ["cable", "machine"], "brands": {"cable": ["LF"], "machine": ["Hammer Strength"]}},
]
const PULL = ["Bent Over Row - Barbell", "Bicep Curl - Dumbbell", "Lat Pulldown - Single arm home", "Hammer Curl - Dumbbell", "Seated Row - Hammer Strength machine"]
const PUSH = ["Bench Press - Barbell", "Lateral Raise - Dumbbell", "Tricep Extension - Home cable"]
const LEGS = ["Squat - Barbell", "Calf Raise - Barbell"]

var main: Node
var tree: SceneTree
var fails = 0
var _finger = 0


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
	await ShotHelper.wait(tree, 0.6)


func _dismiss_reels() -> void:
	for k in range(8):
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


func _win(p: Vector2) -> Vector2:
	return main.get_viewport().get_final_transform() * p


func _mouse(pos: Vector2, button = null, rel: Vector2 = Vector2.ZERO, held: bool = false) -> void:
	var ev
	if button == null:
		ev = InputEventMouseMotion.new()
		ev.relative = rel
		ev.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	else:
		ev = InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = bool(button)
		ev.button_mask = MOUSE_BUTTON_MASK_LEFT if bool(button) else 0
	ev.position = pos
	ev.global_position = pos
	tree.root.push_input(ev)
	await tree.process_frame


func _wheel(c: Control, down: bool) -> void:
	var p = c.get_global_rect().get_center()
	await _mouse(p)
	for pressed in [true, false]:
		var ev = InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_WHEEL_DOWN if down else MOUSE_BUTTON_WHEEL_UP
		ev.pressed = pressed
		ev.position = p
		ev.global_position = p
		tree.root.push_input(ev)
		await tree.process_frame


func _tap(c: Control) -> void:
	ShotHelper.reveal(c)
	await ShotHelper.frames(tree, 4)
	var pos = c.get_global_rect().get_center()
	await _mouse(pos)
	await _mouse(pos, true)
	await _mouse(pos, false)
	await ShotHelper.wait(tree, 0.45)


## A slow mouse drag of `by` from the middle of `c`.
func _drag(c: Control, by: Vector2) -> void:
	var p = c.get_global_rect().get_center()
	await _mouse(p)
	await _mouse(p, true)
	var steps = 10
	for k in range(steps):
		var d = by / float(steps)
		p += d
		await _mouse(p, null, d, true)
		await ShotHelper.wait(tree, 0.03)
	await _mouse(p, false)


func _finger_drag(c: Control, by: Vector2) -> void:
	var p = c.get_global_rect().get_center()
	_finger += 1
	var d0 = InputEventScreenTouch.new()
	d0.index = _finger
	d0.pressed = true
	d0.position = _win(p)
	Input.parse_input_event(d0)
	await ShotHelper.wait(tree, 0.05)
	var steps = 10
	for k in range(steps):
		var d = by / float(steps)
		p += d
		var mv = InputEventScreenDrag.new()
		mv.index = _finger
		mv.position = _win(p)
		mv.relative = d
		Input.parse_input_event(mv)
		await ShotHelper.wait(tree, 0.03)
	var u = InputEventScreenTouch.new()
	u.index = _finger
	u.pressed = false
	u.position = _win(p)
	Input.parse_input_event(u)


## Step a roller to the word `want` with the mouse wheel.
func _roll_to(r: Roller, want: String) -> void:
	var at = r.items.find(want)
	if at < 0:
		return
	for k in range(30):
		if r.index == at:
			return
		await _wheel(r, at > r.index)
		await ShotHelper.frames(tree, 2)


func _day(name_list: Array, back: int) -> Dictionary:
	var exs = []
	for n in name_list:
		exs.append({"name": n, "sets": [{"reps": 10, "weightKg": Fmt.unit_to_kg(50, "lb")}, {"reps": 9, "weightKg": Fmt.unit_to_kg(50, "lb")}]})
	return App.build_session({"discipline": "lift", "date": Dates.add_days(App.today, -back), "exercises": exs})


## A visible key whose words are exactly `text`.
func _key(text: String) -> bool:
	for n in ShotHelper.walk(main):
		if n is Button and n.is_visible_in_tree() and n.text.strip_edges() == text:
			return true
	return false


func _section_ids() -> Array:
	var ids = []
	for n in ShotHelper.walk(main):
		if n.has_meta("section") and n is Control and n.is_visible_in_tree():
			ids.append(str(n.get_meta("section")))
	return ids


func run(p_main: Node, p_tree: SceneTree) -> void:
	main = p_main
	tree = p_tree
	await ShotHelper.wait(tree, 1.0)
	var clean = App.saved.duplicate(true)
	clean.sessions = []
	App.replace_all(clean)
	App.update_settings({"weightUnit": "lb", "focus": "upper", "split": "pull_push_legs", "guess": "recent",
		"gyms": GYMS.duplicate(true), "dayPick": {}, "dayCalls": {}, "preps": {}})
	await ShotHelper.wait(tree, 0.4)
	# Three rounds of pull, push, legs, the last leg day yesterday: today is a pull day.
	var days = []
	var kinds = [PULL, PUSH, LEGS]
	for k in range(9):
		var lifts = kinds[k % 3].duplicate()
		if k == 0:
			lifts = lifts.filter(func(n): return not n.begins_with("Hammer"))
		days.append(_day(lifts, 9 - k))
	App.commit_sessions(days, "Workouts")
	await _dismiss_reels()

	# --- the Hero tab ----------------------------------------------------------------------------------------------------
	App.go("home")
	await ShotHelper.wait(tree, 0.9)
	var ids = _section_ids()
	check(not ids.is_empty() and ids[0] == "workout", "TODAY'S WORKOUT is the first section (%s)" % ", ".join(PackedStringArray(ids)))
	check(ids.has("body_card"), "a BODY section")
	for gone in ["today", "missions", "weekly_boss", "goals", "lift_goals", "challenges"]:
		check(not ids.has(gone), "no %s section" % gone)
	var rows = _all("workout_lift")
	var names = rows.map(func(r): return str(r.get_meta("workout_lift")))
	check(rows.size() == PULL.size() and names[0] == PULL[0], "the suggestion is the last pull day, in its order (%s)" % ", ".join(PackedStringArray(names)))
	var why = _find("workout_why")
	check(why != null and str(why.get_meta("workout_why")).begins_with("Your last"), "it says where it comes from")
	check(_find("start_workout") != null and _find("prep_today") != null, "Prep today and Start workout")
	check(App.claimable_quests() == 0, "no mission dot on the tab bar")
	await ShotHelper.snap(tree, "slim_1_home")
	var bc = _find("section", null, "body_card")
	if bc != null:
		ShotHelper.reveal(bc)
		await ShotHelper.frames(tree, 4)
	await ShotHelper.snap(tree, "slim_2_body")

	# --- Adventure: trophies and games only ------------------------------------------------------------------------------
	App.go("adventure")
	await ShotHelper.wait(tree, 0.7)
	check(_key("Trophies") and _key("Games"), "Adventure has Trophies and Games")
	check(not _key("Boss") and not _key("Missions") and not _key("Campaign"), "and no Boss or Missions")

	# --- the Log tab: today's workout as one row (2026-12-16) -------------------------------------------------------------
	App.draft_store("lift", null)
	App.go("log")
	await ShotHelper.wait(tree, 0.7)
	check(_find("plan_picker") == null, "the Log tab's first page has no second copy of the plan")
	App.open_log("lift")
	await ShotHelper.wait(tree, 0.9)
	var allk = _find("plan_add_all")
	check(allk != null and _all("plan_pick").size() == PULL.size(), "the lift form: today's workout as one row, Add all and a key a lift (%d)" % _all("plan_pick").size())
	check(not ShotHelper.all_text(main).contains("HEAVY DAY") and not ShotHelper.all_text(main).contains("TRY SOMETHING NEW"), "no heavy or light day aims, no try something new")
	await ShotHelper.snap(tree, "slim_2b_log_today")
	if allk != null:
		await ShotHelper.click(tree, allk)
		await ShotHelper.wait(tree, 0.8)
	var f0 = _form()
	check(f0 != null and f0.lift.exercises.size() == PULL.size() and _find("plan_card") == null, "Add all puts the day's lifts in; the row goes (%d)" % (f0.lift.exercises.size() if f0 != null else -1))
	await ShotHelper.snap(tree, "slim_2c_log_added")
	App.draft_store("lift", null)

	# --- the Log tab: the dials --------------------------------------------------------------------------------------------
	App.open_log("lift")
	await ShotHelper.wait(tree, 0.8)
	var form = _form()
	check(form != null, "the lift form is open")
	if form == null:
		print("SLIM WALK: %d failed" % fails)
		return
	form.lift.exercises = []
	form.lift.add_exercise("Seated Row - Hammer Strength machine")
	await ShotHelper.wait(tree, 0.6)
	var title = _find("name_title")
	check(title != null, "the exercise has its title key")
	if title != null:
		await _tap(title)
		await ShotHelper.wait(tree, 0.6)
	var sh = _sheet()
	check(sh != null and sh.has_meta("lift_dial") and str(sh.get_meta("lift_dial")) == "Seated Row", "the title opens the dials for Seated Row")
	var eq: Roller = _find("roller", sh, "equip") if sh != null else null
	var br: Roller = _find("roller", sh, "brand") if sh != null else null
	var sty: Roller = _find("roller", sh, "style") if sh != null else null
	check(eq != null and br != null and sty != null, "three wheels: variation, equipment, brand")
	if eq == null or br == null:
		print("SLIM WALK: %d failed" % fails)
		return
	check(eq.value() == "Machine" and br.value() == "Hammer Strength", "on the way it is: Machine, Hammer Strength (%s, %s)" % [eq.value(), br.value()])
	await ShotHelper.snap(tree, "slim_3_dial")
	# a mouse drag turns the equipment wheel
	var was = eq.value()
	await _drag(eq, Vector2(0, eq.row_h() * 1.0))
	await ShotHelper.wait(tree, 1.2)
	check(eq.value() != was, "a drag turned the wheel (%s -> %s)" % [was, eq.value()])
	await _roll_to(eq, "Cable")
	await ShotHelper.wait(tree, 0.3)
	check(eq.value() == "Cable", "the wheel steps to Cable")
	check(br.value() != "", "a cable gets a brand, never none (%s)" % br.value())
	check(not br.dim and br.items.has("LF") and br.items.has("Home"), "the brand wheel lists cable brands (%s)" % ", ".join(PackedStringArray(br.items)))
	await _roll_to(br, "LF")
	await ShotHelper.wait(tree, 0.3)
	var res = _find("dial_result", sh)
	check(res != null and str(res.get_meta("dial_result")) == "Seated Row - LF", "it reads Seated Row - LF (%s)" % (str(res.get_meta("dial_result")) if res != null else "none"))
	await ShotHelper.snap(tree, "slim_4_dial_cable")
	await _roll_to(eq, "Dumbbell")
	await ShotHelper.wait(tree, 0.3)
	check(br.dim, "a dumbbell has no brand: the brand wheel is dimmed")
	await _roll_to(eq, "Cable")
	await _roll_to(br, "LF")
	await ShotHelper.wait(tree, 0.3)
	var use = _find("dial_use", sh)
	if use != null:
		await _tap(use)
		await ShotHelper.wait(tree, 0.6)
	check(form.lift.exercises.size() == 1 and str(form.lift.exercises[0].name) == "Seated Row - LF", "Use this renames the exercise (%s)" % str(form.lift.exercises[0].name))
	check(_sheet() == null, "and the dials close")

	# the search: a movement never done opens the dials
	var box = null
	for n in ShotHelper.walk(main):
		if n is LineEdit and n.has_meta("anchor_id") and str(n.get_meta("anchor_id")) == "log_search" and n.is_visible_in_tree():
			box = n
	check(box != null, "the search box")
	if box != null:
		box.text = "pullover"
		box.text_changed.emit("pullover")
		await ShotHelper.wait(tree, 0.5)
	var mc = _find("move_chip", null, "Pullover")
	check(mc != null, "the search has one key for the movement Pullover")
	if mc != null:
		await _tap(mc)
		await ShotHelper.wait(tree, 0.6)
	sh = _sheet()
	check(sh != null and str(sh.get_meta("lift_dial", "")) == "Pullover", "it opens the dials")
	await ShotHelper.snap(tree, "slim_5_search_dial")
	use = _find("dial_use", sh) if sh != null else null
	if use != null:
		await _tap(use)
		await ShotHelper.wait(tree, 0.7)
	check(form.lift.exercises.size() == 2 and str(form.lift.exercises[1].name).begins_with("Pullover"), "Add to workout adds it (%s)" % (str(form.lift.exercises[1].name) if form.lift.exercises.size() > 1 else "none"))
	check(_find("try_row") == null, "no TRY keys on the cards")
	await _close_sheets()
	App.draft_store("lift", null)
	App.go("home")
	await ShotHelper.wait(tree, 0.7)

	# --- the prep sheet ----------------------------------------------------------------------------------------------------
	PrepView.open(App.today)
	await ShotHelper.wait(tree, 0.9)
	sh = _sheet()
	var dials = _all("prep_dial", sh) if sh != null else []
	check(dials.size() == PULL.size(), "a dial key on every lift of the suggestion (%d)" % dials.size())
	check(_find("prep_record", sh) == null, "no records to beat")
	await ShotHelper.snap(tree, "slim_6_prep")
	var hi = -1
	for i in range(PrepView._lifts.size()):
		if str(PrepView._lifts[i].name).begins_with("Hammer Curl"):
			hi = i
	check(hi >= 0, "the hammer curl is suggested")
	if hi >= 0:
		PrepView._quiet_until = 0
		PrepView._remove(hi)
		await ShotHelper.wait(tree, 0.4)
		var back = _find("prep_usual_lift", _sheet())
		check(back != null and str(back.get_meta("prep_usual_lift")).begins_with("Hammer Curl"), "taken out, it is under YOUR PULL DAY LIFTS to put back")
		if back != null:
			ShotHelper.reveal(back)
			await ShotHelper.wait(tree, 0.4)
		await ShotHelper.snap(tree, "slim_6b_prep_usual")
		PrepView._save()
		await ShotHelper.wait(tree, 0.6)
	var drops = App.settings().get(PrepGuess.DROP_KEY, {})
	check(drops is Dictionary and (drops as Dictionary).size() == 1, "taking it out is remembered (%s)" % str(drops))
	App.set_prep(App.today, [])
	App.note_prep_drop("Hammer Curl - Dumbbell", Dates.add_days(App.today, -3))
	await ShotHelper.wait(tree, 0.5)
	var planned = App.plan().lifts.map(func(l): return str(l.name))
	check(not planned.any(func(n): return n.begins_with("Hammer Curl")), "taken out twice, it is no longer suggested (%s)" % ", ".join(PackedStringArray(planned)))
	await _close_sheets()

	# --- the gyms sheet: brands for cables and machines --------------------------------------------------------------------
	GymsView.open()
	await ShotHelper.wait(tree, 0.7)
	sh = _sheet()
	var yr = _find("gym_row", sh, "yc") if sh != null else null
	if yr != null:
		await _tap(yr)
		await ShotHelper.wait(tree, 0.6)
	sh = _sheet()
	var kinds_seen = {}
	for k in _all("gym_brand_kind", sh):
		kinds_seen[str(k.get_meta("gym_brand_kind"))] = true
	check(kinds_seen.has("cable") and kinds_seen.has("machine"), "the gym's form has brands for its cables and its machines")
	await ShotHelper.snap(tree, "slim_7_gym")
	await _close_sheets()

	# --- a session's tags in the colour of their equipment ----------------------------------------------------------------
	var last_pull = null
	for s in App.sessions():
		if (s.exercises as Array).any(func(e): return str(e.name) == PULL[0]):
			if last_pull == null or str(s.date) > str(last_pull.date):
				last_pull = s
	SessionView.open(last_pull)
	await ShotHelper.wait(tree, 0.8)
	var fams = {}
	for t in _all("equip_family", _sheet()):
		fams[str(t.get_meta("equip_family"))] = true
	check(fams.size() >= 3, "variation tags by equipment (%s)" % ", ".join(PackedStringArray(fams.keys())))
	await ShotHelper.snap(tree, "slim_8_session")
	await _close_sheets()

	# --- a finger turns a wheel, and the sheet stays ------------------------------------------------------------------------
	var ts = TouchScroll.new()
	main.add_child(ts)
	ts.only_fingers = true
	await ShotHelper.frames(tree, 2)
	LiftDial.open("Lateral Raise - Dumbbell", func(_n): pass, {})
	await ShotHelper.wait(tree, 0.8)
	sh = _sheet()
	eq = _find("roller", sh, "equip") if sh != null else null
	if eq != null:
		var before_scroll = sh._scroll.scroll_vertical
		var v0 = eq.value()
		await _finger_drag(eq, Vector2(0, -eq.row_h() * 1.0))
		await ShotHelper.wait(tree, 1.4)
		check(eq.value() != v0, "a finger drag turns the equipment wheel (%s -> %s)" % [v0, eq.value()])
		check(sh._scroll.scroll_vertical == before_scroll, "and the sheet did not scroll")
	await ShotHelper.snap(tree, "slim_9_finger")
	await _close_sheets()
	print("SLIM WALK: %d failed" % fails)
