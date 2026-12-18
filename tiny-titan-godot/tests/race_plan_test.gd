extends SceneTree
## Unit test for game/race_plan.gd (a race trained for by a plan of weeks) and game/watch_stats.gd (a watch's
## numbers typed by day), with a made-up plan.
##   godot --headless --path . --script res://tests/race_plan_test.gd
## Prints RACEPLAN: X/Y passed and exits with 1 when anything fails.

var passed = 0
var total = 0

const MI = 1609.344

## A small made-up plan: five weeks to a half marathon on a Sunday, a note with commas, an optional Thursday.
const CSV = """week,phase,week_start,monday_run_date,monday_miles,thursday_miles,thursday_optional,long_run_date,long_run_miles,cut_back_week,gym_sessions,notes
1,Base,2031-03-03,2031-03-03,3,,,2031-03-08,6,no,5,
2,Base,2031-03-10,2031-03-10,3,2,yes,2031-03-15,8,no,5,"Shoes, gels, and a hat: try them"
3,Base,2031-03-17,2031-03-17,2,,,2031-03-22,5,yes,4,Cut-back
4,Peak,2031-03-24,2031-03-24,4,3,yes,2031-03-29,16,no,5,"He said ""go"" twice"
5,Taper,2031-03-31,2031-03-31,3,2,no,2031-04-06,13.1,no,1,Race week
"""


func ok(cond: bool, what: String, detail = "") -> void:
	total += 1
	if cond:
		passed += 1
	else:
		print("FAIL  %s  %s" % [what, str(detail)])


func run(date: String, miles: float, sec: int = 0, hr: int = 0) -> Dictionary:
	var s = {"id": "r" + date + str(miles), "discipline": "run", "date": date, "distanceM": miles * MI, "createdAt": 1}
	if sec > 0:
		s["durationSec"] = sec
	if hr > 0:
		s["avgHr"] = hr
	return s


func lift(date: String) -> Dictionary:
	return {"id": "l" + date, "discipline": "lift", "date": date, "createdAt": 1, "exercises": [{"name": "Squat - Barbell", "sets": [{"reps": 5, "weightKg": 100.0}]}]}


func states(w: Dictionary) -> String:
	return ",".join(PackedStringArray(w.runs.map(func(r): return str(r.state))))


