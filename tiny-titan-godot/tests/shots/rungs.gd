extends RefCounted
## Progress by reps (run with "new" data, also --fingers). A bench press done the way the game's own aims
## ask for (double progression): the same weight, a rep more each time, then a step heavier. Snaps every
## place that shows how a lift is going, and the reel of a workout that beat last time by one rep.
## Prints CHECK lines.

var main: Node
var tree: SceneTree
var fails = 0
const BENCH = "Bench Press - Barbell"
## [days ago, kg, reps of each set]
const PLAN = [
	[40, 60.0, [8, 8, 7]],
	[37, 60.0, [8, 8, 8]],
	[33, 60.0, [9, 8, 8]],
	[30, 60.0, [9, 9, 8]],
	[26, 60.0, [9, 9, 9]],
	[23, 60.0, [10, 9, 9]],
	[19, 60.0, [10, 10, 9]],
	[16, 60.0, [10, 10, 10]],
	[12, 62.5, [8, 8, 7]],
	[9, 62.5, [8, 8, 8]],
	[5, 62.5, [9, 8, 8]],
]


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


func _sheet():
	var top = null
	for c in Kit.overlay_root.get_children():
		if c is Sheet and not c._closing and not c.is_queued_for_deletion():
			top = c
	return top


func _close() -> void:
	for c in Kit.overlay_root.get_children():
		if c is Sheet and not c._closing:
			c.close()
	await ShotHelper.wait(tree, 0.5)


func _session(days_ago: int, kg: float, reps: Array) -> Dictionary:
	var sets = []
	for r in reps:
		sets.append({"reps": int(r), "weightKg": kg})
	return App.build_session({"discipline": "lift", "date": Dates.add_days(App.today, -days_ago), "durationSec": 3000,
		"exercises": [{"name": BENCH, "sets": sets}]})


func _dismiss_reels() -> void:
	for k in range(8):
		var b = null
		for i in range(30):
			await ShotHelper.wait(tree, 0.3)
			b = ShotHelper.find_button(main, "Continue")
			if b != null and not b.disabled:
				break
		if b == null:
			return
		ShotHelper.press(b)
		await ShotHelper.wait(tree, 0.4)


func _view(key: String) -> void:
	for n in ShotHelper.walk(_sheet()):
		var tip = {"compare": "This time against", "progress": "A chart over time", "logbook": "Every day you did it"}[key]
		if n is BaseButton and str(n.tooltip_text).begins_with(tip):
			n.pressed.emit()
			break
	await ShotHelper.wait(tree, 0.7)


