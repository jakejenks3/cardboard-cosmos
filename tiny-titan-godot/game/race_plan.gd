class_name RacePlan
extends RefCounted
## A race trained for by a plan of weeks: the Run tab (2026-12-18, the user, with a 42-week plan for a
## marathon on 2027-10-10: "add a marathon training section incorporating these plans and schedule as a goal and
## areas to add in my times etc. basically make the running section separate and a training thing for marathon").
## Pure. Nothing here is a rule of the game: no XP, no trophy reads it. A run is logged as before (a session of
## discipline "run"); this only says which planned run a logged one was.
##
## STORED: settings.race = {
##   name, date (race day), distanceM, goalSec (0 = no time goal yet), optional (bool: the optional runs count),
##   weeks: [{n, phase, start (the week's first day), cutback, gym (lifting sessions planned, 0 = not said), note,
##            runs: [{date, m, kind "short" | "easy" | "long" | "race", optional?, note?}]}],
##   guide: [{title, text}] (the plan's own advice, shown as it is), at}
## Distances are metres, as a session's distanceM. The plan comes from a table (`from_csv`): one row a week with the
## columns of the user's file (week, phase, week_start, monday_run_date, monday_miles, thursday_miles,
## thursday_optional, long_run_date, long_run_miles, cut_back_week, gym_sessions, notes) or the general ones
## (run1_date, run1_miles, run1_kind... up to run4).
##
## WHICH LOGGED RUN WAS WHICH PLANNED ONE (`status`): inside a plan week (start to start + 6) the day's runs are
## added up per day and paired with the planned runs, the nearest in days first and of those the nearest in
## distance (`_cost`), so a long run moved to Sunday is still the long run and a 4 mile run on Wednesday is
## Monday's. A planned run is "done" from DONE_SHARE of its distance, "short" under it, "today", "todo", "open"
## (its day is past, its week is not: it can still be run), "missed" once the week is over, "skipped" for an
## optional one. Runs that pair with nothing are the week's extra miles: runs "of your own", counted apart from the
## plan's (a week said "0 runs done" and "4 miles run" side by side, which read as an error).
##
## A RUN MOVED TO ANOTHER DAY (2026-12-18, the user: "if I want to change what I'm doing that day, I want to be able
## to do that easily and have it update and not mess up the timing of things"): plan.moves = {the day planned: the
## day it is run instead}, always inside the run's own plan week, so every other week stays where it is. `moved_week`
## puts a week's runs on their new days (a moved run keeps "was", the day planned); `status` and `due_on` read the
## weeks that way, so the day's plan, Coming up and every screen follow. `with_move` stores one (a run already on
## that day swaps places with it; back on its own day = the move is gone; race day never moves).

const KEY = "race"
const MILE_M = 1609.344
## A logged run counts as the planned one from this share of its distance.
const DONE_SHARE = 0.95
## A long run from this far on is one of the plan's big ones (16 miles).
const BIG_LONG_M = 25700.0
## Riegel's exponent: a time over one distance said for another (an estimate, said so on screen).
const RIEGEL = 1.06
## The estimate reads the runs of this many days back, of at least this far.
const PREDICT_DAYS = 84
const PREDICT_MIN_M = 4900.0

const KIND_NAMES = {"short": "Short run", "easy": "Easy run", "long": "Long run", "race": "Race day"}
const WEEKDAYS = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]


static func of(settings: Dictionary) -> Dictionary:
	var r = settings.get(KEY)
	return r if r is Dictionary else {}


## Is there a plan with weeks and a race day?
static func on(settings: Dictionary) -> bool:
	var r = of(settings)
	return not (r.get("weeks", []) as Array).is_empty() and str(r.get("date", "")) != ""


static func first_day(plan: Dictionary) -> String:
	var ws = plan.get("weeks", [])
	return str(ws[0].start) if not ws.is_empty() else ""


## Does the plan cover this day (its first week's start to race day)?
static func covers(plan: Dictionary, day: String) -> bool:
	var a = first_day(plan)
	return a != "" and day >= a and day <= str(plan.get("date", ""))


