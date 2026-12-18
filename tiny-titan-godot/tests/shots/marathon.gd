extends RefCounted
## The Run tab and a race trained for by a plan (2026-12-18; year data, also with --fingers after it). A made-up
## plan of eight weeks laid around today: two weeks behind (one run a day late, one long run short), this week with a
## run still open and a long run today, five weeks to come with optional runs, the race at the end. The tab bar has
## five tabs with the Log key in the middle; the Run tab without a plan offers to bring one in; with the plan: the
## Hero tab's card, the Plan page (countdown, this week, the numbers, the long-run chart, the phases, a week's
## sheet, the goal time, the optional runs' switch, the advice), a planned run logged from its "Log it" key (the
## run form opens on its day with the distance in; a heart rate typed), the Watch page (numbers typed, a wrong one
## turned down, the change since), the Stats page, the day's plan carrying the run, and the plan taken off.
## Keys are pressed by their signal, so it also runs without a window. Prints CHECK lines.

const MI = 1609.344

var main: Node
var tree: SceneTree
var fails = 0
var today = ""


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
		for i in range(30):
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


func _section_ids() -> Array:
	var ids = []
	for n in ShotHelper.walk(main):
		if n.has_meta("section") and n is Control and n.is_visible_in_tree():
			ids.append(str(n.get_meta("section")))
	return ids


## A row's tap (a Card's own callable: a real click needs a window).
func _tap_row(c) -> void:
	if c != null and c is Card and c._tap.is_valid():
		c._tap.call()
	await ShotHelper.wait(tree, 0.6)


func _d(n: int) -> String:
	return Dates.add_days(today, n)


## The plan as a table, laid around today: week 3 began two days ago.
func _csv() -> String:
	var rows = ["week,phase,week_start,run1_date,run1_miles,run1_kind,run2_date,run2_miles,run2_kind,run2_optional,run3_date,run3_miles,run3_kind,cut_back_week,gym_sessions,notes"]
	rows.append("1,Base build,%s,%s,4,short,,,,,%s,10,long,no,5," % [_d(-16), _d(-16), _d(-11)])
	rows.append("2,Base build,%s,%s,4,short,,,,,%s,10,long,yes,4,\"Cut-back: shorter runs, and Sunday off\"" % [_d(-9), _d(-9), _d(-4)])
	rows.append("3,Base build,%s,%s,4,short,,,,,%s,11,long,no,5,First run past ten" % [_d(-2), _d(-2), today])
	rows.append("4,Marathon block,%s,%s,5,short,%s,3,easy,yes,%s,12,long,no,5," % [_d(5), _d(5), _d(8), _d(10)])
	rows.append("5,Marathon block,%s,%s,6,short,%s,3,easy,yes,%s,16,long,no,5,First 16" % [_d(12), _d(12), _d(15), _d(17)])
	rows.append("6,Marathon block,%s,%s,6,short,%s,4,easy,yes,%s,18,long,no,4,Peak week" % [_d(19), _d(19), _d(22), _d(24)])
	rows.append("7,Taper,%s,%s,4,short,,,,,%s,8,long,no,5," % [_d(26), _d(26), _d(31)])
	rows.append("8,Taper,%s,%s,3,short,,,,,%s,26.2,long,no,1,Race week" % [_d(33), _d(33), _d(39)])
	return "\n".join(PackedStringArray(rows)) + "\n"


func _run(back: int, miles: float, sec: int = 0, hr: int = 0) -> Dictionary:
	var s = {"discipline": "run", "date": _d(-back), "distanceM": miles * MI, "elevationM": 0.0}
	if sec > 0:
		s["durationSec"] = sec
	if hr > 0:
		s["avgHr"] = hr
	return App.build_session(s)


func _states(root = null) -> String:
	return ",".join(PackedStringArray(_all("race_run", root).map(func(r): return str(r.get_meta("race_run_state")))))


