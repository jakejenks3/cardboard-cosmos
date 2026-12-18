class_name MarathonView
extends RefCounted
## The race plan on screen (game/race_plan.gd; 2026-12-18, the user: "add a marathon training section... make the
## running section separate and a training thing for marathon in 2027 october 10th"). The Run tab's Plan and Stats
## pages (ui/screens/run_screen.gd) and a card on the Hero tab.
##
##   card()              the Hero tab's section (id "marathon"): the countdown, this week's runs, a link to the tab.
##   fill_plan(screen)   Run -> Plan: the race (section "race": countdown, plan bar, goal time), THIS WEEK (section
##                       "race_week": a row a run with its tick or a "Log it" key), the plan so far in tiles
##                       (section "race_numbers"), the long runs as a chart (section "race_chart"; a tap picks a
##                       week), then a section a phase (id "race_phase", meta `race_phase` = its name) with a row a
##                       week (meta `race_week_row` = the week's number; a tap opens the week's sheet), the plan's
##                       own advice (section "race_guide") and the keys to bring in or take off a plan.
##   fill_stats(screen)  Run -> Stats: the running card, the miles of each plan week, the latest runs.
##   open_week(n)        a week's sheet (meta `race_week_sheet` = n).
##   open_goal()         the goal time's sheet (meta `race_goal_sheet`; box `race_goal_box`, key `race_goal_save`).
##   open_import()       bring a plan in from a CSV file (meta `race_import_sheet`).
##
## A run's row (`_run_row`): meta `race_run` = its date, `race_run_state` = done | short | today | todo | open |
## missed | skipped; its key `race_log` = the date (App.log_planned_run: the run form opens on that day with the
## distance in). A done row opens the run's own sheet. Nothing here stores anything but the goal time and the
## optional-runs switch: a run is logged in the Log tab as before, and the plan finds it (RacePlan.status).

## The bar picked in the long-run chart (-1: this week's), kept while the game runs.
static var picked_week: int = -1
## The phases shown open ({name: bool}; a phase not in it is open when it is the one going on).
static var open_phases: Dictionary = {}
## The advice shown open.
static var guide_open: bool = false


static func _col() -> Color:
	return Pal.RUN


static func _day(date: String, with_weekday: bool = true) -> String:
	return Dates.format_date(date, {"weekday": "short", "month": "short", "day": "numeric"} if with_weekday else {"month": "short", "day": "numeric"})


static func _span(a: String, b: String) -> String:
	return "%s - %s" % [_day(a, false), _day(b, false)]


static func state_words(r: Dictionary, today: String, du: String) -> String:
	match str(r.state):
		"done":
			return RacePlan.done_words(r.done, du)
		"short":
			return "Short of it: " + RacePlan.done_words(r.done, du)
		"today":
			return "Today"
		"open":
			return "Still open this week"
		"missed":
			return "Missed"
		"skipped":
			return "Optional: skipped"
	var n = Dates.days_between(today, str(r.date))
	return "Tomorrow" if n == 1 else "In %d days" % n


static func state_color(state: String) -> Color:
	match state:
		"done":
			return Pal.GOOD_DARK
		"short", "open":
			return Pal.ACCENT2
		"missed":
			return Pal.DANGER
		"today":
			return Pal.TEXT
	return Pal.MUTED


## A planned run as a row: the tick, the day and what run it is, how it went or when it is, and at the end the
## distance planned or a "Log it" key (its day has come and it is not run yet).
static func _run_row(r: Dictionary, today: String, du: String, close_sheet = null) -> Control:
	var done = r.done != null
	var tap = Callable()
	if done and not (r.done.ids as Array).is_empty():
		var sid = str(r.done.ids[0])
		tap = func():
			var s = App.session_by_id(sid)
			if s != null:
				SessionView.open(s)
	var tint = Pal.GOOD if str(r.state) == "done" else (Pal.ACCENT if str(r.state) == "today" else null)
	var row = Kit.row(tap, null, tint, 8, 4)
	row.set_meta("race_run", str(r.date))
	row.set_meta("race_run_state", str(r.state))
	var h = Kit.hbox(8)
	var tb = Kit.tick_box(str(r.state) == "done", 24)
	tb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(Kit.vcenter(tb))
	var v = Kit.vbox(1)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var top = Kit.squeeze(6)
	top.add_child(Kit.soft_name(_day(str(r.date)), 14, Pal.TEXT, true, 150.0, 60.0))
	var kind = str(r.kind)
	top.add_child(Kit.vcenter(Kit.tag(RacePlan.kind_name(kind).to_upper(), Pal.ACCENT if kind == "race" else (_col() if kind == "long" else Pal.SECOND_DARK), true, 10)))
	if bool(r.get("optional", false)):
		top.add_child(Kit.vcenter(Kit.tag("OPTIONAL", Pal.MUTED, true, 10)))
	v.add_child(top)
	var sw = Kit.clip(state_words(r, today, du), 12, state_color(str(r.state)), str(r.state) != "todo")
	sw.set_meta("race_run_words", true)
	v.add_child(sw)
	h.add_child(v)
	# The end of the row: one slot of one width, the distance planned and under it the key or nothing.
	var end = Kit.vbox(2)
	end.custom_minimum_size = Vector2(78, 0)
	end.alignment = BoxContainer.ALIGNMENT_CENTER
	var pl = Kit.label(RacePlan.dist(float(r.m), du), 15, Pal.TEXT, true)
	pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pl.set_meta("race_run_planned", float(r.m))
	end.add_child(pl)
	if not done and str(r.date) <= today:
		var date = str(r.date)
		var m = float(r.m)
		var lk = Kit.button("Log it", "good", func():
			if close_sheet != null and is_instance_valid(close_sheet):
				close_sheet.close()
			App.log_planned_run(date, m), "sm")
		lk.set_meta("race_log", date)
		lk.tooltip_text = "Log the run of %s" % _day(date)
		end.add_child(lk)
	h.add_child(end)
	row.add(h)
	return row


