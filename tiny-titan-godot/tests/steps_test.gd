extends SceneTree
## Unit test for a lift's own weight jump (game/steps.gd) and the big-jump rule of the aim (LiftTrend.next_target).
##   godot --headless --path . --script res://tests/steps_test.gd   (with TINY_TITAN_DATA set to a throwaway folder)
## Prints STEPS: X/Y passed and exits with 1 when anything fails.

var passed = 0
var total = 0


func ok(cond: bool, what: String, detail = "") -> void:
	total += 1
	if cond:
		passed += 1
	else:
		print("FAIL  %s  %s" % [what, str(detail)])


func _init() -> void:
	_run()


func lb(v: float) -> float:
	return Fmt.unit_to_kg(v, "lb")


## A history ([{date, sets}] newest first) of days at these weights (lb), 3 x 10 each.
func hist_lb(weights: Array) -> Array:
	var out = []
	var d = 20
	for w in weights:
		out.append({"date": "2026-11-%02d" % d, "id": "s%d" % d, "sets": [{"reps": 10, "weightKg": lb(float(w))}, {"reps": 10, "weightKg": lb(float(w))}, {"reps": 10, "weightKg": lb(float(w))}]})
		d -= 1
	return out


func sets_lb(rows: Array) -> Array:
	var out = []
	for r in rows:
		out.append({"reps": int(r[0]), "weightKg": lb(float(r[1]))})
	return out


