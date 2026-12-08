extends RefCounted
## A lift's page (LiftPage, the one scroll that replaced the three views on 2026-11-30; run with the "year" data): a
## bench done today opens on TODAY VS LAST TIME (both sessions, the set table, the totals, next time) under the four
## record tiles; the chart's metrics and range; the reps at each weight; every day, ten then all; MORE with the ghost
## duel. A bodyweight lift: reps, no weights table. Then the phone note's review: each exercise has small history bars,
## and a tap opens its page on the note's sets against last time, the chart's last bar the note's. Prints CHECK lines.

var main: Node
var tree: SceneTree
var fails = 0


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


func _close_sheets() -> void:
	for c in Kit.overlay_root.get_children():
		if c is Sheet:
			c.close()
	await ShotHelper.wait(tree, 0.4)


func _count(kind, root = null) -> int:
	var n = 0
	var from = root if root != null else _sheet()
	if from == null:
		return 0
	for c in ShotHelper.walk(from):
		if is_instance_of(c, kind):
			n += 1
	return n


func _first(kind, root = null):
	var from = root if root != null else _sheet()
	if from == null:
		return null
	for c in ShotHelper.walk(from):
		if is_instance_of(c, kind):
			return c
	return null


func _find(meta: String, root = null, value = null):
	var from = root if root != null else _sheet()
	if from == null:
		return null
	for n in ShotHelper.walk(from):
		if n.has_meta(meta) and n is Control and n.is_visible_in_tree() and (value == null or str(n.get_meta(meta)) == str(value)):
			return n
	return null


func _all(meta: String, root = null) -> Array:
	var out = []
	var from = root if root != null else _sheet()
	if from == null:
		return out
	for n in ShotHelper.walk(from):
		if n.has_meta(meta) and n is Control and n.is_visible_in_tree():
			out.append(n)
	return out


func _show(c) -> void:
	var s = _sheet()
	if s != null and c != null:
		s._scroll.scroll_vertical += int(c.global_position.y - s._scroll.global_position.y - 8.0)
	await ShotHelper.frames(tree, 4)


## Press Continue on every results reel that is showing.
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