# ---------------------------------------------------------------------------
# The Hero tab's card
# ---------------------------------------------------------------------------

static func card():
	if not App.race_on():
		return null
	var plan = App.race()
	var st = App.race_status()
	if bool(st.over):
		return null
	var du = App.distance_unit()
	var c = Kit.section("marathon", str(plan.get("name", "Race")).to_upper(), "run", _col(), Kit.link("Plan →", App.go.bind("run", "plan"), 13, _col().lightened(0.5)), Callable(), 6, 10)
	var head = Kit.hbox(8)
	var dl = Kit.label("%d day%s to go" % [int(st.daysLeft), "" if int(st.daysLeft) == 1 else "s"], 17, Pal.TEXT, true)
	dl.set_meta("marathon_days", int(st.daysLeft))
	head.add_child(dl)
	var w = st.weeks[int(st.now)] if int(st.now) >= 0 else null
	var where = Kit.clip(("%s · %s" % [week_words(int(w.n), _last_n(plan)), str(w.get("phase", ""))]) if w != null else ("Starts %s" % _day(RacePlan.first_day(plan))), 12, Pal.MUTED)
	where.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	where.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	where.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	head.add_child(where)
	c.add(head)
	var shown = w.runs if w != null else ([st.next] if st.next != null else [])
	for r in shown:
		c.add(_run_row(r, App.today, du))
	if w != null and float(w.plannedM) > 0.0:
		c.add(_miles_line(w, du))
	return c


static func _last_n(plan: Dictionary) -> int:
	var ws = plan.get("weeks", [])
	return int(ws[ws.size() - 1].n) if not ws.is_empty() else 0


## "Week 3 of 42"; a week numbered 0 or less is a lead-in before the plan proper ("Before week 1").
static func week_words(n: int, last: int) -> String:
	return ("Week %d of %d" % [n, last]) if n >= 1 else "Before week 1"


## "4.0 of 14 mi this week" with a bar.
static func _miles_line(w: Dictionary, du: String) -> Control:
	var v = Kit.vbox(3)
	var share = clampf(float(w.doneM) / maxf(1.0, float(w.plannedM)), 0.0, 1.0)
	var b = Kit.bar(share, Pal.GOOD if share >= RacePlan.DONE_SHARE else _col(), 8)
	v.add_child(b)
	var l = Kit.clip("%s of %s this week" % [Fmt.fmt_num(Fmt.m_to_unit(float(w.doneM), du), 1), RacePlan.dist(float(w.plannedM), du)], 12, Pal.MUTED, true)
	l.set_meta("race_week_miles", float(w.doneM))
	v.add_child(l)
	return v


# ---------------------------------------------------------------------------
# Run -> Plan
# ---------------------------------------------------------------------------

static func fill_plan(screen) -> void:
	if not App.race_on():
		screen.add_child(_no_plan(screen))
		return
	var plan = App.race()
	var st = App.race_status()
	var du = App.distance_unit()
	screen.add_child(_race_section(plan, st, du))
	screen.add_child(_week_section(plan, st, du))
	screen.add_child(_numbers_section(plan, st, du))
	screen.add_child(_chart_section(st, du, screen))
	for ph in st.phases:
		screen.add_child(_phase_section(ph, plan, st, du, screen))
	var guide = plan.get("guide", [])
	if guide is Array and not guide.is_empty():
		screen.add_child(_guide_section(guide, screen))
	screen.add_child(_manage_row(plan, screen))


static func _no_plan(screen) -> Control:
	var b = Kit.button("Bring in a plan", "primary", func(): open_import(screen), "md", "plus")
	b.set_meta("race_import", true)
	return Kit.empty("road", "No race plan yet", "Training for a race? Bring in its plan as a table (a CSV file with a row a week) and every planned run shows here with a tick once you log it.", b)


