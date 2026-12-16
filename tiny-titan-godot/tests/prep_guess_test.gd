extends SceneTree
## Unit test for game/prep_guess.gd: the day's lifts from the player's own last days of that kind.
##   godot --headless --path . --script res://tests/prep_guess_test.gd
## Prints PREPGUESS: X/Y passed and exits with 1 when anything fails. Made-up workouts.

var passed = 0
var total = 0
var _n = 0


func ok(cond: bool, what: String, detail = "") -> void:
	total += 1
	if cond:
		passed += 1
	else:
		print("FAIL  %s  %s" % [what, str(detail)])


func lift_day(date: String, names: Array) -> Dictionary:
	_n += 1
	var exs = []
	for n in names:
		exs.append({"name": n, "sets": [{"reps": 8, "weightKg": 20.0}, {"reps": 8, "weightKg": 20.0}]})
	return {"id": "s%d" % _n, "date": date, "discipline": "lift", "exercises": exs, "createdAt": 1000 + _n}


func names_of(list: Array) -> Array:
	return list.map(func(l): return str(l.name))


func _init() -> void:
	var cycle = Missions.split_cycle("pull_push_legs")
	var PUSH = ["Bench Press - Barbell", "Lateral Raise - Dumbbell", "Tricep Pushdown - Rope"]
	var LEGS = ["Squat - Barbell", "Calf Raise - Barbell"]
	var log = [
		lift_day("2026-11-10", ["Bicep Curl - Dumbbell", "Shrug - Dumbbell"]),
		lift_day("2026-11-30", ["Lat Pulldown - Single arm home", "Bicep Curl - Reclined", "Rear Delt Fly - Dumbbell", "Shrug - Dumbbell"]),
		lift_day("2026-12-01", PUSH),
		lift_day("2026-12-02", LEGS),
		lift_day("2026-12-03", ["Bent Over Row - Barbell", "Bicep Curl - Reclined", "Lat Pulldown - Single arm home", "Hammer Curl - Cross body", "Shrug - Dumbbell"]),
		lift_day("2026-12-04", PUSH),
		lift_day("2026-12-05", LEGS),
		lift_day("2026-12-06", ["Bent Over Row - Barbell", "Bicep Curl - Reclined", "Lat Pulldown - Single arm home", "Hammer Curl - Plate", "Face Pull - Cable"]),
		lift_day("2026-12-07", PUSH),
		lift_day("2026-12-08", LEGS),
	]
	var today = "2026-12-09"
	var days = PrepGuess.days_of_kind(log, today, "pull", cycle, {}, null, {})
	ok(days.size() == 4 and str(days[0].date) == "2026-12-06", "pull days, newest first", days.map(func(d): return d.date))

	var g = PrepGuess.likely(log, today, {}, "pull", cycle, {}, null)
	var got = names_of(g)
	ok(got == ["Bent Over Row - Barbell", "Bicep Curl - Reclined", "Lat Pulldown - Single arm home", "Hammer Curl - Plate", "Face Pull - Cable", "Shrug - Dumbbell"], "the last pull day in its order, and a movement of both days before it", got)
	ok(not got.has("Rear Delt Fly - Dumbbell"), "a movement of one older day only is left out")
	ok(str(g[3].name) == "Hammer Curl - Plate", "a movement the way it was done last")
	ok(bool(g[0].get("fromDays", false)) and str(g[0].why).begins_with("Your last pull day"), "said where it comes from", g[0].why)
	ok(g[0].last.sets.size() == 2 and str(g[0].last.date) == "2026-12-06", "last time's sets", g[0].last)

	# a replaced movement: on both older days but its body part came in new on the newest
	var log2 = log.duplicate()
	log2[7] = lift_day("2026-12-06", ["Bent Over Row - Barbell", "Bicep Curl - Reclined", "Lat Pulldown - Single arm home", "Hammer Curl - Plate", "Upright Row - Barbell"])
	var got2 = names_of(PrepGuess.likely(log2, today, {}, "pull", cycle, {}, null))
	ok(not got2.has("Shrug - Dumbbell") or Missions.part_of("Upright Row - Barbell") != Missions.part_of("Shrug - Dumbbell"), "a movement replaced on the newest day stays out", got2)

	# taken out of the suggestion twice: left out until it is logged again
	var st = {}
	var d1 = PrepGuess.with_drop({}, "Face Pull - Cable", "2026-12-07", today)
	st[PrepGuess.DROP_KEY] = PrepGuess.with_drop({PrepGuess.DROP_KEY: d1}, "Face Pull - Cable", "2026-12-08", today)
	ok((st[PrepGuess.DROP_KEY] as Dictionary).size() == 1 and (st[PrepGuess.DROP_KEY].values()[0] as Array).size() == 2, "drops kept by movement and date", st)
	var with_drops = names_of(PrepGuess.likely(log, today, {}, "pull", cycle, st, null))
	ok(not with_drops.has("Face Pull - Cable"), "a lift taken out twice is no longer suggested", with_drops)
	var once = {}
	once[PrepGuess.DROP_KEY] = PrepGuess.with_drop({}, "Face Pull - Cable", "2026-12-07", today)
	ok(names_of(PrepGuess.likely(log, today, {}, "pull", cycle, once, null)).has("Face Pull - Cable"), "once is not enough")
	var log3 = log.duplicate()
	log3.append(lift_day("2026-12-08", ["Face Pull - Cable"]))
	ok(PrepGuess.skipped(st, log3, today).is_empty(), "logged again after the drops: suggested again")
	var dup = PrepGuess.with_drop(st, "Face Pull - Cable", "2026-12-08", today)
	ok((dup.values()[0] as Array).size() == 2, "a date counted once")
	ok(PrepGuess.with_drop({PrepGuess.DROP_KEY: {"x": ["2026-08-01"]}}, "Face Pull - Cable", "2026-12-08", today).has("x") == false, "old drops go")

	# an idea for a lift done the same way every time lately
	var ideas = PrepGuess.likely(log, today, {}, "pull", cycle, {}, null).filter(func(l): return l.has("idea"))
	ok(not ideas.is_empty() and str(ideas[0].name) == "Bicep Curl - Reclined", "an idea on a lift done the same way three times", ideas.map(func(l): return l.name))
	ok(not ideas.is_empty() and str(ideas[0].idea.name) == "Bicep Curl - Dumbbell", "the player's own other way, not done for weeks", ideas[0].idea if not ideas.is_empty() else null)
	ok(ideas.size() <= PrepGuess.IDEAS, "two ideas at most")

	# no day of the kind: nothing (the plan guesses as before)
	ok(PrepGuess.likely(log.slice(0, 1), today, {}, "legs", cycle, {}, null).is_empty(), "no leg day yet: nothing")

	# in the day's plan
	var p = Missions.day_plan(log, today, {}, {"split": "pull_push_legs", "guess": "recent", "focus": "upper"})
	ok(bool(p.guessed) and str(p.kind) == "pull", "the plan is guessed on a pull day", [p.guessed, p.kind])
	ok(names_of(p.lifts).slice(0, 4) == ["Bent Over Row - Barbell", "Bicep Curl - Reclined", "Lat Pulldown - Single arm home", "Hammer Curl - Plate"], "the plan's lifts are the guess", names_of(p.lifts))
	ok(not p.lifts.any(func(l): return l.has("dose")), "no extra lift of the focus", names_of(p.lifts))
	ok(not p.lifts.any(func(l): return l.get("optional") is Dictionary), "none optional")
	var prep = Prep.from_plan(p.lifts, 2.5)
	ok(prep.size() == p.lifts.size(), "the prep keeps every lift", [prep.size(), p.lifts.size()])
	ok(prep.any(func(x): return x.get("idea") is Dictionary), "the idea goes with the prep")
	ok(prep[0].sets.size() == 2 and int(prep[0].sets[0].reps) == 8 and is_equal_approx(float(prep[0].sets[0].weightKg), 20.0), "a guessed lift starts as it was done last time, every set", prep[0].sets)
	var old = Missions.day_plan(log, today, {}, {"split": "pull_push_legs", "focus": "upper"})
	ok(not bool(old.guessed), "without settings.guess the plan is as before")

	# at a gym: its days first
	var gym = {"id": "y", "name": "Y", "station": "LF", "gear": ["cable", "machine"], "brands": {"cable": ["LF"], "machine": ["Hammer Strength"]}}
	var log4 = log.duplicate()
	log4.append(lift_day("2026-11-20", ["Seated Row - Hammer Strength machine", "Lateral Raise - LF cable", "Bicep Curl - Bayesian LF cable"]))
	var at_y = PrepGuess.likely(log4, today, {}, "pull", cycle, {"dayGyms": {}}, gym)
	ok(names_of(at_y).has("Seated Row - Hammer Strength machine"), "at a gym, its own pull day comes first", names_of(at_y))
	print("PREPGUESS: %d/%d passed" % [passed, total])
	quit(0 if passed == total else 1)
