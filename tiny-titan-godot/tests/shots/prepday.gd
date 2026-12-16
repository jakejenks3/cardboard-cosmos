extends RefCounted
## Prep a day ahead (PrepView, game/prep.gd; run with "year" data, also --fingers): Coming up's "Prep tomorrow"
## opens the prep: a card a lift, a way picked, a record to beat put in the first set, a lift added from the
## same muscles, two lifts linked as a superset, saved. Tomorrow's plan is the prep; on that day the Log tab
## starts the workout from it (its ways, sets and superset), and its add-exercise card offers the same muscles'
## lifts as keys. Also (2026-11-28) a NEW lift typed in: the line saying what Add puts in, the Add key staying put,
## the same lift not added twice, Done on the keyboard, and the new lift in the day's plan and the workout.
## Prints CHECK lines.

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


func _one(meta: String, value = null, root = null):
	for n in _all(meta, root):
		if value == null or str(n.get_meta(meta)) == str(value):
			return n
	return null


## The LineEdit with this field key under `root`.
func _box_in(root, key: String):
	for n in ShotHelper.walk(root):
		if n is LineEdit and n.has_meta(LogWidgets.FKEY) and str(n.get_meta(LogWidgets.FKEY)) == key and n.is_visible_in_tree():
			return n
	return null


func _sheet():
	var top = null
	for c in Kit.overlay_root.get_children():
		if c is Sheet and not c._closing and not c.is_queued_for_deletion():
			top = c
	return top


func _press(b) -> void:
	if b == null:
		return
	ShotHelper.reveal(b)
	await ShotHelper.wait(tree, 0.3)
	if b is BaseButton:
		b.pressed.emit()
	await ShotHelper.wait(tree, 0.6)


func _dismiss_reels() -> void:
	for k in range(6):
		var b = null
		for i in range(20):
			await ShotHelper.wait(tree, 0.3)
			b = ShotHelper.find_button(main, "Continue")
			if b != null and not b.disabled:
				break
		if b == null:
			return
		ShotHelper.press(b)
		await ShotHelper.wait(tree, 0.4)