## The race: its day, the days to go, where the plan stands, the goal time.
static func _race_section(plan: Dictionary, st: Dictionary, du: String) -> Control:
	var date = str(plan.date)
	var right = Kit.tag(Dates.format_date(date, {"month": "short", "day": "numeric", "year": "numeric"}), _col(), true, 12)
	var c = Kit.section("race", str(plan.get("name", "Race")).to_upper(), "medal", _col(), right, Callable(), 8, 10)
	var h = Kit.hbox(12)
	var days = int(st.daysLeft)
	var big = Kit.vbox(0)
	var num = Kit.big_number(str(maxi(0, days)), Pal.TEXT, 110, 4)
	num.set_meta("race_days", days)
	big.add_child(num)
	big.add_child(Kit.label("DAY%s TO GO" % ("" if days == 1 else "S") if days >= 0 else "RACE DAY IS PAST", 10, Pal.MUTED, true))
	h.add_child(big)
	var v = Kit.vbox(3)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	var w = st.weeks[int(st.now)] if int(st.now) >= 0 else null
	var last_n = _last_n(plan)
	if w != null:
		var wl = Kit.clip(week_words(int(w.n), last_n), 16, Pal.TEXT, true)
		wl.set_meta("race_week_now", int(w.n))
		v.add_child(wl)
		if str(w.get("phase", "")) != "":
			v.add_child(Kit.clip(str(w.phase), 13, _col().darkened(0.25), true))
	elif not bool(st.started):
		v.add_child(Kit.clip("Starts %s" % _day(RacePlan.first_day(plan)), 15, Pal.TEXT, true))
	v.add_child(Kit.clip("%s · %s" % [Dates.format_date(date, {"weekday": "long"}), RacePlan.dist(float(plan.get("distanceM", 0.0)), du)], 12, Pal.MUTED))
	h.add_child(v)
	c.add(h)
	# The plan as a bar: the weeks gone by.
	# (a lead-in week numbered 0 is not one of the plan's weeks)
	var total = 0
	var gone = 0
	var kept = 0
	for x in st.weeks:
		if int(x.n) < 1:
			continue
		total += 1
		if str(x.end) < App.today:
			gone += 1
			if str(x.state) == "done":
				kept += 1
	var pb = Kit.bar(float(gone) / float(maxi(1, total)), _col(), 8)
	c.add(pb)
	c.add(Kit.clip("%d of %d weeks behind you%s" % [gone, total, (" · %d kept in full" % kept) if gone > 0 else ""], 11, Pal.MUTED))
	c.add(_goal_row(plan, du))
	for line in _estimates(plan, du):
		c.add(line)
	return c


