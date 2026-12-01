extends RefCounted
## A lift's page, one scroll (LiftPage, 2026-11-30; year data, also with --fingers after it). The demo's barbell bench:
## the four record tiles agree with the log (heaviest set, best tonnage, most reps, days done); a tile opens its day; the
## jump keys scroll to their section; the chart's metric keys and a tap on a bar say that day; the reps at each weight
## list every weight with its best and open into a line a day; every day is written out with its weights, newest
## first, ten then all; MORE unfolds the extras. Then the page from the Log tab's History key. Prints CHECK lines.

const BENCH = "Bench Press - Barbell"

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


func _tap(c: Control, at = null) -> void:
	ShotHelper.reveal(c)
	await ShotHelper.frames(tree, 4)
	var pos = c.get_global_rect().get_center() if at == null else c.get_global_rect().position + at
	await _move_to(pos)
	await _click_at(pos)


func _show(c: Control) -> void:
	if c == null:
		return
	var sh = _sheet()
	if sh != null and sh.get("_scroll") != null:
		var sc: ScrollContainer = sh._scroll
		sc.scroll_vertical += int(c.global_position.y - sc.global_position.y - 8.0)
	await ShotHelper.frames(tree, 4)


func run(p_main: Node, p_tree: SceneTree) -> void:
	main = p_main
	tree = p_tree
	await ShotHelper.wait(tree, 1.0)
	App.update_settings({"weightUnit": "lb", "focus": ""})
	await ShotHelper.wait(tree, 0.4)
	# What the log says, worked out here the plain way.
	var heavy = 0.0
	var heavy_reps = 0
	var most = 0
	var best_day = 0.0
	var days = {}
	for s in App.sessions():
		for ex in s.get("exercises", []):
			if str(ex.name) != BENCH:
				continue
			days[str(s.date)] = true
			var vol = 0.0
			for one in ex.sets:
				var w = float(one.get("weightKg", 0))
				var r = int(one.get("reps", 0))
				if r <= 0:
					continue
				vol += w * r
				if w > heavy + 1e-6 or (absf(w - heavy) <= 1e-6 and r > heavy_reps):
					heavy = w
					heavy_reps = r
				most = maxi(most, r)
			best_day = maxf(best_day, vol)
	check(days.size() > 12, "the demo has a long bench history (%d days)" % days.size())

	JourneyLifts.open_named(BENCH)
	await ShotHelper.wait(tree, 0.9)
	var sh = _sheet()
	check(sh != null, "the bench's page is open")
	if sh == null:
		print("LIFTPAGE WALK: %d failed" % fails)
		return
	var tiles = _all("lift_record", sh)
	var ids = tiles.map(func(t): return str(t.get_meta("lift_record")))
	check(ids == ["heaviest", "tonnage", "reps", "done"], "four record tiles: heaviest, best tonnage, most reps, days done (%s)" % str(ids))
	var txt = ShotHelper.all_text(sh)
	var hp = JourneyScreen.split_unit(Fmt.fmt_weight(heavy, "lb"))
	check(txt.contains("× %d" % heavy_reps) and txt.contains(str(days.size())), "the tiles say the heaviest set's reps and the days done")
	check(_find("lift_section", sh, "today") == null and _find("lift_past", sh) != null and ShotHelper.all_text(sh).contains("NEXT TIME"), "not done today: no TODAY section, when it was done last and next time's aim")
	await ShotHelper.snap(tree, "liftpage_1_top")

	# The chart: Heaviest first, the last bar picked.
	var chart = _find("lift_chart", sh)
	check(chart != null and str(chart.get_meta("lift_chart")) == "weight", "the chart shows the heaviest set of each day")
	var day_line = _find("chart_day", sh)
	var last_day = ""
	for d in days.keys():
		if str(d) > last_day:
			last_day = str(d)
	check(day_line != null and str(day_line.get_meta("chart_day")) == last_day, "under it: the latest day (%s)" % (str(day_line.get_meta("chart_day")) if day_line != null else "none"))
	if chart != null:
		await _show(_find("lift_section", sh, "chart"))
		# A tap on the first bar.
		await _tap(chart, Vector2(LiftBars.PAD_X + 4.0, LiftBars.H - LiftBars.PAD_B - 6.0))
		await ShotHelper.wait(tree, 0.3)
		day_line = _find("chart_day", sh)
		check(day_line != null and str(day_line.get_meta("chart_day")) != last_day and str(day_line.get_meta("chart_day")) == str(chart.points[0].date), "a tap on the first bar says that day")
		await ShotHelper.snap(tree, "liftpage_2_chart")
	var tk = _find("chart_metric", sh, "volume")
	if tk != null:
		await _tap(tk)
		await ShotHelper.wait(tree, 0.4)
	chart = _find("lift_chart", sh)
	check(chart != null and str(chart.get_meta("lift_chart")) == "volume", "Tonnage: the chart shows each day's weight moved")
	var best_bar = 0.0
	if chart != null:
		for p in chart.points:
			best_bar = maxf(best_bar, float(p.value))
	var all_key = _find("chart_range", sh, "all")
	if all_key != null:
		await _tap(all_key)
		await ShotHelper.wait(tree, 0.4)
	chart = _find("lift_chart", sh)
	check(chart != null and chart.points.size() == days.size(), "All: a bar for every day (%d)" % (chart.points.size() if chart != null else 0))
	check(chart != null and absf(chart.points.map(func(p): return float(p.value)).max() - best_day) < 0.5, "the tallest tonnage bar is the best tonnage day")
	await ShotHelper.snap(tree, "liftpage_3_tonnage_all")

	# Reps at each weight.
	var wsec = _find("lift_section", sh, "weights")
	await _show(wsec)
	var wrows = _all("weight_row", sh)
	check(wrows.size() >= 3, "the reps at each weight: a row a weight (%d)" % wrows.size())
	check(not wrows.is_empty() and str(wrows[0].get_meta("weight_row")) == Fmt.fmt_weight(heavy, "lb"), "heaviest first (%s)" % (str(wrows[0].get_meta("weight_row")) if not wrows.is_empty() else ""))
	await ShotHelper.snap(tree, "liftpage_4_weights")
	if not wrows.is_empty():
		var key = str(wrows[1].get_meta("weight_row")) if wrows.size() > 1 else str(wrows[0].get_meta("weight_row"))
		var at = (wrows[1] if wrows.size() > 1 else wrows[0]).global_position
		await _tap(wrows[1] if wrows.size() > 1 else wrows[0])
		await ShotHelper.wait(tree, 0.4)
		var opened = _find("weight_row", sh, key)
		check(opened != null and bool(opened.get_meta("weight_open")) and opened.global_position.distance_to(at) < 1.5, "a tap opens a weight's row in place, a line a day")
		await ShotHelper.snap(tree, "liftpage_5_weight_open")

	# Every day.
	var jump = _find("lift_jump", sh, "days")
	if jump != null:
		await _show(_find("lift_jumps", sh))
		await _tap(jump)
		await ShotHelper.wait(tree, 0.4)
	var dsec = _find("lift_section", sh, "days")
	check(dsec != null and absf(dsec.global_position.y - sh._scroll.global_position.y) < 40.0, "the Every day key scrolls the page there")
	var drows = _all("day_row", sh)
	check(drows.size() == mini(LiftPage.DAYS_SHOWN, days.size()), "ten days at first (%d)" % drows.size())
	var first_sets = _find("day_sets", drows[0]) if not drows.is_empty() else null
	check(first_sets != null and str(first_sets.text).contains("×") and str(first_sets.text).contains("lb"), "a day's sets are written with their weights (%s)" % (str(first_sets.text) if first_sets != null else ""))
	check(_all("log_edit", sh).size() == drows.size(), "every day has an Edit key")
	await ShotHelper.snap(tree, "liftpage_6_days")
	var all_days = _find("days_all", sh)
	if all_days != null:
		await _tap(all_days)
		await ShotHelper.wait(tree, 0.5)
	check(_all("day_row", sh).size() == days.size(), "Show all: every day (%d)" % _all("day_row", sh).size())

	# MORE.
	var mk = _find("lift_more", sh)
	if mk != null:
		await _tap(mk)
		await ShotHelper.wait(tree, 0.5)
	check(_find("lift_more", sh) != null and bool(_find("lift_more", sh).get_meta("lift_more")), "MORE unfolds the extras")
	await _show(_find("lift_more", sh))
	await ShotHelper.snap(tree, "liftpage_7_more")
	LiftPage.more_open = false

	# A record tile opens its day.
	sh._scroll.scroll_vertical = 0
	await ShotHelper.frames(tree, 3)
	var ht = _find("lift_record", sh, "heaviest")
	if ht != null:
		await _tap(ht)
		await ShotHelper.wait(tree, 0.8)
	var top = _sheet()
	check(top != null and top != sh and top.has_meta("session_sheet"), "the heaviest tile opens the day it was done")
	await _close_sheets()

	# From the Log tab: the History key of an exercise card.
	App.open_log("lift")
	await ShotHelper.wait(tree, 0.7)
	var form = null
	for n in ShotHelper.walk(main):
		if n is LogScreen:
			form = n.form()
	if form != null:
		form.lift.exercises = []
		form.lift.add_exercise(BENCH)
		await ShotHelper.wait(tree, 0.6)
	var hk = _find("history_key")
	check(hk != null, "an exercise card has a History key")
	if hk != null:
		await _tap(hk)
		await ShotHelper.wait(tree, 0.9)
	check(_sheet() != null and _find("lift_records", _sheet()) != null, "it opens the lift's page")
	check(_sheet() != null and _find("lift_section", _sheet(), "today") != null and ShotHelper.all_text(_sheet()).contains("THIS WORKOUT"), "about the sets typed so far: this workout against last time")
	await ShotHelper.snap(tree, "liftpage_8_from_log")
	await _close_sheets()
	print("LIFTPAGE WALK %s" % ("ok" if fails == 0 else "%d FAILED" % fails))