func run(p_main: Node, p_tree: SceneTree) -> void:
	main = p_main
	tree = p_tree
	await ShotHelper.wait(tree, 1.0)
	App.update_settings({"split": "pull_push_legs"})
	var tomorrow = Dates.add_days(App.today, 1)
	App.go("home")
	await ShotHelper.wait(tree, 1.0)
	var key = _one("prep_tomorrow")
	check(key != null and not bool(key.get_meta("prep_tomorrow")), "Coming up has a Prep tomorrow key")
	if key != null:
		ShotHelper.reveal(key)
		await ShotHelper.wait(tree, 0.4)
	await ShotHelper.snap(tree, "prepday_1_coming_up")
	await _press(key)
	var sh = _sheet()
	check(sh != null and str(sh.get_meta("prep_sheet", "")) == tomorrow, "it opens tomorrow's prep")
	var cards = _all("prep_lift", sh)
	# (some weekdays the demo's plan for tomorrow has one lift only: a lift of the same muscles is added then)
	# (2026-12-15: the demo log has no leg day of its own, so a leg day tomorrow can have nothing to copy: two are added)
	for k in range(2):
		if cards.size() >= 2:
			break
		var sug0 = _one("prep_suggest", null, sh)
		if sug0 != null:
			await _press(sug0)
			sh = _sheet()
			cards = _all("prep_lift", sh)
	check(cards.size() >= 2, "a card a lift of tomorrow's plan, two or more (%d)" % cards.size())
	await ShotHelper.snap(tree, "prepday_2_sheet")
	if cards.size() < 2:
		print("PREPDAY %d FAILED" % fails)
		return

	# A record to beat into the first set of a lift that has one (before any way is switched: a way never done
	# has no records).
	var rec = null
	var rec_i = -1
	for i in range(cards.size()):
		var r = _one("prep_record", null, cards[i])
		if r != null:
			rec = r
			rec_i = i
			break
	check((rec != null) == Slim.GOALS, "a lift shows its records to beat only while goals are on the screens (Slim)")
	if rec != null:
		await _press(rec)
		var s0 = PrepView._lifts[rec_i].sets[-1]
		check(int(s0.reps) > 0 and bool(s0.get("goal", false)), "a tap makes it the goal: its last set (%s reps, %s)" % [str(s0.reps), str(s0.w)])
	sh = _sheet()
	cards = _all("prep_lift", sh)

	# Another way for the first lift: its dial key (2026-12-15: the three wheels, LiftDial; the WAY chips are gone).
	var first_name = str(cards[0].get_meta("prep_lift"))
	var dk = _one("prep_dial", null, cards[0])
	check(dk != null, "the first lift has its dial key (%s)" % first_name)
	if dk != null:
		await _press(dk)
		var dsh = _sheet()
		var eq = null
		for n in ShotHelper.walk(dsh):
			if n is Roller and str(n.id) == "equip":
				eq = n
		check(eq != null, "it opens the wheels")
		if eq != null:
			eq._step_to(eq.index + 1 if eq.index + 1 < eq.items.size() - 1 else eq.index - 1)
			await ShotHelper.wait(tree, 0.4)
			var way = LiftDial.current()
			await _press(_one("dial_use", null, dsh))
			sh = _sheet()
			cards = _all("prep_lift", sh)
			check(way != first_name and str(cards[0].get_meta("prep_lift")) == way and PrepView._lifts[0].name == way, "a turn of the equipment wheel makes it that way: %s" % way)
			first_name = way

	# A lift of the same muscles.
	sh = _sheet()
	var sug = _one("prep_suggest", null, sh)
	var area = _one("prep_area", null, sh)
	var before_n = PrepView._lifts.size()
	check(sug != null and area != null, "Add a lift offers the same muscles' lifts (%s)" % (str(area.get_meta("prep_area")) if area != null else "none"))
	if sug != null:
		var added = str(sug.get_meta("prep_suggest"))
		await _press(sug)
		check(PrepView._lifts.size() == before_n + 1 and PrepView._lifts[before_n].name == added, "a tap adds it: %s" % added)

	# A new lift typed in (2026-11-28, the user: "when I type in a new lift there's no way to actually add it").
	await ShotHelper.wait(tree, 0.5)
	sh = _sheet()
	var sbox = _box_in(sh, "prep_search")
	var addk0 = _one("prep_add_typed", null, sh)
	check(sbox != null and addk0 != null and addk0.disabled, "the add card has a search box and an Add key (off while nothing is typed)")
	if sbox != null:
		ShotHelper.type_into(sbox, "banded march")
		await ShotHelper.frames(tree, 4)
		sh = _sheet()
		var note = _one("prep_new", null, sh)
		var addk = _one("prep_add_typed", null, sh)
		check(note != null and str(note.get_meta("prep_new")) == "March - Band" and str(note.text).contains("March, variation Band"), "typed, it says what Add puts in: %s" % (str(note.text) if note != null else "nothing"))
		check(addk != null and not addk.disabled, "the Add key is on")
		ShotHelper.reveal(sbox)
		await ShotHelper.wait(tree, 0.4)
		await ShotHelper.snap(tree, "prepday_3a_typed")
		var n1 = PrepView._lifts.size()
		var y0 = addk.global_position.y if addk != null else 0.0
		if addk != null:
			addk.pressed.emit()
		await ShotHelper.wait(tree, 0.7)
		check(PrepView._lifts.size() == n1 + 1 and str(PrepView._lifts[n1].name) == "March - Band", "Add puts it in the prep: %s" % (str(PrepView._lifts[-1].name) if not PrepView._lifts.is_empty() else "nothing"))
		var pcards = _all("prep_lift", _sheet())
		check(not pcards.is_empty() and str(pcards[-1].get_meta("prep_lift")) == "March - Band", "with a card of its own")
		var addk2 = _one("prep_add_typed", null, _sheet())
		check(addk2 != null and absf(addk2.global_position.y - y0) < 2.0 and addk2.disabled, "the Add key stays where it was (moved %d px), off again with the box empty" % (int(addk2.global_position.y - y0) if addk2 != null else -1))
		var addn = _one("prep_added", "March - Band", _sheet())
		check(addn != null and str(addn.text).contains("Added March (Band) above"), "the line under the box says what went in above (%s)" % (str(addn.text) if addn != null else "nothing"))
		# The same lift again, written another way, with Done on the keyboard: not twice.
		sbox = _box_in(_sheet(), "prep_search")
		ShotHelper.type_into(sbox, "march - banded")
		await ShotHelper.frames(tree, 4)
		var note2 = _one("prep_new", null, _sheet())
		check(note2 != null and str(note2.text).contains("already"), "the same lift again: it says it is in the prep already (%s)" % (str(note2.text) if note2 != null else "nothing"))
		sbox.text_submitted.emit(sbox.text)
		await ShotHelper.wait(tree, 0.6)
		check(PrepView._lifts.size() == n1 + 1, "and Done does not add it twice")
		# Done on the keyboard adds a new one too.
		sbox = _box_in(_sheet(), "prep_search")
		ShotHelper.type_into(sbox, "")
		ShotHelper.type_into(sbox, "single arm landmine twist")
		await ShotHelper.frames(tree, 4)
		var note3 = _one("prep_new", null, _sheet())
		var want = str(note3.get_meta("prep_new")) if note3 != null else ""
		check(want != "", "another new lift: %s" % (str(note3.text) if note3 != null else "no line"))
		sbox.text_submitted.emit(sbox.text)
		await ShotHelper.wait(tree, 0.7)
		check(PrepView._lifts.size() == n1 + 2 and str(PrepView._lifts[n1 + 1].name) == want, "Done on the keyboard adds it: %s" % (str(PrepView._lifts[-1].name) if not PrepView._lifts.is_empty() else "nothing"))
		var sbox2 = _box_in(_sheet(), "prep_search")
		check(sbox2 != null and sbox2.text == "", "and the box is empty again")
		# "+ Set" twice on the last card: the key stays where it is (2026-11-28: the second tap landed on the new
		# set's minus key), and a set's cross tapped twice at once takes one set out, not two.
		var last_name = str(PrepView._lifts[-1].name)
		var plus = _one("prep_add_set", last_name, _sheet())
		check(plus != null, "the last card has a + Set key")
		if plus != null:
			ShotHelper.reveal(plus)
			await ShotHelper.wait(tree, 0.4)
			var n_sets = (PrepView._lifts[-1].sets as Array).size()
			var py = plus.global_position.y
			plus.pressed.emit()
			await ShotHelper.wait(tree, 0.5)
			var plus2 = _one("prep_add_set", last_name, _sheet())
			check(plus2 != null and absf(plus2.global_position.y - py) < 2.0, "+ Set stays under the finger (moved %d px)" % (int(plus2.global_position.y - py) if plus2 != null else -1))
			if plus2 != null:
				plus2.pressed.emit()
				await ShotHelper.wait(tree, 0.5)
			var plus3 = _one("prep_add_set", last_name, _sheet())
			check((PrepView._lifts[-1].sets as Array).size() == n_sets + 2 and plus3 != null and absf(plus3.global_position.y - py) < 2.0, "and a second tap adds another set (%d sets), the key still there" % (PrepView._lifts[-1].sets as Array).size())
			var crosses = []
			for n in ShotHelper.walk(_all("prep_lift", _sheet())[-1]):
				if n is BaseButton and str(n.tooltip_text).contains("take set"):
					crosses.append(n)
			if not crosses.is_empty():
				var cx = crosses[-1]
				cx.pressed.emit()
				await ShotHelper.frames(tree, 3)
				for n in ShotHelper.walk(_all("prep_lift", _sheet())[-1]):
					if n is BaseButton and str(n.tooltip_text).contains("take set"):
						cx = n
				cx.pressed.emit()
				await ShotHelper.wait(tree, 0.5)
				check((PrepView._lifts[-1].sets as Array).size() == n_sets + 1, "a set's cross tapped twice at once takes one set out (%d sets)" % (PrepView._lifts[-1].sets as Array).size())

	# The first two as a superset.
	sh = _sheet()
	var ss = _one("prep_ss", null, _all("prep_lift", sh)[0])
	await _press(ss)
	check(PrepView._linked(0), "Superset with next links the first two")
	sh = _sheet()
	check(_one("prep_superset_line", 0, sh) != null, "and says so between them")
	await ShotHelper.snap(tree, "prepday_3_edited")
	var prepped_names = PrepView._lifts.map(func(x): return str(x.name))
	await _press(_one("prep_save", null, sh))
	await ShotHelper.wait(tree, 0.8)
	var prep = Prep.of(App.settings(), tomorrow)
	check(prep != null and Prep.lifts_of(prep).map(func(x): return str(x.name)) == prepped_names, "Save stores it for tomorrow (%d lifts)" % (Prep.lifts_of(prep).size() if prep != null else 0))
	App.go("home")
	await ShotHelper.wait(tree, 1.0)
	var key2 = _one("prep_tomorrow")
	check(key2 != null and bool(key2.get_meta("prep_tomorrow")), "Coming up says tomorrow is prepped")

	# Tomorrow: the plan is the prep, and the Log tab starts from it.
	var real_today = App.today
	App.today = tomorrow
	App._recompute()
	App.changed.emit()
	await ShotHelper.wait(tree, 1.0)
	var plan = App.plan()
	check(bool(plan.get("prepped", false)) and plan.lifts.map(func(l): return str(l.name)) == prepped_names, "on the day, its plan is the prep")
	App.go("home")
	await ShotHelper.wait(tree, 1.0)
	check(ShotHelper.all_text(main).contains("YOUR PREP"), "the Today card shows the prepped sets as the aim")
	await ShotHelper.snap(tree, "prepday_4_today")
	App.draft_store("lift", null)
	App.pending_workout = TodayView.workout_names(App.plan())
	App.open_log("lift")
	await ShotHelper.wait(tree, 1.5)
	var f = main._screen._form if main._screen != null and main._screen.get("_form") != null else null
	check(f != null and f.lift.exercises.size() >= 2, "Start workout opens it")
	if f != null:
		var ex_names = f.lift.exercises.map(func(e): return str(e.name))
		check(ex_names.slice(0, 2) == prepped_names.slice(0, 2), "with the prepped lifts in order (%s)" % str(ex_names))
		check(ex_names.has("March - Band"), "the new lift typed into the prep is in the workout too")
		var p0 = Prep.lifts_of(prep)[0]
		check(str(f.lift.exercises[0].sets[0].reps) == str(int(p0.sets[0].reps)), "with the prepped sets")
		check(f.lift.linked_next(0), "and the superset")
		var area_cap = _one("area_caption")
		var area_keys = _all("area_lift")
		check(area_cap != null and not area_keys.is_empty(), "the Log tab's Add exercise offers the same muscles' lifts as keys (%d)" % area_keys.size())
		if area_cap != null:
			ShotHelper.reveal(area_cap)
			await ShotHelper.wait(tree, 0.4)
		await ShotHelper.snap(tree, "prepday_5_log")
		if not area_keys.is_empty():
			var nm = str(area_keys[0].get_meta("area_lift"))
			var n0 = f.lift.exercises.size()
			await _press(area_keys[0])
			await ShotHelper.wait(tree, 0.5)
			check(f.lift.exercises.size() == n0 + 1 and str(f.lift.exercises[n0].name) == nm, "a tap adds it, nothing typed: %s" % nm)
	App.draft_store("lift", null)
	App.today = real_today
	App._recompute()
	App.changed.emit()
	print("PREPDAY %s" % ("ok" if fails == 0 else "%d FAILED" % fails))
