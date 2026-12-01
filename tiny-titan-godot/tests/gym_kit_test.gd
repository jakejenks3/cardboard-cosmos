extends SceneTree
## Unit test for game/gym_kit.gd: what each lift needs, a gym's kit, what its workouts show it has, and a day at a gym
## with a kit offering only what is there (a dip without dip bars, never). Made-up gyms and data.
##   godot --headless --path . --script res://tests/gym_kit_test.gd

var passed = 0
var total = 0

const HOME = {"id": "home", "name": "Home", "station": "Home", "gear": ["cable"], "kit": ["dumbbells", "barbell", "bench", "cable", "bands", "pullup"]}
const CLUB = {"id": "club", "name": "North Club", "station": "Nautilus", "gear": ["cable", "machine"]}


func ok(cond: bool, what: String, detail = "") -> void:
	total += 1
	if cond:
		passed += 1
	else:
		print("FAIL  %s  %s" % [what, str(detail)])


func lift(id: String, date: String, rows: Array) -> Dictionary:
	var ex = []
	for r in rows:
		ex.append({"name": str(r[0]), "sets": [{"reps": 10, "weightKg": float(r[1])}, {"reps": 10, "weightKg": float(r[1])}]})
	return {"id": id, "discipline": "lift", "date": date, "createdAt": 0, "exercises": ex}