static func week_end(w: Dictionary) -> String:
	return Dates.add_days(str(w.start), 6)


## The plan's week that holds `day`, or null.
static func week_of(plan: Dictionary, day: String):
	for w in plan.get("weeks", []):
		if day >= str(w.start) and day <= week_end(w):
			return w
	return null


## Do the optional runs count (the plan's switch)?
static func optional_on(plan: Dictionary) -> bool:
	return bool(plan.get("optional", false))


static func kind_name(kind: String) -> String:
	return str(KIND_NAMES.get(kind, "Run"))



# ---------------------------------------------------------------------------
# Runs moved to another day of their week
# ---------------------------------------------------------------------------

static func moves_of(plan: Dictionary) -> Dictionary:
	var m = plan.get("moves")
	return m if m is Dictionary else {}


## The day a run was planned for (a moved run's "was", else its date).
static func planned_day(r: Dictionary) -> String:
	return str(r.get("was", r.get("date", "")))


## A week with its moved runs on their new days, in the order of their days. A move that points outside the week
## is not followed. The week itself is not changed.
static func moved_week(w: Dictionary, moves: Dictionary) -> Dictionary:
	if moves.is_empty():
		return w
	var hit = false
	var runs = []
	for r in w.runs:
		var to = str(moves.get(str(r.date), ""))
		if to != "" and to != str(r.date) and to >= str(w.start) and to <= week_end(w) and str(r.get("kind", "")) != "race":
			var c = (r as Dictionary).duplicate(true)
			c["was"] = str(r.date)
			c["date"] = to
			runs.append(c)
			hit = true
		else:
			runs.append(r)
	if not hit:
		return w
	runs.sort_custom(func(a, b):
		if str(a.date) != str(b.date):
			return str(a.date) < str(b.date)
		return planned_day(a) < planned_day(b))
	var out = w.duplicate()
	out["runs"] = runs
	return out


## The plan's weeks with every moved run on its new day.
static func weeks_now(plan: Dictionary) -> Array:
	var moves = moves_of(plan)
	var out = []
	for w in plan.get("weeks", []):
		out.append(moved_week(w, moves))
	return out


## The settings with the run planned for `was` run on `to` instead. {"ok", "why", "settings", "swapped" (the planned
## day of a run that changed places with it, or "")}. Only inside the run's own week; a run already on that day takes
## this one's day; `to` == `was` puts it back.
static func with_move(settings: Dictionary, was: String, to: String) -> Dictionary:
	var plan = of(settings)
	var w = null
	var run = null
	for x in plan.get("weeks", []):
		for r in x.runs:
			if str(r.date) == was:
				w = x
				run = r
	if run == null:
		return {"ok": false, "why": "No run is planned for that day", "settings": settings, "swapped": ""}
	if str(run.get("kind", "")) == "race":
		return {"ok": false, "why": "Race day stays where it is", "settings": settings, "swapped": ""}
	if to < str(w.start) or to > week_end(w):
		return {"ok": false, "why": "A run moves inside its own week", "settings": settings, "swapped": ""}
	var moves = moves_of(plan).duplicate()
	var cur = str(moves.get(was, was))
	var swapped = ""
	if to != cur:
		for r in w.runs:
			var o = str(r.date)
			if o != was and str(moves.get(o, o)) == to:
				if str(r.get("kind", "")) == "race":
					return {"ok": false, "why": "Race day stays where it is", "settings": settings, "swapped": ""}
				_set_move(moves, o, cur)
				swapped = o
		_set_move(moves, was, to)
	var out = settings.duplicate(true)
	out[KEY]["moves"] = moves
	return {"ok": true, "why": "", "settings": out, "swapped": swapped}


static func _set_move(moves: Dictionary, was: String, to: String) -> void:
	if to == was:
		moves.erase(was)
	else:
		moves[was] = to