func run(p_main: Node, p_tree: SceneTree) -> void:
	main = p_main
	tree = p_tree
	await ShotHelper.wait(tree, 1.0)
	# The history goes straight into the log (no reel for it).
	for p in PLAN:
		App.saved.sessions.append(_session(int(p[0]), float(p[1]), p[2]))
	App._commit()
	await ShotHelper.wait(tree, 0.8)

	# Today: 10 reps in a set at 62.5 kg, where 9 was the most: a rep record, and beat last time.
	App.commit_sessions([_session(0, 62.5, [10, 9, 8])], "Session logged!")
	var rep = null
	for k in range(40):
		rep = _one("reel_reprec")
		if rep != null:
			break
		await ShotHelper.wait(tree, 0.4)
	check(rep != null and ShotHelper.all_text(rep).contains("10 reps at 62.5"), "the reel has a REP RECORD card: 10 reps at 62.5 kg (%s)" % (ShotHelper.all_text(rep) if rep != null else "none"))
	var beat = null
	for k in range(40):
		beat = _one("reel_beat")
		if beat != null:
			break
		await ShotHelper.wait(tree, 0.4)
	check(beat != null and int(beat.get_meta("reel_beat")) == 1, "the reel has a Beat last time card")
	var up_row = _one("beat_row", "up", beat) if beat != null else null
	check(up_row != null and ShotHelper.all_text(up_row).to_upper().contains("+2 REPS AT 62.5"), "which says +2 reps at 62.5 kg (%s)" % (ShotHelper.all_text(up_row) if up_row != null else "none"))
	if beat != null:
		ShotHelper.reveal(beat)
		await ShotHelper.wait(tree, 0.4)
	await ShotHelper.snap(tree, "rungs_0_reel")
	await _dismiss_reels()

	JourneyLifts.open_named(BENCH)
	await ShotHelper.wait(tree, 1.0)
	await ShotHelper.snap(tree, "rungs_1_page")
	# (2026-11-30: the page is one scroll, LiftPage. Double progression shows as a rep more every day in EVERY DAY, the
	# total reps climbing in the chart, and the best at each weight.)
	var tr = _one("chart_metric", "reps", _sheet())
	if tr != null:
		ShotHelper.press(tr)
		await ShotHelper.frames(tree, 5)
	var chart = _one("lift_chart", null, _sheet())
	check(chart != null and str(chart.get_meta("lift_chart")) == "reps" and chart.points.size() == PLAN.size() + 1, "the chart of total reps, a bar a workout (%d)" % (chart.points.size() if chart != null else 0))
	var rows = _all("day_row", _sheet())
	var ups = 0
	for r in rows:
		var words = ShotHelper.all_text(r)
		if words.contains("+1 rep") or words.contains("+2 reps") or words.contains("PR"):
			ups += 1
	check(ups >= mini(rows.size(), PLAN.size()) - 1, "every day beat the one before it: %d of %d rows say so" % [ups, rows.size()])
	var w625 = _one("weight_row", Fmt.fmt_weight(62.5, "kg"), _sheet())
	var w60 = _one("weight_row", Fmt.fmt_weight(60.0, "kg"), _sheet())
	check(w625 != null and int(_one("weight_best", null, w625).get_meta("weight_best")) == 10 and ShotHelper.all_text(w625).contains("NEW"), "62.5 kg: best 10 reps, new today")
	check(w60 != null and int(_one("weight_best", null, w60).get_meta("weight_best")) == 10, "60 kg: best 10 reps")
	if chart != null:
		ShotHelper.reveal(chart)
		await ShotHelper.wait(tree, 0.4)
	await ShotHelper.snap(tree, "rungs_2_chart")
	if w625 != null:
		ShotHelper.reveal(w625)
		await ShotHelper.wait(tree, 0.4)
	await ShotHelper.snap(tree, "rungs_3_weights")
	LiftPage.chart_metric = ""
	await _close()

	var today = App.sessions().filter(func(x): return str(x.date) == App.today)
	if not today.is_empty():
		SessionView.open(today[0])
		await ShotHelper.wait(tree, 0.8)
		check(_one("session_beat_line", 1, _sheet()) != null, "a workout's sheet says it beat last time")
		await ShotHelper.snap(tree, "rungs_4_session")
		await _close()
	App.set_journey_tab("lifts")
	App.go("journey")
	await ShotHelper.wait(tree, 1.0)
	await ShotHelper.snap(tree, "rungs_5_lifts")
	App.set_journey_tab("history")
	App.go("journey")
	await ShotHelper.wait(tree, 1.0)
	# (the history shows six weeks at first: the oldest workout of the plan can be in the seventh)
	var older = _one("hist_more", null, main)
	if older != null:
		ShotHelper.press(older)
		await ShotHelper.wait(tree, 0.6)
	check(_all("session_beat").size() >= PLAN.size(), "every workout's row in the log has its beat tag (%d)" % _all("session_beat").size())
	check(not _all("session_rep_pr").is_empty(), "and rows with a rep record say REP PR (%d)" % _all("session_rep_pr").size())
	await ShotHelper.snap(tree, "rungs_6_history")
	print("RUNGS %s" % ("ok" if fails == 0 else "%d FAILED" % fails))
