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
	# (2026-12-16: the movements of the last 4 pull days done on two of them or on the newest, in their usual order)
	ok(got.size() == 6 and got.slice(0, 3) == ["Bent Over Row - Barbell", "Bicep Curl - Reclined", "Lat Pulldown - Single arm home"] and got.has("Shrug - Dumbbell") and got.has("Face Pull - Cable") and got.has("Hammer Curl - Plate"), "the pull days' movements: on two of them or on the newest", got)
	ok(not got.has("Rear Delt Fly - Dumbbell"), "a movement of one older day only is left out")
	ok(str(g[3].name) == "Hammer Curl - Plate", "a movement the way it was done last")
	ok(bool(g[0].get("fromDays", false)) and str(g[0].why) == "Your last 4 pull days", "said where it comes from", g[0].why)
	ok(g[0].last.sets.size() == 2 and str(g[0].last.date) == "2026-12-06", "last time's sets", g[0].last)

	# A leg day with a few upper lifts after its squats stays a leg day, and lends a push day nothing (2026-12-16, the
	# user: "it gave me a bunch of leg stuff on push day").
	var mixed = lift_day("2026-12-08", ["Squat - Barbell", "Calf Raise - Barbell", "Leg Curl - Lying", "Oblique Raise - Dumbbell", "Tricep Pushdown - Rope", "Overhead Press - Barbell", "Lateral Raise - Dumbbell"])
	ok(Missions.kind_of_day(mixed.exercises, cycle) == "legs", "squats first and a few push lifts after: a leg day", Missions.kind_of_day(mixed.exercises, cycle))
	ok(PrepGuess.fit_of("Oblique Raise - Dumbbell", "push", {}) == "any" and PrepGuess.fit_of("Squat - Barbell", "push", {}) == "off" and PrepGuess.fit_of("Bench Press - Barbell", "push", {}) == "in", "an oblique raise goes with any day, a squat is not a push day's")
	var log5 = log.duplicate()
	log5[6] = lift_day("2026-12-07", PUSH + ["Squat - Barbell", "Calf Raise - Barbell"])
	var push5 = names_of(PrepGuess.likely(log5, "2026-12-10", {}, "push", cycle, {}, null))
	ok(push5.has("Bench Press - Barbell") and not push5.has("Squat - Barbell") and not push5.has("Calf Raise - Barbell"), "leg lifts on the newest push day once: not suggested for a push day", push5)
	var log6 = log.duplicate()
	log6[2] = lift_day("2026-12-01", PUSH + ["Wrist Curl - Dumbbell"])
	log6[5] = lift_day("2026-12-04", PUSH + ["Wrist Curl - Dumbbell"])
	ok(names_of(PrepGuess.likely(log6, "2026-12-10", {}, "push", cycle, {}, null)).has("Wrist Curl - Dumbbell"), "a lift of any day on two push days: suggested")
	var usual = PrepGuess.usual(log5, "2026-12-10", {}, "push", cycle, {}, null, ["Bench Press - Dumbbell"])
	ok(not usual.has("Squat - Barbell") and not usual.any(func(n): return Missions.move_of(str(n)) == "Bench Press") and usual.has("Lateral Raise - Dumbbell"), "a push day's usual lifts to add: none of another kind, none already in", usual)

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

	# at a gym that cannot do a lift: its family's lift done there (a machine row at home becomes the bent over row)
	var home = {"id": "home", "name": "Home", "station": "Home", "gear": ["cable"], "brands": {"cable": ["Home"]}}
	var log4 = log.duplicate()
	log4[7] = lift_day("2026-12-06", ["Seated Row - Hammer Strength machine", "Bicep Curl - Reclined", "Lat Pulldown - Single arm home", "Hammer Curl - Plate"])
	var at_home = names_of(PrepGuess.likely(log4, today, {}, "pull", cycle, {"dayGyms": {"2026-12-03": "home"}, "gyms": [home]}, home))
	ok(at_home.has("Bent Over Row - Barbell") and not at_home.has("Seated Row - Hammer Strength machine"), "at home, the machine row becomes the row done at home", at_home)
	print("PREPGUESS: %d/%d passed" % [passed, total])
	quit(0 if passed == total else 1)