## The days a run can be moved to: every day of its week from `today` on (and its own day), as [{date, state}]:
## "here" (where it is now), "planned" (its own day, when it has been moved off it), "taken" (another run of the week
## is there: the two swap), "past", "free".
static func move_days(plan: Dictionary, was: String, today: String) -> Array:
	var out = []
	for x in plan.get("weeks", []):
		for r in x.runs:
			if str(r.date) != was:
				continue
			var moves = moves_of(plan)
			var cur = str(moves.get(was, was))
			var others = {}
			for o in x.runs:
				if str(o.date) != was:
					others[str(moves.get(str(o.date), str(o.date)))] = str(o.get("kind", ""))
			var day = str(x.start)
			while day <= week_end(x):
				var st = "free"
				if day == cur:
					st = "here"
				elif day < today:
					st = "past"
				elif others.has(day):
					st = "race" if str(others[day]) == "race" else "taken"
				elif day == was:
					st = "planned"
				out.append({"date": day, "state": st})
				day = Dates.add_days(day, 1)
	return out


# ---------------------------------------------------------------------------
# A plan from a table
# ---------------------------------------------------------------------------

## A CSV text as rows of cells: quotes hold commas and line breaks, "" is a quote.
static func parse_csv(text: String) -> Array:
	var rows = []
	var row = []
	var cell = ""
	var quoted = false
	var i = 0
	var t = text.replace("\r\n", "\n").replace("\r", "\n")
	while i < t.length():
		var ch = t[i]
		if quoted:
			if ch == "\"":
				if i + 1 < t.length() and t[i + 1] == "\"":
					cell += "\""
					i += 1
				else:
					quoted = false
			else:
				cell += ch
		elif ch == "\"":
			quoted = true
		elif ch == ",":
			row.append(cell)
			cell = ""
		elif ch == "\n":
			row.append(cell)
			cell = ""
			if row.any(func(c): return str(c).strip_edges() != ""):
				rows.append(row)
			row = []
		else:
			cell += ch
		i += 1
	row.append(cell)
	if row.any(func(c): return str(c).strip_edges() != ""):
		rows.append(row)
	return rows


static func _is_date(s: String) -> bool:
	return s.length() == 10 and s[4] == "-" and s[7] == "-" and s.substr(0, 4).is_valid_int() and s.substr(5, 2).is_valid_int() and s.substr(8, 2).is_valid_int()


static func _yes(s: String) -> bool:
	return ["yes", "y", "true", "1", "x"].has(s.strip_edges().to_lower())


static func _num(s: String) -> float:
	var v = s.strip_edges()
	return float(v) if v.is_valid_float() else 0.0