func run(p_main: Node, p_tree: SceneTree) -> void:
	main = p_main
	tree = p_tree
	await ShotHelper.wait(tree, 1.0)
	today = App.today
	# The demo's own runs of the last weeks out of the way (they would pair with the plan's runs), miles for words.
	var clean = App.saved.duplicate(true)
	clean.sessions = clean.sessions.filter(func(s): return str(s.discipline) != "run" or str(s.date) < _d(-20))
	App.replace_all(clean)
	App.update_settings({"distanceUnit": "mi", "weightUnit": "lb"})
	await ShotHelper.wait(tree, 0.4)

	# --- five tabs, the Log key in the middle -------------------------------------------------------------------
	var tabs = _all("tab")
	var ids = tabs.map(func(t): return str(t.get_meta("tab")))
	check(ids == ["home", "adventure", "log", "journey", "run"], "five tabs: Hero, Adventure, Log, Journey, Run (%s)" % ", ".join(PackedStringArray(ids)))
	if tabs.size() == 5:
		var mid = tabs[2].get_global_rect().get_center().x
		var bar = tabs[0].get_global_rect().position.x + (tabs[4].get_global_rect().end.x - tabs[0].get_global_rect().position.x) / 2.0
		check(absf(mid - bar) < 2.0, "the Log key is in the middle of the bar (%d of %d)" % [int(mid), int(bar)])

	# --- no plan yet --------------------------------------------------------------------------------------------
	App.go("run")
	await ShotHelper.wait(tree, 0.8)
	check(_find("race_import") != null and ShotHelper.all_text(main).contains("No race plan yet"), "the Run tab without a plan offers to bring one in")
	await ShotHelper.snap(tree, "marathon_0_empty")
	ShotHelper.press(_find("race_import"))
	await ShotHelper.wait(tree, 0.6)
	var ish = _sheet()
	check(ish != null and ish.has_meta("race_import_sheet") and _find("race_name_box", ish) != null and _find("race_import_pick", ish) != null, "its sheet asks for a name and a file")
	await ShotHelper.snap(tree, "marathon_0b_import")
	await _close_sheets()
	App.go("home")
	await ShotHelper.wait(tree, 0.6)
	check(not _section_ids().has("marathon"), "no card on the Hero tab without a plan")

	# --- the plan, and the runs logged so far -------------------------------------------------------------------
	var res = RacePlan.from_csv(_csv(), "Lakeside Marathon")
	check(bool(res.ok) and res.plan.weeks.size() == 8 and str(res.plan.date) == _d(39) and absf(float(res.plan.distanceM) - 42195.0) < 1.0, "the made-up plan reads: 8 weeks, the race in 39 days, a marathon")
	var plan = res.plan
	plan["guide"] = [{"title": "Easy means easy", "text": "Every run is easy unless the table says otherwise: you can speak in full sentences."}, {"title": "Fuel", "text": "On any run past 90 minutes take carbohydrate, starting 30 to 40 minutes in."}]
	App.set_race(plan)
	App.commit_sessions([_run(16, 4.0, 2580, 148), _run(11, 10.0, 6480, 152), _run(8, 4.0, 2560), _run(4, 7.5, 4900, 155)], "Runs")
	await _dismiss_reels()
	var st = App.race_status()
	check(st != null and int(st.now) == 2 and int(st.daysLeft) == 39 and int(st.runsDone) == 4 and int(st.runsDue) == 5, "the plan against the log: week 3 now, 39 days, 4 of 5 runs (%d/%d)" % [int(st.runsDone), int(st.runsDue)])
	var dp = App.plan()
	check(bool(dp.runToday) and dp.run != null and absf(float(dp.run.targetM) - 11.0 * MI) < 1.0 and bool(dp.run.get("plan", false)), "today's plan carries the long run of the plan (11 mi)")
	check(App.plan_on(_d(5)) != null and bool(App.plan_on(_d(5)).runToday) and not bool(App.plan_on(_d(3)).runToday), "and the days ahead: a run on its day (in 5 days), none on a day without one")

	# --- the Hero tab's card ------------------------------------------------------------------------------------
	App.go("home")
	await ShotHelper.wait(tree, 0.9)
	var hids = _section_ids()
	check(hids.size() > 1 and hids[0] == "workout" and hids[1] == "marathon", "the Hero tab: the race right under TODAY'S WORKOUT (%s)" % ", ".join(PackedStringArray(hids.slice(0, 4))))
	var card = _find("section", null, "marathon")
	check(card != null and _find("marathon_days", card) != null and int(_find("marathon_days", card).get_meta("marathon_days")) == 39 and ShotHelper.all_text(card).contains("Week 3 of 8"), "it says 39 days to go and week 3 of 8")
	check(card != null and _states(card) == "open,today" and _all("race_log", card).size() == 2, "this week's two runs: one still open, one today, each with a Log it key (%s)" % (_states(card) if card != null else ""))
	if card != null:
		ShotHelper.reveal(card)
		await ShotHelper.frames(tree, 4)
	await ShotHelper.snap(tree, "marathon_1_hero")

	# --- Run -> Plan --------------------------------------------------------------------------------------------
	App.go("run", "plan")
	await ShotHelper.wait(tree, 0.9)
	var pids = _section_ids()
	check(pids == ["race", "race_week", "race_numbers", "race_chart", "race_phase", "race_phase", "race_phase", "race_guide", "race_manage"], "the Plan page's sections in order (%s)" % ", ".join(PackedStringArray(pids)))
	check(_find("race_days") != null and int(_find("race_days").get_meta("race_days")) == 39 and _find("race_week_now") != null and int(_find("race_week_now").get_meta("race_week_now")) == 3, "the race: 39 days, week 3")
	check(_find("race_goal") != null and ShotHelper.all_text(_find("race_goal")).contains("Open for now"), "the goal time is open for now")
	check(_find("race_estimate") != null, "an estimate from the player's own runs, said to be one")
	var wk = _find("section", null, "race_week")
	check(wk != null and int(wk.get_meta("race_week_n")) == 3 and _states(wk) == "open,today" and ShotHelper.all_text(wk).contains("First run past ten"), "THIS WEEK: week 3, its two runs and its note")
	check(_find("race_tiles") != null and int(_find("race_tiles").get_meta("race_tiles")) == 4 and _find("race_next_long") != null and str(_find("race_next_long").get_meta("race_next_long")) == today, "the numbers so far as four tiles (the big long runs too), and the next long run")
	await ShotHelper.snap(tree, "marathon_2_plan")
	# The chart: eight bars, this week picked; another bar picked says its week.
	var ch = _find("plan_bars")
	var said = _find("race_chart_said")
	check(ch != null and int(ch.get_meta("plan_bars")) == 8 and said != null and str(said.text).begins_with("Week 3 "), "the long runs as eight bars, this week picked (%s)" % (str(said.text) if said != null else ""))
	if ch != null:
		ShotHelper.reveal(ch)
		await ShotHelper.frames(tree, 4)
		ch.pick(5)
		await ShotHelper.frames(tree, 3)
		check(str(said.text).begins_with("Week 6 ") and str(said.text).contains("18 mi planned"), "a tap on a bar says that week (%s)" % str(said.text))
		ch.pick(1)
		await ShotHelper.frames(tree, 3)
		check(str(said.text).contains("ran 7.5 mi"), "a week behind says what was run (%s)" % str(said.text))
		await ShotHelper.snap(tree, "marathon_3_chart")
	# The phases: the one going on is open, the others folded until asked.
	var phases = _all("race_phase")
	check(phases.size() == 3 and bool(phases[0].get_meta("race_phase_open")) and not bool(phases[1].get_meta("race_phase_open")) and _all("race_week_row").size() == 3, "three phases: Base build open with its three weeks, the others folded")
	var rows = _all("race_week_row")
	check(rows.size() == 3 and str(rows[0].get_meta("race_week_state")) == "done" and str(rows[1].get_meta("race_week_state")) == "part" and str(rows[2].get_meta("race_week_state")) == "now", "the weeks: done, in part, now")
	ShotHelper.press(_find("race_phase_toggle", null, "Marathon block"))
	await ShotHelper.wait(tree, 0.6)
	check(_all("race_week_row").size() == 6, "Show opens a phase: six week rows now")
	if _find("race_week_row", null, 5) != null:
		ShotHelper.reveal(_find("race_week_row", null, 5))
		await ShotHelper.frames(tree, 4)
	await ShotHelper.snap(tree, "marathon_4_phases")
	# A week's sheet.
	await _tap_row(_find("race_week_row", null, 2))
	var wsh = _sheet()
	check(wsh != null and int(wsh.get_meta("race_week_sheet", 0)) == 2 and _states(wsh) == "done,short" and ShotHelper.all_text(wsh).contains("Short of it: 7.5 mi") and ShotHelper.all_text(wsh).contains("Gym:"), "week 2's sheet: Monday's run a day late counts, the long run was short")
	check(wsh != null and _all("race_log", wsh).is_empty(), "nothing to log in a week whose runs are in")
	await ShotHelper.snap(tree, "marathon_5_week")
	await _close_sheets()
	# The goal time.
	ShotHelper.press(_find("race_goal_key"))
	await ShotHelper.wait(tree, 0.6)
	var gsh = _sheet()
	var gbox = _find("race_goal_box", gsh) if gsh != null else null
	check(gbox != null, "the goal's sheet has a box")
	if gbox != null:
		ShotHelper.type_into(gbox, "9")
		await ShotHelper.frames(tree, 2)
		ShotHelper.type_into(gbox, "430")
		await ShotHelper.frames(tree, 2)
		check(str(_find("race_goal_echo", gsh).text) == "4:30:00 · 10:18 /mi", "430 reads as 4:30:00, 10:18 a mile (%s)" % str(_find("race_goal_echo", gsh).text))
		await ShotHelper.snap(tree, "marathon_6_goal")
		ShotHelper.press(_find("race_goal_save", gsh))
		await ShotHelper.wait(tree, 0.8)
	check(int(App.race().get("goalSec", 0)) == 16200 and _find("race_goal") != null and ShotHelper.all_text(_find("race_goal")).contains("4:30:00"), "the goal is kept and shown")
	# The optional runs.
	var before_m = float(App.race_status().plannedM)
	var sw = _find("race_optional")
	check(sw != null and not bool(sw.get_meta("race_optional")), "the optional runs' switch is off")
	if sw != null:
		sw.pressed.emit()
		await ShotHelper.wait(tree, 0.7)
	check(RacePlan.optional_on(App.race()) and float(App.race_status().plannedM) > before_m + 9.0 * MI, "switched on, the three optional runs are in the plan's miles")
	if _find("race_optional") != null:
		_find("race_optional").pressed.emit()
		await ShotHelper.wait(tree, 0.7)
	check(not RacePlan.optional_on(App.race()), "and off again")
	# The plan's advice.
	ShotHelper.press(_find("race_guide_toggle"))
	await ShotHelper.wait(tree, 0.6)
	var gs = _find("section", null, "race_guide")
	check(gs != null and ShotHelper.all_text(gs).contains("Every run is easy") and ShotHelper.all_text(gs).contains("carbohydrate"), "the plan's own advice opens")
	if gs != null:
		ShotHelper.reveal(gs)
		await ShotHelper.frames(tree, 4)
	await ShotHelper.snap(tree, "marathon_7_guide")

	# --- a planned run logged from its key ----------------------------------------------------------------------
	var n_before = App.sessions().size()
	ShotHelper.press(_find("race_log", _find("section", null, "race_week"), today))
	await ShotHelper.wait(tree, 0.9)
	var form = _form()
	check(form != null and str(form.discipline) == "run" and str(form.date) == today and str(form.distance) == "11" and _find("planned_run_note") != null, "Log it opens the run form on today with 11 in the distance")
	check(_all("watch_box").size() == 2, "the run form has the watch's two boxes")
	if form != null:
		form.set_duration(7260)
		for b in _all("watch_box"):
			ShotHelper.type_into(b, "151" if str(b.get_meta("watch_box")) == "hr" else "168")
		await ShotHelper.wait(tree, 0.4)
		if _find("watch_card") != null:
			ShotHelper.reveal(_find("watch_card"))
			await ShotHelper.frames(tree, 4)
		await ShotHelper.snap(tree, "marathon_8_log_run")
		form.save()
		await _dismiss_reels()
	var newest = App.sessions().filter(func(s): return str(s.discipline) == "run" and str(s.date) == today)
	check(App.sessions().size() == n_before + 1 and newest.size() == 1 and int(newest[0].get("avgHr", 0)) == 151 and int(newest[0].get("cadence", 0)) == 168 and int(newest[0].durationSec) == 7260, "the run is saved with its time, heart rate and cadence")
	# The run still open, two days ago: its key opens the form on that day.
	App.go("run", "plan")
	await ShotHelper.wait(tree, 0.9)
	wk = _find("section", null, "race_week")
	check(wk != null and _states(wk) == "open,done" and ShotHelper.all_text(wk).contains("11:00 /mi") and ShotHelper.all_text(wk).contains("151 bpm"), "today's long run is ticked, with its pace and heart rate (%s)" % (_states(wk) if wk != null else ""))
	ShotHelper.press(_find("race_log", wk, _d(-2)))
	await ShotHelper.wait(tree, 0.9)
	form = _form()
	check(form != null and str(form.date) == _d(-2) and str(form.distance) == "4", "the open run's key opens the form two days back with 4 in")
	if form != null:
		form.save()
		await _dismiss_reels()
	App.go("run", "plan")
	await ShotHelper.wait(tree, 0.9)
	wk = _find("section", null, "race_week")
	check(wk != null and _states(wk) == "done,done" and _all("race_log", wk).is_empty() and int(App.race_status().runsDone) == 6, "both runs of the week are in: nothing left to log")
	await ShotHelper.snap(tree, "marathon_9_week_done")
	App.go("home")
	await ShotHelper.wait(tree, 0.8)
	card = _find("section", null, "marathon")
	check(card != null and _states(card) == "done,done" and _all("race_log", card).is_empty(), "the Hero card shows both ticked, with nothing left to log")

	# --- Run -> Watch -------------------------------------------------------------------------------------------
	App.go("run", "watch")
	await ShotHelper.wait(tree, 0.9)
	check(_all("watch_tile").size() == 4 and _all("watch_tile").all(func(t): return float(t.get_meta("watch_value")) == 0.0), "the Watch page: four numbers asked for, none typed yet")
	await ShotHelper.snap(tree, "marathon_10_watch_empty")
	ShotHelper.press(_find("watch_add"))
	await ShotHelper.wait(tree, 0.6)
	var wsheet = _sheet()
	check(wsheet != null and str(wsheet.get_meta("watch_form", "")) == today and _all("watch_box", wsheet).size() == WatchStats.FIELDS.size(), "the day's form has a box a number (%d)" % WatchStats.FIELDS.size())
	if wsheet != null:
		ShotHelper.type_into(_find("watch_box", wsheet, "vo2"), "500")
		ShotHelper.press(_find("watch_save", wsheet))
		await ShotHelper.wait(tree, 0.5)
		check(_sheet() == wsheet and App.watch().is_empty(), "a VO2 max of 500 is turned down, the sheet stays")
		ShotHelper.type_into(_find("watch_box", wsheet, "vo2"), "47")
		ShotHelper.type_into(_find("watch_box", wsheet, "marathonSec"), "4.40")
		ShotHelper.type_into(_find("watch_box", wsheet, "restHr"), "50")
		ShotHelper.type_into(_find("watch_box", wsheet, "ltPace"), "9.45")
		await ShotHelper.frames(tree, 3)
		await ShotHelper.snap(tree, "marathon_11_watch_form")
		ShotHelper.press(_find("watch_save", wsheet))
		await ShotHelper.wait(tree, 0.9)
	var w0 = WatchStats.on_day(App.watch(), today)
	check(w0 != null and float(w0.vo2) == 47.0 and float(w0.marathonSec) == 16800.0 and float(w0.restHr) == 50.0 and absf(float(w0.ltPace) - 585.0 / 1.609344) < 0.01, "today's numbers are kept: VO2 47, marathon 4:40:00, resting 50, threshold 9:45 a mile")
	# An earlier day's numbers (typed three weeks ago), so there is a change to say.
	App.set_watch(_d(-21), {"vo2": 45.0, "marathonSec": 17400.0, "restHr": 53.0})
	await ShotHelper.wait(tree, 0.8)
	var vt = _find("watch_tile", null, "vo2")
	check(vt != null and float(vt.get_meta("watch_value")) == 47.0 and ShotHelper.all_text(vt).contains("+2 since"), "the VO2 max tile: 47, +2 since three weeks ago")
	var mt = _find("watch_tile", null, "marathonSec")
	check(mt != null and ShotHelper.all_text(mt).contains("4:40:00") and ShotHelper.all_text(mt).contains("10:00 quicker"), "the marathon prediction: 4:40:00, ten minutes quicker")
	check(_all("watch_tile").size() == 5 and _all("watch_trend").size() == 3 and _all("watch_day").size() == 2, "five tiles (the threshold pace too), three numbers over time, two days typed")
	var drow = _find("watch_day", null, today)
	check(drow != null and ShotHelper.all_text(drow).contains("VO2 max 47") and ShotHelper.all_text(drow).contains("Resting HR 50 bpm"), "a typed day's row names its numbers plainly (%s)" % (ShotHelper.all_text(drow) if drow != null else ""))
	await ShotHelper.snap(tree, "marathon_12_watch")
	if _find("section", null, "watch_days") != null:
		ShotHelper.reveal(_find("section", null, "watch_days"))
		await ShotHelper.frames(tree, 4)
		await ShotHelper.snap(tree, "marathon_13_watch_days")
	# A day's row opens that day; an emptied box takes the number off.
	await _tap_row(_find("watch_day", null, _d(-21)))
	wsheet = _sheet()
	check(wsheet != null and str(wsheet.get_meta("watch_form", "")) == _d(-21) and str(_find("watch_box", wsheet, "marathonSec").text) == "4:50:00" and _find("watch_remove", wsheet) != null, "a typed day opens with its numbers in the boxes")
	if wsheet != null:
		ShotHelper.type_into(_find("watch_box", wsheet, "restHr"), "")
		ShotHelper.press(_find("watch_save", wsheet))
		await ShotHelper.wait(tree, 0.9)
	check(not WatchStats.on_day(App.watch(), _d(-21)).has("restHr") and WatchStats.on_day(App.watch(), _d(-21)).has("vo2"), "an emptied box takes that number off the day, the others stay")
	App.go("run", "plan")
	await ShotHelper.wait(tree, 0.8)
	check(_find("race_watch_says") != null and float(_find("race_watch_says").get_meta("race_watch_says")) == 16800.0, "the Plan page says what the watch predicts for the race")

	# --- Run -> Stats -------------------------------------------------------------------------------------------
	App.go("run", "stats")
	await ShotHelper.wait(tree, 0.9)
	var sids = _section_ids()
	check(sids.has("run_card") and sids.has("race_miles") and sids.has("run_recent"), "the Stats page: the running card, the miles a week, the latest runs (%s)" % ", ".join(PackedStringArray(sids)))
	var rrows = _all("run_row")
	check(rrows.size() >= 6 and ShotHelper.all_text(rrows[0]).contains("11 mi") and ShotHelper.all_text(rrows[0]).contains("2:01:00") and ShotHelper.all_text(rrows[0]).contains("151 bpm"), "the latest run first, with its numbers (%s)" % (ShotHelper.all_text(rrows[0]) if not rrows.is_empty() else ""))
	var ms = _find("race_miles_said")
	check(ms != null and str(ms.text).begins_with("Week 3 ") and str(ms.text).contains("15 of 15 mi"), "this week's miles against the plan (%s)" % (str(ms.text) if ms != null else ""))
	await ShotHelper.snap(tree, "marathon_14_stats")

	# --- Journey says where running went; Coming up names the run ----------------------------------------------
	App.go("journey", "stats")
	await ShotHelper.wait(tree, 0.9)
	check(_find("run_moved") != null and not _section_ids().has("run_card"), "Journey -> Stats leads to the Run tab instead of repeating the running card")

	# --- the plan taken off -------------------------------------------------------------------------------------
	App.go("run", "plan")
	await ShotHelper.wait(tree, 0.8)
	ShotHelper.press(_find("race_remove"))
	await ShotHelper.wait(tree, 0.6)
	ShotHelper.press(ShotHelper.find_button(Kit.overlay_root, "Take it off"))
	await ShotHelper.wait(tree, 0.9)
	check(not App.race_on() and App.race_status() == null and _find("race_import") != null and App.sessions().size() == n_before + 2, "the plan is off, the runs stay in the log")
	App.go("home")
	await ShotHelper.wait(tree, 0.7)
	check(not _section_ids().has("marathon") and not App.watch().is_empty(), "no card on the Hero tab; the watch's numbers stay")
	print("MARATHON done, fails=%d" % fails)
