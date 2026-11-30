extends RefCounted
## Editing a past day of a lift from its page (2026-11-30; year data, also --fingers): the user's case, a dumbbell
## shrug typed as both dumbbells together (105 lb) a week ago and per dumbbell (55 lb) today. The Compare view says
## the old day looks doubled, has "Edit <day>" and "Edit today"; the old day's key opens that workout in the Log
## tab; fixed to 52.5 lb and saved, the hint is gone; the Logbook has an Edit key on every day. Prints CHECK lines.

var main: Node
var tree: SceneTree
var fails = 0

const SHRUG = "Shrug - Dumbbell"


func check(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
	print("CHECK %s  %s" % ["ok  " if cond else "FAIL", what])


func _sheet():
	var top = null
	for c in Kit.overlay_root.get_children():
		if c is Sheet and not c._closing:
			top = c
	return top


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


func _open_page() -> void:
	JourneyLifts.open_named(SHRUG, {"view": "compare"})
	await ShotHelper.wait(tree, 0.8)


func run(m: Node, t: SceneTree) -> void:
	main = m
	tree = t
	App.update_settings({"weightUnit": "lb"})
	var wk = Dates.add_days(App.today, -7)
	var lb = func(x): return Fmt.unit_to_kg(float(x), "lb")
	App.commit_sessions([{"id": "shrug_old", "discipline": "lift", "date": wk, "createdAt": App.now_ms() - 7 * 86400000, "source": "manual",
		"exercises": [{"name": SHRUG, "sets": [{"reps": 12, "weightKg": lb.call(105)}, {"reps": 12, "weightKg": lb.call(105)}]}]}], "Workout logged!")
	await _dismiss_reels()
	App.commit_sessions([{"id": "shrug_now", "discipline": "lift", "date": App.today, "createdAt": App.now_ms(), "source": "manual",
		"exercises": [{"name": SHRUG, "sets": [{"reps": 12, "weightKg": lb.call(55)}, {"reps": 12, "weightKg": lb.call(55)}]}]}], "Workout logged!")
	await _dismiss_reels()
	check(Pairs.n(App.settings(), SHRUG) == 2, "a dumbbell shrug is typed per dumbbell")
	await _open_page()
	var sh = _sheet()
	check(sh != null, "the shrug's page is open")
	var hint = _one("lift_doubled", null, sh) if sh != null else null
	check(hint != null and str(hint.get_meta("lift_doubled")) == "shrug_old", "the week-old day reads as both dumbbells together, and says so")
	var keys = _all("lift_edit_day", sh) if sh != null else []
	check(keys.size() == 2 and keys.any(func(k): return str(k.get_meta("lift_edit_day")) == "shrug_old") and keys.any(func(k): return str(k.get_meta("lift_edit_day")) == "shrug_now"),
		"Edit keys for the day compared with and for today (%d)" % keys.size())
	if hint != null:
		ShotHelper.reveal(hint)
		await ShotHelper.frames(tree, 3)
	await ShotHelper.snap(tree, "editday_1_compare")
	var old_key = _one("lift_edit_day", "shrug_old", sh) if sh != null else null
	if old_key != null:
		ShotHelper.reveal(old_key)
		await ShotHelper.frames(tree, 3)
		await ShotHelper.click(tree, old_key)
		await ShotHelper.wait(tree, 1.0)
	var form = main._screen._form if main._screen != null and main._screen.get("_form") != null else null
	check(_sheet() == null and App.tab == "log" and form != null and form.editing != null and str(form.editing.id) == "shrug_old",
		"its Edit key opens that day's workout in the Log tab, every sheet closed")
	await ShotHelper.snap(tree, "editday_2_form")
	if form != null and form.editing != null:
		for s in form.lift.exercises[0].sets:
			s.weight = "52.5"
		form.lift._changed(true)
		await ShotHelper.wait(tree, 0.5)
		ShotHelper.press(ShotHelper.find_button(main, "Save changes"))
		await ShotHelper.wait(tree, 1.0)
		await _dismiss_reels()
	var fixed = App.session_by_id("shrug_old")
	check(fixed != null and absf(Fmt.kg_to_unit(float(fixed.exercises[0].sets[0].weightKg), "lb") - 52.5) < 0.05, "saved: the old day is 52.5 lb a dumbbell")
	await _open_page()
	sh = _sheet()
	check(sh != null and _one("lift_doubled", null, sh) == null and ShotHelper.all_text(sh).contains("52.5"), "and the page no longer says it looks doubled")
	# The Logbook: an Edit key on every day.
	var lb_key = null
	if sh != null:
		for n in ShotHelper.walk(sh):
			if n is Button and n.is_visible_in_tree() and str(n.text) == "Logbook":
				lb_key = n
	if lb_key != null:
		await ShotHelper.click(tree, lb_key)
		await ShotHelper.wait(tree, 0.6)
	var edits = _all("log_edit", _sheet()) if _sheet() != null else []
	check(edits.size() == 2, "the Logbook has an Edit key on each day (%d)" % edits.size())
	if not edits.is_empty():
		ShotHelper.reveal(edits[0])
		await ShotHelper.frames(tree, 3)
	await ShotHelper.snap(tree, "editday_3_logbook")
	if _sheet() != null:
		_sheet().close()
	await ShotHelper.wait(tree, 0.4)
	print("EDITDAY %s" % ("ok" if fails == 0 else "%d FAILED" % fails))