## A plan from a CSV table. Returns {"ok", "why", "plan"}. `name` and `date` (race day) may be "" when the table's
## last run is the race; `unit` is what the table's distances are in ("mi" or "km").
static func from_csv(text: String, name: String = "", date: String = "", distance_m: float = 0.0, unit: String = "mi") -> Dictionary:
	var rows = parse_csv(text)
	if rows.size() < 2:
		return {"ok": false, "why": "The table has no rows", "plan": {}}
	var head = {}
	for i in range(rows[0].size()):
		head[str(rows[0][i]).strip_edges().to_lower()] = i
	var cell = func(r: Array, key: String) -> String:
		var k = head.get(key, -1)
		return str(r[k]).strip_edges() if int(k) >= 0 and int(k) < r.size() else ""
	var per = MILE_M if unit == "mi" else 1000.0
	var weeks = []
	for ri in range(1, rows.size()):
		var r = rows[ri]
		var runs = []
		var start = cell.call(r, "week_start")
		# The user's own columns: a Monday run, a Thursday run without a date (the week's fourth day), a long run.
		var md = cell.call(r, "monday_run_date")
		if _is_date(md) and _num(cell.call(r, "monday_miles")) > 0.0:
			runs.append({"date": md, "m": _num(cell.call(r, "monday_miles")) * per, "kind": "short"})
		var th = _num(cell.call(r, "thursday_miles"))
		if th > 0.0 and _is_date(start):
			var tr = {"date": Dates.add_days(start, 3), "m": th * per, "kind": "easy"}
			if _yes(cell.call(r, "thursday_optional")):
				tr["optional"] = true
			runs.append(tr)
		var ld = cell.call(r, "long_run_date")
		if _is_date(ld) and _num(cell.call(r, "long_run_miles")) > 0.0:
			runs.append({"date": ld, "m": _num(cell.call(r, "long_run_miles")) * per, "kind": "long"})
		# The general columns: run1_date, run1_miles (or run1_km), run1_kind, run1_optional ... run4.
		for k in range(1, 5):
			var rd = cell.call(r, "run%d_date" % k)
			var rm = _num(cell.call(r, "run%d_miles" % k)) * MILE_M + _num(cell.call(r, "run%d_km" % k)) * 1000.0
			if _is_date(rd) and rm > 0.0:
				var kind = cell.call(r, "run%d_kind" % k).to_lower()
				var gr = {"date": rd, "m": rm, "kind": kind if KIND_NAMES.has(kind) else "easy"}
				if _yes(cell.call(r, "run%d_optional" % k)):
					gr["optional"] = true
				runs.append(gr)
		if runs.is_empty():
			continue
		runs.sort_custom(func(a, b): return str(a.date) < str(b.date))
		if not _is_date(start):
			start = Dates.week_key(str(runs[0].date))
		var wn = cell.call(r, "week")
		var w = {"n": int(wn) if wn.is_valid_int() else weeks.size() + 1, "phase": cell.call(r, "phase"), "start": start,
			"cutback": _yes(cell.call(r, "cut_back_week")), "gym": int(_num(cell.call(r, "gym_sessions"))),
			"note": cell.call(r, "notes"), "runs": runs}
		weeks.append(w)
	if weeks.is_empty():
		return {"ok": false, "why": "No week of the table has a run with a date", "plan": {}}
	weeks.sort_custom(func(a, b): return str(a.start) < str(b.start))
	# The race: the day given, else the plan's last run. That run is the race itself.
	var last_week = weeks[weeks.size() - 1]
	var last_run = last_week.runs[last_week.runs.size() - 1]
	var day = date if _is_date(date) else str(last_run.date)
	for w in weeks:
		for r in w.runs:
			if str(r.date) == day and str(r.kind) == "long":
				r["kind"] = "race"
	var dist = distance_m
	if dist <= 0.0:
		dist = float(last_run.m) if str(last_run.date) == day else 42195.0
		# (26.2 miles written in a table is a marathon: the real distance, not 42,164.8 m)
		var whole = RunSplits.counted(dist)
		if whole is float or whole is int:
			dist = float(whole)
	var plan = {"name": name if name.strip_edges() != "" else "Race", "date": day, "distanceM": dist, "goalSec": 0,
		"optional": false, "weeks": weeks, "guide": []}
	return {"ok": true, "why": "", "plan": plan}


## The settings with this plan as the race (its time is kept by the caller: "at").
static func with_plan(settings: Dictionary, plan: Dictionary) -> Dictionary:
	var out = settings.duplicate(true)
	out[KEY] = plan.duplicate(true)
	return out


static func without(settings: Dictionary) -> Dictionary:
	var out = settings.duplicate(true)
	out.erase(KEY)
	return out


## The settings with one field of the plan changed (goalSec, optional, name...).
static func with_field(settings: Dictionary, key: String, value) -> Dictionary:
	var out = settings.duplicate(true)
	if not (out.get(KEY) is Dictionary):
		return out
	out[KEY][key] = value
	return out


# ---------------------------------------------------------------------------
# The plan against the log
# ---------------------------------------------------------------------------

