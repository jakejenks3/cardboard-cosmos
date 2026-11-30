extends SceneTree
## Unit test for optional lifts (Dose.mark_optional): a planned lift of a muscle being built whose week is full
## already, and what the plan, the boxes, the missions, the picks, the morning text and the look-ahead make of it.
##   godot --headless --path . --script res://tests/optional_test.gd
## Prints OPTIONAL: X/Y passed and exits with 1 when anything fails.

var passed = 0
var total = 0
var _n = 0


func ok(cond: bool, what: String, detail = "") -> void:
	total += 1
	if cond:
		passed += 1
	else:
		print("FAIL  %s  %s" % [what, str(detail)])


func lift(date: String, exercises: Dictionary) -> Dictionary:
	_n += 1
	var exs = []
	for name in exercises:
		var sets = []
		for st in exercises[name]:
			sets.append({"reps": st[0], "weightKg": float(st[1])})
		exs.append({"name": name, "sets": sets})
	return {"id": "s%d" % _n, "discipline": "lift", "date": date, "createdAt": 1700000000000 + _n, "source": "manual", "exercises": exs}


func sets_of(n: int, reps: int, kg: float) -> Array:
	var out = []
	for i in range(n):
		out.append([reps, kg])
	return out


func named(lifts: Array, name: String):
	for l in lifts:
		if str(l.name) == name:
			return l
	return null