func _run() -> void:
	var LB = {"weightUnit": "lb"}
	var KG = {"weightUnit": "kg"}
	# --- the default ---
	var d0 = Steps.of(LB, "Lateral Raise - Dumbbell", [])
	ok(is_equal_approx(float(d0.step), 5.0) and str(d0.how) == "default" and is_equal_approx(float(d0.kg), lb(5.0)), "nothing known: the usual 5 lb", d0)
	ok(is_equal_approx(float(Steps.of(KG, "Lateral Raise - Dumbbell", []).step), 2.5), "or 2.5 kg")

	# --- worked out from the weights used ---
	ok(is_equal_approx(Steps.inferred(hist_lb([20, 15, 15, 25]), "lb", "Lateral Raise - Dumbbell"), 5.0), "15, 20, 25 lb: a step of 5")
	ok(is_equal_approx(Steps.inferred(hist_lb([42.5, 35, 27.5]), "lb", "Tricep Pushdown - Rope"), 7.5), "27.5, 35, 42.5 lb: a step of 7.5")
	ok(is_equal_approx(Steps.inferred(hist_lb([12.5, 15]), "lb", "Lateral Raise - Dumbbell"), 2.5), "12.5 and 15 lb: a step of 2.5")
	ok(Steps.inferred(hist_lb([15, 15, 15]), "lb", "Lateral Raise - Dumbbell") == 0.0, "one weight only: cannot tell")
	ok(Steps.inferred(hist_lb([10, 30]), "lb", "Lat Pulldown - Cable") == 0.0, "10 and 30 lb, seen once: not a 20 lb stack")
	ok(is_equal_approx(Steps.inferred(hist_lb([70, 55, 40]), "lb", "Lat Pulldown - Cable"), 15.0), "40, 55, 70 lb: 15 lb plates, seen twice")
	ok(Steps.inferred(hist_lb([225, 185, 135]), "lb", "Bench Press - Barbell") == 0.0, "a barbell lift is never worked out (plates make any step)")
	ok(Steps.inferred(hist_lb([33, 20]), "lb", "Lat Pulldown - Cable") == 0.0, "a gap no equipment comes in (13 lb): cannot tell")
	var d1 = Steps.of(LB, "Tricep Pushdown - Rope", hist_lb([42.5, 35, 27.5]))
	ok(str(d1.how) == "log" and is_equal_approx(float(d1.step), 7.5), "of(): from the log", d1)

	# --- the player's own ---
	var m = {"weightUnit": "lb", Steps.KEY: Steps.with_mark(LB, "Lateral Raise - Dumbbell", 2.5, "lb")}
	var d2 = Steps.of(m, "lateral raise - dumbbell", hist_lb([20, 15]))
	ok(str(d2.how) == "set" and is_equal_approx(float(d2.step), 2.5), "the player's own step wins", d2)
	var off = {"weightUnit": "lb", Steps.KEY: Steps.with_mark(m, "Lateral Raise - Dumbbell", 0.0, "lb")}
	ok(Steps.marks(off).is_empty() and str(Steps.of(off, "Lateral Raise - Dumbbell", hist_lb([20, 15])).how) == "log", "taken off: worked out again")
	var mkg = {"weightUnit": "kg", Steps.KEY: m[Steps.KEY]}
	ok(is_equal_approx(Steps.marked(mkg, "Lateral Raise - Dumbbell", "kg"), lb(2.5)), "a step set in lb reads in kg after a change of unit")
	var rn = Steps.renamed(m, "Lateral Raise - Dumbbell", "Lateral Raise - Seated dumbbell", false)
	ok(rn.has(Steps.key("Lateral Raise - Seated dumbbell")) and not rn.has(Steps.key("Lateral Raise - Dumbbell")), "renamed, a lift keeps its step", rn)

	# --- the tag on copies of sets ---
	var sets = sets_lb([[10, 100], [10, 100], [10, 100]])
	var tagged = Steps.tag_sets(sets, lb(7.5))
	ok(is_equal_approx(Steps.of_sets(tagged, lb(5.0)), lb(7.5)) and is_equal_approx(Steps.of_sets(sets, lb(5.0)), lb(5.0)) and not (sets[0] as Dictionary).has(Steps.TAG), "sets carry the step; the ones given are left alone")
	ok(is_same(Steps.tag_for(sets, LB, {}, "Bench Press - Barbell", lb(5.0)), sets), "nothing to say: the same sets")
	var t75 = LiftTrend.next_target(tagged, lb(5.0))
	ok(str(t75.kind) == "weight" and is_equal_approx(float(t75.addKg), lb(7.5)), "the aim steps by the lift's own jump (100 lb + 7.5)", t75)

	# --- a small jump: as it always was ---
	var t1 = LiftTrend.next_target(sets_lb([[8, 185], [8, 185], [8, 185]]), lb(5.0))
	ok(str(t1.kind) == "weight" and is_equal_approx(float(t1.addKg), lb(5.0)) and int(t1.reps) == 8 and not t1.has("big"), "185 lb, all sets level: +5 lb at the same reps", t1)

	# --- a big jump: more reps first ---
	ok(LiftTrend.ready_reps(lb(15.0), lb(5.0), 8) == LiftTrend.HIGH_REPS and LiftTrend.ready_reps(lb(40.0), lb(5.0), 8) == 13, "the reps to reach first: 15 at 15 lb, 13 at 40 lb", [LiftTrend.ready_reps(lb(15.0), lb(5.0), 8), LiftTrend.ready_reps(lb(40.0), lb(5.0), 8)])
	var b1 = LiftTrend.next_target(sets_lb([[12, 40], [12, 40], [12, 40]]), lb(5.0))
	ok(str(b1.kind) == "reps" and int(b1.reps) == 13 and bool(b1.get("big", false)) and int(b1.ready) == 13, "40 lb x 12 on every set: one more rep, not +5 lb", b1)
	var b2 = LiftTrend.next_target(sets_lb([[13, 40], [13, 40], [13, 40]]), lb(5.0))
	ok(str(b2.kind) == "weight" and is_equal_approx(float(b2.addKg), lb(5.0)) and int(b2.reps) == LiftTrend.BIG_DOWN_TO and int(b2.sets[0].reps) == 8, "at 13 a set: +5 lb, back to 8 reps", b2)
	var b3 = LiftTrend.next_target(sets_lb([[15, 15], [15, 15], [15, 15]]), lb(5.0))
	ok(str(b3.kind) == "weight" and bool(b3.get("heavier", false)) and int(b3.reps) == LiftTrend.DOWN_TO, "at 15 a set the old rule still takes over (heavier, down to 10)", b3)
	# a weighted pull-up: the body is part of the load, so +5 lb is a small jump
	var wp = Steps.tag_sets(sets_lb([[6, 10], [6, 10], [6, 10]]), 0.0, 80.0)
	var b4 = LiftTrend.next_target(wp, lb(5.0))
	ok(str(b4.kind) == "weight" and not b4.has("big") and int(b4.reps) == 6, "a weighted pull-up (body in the load): +5 lb at the same reps", b4)
	# both sides added up: the reps to reach are doubled
	var lr = Sides.tag_sets(sets_lb([[24, 15], [24, 15], [24, 15]]), 2)
	var b5 = LiftTrend.next_target(lr, lb(5.0))
	ok(str(b5.kind) == "reps" and int(b5.reps) == 25 and int(b5.ready) == 30, "L+R: 12 a side is not there yet (15 a side)", b5)
	# a heavy / light day: the top of the range waits for the reps too
	var rg = LiftTrend.tag_range(sets_lb([[12, 40], [12, 40], [12, 40]]), "light")
	var b6 = LiftTrend.next_target(rg, lb(5.0))
	ok(str(b6.kind) == "reps" and int(b6.reps) == 13 and not b6.has("range"), "a light day at the top of 10-12 with a big jump: a 13th rep, no '10-12' over it", b6)
	var rg2 = LiftTrend.tag_range(sets_lb([[12, 185], [12, 185], [12, 185]]), "light")
	var b7 = LiftTrend.next_target(rg2, lb(5.0))
	ok(str(b7.kind) == "weight" and int(b7.reps) == 10 and str(b7.get("range", "")) == "light", "with a small jump the range works as before", b7)

	# --- the day's plan carries it ---
	var sessions = []
	var day = 1
	for w in [27.5, 35.0, 42.5]:
		sessions.append({"id": "p%d" % day, "date": "2026-11-%02d" % (day * 7), "discipline": "lift", "createdAt": day,
			"exercises": [{"name": "Tricep Pushdown - Rope", "sets": sets_lb([[10, w], [10, w], [10, w]])}, {"name": "Bench Press - Barbell", "sets": sets_lb([[5, 185], [5, 185]])}]})
		day += 1
	var plan = Missions.day_plan(sessions, "2026-11-28", {}, {"weightUnit": "lb"})
	var pd = null
	for l in plan.lifts:
		if str(l.name) == "Tricep Pushdown - Rope":
			pd = l
	ok(pd != null and is_equal_approx(Steps.of_sets(pd.last.sets, 0.0), lb(7.5)) and is_equal_approx(Steps.of_sets(pd.options[0].last, 0.0), lb(7.5)), "the planned pushdown's sets carry its 7.5 lb jump", pd.last.sets if pd != null else plan.lifts.map(func(l): return str(l.name)))
	ok(sessions[2].exercises[0].sets.all(func(x): return not x.has(Steps.TAG)), "the log is never tagged")
	print("STEPS: %d/%d passed" % [passed, total])
	quit(0 if passed == total else 1)