## The runs logged, added up per day: {date: {"date", "m", "sec" (0 when one of them has no time), "ids", "hr"
## (the average heart rate typed, weighted by distance; 0 when none)}}.
static func day_runs(sessions: Array) -> Dictionary:
	var out = {}
	for s in sessions:
		if str(s.get("discipline", "")) != "run" or float(s.get("distanceM", 0.0)) <= 0.0:
			continue
		var d = str(s.get("date", ""))
		if not out.has(d):
			out[d] = {"date": d, "m": 0.0, "sec": 0.0, "ids": [], "hr": 0.0, "_timed": true, "_hr_m": 0.0}
		var e = out[d]
		var m = float(s.distanceM)
		e.m += m
		var sec = float(s.get("durationSec", 0)) if s.get("durationSec") != null else 0.0
		if sec > 0.0:
			e.sec += sec
		else:
			e["_timed"] = false
		var hr = float(s.get("avgHr", 0)) if s.get("avgHr") != null else 0.0
		if hr > 0.0:
			e.hr += hr * m
			e["_hr_m"] += m
		e.ids.append(str(s.get("id", "")))
	for d in out:
		var e = out[d]
		if not bool(e["_timed"]):
			e.sec = 0.0
		e.hr = e.hr / float(e["_hr_m"]) if float(e["_hr_m"]) > 0.0 else 0.0
		e.erase("_timed")
		e.erase("_hr_m")
	return out


## How far a logged day is from a planned run: days apart, plus how far off its distance (at most OFF_DAYS days'
## worth: a 5 mile run on Wednesday is the 5 mile long run, not Monday's 2), and a little more for an optional
## run, so a run that could be either is the one that counts.
const OFF_DAYS = 1.5

static func _cost(planned: Dictionary, logged: Dictionary) -> float:
	var days = absf(float(Dates.days_between(str(planned.date), str(logged.date))))
	var pm = maxf(1.0, float(planned.m))
	var off = minf(1.0, absf(float(logged.m) - pm) / pm)
	return days + off * OFF_DAYS + (0.25 if bool(planned.get("optional", false)) else 0.0)


## A run logged BEFORE a planned run's day is that run only from this share of its distance: Monday's 4 miles are
## never Saturday's 9 cut short (the long run would then not be asked for on its day), while 9 of 10 miles on
## Friday are the long run, a day early.
const EARLY_SHARE = 0.75

static func can_be(planned: Dictionary, logged: Dictionary) -> bool:
	if str(logged.date) >= str(planned.date):
		return true
	return float(logged.m) >= float(planned.m) * EARLY_SHARE


## The planned runs of one week paired with the days run in it: [index of the logged day or -1, per planned run].
static func pair(planned: Array, logged: Array) -> Array:
	var pairs = []
	for i in range(planned.size()):
		for j in range(logged.size()):
			if can_be(planned[i], logged[j]):
				pairs.append([_cost(planned[i], logged[j]), i, j])
	pairs.sort_custom(func(a, b):
		if float(a[0]) != float(b[0]):
			return float(a[0]) < float(b[0])
		return int(a[1]) < int(b[1]) if int(a[1]) != int(b[1]) else int(a[2]) < int(b[2]))
	var got = []
	got.resize(planned.size())
	got.fill(-1)
	var used = {}
	for p in pairs:
		if int(got[int(p[1])]) >= 0 or used.has(int(p[2])):
			continue
		got[int(p[1])] = int(p[2])
		used[int(p[2])] = true
	return got