func run(m: Node, t: SceneTree) -> void:
	main = m
	tree = t
	App.update_settings({"weightUnit": "lb"})
	var lift = "Bench Press - Barbell"
	# The demo bench only goes up, 5 reps at a time: a lighter day yesterday and sets of 8 today.
	var yday = Dates.add_days(App.today, -1)
	App.commit_sessions([
		{"id": "pv1", "discipline": "lift", "date": yday, "createdAt": App.now_ms() - 3600000, "source": "manual",
			"exercises": [{"name": lift, "sets": [{"reps": 8, "weightKg": 60.0}, {"reps": 8, "weightKg": 60.0}, {"reps": 8, "weightKg": 60.0}]}]},
		{"id": "pv2", "discipline": "lift", "date": App.today, "createdAt": App.now_ms(), "source": "manual",
			"exercises": [{"name": lift, "sets": [{"reps": 8, "weightKg": 70.0}, {"reps": 8, "weightKg": 70.0}, {"reps": 7, "weightKg": 70.0}, {"reps": 6, "weightKg": 70.0}]}]},
	], "Workout logged!")
	await _dismiss_reels()
	var st = LiftLibrary.stats(App.sessions()).get(Xp.normalize_exercise(lift))
	check(st != null and int(st.count) > 20, "the year data has a long bench history (%d)" % (int(st.count) if st != null else 0))

	# --- Today against last time -------------------------------------------------------------
	JourneyLifts.open_named(lift)
	await ShotHelper.wait(tree, 0.7)
	var page = _sheet()
	var said = ShotHelper.all_text(page)
	check(page != null and _all("lift_record").size() == 4, "the page opens with its four record tiles")
	check(_find("lift_section", null, "today") != null and said.contains("TODAY VS LAST TIME") and said.contains("LAST TIME") and said.contains("THIS TIME") and said.contains("SET"), "done today: today against last time, both sessions and the set table")
	var pairs = LiftTrend.pairs(st.history[0].sets, st.history[1].sets)
	check(said.contains(LiftViews.set_text(pairs[0].cur, "lb")) and said.contains(LiftViews.set_text(pairs[0].prev, "lb")), "set 1 shows both numbers (%s / %s)" % [LiftViews.set_text(pairs[0].prev, "lb"), LiftViews.set_text(pairs[0].cur, "lb")])
	check(said.contains("Sets") and said.contains("Reps") and said.contains("Moved") and said.contains("NEXT TIME"), "the totals, and a target for next time")
	check(not said.contains("GHOST DUEL") and not said.contains("Best day"), "no ghost and no best-day switch up here: the records are the tiles")
	await ShotHelper.snap(tree, "progress_1_today")

	# --- The chart --------------------------------------------------------------------------
	var chart = _first(LiftBars)
	check(chart != null and chart.points.size() == LiftPage.CHART_LAST and str(chart.get_meta("lift_chart")) == "weight", "the chart: the heaviest set of the last %d days" % LiftPage.CHART_LAST)
	check(chart != null and chart.points.any(func(p): return bool(p.record)), "with new bests marked")
	await _show(_find("lift_section", null, "chart"))
	await ShotHelper.snap(tree, "progress_2_chart")
	var allk = _find("chart_range", null, "all")
	if allk != null:
		ShotHelper.press(allk)
		await ShotHelper.frames(tree, 5)
	chart = _first(LiftBars)
	var days = LiftTrend.by_day(st.history).size()
	check(chart != null and chart.points.size() == days, "All: every day (%d of %d)" % [chart.points.size() if chart != null else 0, days])
	var tk = _find("chart_metric", null, "volume")
	if tk != null:
		ShotHelper.press(tk)
		await ShotHelper.frames(tree, 5)
	chart = _first(LiftBars)
	check(chart != null and str(chart.get_meta("lift_chart")) == "volume" and chart.points.size() == days, "Tonnage keeps the range")
	if chart != null:
		chart.pick(chart.points.size() - 3)
		await ShotHelper.frames(tree, 3)
	var dl = _find("chart_day")
	check(dl != null and chart != null and str(dl.get_meta("chart_day")) == str(chart.points[chart.points.size() - 3].date), "a picked bar says its day under the chart")
	await ShotHelper.snap(tree, "progress_3_tonnage")
	LiftPage.chart_metric = ""
	LiftPage.chart_range = "last"

	# --- Reps at each weight, every day, more ---------------------------------------------------
	var wrows = _all("weight_row")
	var top_kg = 0.0
	for h in st.history:
		for one in h.sets:
			top_kg = maxf(top_kg, float(one.get("weightKg", 0)))
	check(wrows.size() >= 3 and str(wrows[0].get_meta("weight_row")) == Fmt.fmt_weight(top_kg, "lb"), "the reps at each weight, heaviest first (%s)" % (str(wrows[0].get_meta("weight_row")) if not wrows.is_empty() else "none"))
	var w70 = _find("weight_row", null, Fmt.fmt_weight(70.0, "lb"))
	check(w70 != null and int(_find("weight_best", w70).get_meta("weight_best")) == 8, "70 kg: best 8 reps")
	await _show(_find("lift_section", null, "weights"))
	await ShotHelper.snap(tree, "progress_4_weights")
	check(_all("day_row").size() == LiftPage.DAYS_SHOWN, "every day: ten at first")
	var more = _find("days_all")
	if more != null:
		ShotHelper.press(more)
		await ShotHelper.frames(tree, 6)
	check(_all("day_row").size() == int(st.count), "all %d days" % int(st.count))
	await _show(_find("lift_section", null, "days"))
	await ShotHelper.snap(tree, "progress_5_days")
	var mk = _find("lift_more")
	if mk != null:
		ShotHelper.press(mk)
		await ShotHelper.frames(tree, 6)
	said = ShotHelper.all_text(_sheet())
	var gh = LiftTrend.ghost(st.history, st.history[0])
	check(gh == null or (said.contains("GHOST DUEL") and (said.contains("beat your ghost") or said.contains("ghost is") or said.contains("Dead heat"))), "MORE: the ghost duel against about four weeks back (%s)" % ("none: nothing 3 to 6 weeks back" if gh == null else "%+d%%" % int(round(float(gh.pct)))))
	check(_count(LiftCalendar) == 1, "and the calendar")
	await _show(_find("lift_more"))
	await ShotHelper.snap(tree, "progress_6_more")
	LiftPage.more_open = false
	await _close_sheets()

	# A bodyweight lift: reps instead of weight.
	JourneyLifts.open_named("Pull-up")
	await ShotHelper.wait(tree, 0.7)
	check(_find("chart_metric", null, "best") != null and _find("chart_metric", null, "weight") == null and _find("lift_section", null, "weights") == null, "a bodyweight lift charts its best set, with no weights table")
	check(_find("lift_record", null, "reps") != null and _find("lift_record", null, "heaviest") == null, "and its records are reps")
	await ShotHelper.snap(tree, "progress_7_bodyweight")
	await _close_sheets()

	# --- The phone note's review ---------------------------------------------------------------
	var r = App.inbox.check_text("%s\nbench 3x5 @ 230\npull-up 12, 10, 9\nsquat 5, 5, 5 @ 250" % App.today)
	InboxSheet.open(r)
	await ShotHelper.wait(tree, 0.7)
	var review = _sheet()
	check(r.fresh.size() == 1 and _count(SparkBars, review) == 3, "each exercise in the review has its history bars (%d)" % _count(SparkBars, review))
	await ShotHelper.snap(tree, "progress_8_review")
	var row = null
	for n in ShotHelper.walk(review):
		if n is Card and n.tooltip_text == "Trends and history of %s" % lift:
			row = n
	check(row != null, "the bench row")
	if row != null:
		await ShotHelper.click(tree, row)
		await ShotHelper.wait(tree, 0.7)
	said = ShotHelper.all_text(_sheet())
	check(_sheet() != review and said.contains("IN YOUR NOTE VS LAST TIME") and said.contains("LAST TIME"), "a tap opens it on the note's sets against last time")
	var nc = _first(LiftBars)
	check(nc != null and bool(nc.points[nc.points.size() - 1].get("note", false)), "the note's sets are the chart's last bar")
	await ShotHelper.snap(tree, "progress_9_note")
	await _close_sheets()
	print("PROGRESS DONE, failures: %d" % fails)