func _init() -> void:
	var n = func(l): return GymKit.needs(l)
	ok(n.call("Dip") == ["dip"], "a dip needs dip bars", n.call("Dip"))
	ok(n.call("Pull-up") == ["pullup"] and n.call("Toes-to-Bar") == ["pullup"] and n.call("Chin-up - Weighted") == ["pullup"], "pull-ups and toes-to-bar need a bar", [n.call("Pull-up"), n.call("Chin-up - Weighted")])
	ok(n.call("Push-up").is_empty() and n.call("Plank").is_empty(), "a push-up needs nothing")
	ok(n.call("Bench Press - Barbell") == ["barbell", "bench", "rack"], "a barbell bench press: bar, bench and rack", n.call("Bench Press - Barbell"))
	ok(n.call("Bench Press - Incline dumbbell") == ["dumbbells", "bench"], "an incline dumbbell press: dumbbells and a bench", n.call("Bench Press - Incline dumbbell"))
	ok(n.call("Squat - Barbell") == ["barbell", "rack"] and n.call("Romanian Deadlift - Barbell") == ["barbell"], "a squat needs a rack, a deadlift does not", n.call("Squat - Barbell"))
	ok(n.call("Lat Pulldown - Single arm home") == ["cable"] and n.call("Lat Pulldown - Nautilus machine") == ["machines"], "a pulldown: a cable, or a machine", [n.call("Lat Pulldown - Single arm home"), n.call("Lat Pulldown - Nautilus machine")])
	ok(n.call("Tricep Pushdown - Rope") == ["cable"] and n.call("Leg Press") == ["leg_press"] and n.call("Sit-up - GHD") == ["ghd"], "a rope, a leg press, a GHD", [n.call("Leg Press"), n.call("Sit-up - GHD")])
	ok(n.call("Face Pull - Green band") == ["bands"] and n.call("Calf Stretch - Slant board") == ["slant_board"], "a band, a slant board")

	# A gym with a kit: only what is there.
	ok(Gyms.here("Dip", HOME) == "" and Gyms.here("Pull-up", HOME) == "Pull-up" and Gyms.here("Push-up", HOME) == "Push-up", "home has no dip bars: no dips; a pull-up bar: pull-ups")
	ok(Gyms.here("Bench Press - Barbell", HOME) == "" and Gyms.here("Bench Press - Dumbbell", HOME) == "Bench Press - Dumbbell", "no rack at home: no barbell bench, the dumbbell one is fine")
	ok(Gyms.here("Chest Fly - Nautilus cable", HOME) == "Chest Fly - Home cable", "a cable lift is still written as home's")
	ok(Gyms.here("Dip", CLUB) == "Dip" and Gyms.here("Bench Press - Barbell", CLUB) == "Bench Press - Barbell", "a gym not set up: everything but its stations, as before")
	var listed = Gyms.list({"gyms": [HOME]})
	ok(listed[0].kit == HOME.kit and listed[0].gear == ["cable"], "the kit is kept and gives the gear", listed[0])
	var mach = Gyms.list({"gyms": [{"id": "x", "name": "X", "station": "LF", "kit": ["leg_press"]}]})[0]
	ok(mach.gear == ["machine"] and Gyms.here("Leg Press - LF", mach) != "" and Gyms.here("Lat Pulldown - LF machine", mach) == "", "a gym with only a leg press: the leg press, not other machines")

	# What the workouts at a gym show.
	var today = "2026-11-30"
	var settings = {"gyms": [HOME, CLUB], "dayGyms": {"2026-11-20": "home"}}
	var sessions = [
		lift("h1", "2026-11-20", [["Toes-to-Bar", 0], ["Bench Press - Incline dumbbell", 20]]),
		lift("c1", "2026-11-23", [["Chest Fly - Nautilus cable", 15], ["Dip", 0], ["Squat - Barbell", 100]]),
	]
	var lh = GymKit.learned(sessions, HOME, settings)
	ok(lh.has("pullup") and lh.has("dumbbells") and lh.has("bench") and not lh.has("dip"), "home's workouts show a bar, dumbbells and a bench", lh)
	var lc = GymKit.learned(sessions, CLUB, settings)
	ok(lc.has("cable") and lc.has("dip") and lc.has("rack"), "the club's (by its Nautilus lift): cables, dip bars, a rack", lc)
	var sk = GymKit.starting_kit({"id": "home2", "name": "Home", "station": "Home", "gear": ["cable"]}, [], {})
	ok(sk == ["dumbbells", "cable"], "home not set up starts with dumbbells and its cable", sk)
	ok(GymKit.starting_kit(CLUB, [], {}).size() == GymKit.ITEMS.size(), "a gym with machines starts with everything")
	ok(GymKit.with_item(["bench", "dumbbells"], "dip", true) == ["dumbbells", "bench", "dip"] and GymKit.with_item(["dumbbells", "dip"], "dip", false) == ["dumbbells"], "pieces put in and taken out, in the catalog's order")
	ok(GymKit.missing("Dip", HOME.kit) == ["dip"] and GymKit.missing("Pull-up", HOME.kit).is_empty(), "missing: what a lift needs the kit lacks")

	# A day at home: the plan offers no dips.
	var log = []
	for w in [21, 14, 7]:
		log.append(lift("p%d" % w, Dates.add_days(today, -w), [["Bench Press - Dumbbell", 25], ["Dip", 0], ["Chest Fly - Dumbbell", 12]]))
	var plain = Missions.day_plan(log, today, {}, {})
	var any_dip = func(plan): return plan.lifts.any(func(l): return str(l.name) == "Dip" or l.options.any(func(o): return str(o.name) == "Dip"))
	ok(any_dip.call(plain), "with no gym the plan has the dips")
	var at_home = Missions.day_plan(log, today, {}, {"gyms": [HOME], "dayGyms": {today: "home"}})
	ok(not any_dip.call(at_home), "at home: no dip anywhere in the plan", at_home.lifts.map(func(l): return [l.name, l.options.map(func(o): return o.name)]))
	ok(at_home.lifts.all(func(l): return l.get("notHere", false) or GymKit.has_all(str(l.name), HOME.kit)), "every lift planned at home is there")

	# The gym's heaviest dumbbells: the aim asks for a rep more, never a heavier pair.
	var cap_gym = {"id": "home", "name": "Home", "station": "Home", "gear": ["cable"], "dbMax": 22.5}
	# (15 reps a set: past the reps a big jump waits for, LiftTrend.ready_reps, so with no limit it is a heavier pair)
	var at_cap = [{"reps": 15, "weightKg": 22.5}, {"reps": 15, "weightKg": 22.5}, {"reps": 15, "weightKg": 22.5}]
	var free = LiftTrend.next_target(at_cap, 2.5)
	ok(str(free.kind) == "weight", "no limit: fifteen reps on every set asks for a heavier pair", free.kind)
	var capped = LiftTrend.next_target(Gyms.tag_cap(at_cap, cap_gym, "Bench Press - Dumbbell"), 2.5)
	ok(str(capped.kind) == "reps" and bool(capped.get("capped", false)) and capped.sets.all(func(s): return float(s.weightKg) <= 22.5) and int(capped.sets[0].reps) == 16, "at the gym's heaviest pair: a 16th rep instead", capped)
	ok(Gyms.tag_cap(at_cap, cap_gym, "Squat - Barbell") == at_cap and Gyms.tag_cap(at_cap, null, "Bench Press - Dumbbell") == at_cap, "a barbell lift, or no gym: no cap")
	var db_log = []
	for w in [21, 14, 7]:
		db_log.append(lift("d%d" % w, Dates.add_days(today, -w), [["Bench Press - Dumbbell", 22.5], ["Lateral Raise - Dumbbell", 10.0]]))
	for s in db_log:
		for ex in s.exercises:
			for one in ex.sets:
				one.reps = 15
	var cp = Missions.day_plan(db_log, today, {}, {"gyms": [cap_gym], "dayGyms": {today: "home"}})
	var bench = cp.lifts.filter(func(l): return str(l.name) == "Bench Press - Dumbbell")
	ok(not bench.is_empty() and LiftTrend.max_of(bench[0].last.sets) == 22.5 and str(LiftTrend.next_target(bench[0].last.sets, 2.5).kind) == "reps", "the plan at that gym: the bench's aim is more reps", bench)

	print("gym_kit_test: %d / %d passed" % [passed, total])
	quit(0 if passed == total else 1)