## A week of the plan against the log: the week with each run's "state" and "done" (the logged day, or null),
## "plannedM" (the runs that count), "doneM" (every metre run that week), "extraM" / "extraRuns" (runs of the
## player's own, paired with no planned run), "runCount" (runs logged), "longestM", "end", "state" (ahead | now |
## done | part | missed), "gymDone" (days lifted that week).
static func week_status(w: Dictionary, runs_by_day: Dictionary, lift_days: Dictionary, today: String, count_optional: bool) -> Dictionary:
	var end = week_end(w)
	var logged = []
	var day = str(w.start)
	while day <= end:
		if runs_by_day.has(day):
			logged.append(runs_by_day[day])
		day = Dates.add_days(day, 1)
	var got = pair(w.runs, logged)
	var over = end < today
	var runs = []
	var planned_m = 0.0
	var need = 0
	var have = 0
	var used = {}
	for i in range(w.runs.size()):
		var r = (w.runs[i] as Dictionary).duplicate(true)
		var optional = bool(r.get("optional", false)) and not count_optional
		r["optional"] = optional
		var done = logged[int(got[i])] if int(got[i]) >= 0 else null
		r["done"] = done
		var st = "todo"
		if done != null:
			used[int(got[i])] = true
			st = "done" if float(done.m) >= float(r.m) * DONE_SHARE else "short"
		elif str(r.date) == today:
			st = "today"
		elif str(r.date) < today:
			st = ("skipped" if optional else "missed") if over else "open"
		r["state"] = st
		if not optional:
			planned_m += float(r.m)
			need += 1
			if st == "done":
				have += 1
		runs.append(r)
	var done_m = 0.0
	var extra_m = 0.0
	var extra_runs = 0
	var run_count = 0
	var longest = 0.0
	for j in range(logged.size()):
		done_m += float(logged[j].m)
		run_count += (logged[j].ids as Array).size()
		longest = maxf(longest, float(logged[j].m))
		if not used.has(j):
			extra_m += float(logged[j].m)
			extra_runs += (logged[j].ids as Array).size()
	var state = "ahead"
	if str(w.start) <= today:
		if not over:
			state = "now"
		elif have >= need:
			state = "done"
		else:
			state = "part" if runs.any(func(r): return r.done != null) else "missed"
	var gym_done = 0
	day = str(w.start)
	while day <= end:
		if lift_days.has(day):
			gym_done += 1
		day = Dates.add_days(day, 1)
	var out = w.duplicate(true)
	out["runs"] = runs
	out["end"] = end
	out["plannedM"] = planned_m
	out["doneM"] = done_m
	out["extraM"] = extra_m
	out["extraRuns"] = extra_runs
	out["runCount"] = run_count
	out["longestM"] = longest
	out["state"] = state
	out["need"] = need
	out["have"] = have
	out["gymDone"] = gym_done
	return out


## The days with real lifting (a push-up game's workout is not a gym session).
static func lift_days(sessions: Array) -> Dictionary:
	var out = {}
	for s in sessions:
		if str(s.get("discipline", "")) == "lift" and str(s.get("source", "")) != "game":
			out[str(s.get("date", ""))] = true
	return out