func _init() -> void:
	# Pull, push, legs for two weeks; the push days have EIGHT sets of pushdowns, so the triceps' week is full.
	var PUSH = {"Chest Fly - Cable": sets_of(3, 12, 15), "Arnold Press - Dumbbell": sets_of(3, 8, 20), "Lateral Raise - Dumbbell": sets_of(3, 12, 8), "Tricep Pushdown": sets_of(8, 10, 30)}
	var PULL = {"Bent Over Row - Barbell": sets_of(3, 8, 60), "Lat Pulldown": sets_of(3, 10, 50), "Bicep Curl - Dumbbell": sets_of(3, 10, 12)}
	var LEGS = {"Squat - Barbell": sets_of(8, 5, 100), "Romanian Deadlift - Barbell": sets_of(3, 5, 80), "Calf Raise": sets_of(3, 12, 60)}
	var log = []
	var kinds = [PULL, PUSH, LEGS]
	var i = 0
	for d in ["2026-11-09", "2026-11-10", "2026-11-11", "2026-11-12", "2026-11-13", "2026-11-14", "2026-11-16", "2026-11-17", "2026-11-18", "2026-11-19", "2026-11-20", "2026-11-21", "2026-11-22"]:
		log.append(lift(d, kinds[i % 3]))
		i += 1
	var today = "2026-11-23"
	var marks = {}
	var off = {"weightUnit": "kg", "distanceUnit": "km", "split": "pull_push_legs", "weeklyGoal": 3}
	var st = off.duplicate()
	st["focus"] = "upper"
	var no = st.duplicate()
	no["optionalLifts"] = false
	var state = {"levels": {"hero": {"level": 10}}, "sessionXp": {}, "body": {"entries": 0}}

	# --- the plan ---
	var plan = Missions.day_plan(log, today, marks, st)
	var plain = Missions.day_plan(log, today, marks, no)
	var none = Missions.day_plan(log, today, marks, off)
	var pd = named(plan.lifts, "Tricep Pushdown")
	ok(plan.kind == "push" and pd != null and Missions.is_optional(pd) and str(pd.optional.part) == "triceps" and float(pd.optional.have) >= 16.0 and is_equal_approx(float(pd.optional.max), 16.0), "a push day: the pushdown is optional, the triceps have had their week", pd.get("optional") if pd != null else plan.lifts.map(func(l): return str(l.name)))
	ok(plan.lifts.filter(func(l): return Missions.is_optional(l)).size() == 1, "and it is the only one", plan.lifts.filter(func(l): return Missions.is_optional(l)).map(func(l): return str(l.name)))
	ok(plan.lifts.map(func(l): return str(l.name)) == plain.lifts.map(func(l): return str(l.name)), "the plan's lifts and their order are as without the marks")
	ok(not plain.lifts.any(func(l): return Missions.is_optional(l)) and not none.lifts.any(func(l): return Missions.is_optional(l)), "switched off, or with no focus: nothing is optional")
	ok(Missions.optional_why(pd).begins_with("Triceps: ") and Missions.optional_why(pd).ends_with("of 8-16 sets this week already") and Missions.optional_why(plan.lifts[0]) == "", "why, in words", Missions.optional_why(pd))
	ok(Dose.planned_sets(pd, marks) == 0 and Dose.planned_sets(named(plain.lifts, "Tricep Pushdown"), marks) == 8, "it counts no sets for today")
	var tri = plan.doseToday.filter(func(d): return str(d.part) == "triceps")
	var tri_plain = plain.doseToday.filter(func(d): return str(d.part) == "triceps")
	ok(not tri.is_empty() and not tri_plain.is_empty() and is_equal_approx(float(tri_plain[0].today) - float(tri[0].today), 8.0), "the day's sum leaves its sets out", [tri, tri_plain])

	# --- a kept muscle's lift is never optional (the legs keep the volume they have) ---
	var leg_log = log.duplicate()
	leg_log.append(lift("2026-11-23", PUSH))
	var legs = Missions.day_plan(leg_log, "2026-11-24", marks, st)
	ok(legs.kind == "legs" and not legs.lifts.any(func(l): return Missions.is_optional(l)), "a leg day with 16 squat sets in the week: nothing optional", legs.lifts.map(func(l): return [str(l.name), l.get("optional")]))

	# --- a day is never all optional ---
	var only = [{"name": "Tricep Pushdown", "pt": false, "last": {"date": "2026-11-20", "sets": [{"reps": 10, "weightKg": 30.0}, {"reps": 10, "weightKg": 30.0}, {"reps": 10, "weightKg": 30.0}]}}]
	Dose.mark_optional(only, log, today, marks, st)
	ok(not Missions.is_optional(only[0]), "the only lift of a day stays required")
	var two = [only[0].duplicate(true), {"name": "Tricep Extension - Overhead dumbbell", "pt": false, "last": {"date": "2026-11-20", "sets": [{"reps": 10, "weightKg": 15.0}]}}]
	Dose.mark_optional(two, log, today, marks, st)
	ok(not Missions.is_optional(two[0]) and Missions.is_optional(two[1]), "of two that would both be optional, the first stays required", two.map(func(l): return l.get("optional")))

	# --- the boxes, the missions, the picks ---
	var boxes = Missions.day_boxes(plan, log, today)
	var boxes_plain = Missions.day_boxes(plain, log, today)
	ok(boxes.size() == boxes_plain.size() - 1 and not boxes.any(func(b): return str(b.what) == "Tricep Pushdown"), "no box of the day for it", boxes.map(func(b): return str(b.what)))
	var data = {"sessions": log, "pt": marks, "settings": st, "reading": [], "now": today}
	var day = Missions.daily(today, data, state, [])
	ok(not day.any(func(m): return str(m.id).contains(":beat:") and str(m.id).ends_with(Xp.normalize_exercise("Tricep Pushdown"))), "no challenge on it", day.map(func(m): return str(m.id)))
	var pk = Missions.picks(plan, log, today)
	var pl = pk.filter(func(r): return str(r.kind) != "new")
	ok(not pl.is_empty() and str(pl[-1].name) == "Tricep Pushdown" and str(pl[-1].kind) == "optional" and str(pl[-1].optional) != "" and pk.filter(func(r): return str(r.kind) == "optional").size() == 1, "the Log tab's plan card has it last of the lifts, as optional", pk.map(func(r): return [str(r.name), str(r.kind)]))
	ok(pk.filter(func(r): return str(r.kind) != "optional").all(func(r): return str(r.get("optional", "")) == ""), "the other rows are plain")

	# --- the morning text, a prep from the plan, the look-ahead ---
	var text = Missions.morning_text(plan, day, "kg")
	ok(text.contains("Optional today: Tricep Pushdown (triceps: ") and not text.contains("\nTricep Pushdown: "), "the morning text says it in one line", text)
	var prep = Prep.from_plan(plan.lifts, 2.5)
	ok(not prep.any(func(x): return str(x.name) == "Tricep Pushdown") and prep.size() == plan.lifts.size() - 1, "a prep made from the plan leaves it out", prep.map(func(x): return str(x.name)))
	var pretend = Missions.pretend_lift(log, today, plan, true)
	ok(pretend != null and not pretend.exercises.any(func(e): return str(e.name) == "Tricep Pushdown") and pretend.exercises.size() >= 3, "the look-ahead does not count on it", pretend.exercises.map(func(e): return str(e.name)) if pretend != null else null)

	# --- logging today does not move the marks ---
	var logged = log.duplicate()
	logged.append(lift(today, {"Arnold Press - Dumbbell": sets_of(3, 8, 20), "Tricep Pushdown": sets_of(3, 10, 30)}))
	var later = Missions.day_plan(logged, today, marks, st)
	ok(later.lifts.map(func(l): return [str(l.name), Missions.is_optional(l)]) == plan.lifts.map(func(l): return [str(l.name), Missions.is_optional(l)]), "the marks do not move while the day is logged")
	ok(Missions.lift_done(named(later.lifts, "Tricep Pushdown"), later, logged, today) != "", "and an optional lift that is done is done")
	ok(not log.any(func(s): return s.exercises.any(func(e): return e.has("optional"))), "the log is untouched")
	print("OPTIONAL: %d/%d passed" % [passed, total])
	quit(0 if passed == total else 1)