static func _goal_row(plan: Dictionary, du: String) -> Control:
	var row = Kit.row(Callable(), null, null, 8, 4)
	row.set_meta("race_goal", int(plan.get("goalSec", 0)))
	var h = Kit.hbox(8)
	h.add_child(Kit.vcenter(Icons.rect("target", 16)))
	var v = Kit.vbox(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(Kit.label("GOAL TIME", 10, Pal.MUTED, true))
	var sec = int(plan.get("goalSec", 0))
	if sec > 0:
		var gl = Kit.clip("%s · %s" % [Fmt.fmt_duration(float(sec)), Fmt.fmt_pace(RacePlan.goal_pace(plan), du)], 16, Pal.TEXT, true)
		gl.set_meta("race_goal_words", true)
		v.add_child(gl)
	else:
		var gl = Kit.clip("Open for now", 15, Pal.TEXT, true)
		gl.set_meta("race_goal_words", true)
		v.add_child(gl)
	h.add_child(v)
	var k = Kit.button("Change" if sec > 0 else "Set", "secondary", MarathonView.open_goal, "sm")
	k.set_meta("race_goal_key", true)
	k.custom_minimum_size.x = 72
	h.add_child(Kit.vcenter(k))
	row.add(h)
	return row


## What the player's own runs and their watch say about the race time, each said to be what it is.
static func _estimates(plan: Dictionary, du: String) -> Array:
	var out = []
	var dist = float(plan.get("distanceM", 0.0))
	var p = RacePlan.predict(App.sessions(), App.today, dist)
	if p != null:
		var l = Kit.para("Your runs say about %s: an estimate from your %s on %s. It assumes more running a week than two or three runs, so read it as the quick end." % [
			Fmt.fmt_duration(roundf(float(p.sec) / 60.0) * 60.0), Fmt.fmt_distance(float(p.from.m), du), _day(str(p.from.date), false)], 11, Pal.MUTED)
		l.set_meta("race_estimate", float(p.sec))
		out.append(l)
	# The watch's own prediction, for a race of a distance it predicts.
	for f in WatchStats.FIELDS:
		if str(f.kind) == "time" and absf(float(f.m) - dist) < dist * 0.01:
			var ch = WatchStats.change(App.watch(), str(f.id))
			if ch != null:
				var wl = Kit.para("Your watch predicts %s (%s)." % [WatchStats.said(str(f.id), float(ch.now), du), _day(str(ch.date), false)], 11, Pal.MUTED)
				wl.set_meta("race_watch_says", float(ch.now))
				out.append(wl)
	return out


## THIS WEEK: its runs, its miles, its lifting sessions, its note. Before the plan begins: its first week.
static func _week_section(plan: Dictionary, st: Dictionary, du: String) -> Control:
	var w = st.weeks[int(st.now)] if int(st.now) >= 0 else null
	var title = "THIS WEEK"
	if w == null:
		# (before the first week or after the last: the next week to come, else the last one)
		for x in st.weeks:
			if str(x.start) > App.today:
				w = x
				title = "FIRST WEEK" if x == st.weeks[0] else "NEXT WEEK"
				break
		if w == null:
			w = st.weeks[(st.weeks as Array).size() - 1]
			title = "LAST WEEK"
	var right = Kit.tag("Cut-back", Pal.SECOND, true, 12) if bool(w.get("cutback", false)) else null
	var c = Kit.section("race_week", title, "calendar", _col(), right, Callable(), 6, 10)
	c.set_meta("race_week_n", int(w.n))
	c.add(Kit.sub_head("%s · %s" % [("WEEK %d" % int(w.n)) if int(w.n) >= 1 else "BEFORE WEEK 1", _span(str(w.start), str(w.end)).to_upper()], _col()))
	for r in w.runs:
		c.add(_run_row(r, App.today, du))
	if float(w.plannedM) > 0.0:
		c.add(_miles_line(w, du))
	var bits = []
	if float(w.extraM) > 0.0:
		bits.append("%s more run besides the plan" % Fmt.fmt_distance(float(w.extraM), du))
	if int(w.get("gym", 0)) > 0:
		bits.append("Gym: %d of %d sessions" % [int(w.gymDone), int(w.gym)])
	if not bits.is_empty():
		var gl = Kit.clip(" · ".join(PackedStringArray(bits)), 12, Pal.MUTED)
		gl.set_meta("race_week_gym", int(w.gymDone))
		c.add(gl)
	if str(w.get("note", "")) != "":
		var nl = Kit.para(str(w.note), 12, Pal.TEXT)
		nl.set_meta("race_week_note", true)
		c.add(nl)
	return c


## The plan so far in four numbers.
static func _numbers_section(plan: Dictionary, st: Dictionary, du: String) -> Control:
	var c = Kit.section("race_numbers", "SO FAR", "journey", _col(), null, Callable(), 8, 10)
	var runs = "%d/%d" % [int(st.runsDone), int(st.runsDue)]
	var miles = Fmt.fmt_num(Fmt.m_to_unit(float(st.doneM), du), 0)
	var longest = maxf(float(st.longestM), 0.0)
	var long_words = JourneyScreen.split_unit(Fmt.fmt_distance(longest, du))
	var tiles = [
		JourneyScreen.well_tile(runs, "runs done", _col(), 2, "Planned runs done, of the ones whose day has come"),
		JourneyScreen.well_tile(miles, "%s of %s" % [du, Fmt.fmt_num(Fmt.m_to_unit(float(st.plannedM), du), 0)], Pal.TEXT, 2, "Run since the plan began, of every mile it plans"),
		JourneyScreen.well_tile(str(long_words[0]), "%s longest" % str(long_words[1]), Pal.TEXT, 2, "Your longest run since the plan began"),
	]
	if int(st.big.of) > 0:
		tiles.append(JourneyScreen.well_tile("%d/%d" % [int(st.big.done), int(st.big.of)], "big long runs", Pal.TEXT, 2, "Long runs of %s and more: the ones that matter most" % RacePlan.dist(RacePlan.BIG_LONG_M + 49.5, du)))
	var g = JourneyScreen._tiles(tiles, 2)
	g.set_meta("race_tiles", tiles.size())
	c.add(g)
	if st.nextLong != null:
		var nl = st.nextLong
		var l = Kit.clip("Next long run: %s on %s" % [RacePlan.dist(float(nl.m), du), _day(str(nl.date))], 12, Pal.MUTED, true)
		l.set_meta("race_next_long", str(nl.date))
		c.add(l)
	return c


## The long runs of every week as bars; a tap picks a week and the line under the chart says it.
static func _chart_section(st: Dictionary, du: String, screen) -> Control:
	var c = Kit.section("race_chart", "LONG RUNS", "road", _col(), null, Callable(), 6, 10)
	var bars = RacePlan.long_bars(st)
	var now_n = int(st.weeks[int(st.now)].n) if int(st.now) >= 0 else -1
	var pick = -1
	for i in range(bars.size()):
		bars[i]["now"] = int(bars[i].n) == now_n
		if int(bars[i].n) == picked_week or (picked_week < 0 and pick < 0 and (int(bars[i].n) == now_n or (now_n < 0 and str(bars[i].date) >= App.today))):
			pick = i
	if pick < 0:
		pick = 0
	var said = Kit.clip("", 12, Pal.TEXT, true)
	said.set_meta("race_chart_said", true)
	var say = func(i: int):
		var b = bars[i]
		var words = "Week %d · %s · %s planned" % [int(b.n), _day(str(b.date)), RacePlan.dist(float(b.m), du)]
		if float(b.done) > 0.0:
			words += " · ran %s" % Fmt.fmt_distance(float(b.done), du)
		elif str(b.state) == "missed":
			words += " · missed"
		said.text = words
	var ch = PlanBars.new()
	var fmt_m = func(m): return RacePlan.dist(float(m), du)
	var on_pick = func(i):
		MarathonView.picked_week = int(bars[i].n)
		say.call(i)
	ch.setup(bars, {"picked": pick, "fmt": fmt_m, "on_pick": on_pick})
	c.add(ch)
	say.call(pick)
	c.add(said)
	var key = Kit.hbox(10)
	for k in [["Planned", Pal.with_alpha(_col(), 0.4)], ["Run", Pal.GOOD], ["Short", Pal.ACCENT2], ["Race", Pal.ACCENT]]:
		var one = Kit.hbox(4)
		var sw = ColorRect.new()
		sw.color = k[1]
		sw.custom_minimum_size = Vector2(10, 10)
		sw.mouse_filter = Control.MOUSE_FILTER_IGNORE
		one.add_child(Kit.vcenter(sw))
		one.add_child(Kit.label(str(k[0]), 11, Pal.MUTED))
		key.add_child(one)
	c.add(key)
	return c


static func _phase_open(ph: Dictionary) -> bool:
	if open_phases.has(str(ph.name)):
		return bool(open_phases[str(ph.name)])
	return App.today >= str(ph.from) and App.today <= str(ph.to)


## A phase: its weeks as rows (folded unless it is the one going on).
static func _phase_section(ph: Dictionary, plan: Dictionary, st: Dictionary, du: String, screen) -> Control:
	var open = _phase_open(ph)
	var name = str(ph.name) if str(ph.name) != "" else "The plan"
	var toggle = func():
		MarathonView.open_phases[str(ph.name)] = not open
		Sfx.tap()
		screen.rebuild()
	var link = Kit.link("Hide" if open else "Show", toggle, 13, _col().lightened(0.5))
	link.set_meta("race_phase_toggle", name)
	link.tooltip_text = "Weeks of %s" % name
	var c = Kit.section("race_phase", name.to_upper(), "calendar", _col(), link, Callable(), 6, 10)
	c.set_meta("race_phase", name)
	c.set_meta("race_phase_open", open)
	var done = 0
	# (a lead-in week numbered 0 is listed with the phase, not counted as one of its weeks)
	var numbered = 0
	for w in st.weeks:
		if int(w.n) >= int(ph.first) and int(w.n) <= int(ph.last):
			if int(w.n) >= 1:
				numbered += 1
			if str(w.state) == "done":
				done += 1
	var long_words = ""
	if float(ph.longMax) > 0.0:
		long_words = " · long run %s" % (RacePlan.dist(float(ph.longMax), du) if absf(float(ph.longMax) - float(ph.longMin)) < 1.0 else "%s to %s" % [Fmt.fmt_num(Fmt.m_to_unit(float(ph.longMin), du), 0), RacePlan.dist(float(ph.longMax), du)])
	c.add(Kit.clip("%s · %d week%s%s" % [_span(str(ph.from), str(ph.to)), numbered, "" if numbered == 1 else "s", long_words], 12, Pal.MUTED, true))
	if not open:
		return c
	for w in st.weeks:
		if int(w.n) >= int(ph.first) and int(w.n) <= int(ph.last) and str(w.get("phase", "")) == str(ph.name):
			c.add(_week_row(w, du))
	return c


static func week_tag(w: Dictionary):
	match str(w.state):
		"done":
			return Kit.tag("DONE", Pal.GOOD, true, 10)
		"now":
			return Kit.tag("NOW", Pal.ACCENT, true, 10)
		"part":
			return Kit.tag("%d OF %d" % [int(w.have), int(w.need)], Pal.ACCENT2, true, 10)
		"missed":
			return Kit.tag("MISSED", Pal.DANGER, true, 10)
	return Kit.tag("CUT-BACK", Pal.SECOND, true, 10) if bool(w.get("cutback", false)) else null


## A week in a line: its number, its days, each run's distance, the week's miles, how it went.
static func _week_row(w: Dictionary, du: String) -> Control:
	var n = int(w.n)
	var row = Kit.row(MarathonView.open_week.bind(n), null, Pal.GOOD if str(w.state) == "done" else (Pal.ACCENT if str(w.state) == "now" else null), 8, 4)
	row.set_meta("race_week_row", n)
	row.set_meta("race_week_state", str(w.state))
	row.tooltip_text = ("Week %d" % n) if n >= 1 else "Before week 1"
	var h = Kit.hbox(8)
	var plate = Kit.label(("W%d" % n) if n >= 1 else "PRE", 13, Pal.MUTED, true)
	plate.custom_minimum_size = Vector2(34, 0)
	plate.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(plate)
	var v = Kit.vbox(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var runs = []
	for r in w.runs:
		var wd = RacePlan.WEEKDAYS[Dates.weekday_index(str(r.date))]
		var num = Fmt.fmt_num(Fmt.m_to_unit(float(r.m), du), 0 if absf(Fmt.m_to_unit(float(r.m), du) - roundf(Fmt.m_to_unit(float(r.m), du))) < 0.05 else 1)
		runs.append("%s %s%s" % [wd, num, "?" if bool(r.get("optional", false)) else ""])
	v.add_child(Kit.clip("%s · %s" % [_day(str(w.start), false), "  ".join(PackedStringArray(runs))], 13, Pal.TEXT, true))
	var note = str(w.get("note", ""))
	if note != "":
		v.add_child(Kit.clip(note, 11, Pal.MUTED))
	h.add_child(v)
	var tag = week_tag(w)
	if tag != null:
		h.add_child(Kit.vcenter(tag))
	var total = Kit.label(RacePlan.dist(float(w.plannedM), du), 13, Pal.TEXT, true)
	total.custom_minimum_size = Vector2(52, 0)
	total.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	total.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(total)
	row.add(h)
	return row


## The plan's own advice, folded.
static func _guide_section(guide: Array, screen) -> Control:
	var toggle = func():
		MarathonView.guide_open = not MarathonView.guide_open
		Sfx.tap()
		screen.rebuild()
	var link = Kit.link("Hide" if guide_open else "Show", toggle, 13, _col().lightened(0.5))
	link.set_meta("race_guide_toggle", true)
	link.tooltip_text = "The plan's advice"
	var c = Kit.section("race_guide", "HOW TO RUN IT", "book", _col(), link, Callable(), 8, 10)
	if not guide_open:
		c.add(Kit.clip("%d notes from your plan: paces, fuel, what to do when a week goes wrong" % guide.size(), 12, Pal.MUTED))
		return c
	for g in guide:
		if not (g is Dictionary):
			continue
		c.add(Kit.sub_head(str(g.get("title", "")).to_upper(), _col()))
		c.add(Kit.para(str(g.get("text", "")), 12, Pal.TEXT))
	return c


## The optional runs' switch and the keys to bring in another plan or take this one off.
static func _manage_row(plan: Dictionary, screen) -> Control:
	var c = Kit.section("race_manage", "THE PLAN", "settings", Pal.MUTED, null, Callable(), 8, 10)
	var has_optional = false
	for w in plan.get("weeks", []):
		for r in w.runs:
			if bool(r.get("optional", false)):
				has_optional = true
	if has_optional:
		var h = Kit.hbox(8)
		var v = Kit.vbox(0)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(Kit.label("Count the optional runs", 14, Pal.TEXT, true))
		v.add_child(Kit.para("On: the plan's optional runs are part of each week's miles and of the day's plan. Off: they are shown, and never held against you.", 11, Pal.MUTED))
		h.add_child(v)
		var sw = Kit.switch(RacePlan.optional_on(plan), func(on): App.set_race_optional(on), "Count the optional runs")
		sw.set_meta("race_optional", RacePlan.optional_on(plan))
		h.add_child(Kit.vcenter(sw))
		c.add(h)
	var keys = Kit.hbox(8)
	var imp = Kit.button("Bring in another plan", "secondary", func(): open_import(screen), "sm")
	imp.set_meta("race_import", true)
	imp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	keys.add_child(imp)
	var rm = Kit.button("Take the plan off", "ghost", func():
		Kit.confirm("Take the plan off?", "The plan goes. Every run you logged stays in your log.", "Take it off", func():
			App.remove_race()
			App.toast("The plan is off", "info", "road")), "sm")
	rm.set_meta("race_remove", true)
	keys.add_child(rm)
	c.add(keys)
	return c


# ---------------------------------------------------------------------------
# Sheets
# ---------------------------------------------------------------------------

## A week of the plan: its runs with their keys, its miles, its lifting sessions and its note.
static func open_week(n: int) -> void:
	var st = App.race_status()
	if st == null:
		return
	var w = null
	for x in st.weeks:
		if int(x.n) == n:
			w = x
	if w == null:
		return
	Sfx.tap()
	var du = App.distance_unit()
	var sh = Kit.sheet(("Week %d" % n) if n >= 1 else "Before week 1")
	sh.set_meta("race_week_sheet", n)
	var top = Kit.hbox(6)
	var span = Kit.label(_span(str(w.start), str(w.end)), 15, Pal.TEXT, true)
	span.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(span)
	if str(w.get("phase", "")) != "":
		top.add_child(Kit.tag(str(w.phase), _col(), true, 11))
	var tag = week_tag(w)
	if tag != null:
		top.add_child(tag)
	sh.box.add_child(top)
	for r in w.runs:
		sh.box.add_child(_run_row(r, App.today, du, sh))
	if float(w.plannedM) > 0.0 and str(w.start) <= App.today:
		sh.box.add_child(_miles_line(w, du))
	else:
		sh.box.add_child(Kit.clip("%s planned" % RacePlan.dist(float(w.plannedM), du), 12, Pal.MUTED, true))
	if int(w.get("gym", 0)) > 0:
		sh.box.add_child(Kit.clip(("Gym: %d of %d sessions" % [int(w.gymDone), int(w.gym)]) if str(w.start) <= App.today else ("Gym: %d sessions planned" % int(w.gym)), 12, Pal.MUTED))
	if str(w.get("note", "")) != "":
		sh.box.add_child(Kit.para(str(w.note), 13, Pal.TEXT))
	sh.open()


## The goal time: typed as 4.30.00, 43000 or 430 (hours and minutes); empty = open.
static func open_goal() -> void:
	var plan = App.race()
	if plan.is_empty():
		return
	Sfx.tap()
	var du = App.distance_unit()
	var dist = float(plan.get("distanceM", 0.0))
	var sh = Kit.sheet("Goal time")
	sh.set_meta("race_goal_sheet", true)
	sh.box.add_child(Kit.para("The finish time you are aiming for at %s. Type it with dots or as one number: 4.30.00, 43000 or just 430 for 4 hours 30. Leave it empty to keep the goal open." % str(plan.get("name", "the race")), 12, Pal.MUTED))
	var sec = int(plan.get("goalSec", 0))
	var box = Kit.input(Fmt.fmt_duration(float(sec)) if sec > 0 else "", "4.30.00", true)
	box.set_meta("race_goal_box", true)
	box.custom_minimum_size = Vector2(140, 46)
	sh.box.add_child(box)
	var echo = Kit.label("", 14, Pal.TEXT, true)
	echo.set_meta("race_goal_echo", true)
	sh.box.add_child(echo)
	var say = func(t: String):
		var s = RacePlan.parse_goal(t, dist)
		if t.strip_edges() == "":
			echo.text = "No goal: open for now"
		elif s <= 0:
			echo.text = "Not a time yet"
		else:
			echo.text = "%s · %s" % [Fmt.fmt_duration(float(s)), Fmt.fmt_pace(float(s) / (dist / 1000.0), du)]
	say.call(box.text)
	box.text_changed.connect(say)
	var save = func():
		var t = str(box.text)
		var s = RacePlan.parse_goal(t, dist)
		if t.strip_edges() != "" and s <= 0:
			Sfx.error()
			App.toast("That does not read as a time", "bad", "warning")
			return
		App.set_race_goal(s)
		Sfx.pop()
		App.toast(("Goal: %s" % Fmt.fmt_duration(float(s))) if s > 0 else "Goal left open", "good", "target")
		sh.close()
	box.text_submitted.connect(func(_t): save.call())
	var k = Kit.button("Save", "good", save)
	k.set_meta("race_goal_save", true)
	sh.box.add_child(k)
	sh.open()


## Bring a plan in from a CSV file: a name for the race, then the file.
static func open_import(screen) -> void:
	Sfx.tap()
	var sh = Kit.sheet("Race plan")
	sh.set_meta("race_import_sheet", true)
	sh.box.add_child(Kit.para("A plan is a table saved as a CSV file, a row a week. Columns: week, phase, week_start, then the runs: monday_run_date, monday_miles, thursday_miles, thursday_optional, long_run_date, long_run_miles (or run1_date, run1_miles, run1_kind... up to run4), and cut_back_week, gym_sessions, notes. The last run is the race.", 12, Pal.MUTED))
	sh.box.add_child(Kit.label("RACE NAME", 10, Pal.MUTED, true))
	var name_box = Kit.input(str(App.race().get("name", "")), "Marathon")
	name_box.set_meta("race_name_box", true)
	sh.box.add_child(name_box)
	var take = func(text: String):
		var res = RacePlan.from_csv(text, str(name_box.text).strip_edges())
		if not bool(res.ok):
			Sfx.error()
			App.toast("That file is no plan: %s" % str(res.why), "bad", "warning")
			return
		App.set_race(res.plan)
		Sfx.claim()
		App.toast("Plan in: %d weeks to %s" % [(res.plan.weeks as Array).size(), _day(str(res.plan.date), false)], "good", "road")
		sh.close()
		if screen != null and is_instance_valid(screen):
			screen.rebuild()
	var pick = func():
		if WebFiles.available():
			WebFiles.pick(".csv,text/csv,text/plain", "Choose a plan", func(file_name: String, bytes: PackedByteArray):
				if file_name == "" or bytes.is_empty():
					return
				take.call(bytes.get_string_from_utf8()))
			return
		var dlg = SettingsPanel._dialog(FileDialog.FILE_MODE_OPEN_FILE)
		dlg.title = "Choose a plan (CSV)"
		dlg.file_selected.connect(func(path: String):
			if is_instance_valid(dlg):
				dlg.queue_free()
			take.call(FileAccess.get_file_as_string(path)))
		dlg.popup_centered_ratio(0.8)
	var k = Kit.button("Choose the file", "primary", pick, "md", "plus")
	k.set_meta("race_import_pick", true)
	sh.box.add_child(k)
	sh.open()


# ---------------------------------------------------------------------------
# Run -> Stats
# ---------------------------------------------------------------------------

## How many of the latest runs the Stats page lists.
const RECENT_RUNS = 8

static func fill_stats(screen) -> void:
	var s = App.state
	var du = App.distance_unit()
	var runs = App.sessions().filter(func(x): return str(x.get("discipline", "")) == "run")
	if runs.is_empty():
		screen.add_child(Kit.empty("run", "No runs yet", "Log a run and its numbers show here.", Kit.button("Log a run", "primary", func(): App.open_log("run"), "md", "plus")))
		return
	screen.add_child(JourneyScreen.run_card(s, App.sessions(), du))
	var st = App.race_status()
	if st != null:
		var bars = []
		for w in st.weeks:
			if str(w.start) > App.today or float(w.plannedM) <= 0.0:
				continue
			bars.append({"m": float(w.plannedM), "done": float(w.doneM), "state": "done" if float(w.doneM) >= float(w.plannedM) * RacePlan.DONE_SHARE else ("short" if float(w.doneM) > 0.0 else ("missed" if str(w.state) != "now" else "todo")),
				"cutback": bool(w.get("cutback", false)), "phase": str(w.get("phase", "")), "now": str(w.state) == "now", "n": int(w.n), "start": str(w.start)})
		bars = bars.slice(maxi(0, bars.size() - 16))
		if not bars.is_empty():
			var c = Kit.section("race_miles", "MILES A WEEK" if du == "mi" else "KM A WEEK", "journey", _col(), null, Callable(), 6, 10)
			var said = Kit.clip("", 12, Pal.TEXT, true)
			said.set_meta("race_miles_said", true)
			var say = func(i: int):
				var b = bars[i]
				said.text = "Week %d · %s · %s of %s planned" % [int(b.n), _day(str(b.start), false), Fmt.fmt_num(Fmt.m_to_unit(float(b.done), du), 1), RacePlan.dist(float(b.m), du)]
			var ch = PlanBars.new()
			var fmt_m = func(m): return RacePlan.dist(float(m), du)
			ch.setup(bars, {"picked": bars.size() - 1, "fmt": fmt_m, "on_pick": say})
			c.add(ch)
			say.call(bars.size() - 1)
			c.add(said)
			screen.add_child(c)
	var recent = runs.duplicate()
	recent.sort_custom(func(a, b): return str(a.date) > str(b.date) if str(a.date) != str(b.date) else float(a.get("createdAt", 0)) > float(b.get("createdAt", 0)))
	var rc = Kit.section("run_recent", "LATEST RUNS", "run", _col(), Kit.button("Log a run", "good", func(): App.open_log("run"), "sm"), Callable(), 6, 10)
	for x in recent.slice(0, RECENT_RUNS):
		rc.add(_logged_row(x, du))
	screen.add_child(rc)


## A logged run in a line: its day, its distance, time, pace and heart rate.
static func _logged_row(x: Dictionary, du: String) -> Control:
	var row = Kit.row(SessionView.open.bind(x), null, null, 8, 4)
	row.set_meta("run_row", str(x.id))
	var h = Kit.hbox(8)
	var d = Kit.label(_day(str(x.date)), 13, Pal.TEXT, true)
	d.custom_minimum_size = Vector2(96, 0)
	d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(d)
	var m = float(x.get("distanceM", 0.0))
	var sec = float(x.get("durationSec", 0)) if x.get("durationSec") != null else 0.0
	var hr = float(x.get("avgHr", 0)) if x.get("avgHr") != null else 0.0
	var words = Kit.clip(RacePlan.done_words({"m": m, "sec": sec, "hr": hr}, du), 13, Pal.TEXT)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(words)
	row.add(h)
	return row