## The whole plan against the log: {
##   "weeks" (week_status of each), "now" (index of this week, -1 outside the plan), "daysLeft", "weeksLeft",
##   "started", "over" (race day is past), "phases" ([{name, from, to, first, last, longMin, longMax}]),
##   "today" (the runs planned for today, with their state), "next" (the next run still to do, today's included),
##   "nextLong", "plannedM" (every run that counts), "dueM" (planned up to today), "doneM" (run since the plan
##   began), "runsDue", "runsDone", "runsAll" (every planned run that counts), "pairedM" (metres of the runs that
##   were a planned one), "extraM" / "extraRuns" (the player's own runs besides the plan), "runsLogged" (every run
##   since the plan began), "weeksOver", "weeksKept", "longestM" (the longest day run since the plan began), "big"
##   {done, of} (long runs of BIG_LONG_M and more)}
static func status(plan: Dictionary, sessions: Array, today: String) -> Dictionary:
	var by_day = day_runs(sessions)
	var lifts = lift_days(sessions)
	var count_optional = optional_on(plan)
	var weeks = []
	var now = -1
	var planned_m = 0.0
	var due_m = 0.0
	var done_m = 0.0
	var runs_due = 0
	var runs_done = 0
	var runs_all = 0
	var extra_m = 0.0
	var extra_runs = 0
	var runs_logged = 0
	var weeks_over = 0
	var weeks_kept = 0
	var longest = 0.0
	var big = {"done": 0, "of": 0}
	var today_runs = []
	var next = null
	var next_long = null
	var phases = []
	for w in weeks_now(plan):
		var ws = week_status(w, by_day, lifts, today, count_optional)
		if str(ws.state) == "now":
			now = weeks.size()
		planned_m += float(ws.plannedM)
		if str(ws.start) <= today:
			done_m += float(ws.doneM)
			extra_m += float(ws.extraM)
			extra_runs += int(ws.extraRuns)
			runs_logged += int(ws.runCount)
			longest = maxf(longest, float(ws.longestM))
		if str(ws.end) < today:
			weeks_over += 1
			if str(ws.state) == "done":
				weeks_kept += 1
		for r in ws.runs:
			if str(r.kind) != "race" and float(r.m) >= BIG_LONG_M:
				big.of += 1
				if r.done != null and float(r.done.m) >= BIG_LONG_M * DONE_SHARE:
					big.done += 1
			if bool(r.optional):
				if str(r.date) == today:
					today_runs.append(r)
				continue
			runs_all += 1
			if str(r.date) <= today:
				due_m += float(r.m)
			if str(r.date) < today or r.done != null:
				runs_due += 1
				if r.done != null:
					runs_done += 1
			if str(r.date) == today:
				today_runs.append(r)
			if r.done == null and str(r.date) >= today:
				if next == null:
					next = r
				if next_long == null and (str(r.kind) == "long" or str(r.kind) == "race"):
					next_long = r
		var ph = str(ws.get("phase", ""))
		var long_m = 0.0
		for r in ws.runs:
			if str(r.kind) == "long":
				long_m = maxf(long_m, float(r.m))
		if phases.is_empty() or str(phases[phases.size() - 1].name) != ph:
			phases.append({"name": ph, "from": str(ws.start), "to": str(ws.end), "first": int(ws.n), "last": int(ws.n), "longMin": long_m, "longMax": long_m, "weeks": 1})
		else:
			var p = phases[phases.size() - 1]
			p.to = str(ws.end)
			p.last = int(ws.n)
			p.weeks += 1
			if long_m > 0.0:
				p.longMin = long_m if float(p.longMin) <= 0.0 else minf(float(p.longMin), long_m)
				p.longMax = maxf(float(p.longMax), long_m)
		weeks.append(ws)
	# (runs logged in the plan's weeks that paired with nothing are in doneM; so are a week's extras)
	var race_day = str(plan.get("date", ""))
	var days_left = Dates.days_between(today, race_day) if race_day != "" else 0
	return {"weeks": weeks, "now": now, "daysLeft": days_left, "weeksLeft": int(ceil(maxf(0.0, float(days_left)) / 7.0)),
		"started": first_day(plan) != "" and today >= first_day(plan), "over": race_day != "" and today > race_day,
		"phases": phases, "today": today_runs, "next": next, "nextLong": next_long,
		"plannedM": planned_m, "dueM": due_m, "doneM": done_m, "runsDue": runs_due, "runsDone": runs_done,
		"runsAll": runs_all, "pairedM": maxf(0.0, done_m - extra_m), "extraM": extra_m, "extraRuns": extra_runs, "runsLogged": runs_logged,
		"weeksOver": weeks_over, "weeksKept": weeks_kept, "longestM": longest, "big": big}


## The planned runs of `day` that are still to do going by the runs logged BEFORE that day (a long run already
## run a day early is not asked for again). Optional ones only when the plan counts them. For the day's plan.
static func due_on(plan: Dictionary, sessions: Array, day: String) -> Array:
	var w = week_of(plan, day)
	if w == null:
		return []
	var before = sessions.filter(func(s): return str(s.get("date", "")) < day)
	var ws = week_status(moved_week(w, moves_of(plan)), day_runs(before), {}, day, optional_on(plan))
	return ws.runs.filter(func(r): return str(r.date) == day and r.done == null and not bool(r.optional))


## A planned run as the day's plan carries a run goal (the shape of Dose.run_goal, step "plan").
static func as_goal(r: Dictionary, plan: Dictionary) -> Dictionary:
	var why = "%s of your %s plan" % [kind_name(str(r.kind)), str(plan.get("name", "race"))]
	return {"targetM": float(r.m), "lastM": float(r.m), "lastDate": str(r.date), "gap": 0, "step": "plan",
		"paceSec": 0.0, "paceM": float(r.m), "plan": true, "kind": str(r.kind), "why": why}