func _init() -> void:
	# --- the table ----------------------------------------------------------------------
	var rows = RacePlan.parse_csv("a,b\n1,\"x, y\"\n2,\"he said \"\"hi\"\"\"\n\n")
	ok(rows.size() == 3 and str(rows[1][1]) == "x, y" and str(rows[2][1]) == "he said \"hi\"", "csv: quotes hold commas and quotes", rows)
	var res = RacePlan.from_csv(CSV, "Lakeside Half")
	ok(bool(res.ok), "the plan reads", res.why)
	var plan = res.plan
	ok(plan.weeks.size() == 5 and str(plan.name) == "Lakeside Half" and str(plan.date) == "2031-04-06", "five weeks, its name, race day = the last run", [plan.weeks.size(), plan.date])
	ok(absf(float(plan.distanceM) - 21097.5) < 1.0, "13.1 miles in a table is a half marathon", plan.distanceM)
	var w2 = plan.weeks[1]
	ok(w2.runs.size() == 3 and str(w2.runs[1].date) == "2031-03-13" and bool(w2.runs[1].get("optional", false)) and str(w2.runs[1].kind) == "easy", "a Thursday run is the week's fourth day, optional", w2.runs)
	ok(str(w2.note) == "Shoes, gels, and a hat: try them" and str(plan.weeks[3].note) == "He said \"go\" twice", "notes keep their commas and quotes")
	ok(bool(plan.weeks[2].cutback) and int(plan.weeks[2].gym) == 4, "cut-back and gym sessions")
	var last = plan.weeks[4].runs
	ok(str(last[last.size() - 1].kind) == "race" and not bool(last[1].get("optional", false)), "the last run is the race; that week's Thursday is no option")
	ok(not bool(RacePlan.from_csv("week,phase\n1,Base\n").ok) and not bool(RacePlan.from_csv("").ok), "a table without runs is no plan")
	var gen = RacePlan.from_csv("week,run1_date,run1_km,run1_kind,run2_date,run2_miles,run2_kind\n1,2031-05-05,5,short,2031-05-10,6.2,long\n", "Ten")
	ok(bool(gen.ok) and gen.plan.weeks[0].runs.size() == 2 and absf(float(gen.plan.weeks[0].runs[0].m) - 5000.0) < 0.1 and str(gen.plan.weeks[0].start) == "2031-05-05" and absf(float(gen.plan.distanceM) - 10000.0) < 1.0, "the general columns, km or miles; the week starts on its Monday; 6.2 mi is a 10K", gen)
	var settings = RacePlan.with_plan({}, plan)
	ok(RacePlan.on(settings) and not RacePlan.on({}) and RacePlan.covers(plan, "2031-03-03") and RacePlan.covers(plan, "2031-04-06") and not RacePlan.covers(plan, "2031-04-07") and not RacePlan.covers(plan, "2031-03-02"), "on, and the days it covers")
	ok(int(RacePlan.week_of(plan, "2031-03-16").n) == 2 and RacePlan.week_of(plan, "2031-02-01") == null, "the week of a day")

	# --- the plan against the log -------------------------------------------------------
	# Week 1 as planned; week 2: Monday's run on Tuesday, the long run on Sunday and short; week 3: one run on
	# Wednesday only. Today is the Wednesday of week 4, its Monday run not done.
	var log = [
		run("2031-03-03", 3.0, 1800, 150), run("2031-03-08", 6.1, 3700, 152), lift("2031-03-04"), lift("2031-03-05"),
		run("2031-03-11", 3.0), run("2031-03-16", 6.5, 4000),
		run("2031-03-19", 5.0),
		run("2031-03-25", 1.0),
	]
	var today = "2031-03-26"
	var st = RacePlan.status(plan, log, today)
	ok(states(st.weeks[0]) == "done,done" and str(st.weeks[0].state) == "done" and int(st.weeks[0].gymDone) == 2, "week 1: both done, two gym days", [states(st.weeks[0]), st.weeks[0].gymDone])
	ok(states(st.weeks[1]) == "done,skipped,short" and str(st.weeks[1].state) == "part", "week 2: Monday's on Tuesday counts, the Sunday long run is the long run and short, the option skipped", states(st.weeks[1]))
	ok(str(st.weeks[1].runs[2].done.date) == "2031-03-16", "the long run was the one on Sunday")
	ok(states(st.weeks[2]) == "missed,done" and absf(float(st.weeks[2].runs[1].done.m) - 5.0 * MI) < 1.0, "week 3: a 5 mile Wednesday run is the 5 mile long run, Monday missed", states(st.weeks[2]))
	ok(int(st.now) == 3 and states(st.weeks[3]) == "short,todo,todo", "this week: Tuesday's mile is Monday's run, short; the rest to come", states(st.weeks[3]))
	ok(states(st.weeks[4]) == "todo,todo,todo" and str(st.weeks[4].state) == "ahead", "next week is ahead")
	ok(int(st.daysLeft) == 11 and int(st.weeksLeft) == 2 and bool(st.started) and not bool(st.over), "11 days, 2 weeks to go", [st.daysLeft, st.weeksLeft])
	ok(int(st.weeksOver) == 3 and int(st.weeksKept) == 1, "three weeks gone, one kept in full", [st.weeksOver, st.weeksKept])
	ok(int(st.runsDue) == 7 and int(st.runsDone) == 6, "runs: 6 of 7 whose day has come (the option aside)", [st.runsDone, st.runsDue])
	ok(absf(float(st.doneM) - 24.6 * MI) < 1.0, "every mile run in the plan's weeks", float(st.doneM) / MI)
	ok(absf(float(st.longestM) - 6.5 * MI) < 1.0, "the longest so far")
	ok(int(st.big.of) == 1 and int(st.big.done) == 0, "one big long run in the plan (16 mi), the race is not one", st.big)
	ok(st.next != null and str(st.next.date) == "2031-03-29" and str(st.nextLong.date) == "2031-03-29", "the next run to do, and the next long run", st.next)
	ok(st.phases.size() == 3 and str(st.phases[0].name) == "Base" and int(st.phases[0].weeks) == 3 and absf(float(st.phases[0].longMax) - 8.0 * MI) < 1.0 and absf(float(st.phases[0].longMin) - 5.0 * MI) < 1.0, "phases with their weeks and long runs", st.phases)
	# An open run: its day is past, its week is not.
	var open_st = RacePlan.status(plan, [], "2031-03-05")
	ok(states(open_st.weeks[0]) == "open,todo" and RacePlan.status(plan, [], "2031-03-03").weeks[0].runs[0].state == "today", "a run whose day is past in a week still going is open; on its day it is today's")
	ok(RacePlan.status(plan, [], "2031-04-20").over and states(RacePlan.status(plan, [], "2031-04-20").weeks[4]) == "missed,missed,missed", "after race day everything not run is missed")
	# Two runs on one day are one day's run; the heart rate is weighted by distance.
	var two = RacePlan.day_runs([run("2031-03-08", 2.0, 1200, 140), run("2031-03-08", 4.0, 2400, 155)])
	ok(absf(float(two["2031-03-08"].m) - 6.0 * MI) < 1.0 and int(two["2031-03-08"].sec) == 3600 and absf(float(two["2031-03-08"].hr) - 150.0) < 0.01, "a day's runs added up", two)
	ok(float(RacePlan.day_runs([run("2031-03-08", 2.0, 1200), run("2031-03-08", 4.0)])["2031-03-08"].sec) == 0.0, "no time when one of them has none")
	# With the optional runs counted, the Thursday run is part of the week.
	var on_plan = plan.duplicate(true)
	on_plan["optional"] = true
	var st_on = RacePlan.status(on_plan, log, today)
	ok(states(st_on.weeks[1]) == "done,missed,short" and float(st_on.weeks[1].plannedM) > float(st.weeks[1].plannedM), "counted: the Thursday run is missed and in the week's miles", states(st_on.weeks[1]))
	# An extra run beside the plan is the week's extra miles.
	var extra = RacePlan.status(plan, [run("2031-03-03", 3.0), run("2031-03-05", 2.0), run("2031-03-08", 6.0)], "2031-03-09")
	ok(absf(float(extra.weeks[0].extraM) - 2.0 * MI) < 1.0 and states(extra.weeks[0]) == "done,done", "a third run pairs with nothing: extra miles", extra.weeks[0].extraM)

	# --- the day's plan -----------------------------------------------------------------
	ok(RacePlan.due_on(plan, [], "2031-03-08").size() == 1 and RacePlan.due_on(plan, [], "2031-03-09").is_empty(), "a run is due on its day only")
	ok(RacePlan.due_on(plan, [run("2031-03-03", 3.0), run("2031-03-07", 6.0)], "2031-03-08").is_empty(), "a long run already run the day before is not asked for again")
	# (the user's own case, 2026-12-18: 4 miles on Monday, 9 planned for Saturday: the Monday run is Monday's)
	ok(RacePlan.due_on(plan, [run("2031-03-03", 3.0), run("2031-03-05", 3.0)], "2031-03-08").size() == 1, "a short run earlier in the week is not the long run cut short: the long run is still asked for")
	ok(RacePlan.due_on(plan, [run("2031-03-03", 3.0), run("2031-03-07", 5.0)], "2031-03-08").is_empty() and not RacePlan.can_be({"date": "2031-03-08", "m": 6.0 * MI}, {"date": "2031-03-07", "m": 4.0 * MI}), "five of six miles a day early are the long run; four are not")
	ok(RacePlan.due_on(plan, [], "2031-03-13").is_empty() and RacePlan.due_on(on_plan, [], "2031-03-13").size() == 1, "an optional run is due only when the plan counts it")
	var dp = Missions.day_plan(log, "2031-03-29", {}, settings)
	ok(bool(dp.runToday) and dp.run != null and absf(float(dp.run.targetM) - 16.0 * MI) < 1.0 and str(dp.others[0].discipline) == "run", "the day's plan has the long run on its day", dp.get("run"))
	var dq = Missions.day_plan(log, "2031-03-27", {}, settings)
	ok(not bool(dq.runToday) and dq.others.all(func(o): return str(o.discipline) != "run"), "and no run on a day the plan has none")
	var after = Missions.day_plan(log, "2031-04-20", {}, settings)
	ok(not bool(after.get("run") != null and bool(after.run.get("plan", false))), "after race day the plan plans nothing")
	ok(Dose.run_why(dp.run, "mi").contains("Lakeside Half"), "the run's why names the plan", Dose.run_why(dp.run, "mi"))
	# The days ahead from the Friday of week 4: Saturday's long run, and Monday's run two days after it (a run so
	# soon after another is otherwise left out of the look-ahead), then Thursday's (not optional in week 5).
	var ah = Missions.ahead(log, "2031-03-28", {}, settings, 6)
	var run_days = []
	for a in ah:
		if (a.others as Array).any(func(o): return str(o.discipline) == "run"):
			run_days.append(str(a.date))
	ok(run_days.slice(0, 2) == ["2031-03-29", "2031-03-31"] and (run_days.size() == 2 or run_days == ["2031-03-29", "2031-03-31", "2031-04-03"]), "the days ahead carry every planned run on its day", run_days)

	# --- a run moved to another day of its week -----------------------------------------
	# (2026-12-18: "if I want to change what I'm doing that day, I want to be able to do that easily and have it
	# update and not mess up the timing of things")
	var mv = RacePlan.with_move(settings, "2031-03-08", "2031-03-09")
	ok(bool(mv.ok) and str(RacePlan.moves_of(RacePlan.of(mv.settings)).get("2031-03-08", "")) == "2031-03-09" and RacePlan.moves_of(plan).is_empty(), "the long run moved to Sunday is stored, the plan given is left alone", mv)
	var mplan = RacePlan.of(mv.settings)
	var mst = RacePlan.status(mplan, [], "2031-03-05")
	var mr = mst.weeks[0].runs[1]
	ok(str(mr.date) == "2031-03-09" and str(mr.was) == "2031-03-08" and RacePlan.planned_day(mr) == "2031-03-08" and RacePlan.planned_day(mst.weeks[0].runs[0]) == "2031-03-03", "the week shows it on its new day and keeps the day planned", mr)
	ok(RacePlan.due_on(mplan, [], "2031-03-08").is_empty() and RacePlan.due_on(mplan, [], "2031-03-09").size() == 1, "it is asked for on the new day, not the old")
	var same_weeks = true
	for i in range(1, 5):
		for j in range(plan.weeks[i].runs.size()):
			if str(mst.weeks[i].runs[j].date) != str(plan.weeks[i].runs[j].date) or mst.weeks[i].runs[j].has("was"):
				same_weeks = false
	ok(same_weeks and int(mst.daysLeft) == int(RacePlan.status(plan, [], "2031-03-05").daysLeft), "every other week keeps its days")
	ok(states(RacePlan.status(mplan, [run("2031-03-03", 3.0), run("2031-03-09", 6.0)], "2031-03-10").weeks[0]) == "done,done", "run on the new day, it is done")
	var mdp = Missions.day_plan([], "2031-03-09", {}, mv.settings)
	ok(bool(mdp.runToday) and absf(float(mdp.run.targetM) - 6.0 * MI) < 1.0 and not bool(Missions.day_plan([], "2031-03-08", {}, mv.settings).runToday), "the day's plan follows the move")
	ok(not bool(RacePlan.with_move(settings, "2031-03-08", "2031-03-10").ok) and not bool(RacePlan.with_move(settings, "2031-03-08", "2031-03-02").ok), "a run moves inside its own week only")
	ok(not bool(RacePlan.with_move(settings, "2031-04-06", "2031-04-05").ok) and not bool(RacePlan.with_move(settings, "2031-03-09", "2031-03-08").ok), "race day never moves; a day with no planned run has nothing to move")
	var back = RacePlan.with_move(mv.settings, "2031-03-08", "2031-03-08")
	ok(bool(back.ok) and RacePlan.moves_of(RacePlan.of(back.settings)).is_empty(), "moved back to its own day, the move is gone")
	# A day that has another run: the two change places.
	var sw = RacePlan.with_move(settings, "2031-03-08", "2031-03-03")
	var swst = RacePlan.status(RacePlan.of(sw.settings), [], "2031-03-03")
	ok(bool(sw.ok) and str(sw.swapped) == "2031-03-03" and str(swst.weeks[0].runs[0].kind) == "long" and str(swst.weeks[0].runs[0].date) == "2031-03-03" and str(swst.weeks[0].runs[1].kind) == "short" and str(swst.weeks[0].runs[1].date) == "2031-03-08", "moved onto Monday's run, the two swap days", swst.weeks[0].runs)
	ok(not bool(RacePlan.with_move(settings, "2031-03-31", "2031-04-06").ok), "no run swaps with race day")
	# The days offered: gone-by days are off, its own day once moved off it is "planned", another run's day "taken".
	var md = {}
	for d in RacePlan.move_days(mplan, "2031-03-08", "2031-03-05"):
		md[str(d.date)] = str(d.state)
	ok(md.size() == 7 and md["2031-03-03"] == "past" and md["2031-03-04"] == "past" and md["2031-03-05"] == "free" and md["2031-03-08"] == "planned" and md["2031-03-09"] == "here", "the days a run can move to", md)
	var md2 = {}
	for d in RacePlan.move_days(plan, "2031-03-08", "2031-03-03"):
		md2[str(d.date)] = str(d.state)
	ok(md2["2031-03-03"] == "taken" and md2["2031-03-08"] == "here", "the day of the week's other run is taken (they swap)", md2)
	# A move that points outside the week (a plan brought in again with other dates) is not followed.
	var odd = plan.duplicate(true)
	odd["moves"] = {"2031-03-08": "2031-03-20"}
	ok(str(RacePlan.status(odd, [], "2031-03-05").weeks[0].runs[1].date) == "2031-03-08", "a move out of the week is ignored")

	# --- the plan's runs and the player's own, counted apart -----------------------------
	# (2026-12-18: "it says I've done 0 runs, but for some reason it says I've also ran 4 miles")
	ok(int(extra.runsAll) == 11 and int(extra.runsLogged) == 3 and int(extra.extraRuns) == 1 and absf(float(extra.extraM) - 2.0 * MI) < 1.0 and absf(float(extra.pairedM) - 9.0 * MI) < 1.0 and absf(float(extra.doneM) - 11.0 * MI) < 1.0, "11 planned runs in all; 3 logged, 1 of them the player's own: its miles apart from the plan's", [extra.runsAll, extra.runsLogged, extra.extraRuns, extra.pairedM])
	var lead = RacePlan.from_csv("week,run1_date,run1_miles,run1_kind\n0,2031-05-10,9,long\n1,2031-05-17,10,long\n", "Ten").plan
	var own = RacePlan.status(lead, [run("2031-05-05", 4.0)], "2031-05-08")
	ok(int(own.runsDone) == 0 and int(own.runsLogged) == 1 and int(own.extraRuns) == 1 and float(own.pairedM) == 0.0 and absf(float(own.doneM) - 4.0 * MI) < 1.0 and absf(float(own.longestM) - 4.0 * MI) < 1.0, "a short Monday run before Saturday's long run: no planned run done, one run of the player's own, 4 miles", own)
	ok(int(own.weeks[0].extraRuns) == 1 and int(own.weeks[0].runCount) == 1 and absf(float(own.weeks[0].extraM) - 4.0 * MI) < 1.0, "the week says the same")

	# --- best times from before the log ---------------------------------------------------
	var ob = RunSplits.with_old_best({}, "5k", 1450, "  2023, Lakeside 5K ", 5.0)
	ok(RunSplits.old_bests(ob).size() == 1 and int(RunSplits.old_bests(ob)["5k"].sec) == 1450 and str(RunSplits.old_bests(ob)["5k"].when) == "2023, Lakeside 5K", "a time from before the log is kept with its words", ob)
	ok(RunSplits.old_bests(RunSplits.with_old_best(ob, "5k", 0, "", 6.0)).is_empty() and RunSplits.old_bests(RunSplits.with_old_best(ob, "nope", 100, "", 6.0)).size() == 1 and RunSplits.old_bests({}).is_empty(), "0 takes it off; an unknown distance is not kept")
	ok(RacePlan.parse_goal("2410", 5000.0) == 1450 and RacePlan.parse_goal("145", 21097.5) == 6300 and RacePlan.parse_goal("7.45", 1609.344) == 465, "typed 2410 for a 5K is 24:10, 145 for a half is 1:45:00, 7.45 for a mile is 7:45")

	# --- the goal -----------------------------------------------------------------------
	ok(RacePlan.parse_goal("4.30.00", 42195.0) == 16200 and RacePlan.parse_goal("4:30", 42195.0) == 16200 and RacePlan.parse_goal("430", 42195.0) == 16200 and RacePlan.parse_goal("43000", 42195.0) == 16200, "a marathon's goal typed four ways", [RacePlan.parse_goal("4.30.00", 42195.0), RacePlan.parse_goal("4:30", 42195.0), RacePlan.parse_goal("430", 42195.0), RacePlan.parse_goal("43000", 42195.0)])
	ok(RacePlan.parse_goal("2.05", 21097.5) == 7500 and RacePlan.parse_goal("25.30", 5000.0) == 1530 and RacePlan.parse_goal("", 42195.0) == 0 and RacePlan.parse_goal("abc", 42195.0) == 0, "a half's 2.05 is hours, a 5K's 25.30 minutes")
	var with_goal = RacePlan.with_field(settings, "goalSec", 7500)
	ok(absf(RacePlan.goal_pace(RacePlan.of(with_goal)) - 7500.0 / 21.0975) < 0.01 and RacePlan.goal_pace(plan) == 0.0 and int(RacePlan.of(settings).goalSec) == 0, "the goal's pace; the settings given are not changed")
	var pr = RacePlan.predict(log, today, 21097.5)
	ok(pr != null and str(pr.from.date) == "2031-03-08" and absf(float(pr.sec) - 3700.0 * pow(21097.5 / (6.1 * MI), 1.06)) < 1.0, "an estimate from the best timed run", pr)
	ok(RacePlan.predict([run("2031-03-08", 2.0, 900)], today, 21097.5) == null and RacePlan.predict([run("2030-01-01", 6.0, 3600)], today, 21097.5) == null, "not from a short run or an old one")
	ok(RacePlan.dist(10.0 * MI, "mi") == "10 mi" and RacePlan.dist(26.2 * MI, "mi") == "26.2 mi" and RacePlan.dist(10.0 * MI, "km") == "16.1 km", "distances whole where they are whole", [RacePlan.dist(10.0 * MI, "mi"), RacePlan.dist(26.2 * MI, "mi"), RacePlan.dist(10.0 * MI, "km")])
	var bars = RacePlan.long_bars(st)
	ok(bars.size() == 5 and bool(bars[4].race) and float(bars[0].done) > 0.0 and str(bars[2].state) == "done", "the long runs as bars", bars)

	# --- the watch's numbers ------------------------------------------------------------
	ok(WatchStats.read("vo2", "47.5", "mi") == 47.5 and WatchStats.read("vo2", "5", "mi") == null and WatchStats.read("vo2", "x", "mi") == null and WatchStats.read("vo2", "", "mi") == null, "a number in range, or null")
	ok(WatchStats.read("marathonSec", "4.25", "mi") == 15900.0 and WatchStats.read("marathonSec", "4.25.10", "mi") == 15910.0 and WatchStats.read("halfSec", "2.05", "mi") == 7500.0 and WatchStats.read("fiveKSec", "25.30", "mi") == 1530.0 and WatchStats.read("tenKSec", "55", "mi") == 3300.0, "predicted times as typed", [WatchStats.read("marathonSec", "4.25", "mi"), WatchStats.read("halfSec", "2.05", "mi"), WatchStats.read("fiveKSec", "25.30", "mi"), WatchStats.read("tenKSec", "55", "mi")])
	var pace = WatchStats.read("ltPace", "9.30", "mi")
	ok(pace != null and absf(float(pace) - 570.0 / 1.609344) < 0.01 and WatchStats.read("ltPace", "5.50", "km") == 350.0, "a pace is for the player's mile or kilometre, kept a kilometre", pace)
	ok(WatchStats.said("marathonSec", 15910.0, "mi") == "4:25:10" and WatchStats.said("restHr", 48.0, "mi") == "48 bpm" and WatchStats.said("vo2", 47.5, "mi") == "47.5" and WatchStats.said("vo2", 48.0, "mi") == "48" and WatchStats.said("ltPace", 570.0 / 1.609344, "mi") == "9:30 /mi", "said back", [WatchStats.said("marathonSec", 15910.0, "mi"), WatchStats.said("restHr", 48.0, "mi"), WatchStats.said("vo2", 47.5, "mi"), WatchStats.said("ltPace", 570.0 / 1.609344, "mi")])
	ok(WatchStats.read("ltPace", WatchStats.typed("ltPace", float(pace), "mi"), "mi") != null and absf(float(WatchStats.read("ltPace", WatchStats.typed("ltPace", float(pace), "mi"), "mi")) - float(pace)) < 0.4 and WatchStats.typed("marathonSec", 15910.0, "mi") == "4:25:10", "what a box shows reads back as itself")
	var list = WatchStats.with_day([], "2031-03-01", {"vo2": 46.0, "marathonSec": 16500.0, "restHr": 52.0}, "w1", 10)
	list = WatchStats.with_day(list, "2031-03-20", {"vo2": 47.5, "marathonSec": 15910.0}, "w2", 20)
	ok(list.size() == 2 and WatchStats.count(list[0]) == 3, "a day's numbers kept")
	list = WatchStats.with_day(list, "2031-03-20", {"restHr": 50.0, "hrv": 61.0, "vo2": 48.0}, "w3", 30)
	ok(list.size() == 2 and str(list[1].id) == "w2" and float(list[1].vo2) == 48.0 and float(list[1].marathonSec) == 15910.0 and float(list[1].hrv) == 61.0, "the same day again changes that day's entry, the rest of it kept", list[1])
	var ch = WatchStats.change(list, "vo2")
	ok(ch != null and float(ch.now) == 48.0 and float(ch.was) == 46.0 and ch.good == true and WatchStats.change_words("vo2", ch, "mi") == "+2 since Mar 1", "VO2 max up is good", [ch, WatchStats.change_words("vo2", ch, "mi")])
	var cm = WatchStats.change(list, "marathonSec")
	ok(cm.good == true and WatchStats.change_words("marathonSec", cm, "mi") == "9:50 quicker since Mar 1", "a predicted time down is good", WatchStats.change_words("marathonSec", cm, "mi"))
	ok(WatchStats.change(list, "restHr").good == true and WatchStats.change(list, "hrv").good == null and WatchStats.change_words("hrv", WatchStats.change(list, "hrv"), "mi") == "" and WatchStats.change(list, "hill") == null, "resting heart rate down is good; one value has no change; none is null")
	list = WatchStats.with_day(list, "2031-03-20", {"vo2": null, "marathonSec": null, "restHr": null, "hrv": null}, "w4", 40)
	ok(list.size() == 1 and str(list[0].date) == "2031-03-01", "a day left with no number goes")
	ok(WatchStats.without(list, "w1").is_empty(), "a day taken off")
	var parsed = WatchStats.parse([{"id": "a", "date": "2031-03-02", "vo2": 47, "junk": 1, "restHr": 900}, {"id": "b", "date": "2031-03-01", "at": 5, "hrv": 60}, {"date": "2031-03-03", "vo2": 40}, "x", {"id": "c", "date": "2031-03-04"}])
	ok(parsed.size() == 2 and str(parsed[0].id) == "b" and not parsed[1].has("junk") and not parsed[1].has("restHr") and float(parsed[1].vo2) == 47.0, "a stored list keeps only what it knows, oldest first", parsed)
	ok(WatchStats.series(parsed, "vo2").size() == 1 and WatchStats.on_day(parsed, "2031-03-01") != null and WatchStats.on_day(parsed, "2031-03-09") == null, "a number's days")

	# --- two devices --------------------------------------------------------------------
	var base = {"sessions": [], "watch": [{"id": "w1", "date": "2031-03-01", "at": 10, "vo2": 46.0}], "settings": {"race": plan}, "updatedAt": 100}
	var mine = base.duplicate(true)
	mine.watch.append({"id": "w2", "date": "2031-03-10", "at": 20, "vo2": 47.0})
	mine["updatedAt"] = 200
	var theirs = base.duplicate(true)
	theirs.watch.append({"id": "w3", "date": "2031-03-12", "at": 30, "restHr": 50.0})
	theirs.settings.race["goalSec"] = 7500
	theirs["updatedAt"] = 300
	var merged = SaveMerge.merge(base, mine, theirs)
	ok(merged.watch.size() == 3 and int(merged.settings.race.goalSec) == 7500 and merged.settings.race.weeks.size() == 5, "watch days typed on two devices are all kept; the goal set on one reaches the other", [merged.watch.size(), merged.settings.race.get("goalSec")])

	print("RACEPLAN: %d/%d passed" % [passed, total])
	quit(0 if passed == total else 1)