# ---------------------------------------------------------------------------
# The goal
# ---------------------------------------------------------------------------

## The goal's pace in seconds a kilometre, 0 with no goal.
static func goal_pace(plan: Dictionary) -> float:
	var sec = float(plan.get("goalSec", 0))
	var m = float(plan.get("distanceM", 0.0))
	return sec / (m / 1000.0) if sec > 0.0 and m > 0.0 else 0.0


## A race time typed on a phone's number pad: "4:30:00", "4.30.00", "43000", and for a race this long "4:30" and
## "430" are hours and minutes (RunSplits.parse_time reads those as minutes and seconds). 0 = not a time.
static func parse_goal(text: String, distance_m: float) -> int:
	var sec = RunSplits.parse_time(text)
	if sec <= 0:
		return 0
	# Under 2 minutes a kilometre nobody runs: it was hours and minutes.
	if distance_m > 0.0 and float(sec) / (distance_m / 1000.0) < 120.0:
		sec *= 60
	return sec


## A time over the race's distance from the player's own timed runs: each run of the last PREDICT_DAYS days of
## PREDICT_MIN_M or more said for the race by Riegel's rule, the best of them. An ESTIMATE (the screens say so):
## it assumes far more running a week than two or three runs. {"sec", "from": {date, m, sec}} or null.
static func predict(sessions: Array, today: String, distance_m: float):
	var from = Dates.add_days(today, -PREDICT_DAYS)
	var best = null
	for s in sessions:
		if str(s.get("discipline", "")) != "run":
			continue
		var d = str(s.get("date", ""))
		var m = float(s.get("distanceM", 0.0))
		var sec = float(s.get("durationSec", 0)) if s.get("durationSec") != null else 0.0
		if d < from or d > today or m < PREDICT_MIN_M or sec <= 0.0 or distance_m <= 0.0:
			continue
		var t = sec * pow(distance_m / m, RIEGEL)
		if best == null or t < float(best.sec):
			best = {"sec": t, "from": {"date": d, "m": m, "sec": sec}}
	return best


## The long runs of the plan week by week, for the chart: [{n, start, phase, cutback, m (planned), done (metres
## run that long-run day, 0 = not yet), state, race}].
static func long_bars(st: Dictionary) -> Array:
	var out = []
	for w in st.weeks:
		var lr = null
		for r in w.runs:
			if str(r.kind) == "long" or str(r.kind) == "race":
				lr = r
		if lr == null:
			continue
		out.append({"n": int(w.n), "start": str(w.start), "date": str(lr.date), "phase": str(w.get("phase", "")),
			"cutback": bool(w.get("cutback", false)), "m": float(lr.m), "done": float(lr.done.m) if lr.done != null else 0.0,
			"state": str(lr.state), "race": str(lr.kind) == "race"})
	return out


## A planned distance in the player's unit, whole where it is whole: "10 mi", "26.2 mi", "16.1 km".
static func dist(m: float, du: String) -> String:
	var v = Fmt.m_to_unit(m, du)
	return "%s %s" % [Fmt.fmt_num(v, 0 if absf(v - roundf(v)) < 0.05 else 1), du]


## A run logged, in words: "10.0 mi · 1:47:20 · 10:44 /mi · 148 bpm" (the time, pace and heart rate when it has them).
static func done_words(done: Dictionary, du: String) -> String:
	var bits = [Fmt.fmt_distance(float(done.m), du)]
	if float(done.get("sec", 0.0)) > 0.0 and float(done.m) > 0.0:
		bits.append(Fmt.fmt_duration(float(done.sec)))
		bits.append(Fmt.fmt_pace(float(done.sec) / (float(done.m) / 1000.0), du))
	if float(done.get("hr", 0.0)) > 0.0:
		bits.append("%d bpm" % int(round(float(done.hr))))
	return " · ".join(PackedStringArray(bits))
