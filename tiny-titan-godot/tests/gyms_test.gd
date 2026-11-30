extends SceneTree
## Unit test for game/gyms.gd: the player's gyms, the gym of a day, a lift as it is done at a gym, and the day's plan
## offering only what that gym has (Missions.day_plan). Made-up gyms and data.
##   godot --headless --path . --script res://tests/gyms_test.gd

var passed = 0
var total = 0

const HOME = {"id": "home", "name": "Home", "station": "Home", "gear": ["cable"]}
const NORTH = {"id": "north", "name": "North Club", "station": "Nautilus", "gear": ["cable", "machine"]}
const SOUTH = {"id": "south", "name": "South Gym", "station": "LF", "gear": ["cable", "machine"]}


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
	var st = {"gyms": [HOME, NORTH, SOUTH, {"id": "", "name": "no id"}, {"id": "x", "name": "  "}, "junk"]}
	var gl = Gyms.list(st)
	ok(gl.size() == 3 and gl.map(func(g): return g.id) == ["home", "north", "south"], "list: only gyms with an id and a name", gl)
	ok(Gyms.by_id(st, "south").station == "LF" and Gyms.by_id(st, "nope") == null, "by_id")
	var days = Gyms.with_day(st, "2026-11-30", "south", "2026-11-30")
	st["dayGyms"] = days
	ok(Gyms.of_day(st, "2026-11-30").name == "South Gym" and Gyms.of_day(st, "2026-12-01") == null, "the gym of a day")
	var old = {"dayGyms": {"2026-10-01": "home", "2026-11-29": "north"}}
	var d2 = Gyms.with_day(old, "2026-11-30", "", "2026-11-30")
	ok(not d2.has("2026-10-01") and d2.has("2026-11-29") and not d2.has("2026-11-30"), "old days are dropped, \"\" takes a day off", d2)
	ok(Gyms.new_id(st, "North Club") == "northclub" and Gyms.new_id({"gyms": [{"id": "home", "name": "Home"}]}, "Home") == "home2", "new ids", Gyms.new_id(st, "North Club"))
	var put = Gyms.with_gym(st, {"id": "home", "name": "Home", "station": "Home", "gear": ["cable", "machine"]})
	ok(put.size() == 3 and put[0].gear.size() == 2, "with_gym replaces by id")
	ok(Gyms.with_gym(st, null, "north").size() == 2, "with_gym takes one out")
	ok(Gyms.gear_words(SOUTH) == "Life Fitness cables and machines, dumbbells and barbells" and Gyms.gear_words(HOME) == "Home cable, dumbbells and barbells", "gear words", [Gyms.gear_words(SOUTH), Gyms.gear_words(HOME)])

	# here
	ok(Gyms.here("Chest Fly - Nautilus cable", SOUTH) == "Chest Fly - LF cable", "a cable at another gym", Gyms.here("Chest Fly - Nautilus cable", SOUTH))
	ok(Gyms.here("Chest Fly - Nautilus cable", HOME) == "Chest Fly - Home cable", "a cable at home")
	ok(Gyms.here("Lat Pulldown - Nautilus machine", HOME) == "", "no machines at home")
	ok(Gyms.plain_here("Lat Pulldown - Nautilus machine", HOME) == "Lat Pulldown - Home", "but a pulldown on the home cable", Gyms.plain_here("Lat Pulldown - Nautilus machine", HOME))
	ok(Gyms.plain_here("Leg Press - Nautilus", HOME) == "", "a leg press has no cable to go to", Gyms.plain_here("Leg Press - Nautilus", HOME))
	ok(Gyms.here("Lat Pulldown - Nautilus machine", SOUTH) == "Lat Pulldown - LF machine", "a machine at another gym", Gyms.here("Lat Pulldown - Nautilus machine", SOUTH))
	ok(Gyms.here("Lat Pulldown - Single arm home", NORTH) == "Lat Pulldown - Single arm Nautilus", "a single arm cable pulldown", Gyms.here("Lat Pulldown - Single arm home", NORTH))
	ok(Gyms.here("Bench Press - Dumbbell", HOME) == "Bench Press - Dumbbell" and Gyms.here("Squat - Barbell", SOUTH) == "Squat - Barbell" and Gyms.here("Pull-up", HOME) == "Pull-up", "free weights and bodyweight are everywhere")
	ok(Gyms.here("Chest Fly - Cable", NORTH) == "Chest Fly - Nautilus cable", "a cable that says no gym is that gym's")

	# The day's plan: a pull and chest habit on this weekday at the North Club, a home pulldown and fly once.
	var today = "2026-11-30"
	var sessions = []
	for w in [21, 14, 7]:
		sessions.append(lift("n%d" % w, Dates.add_days(today, -w), [["Lat Pulldown - Nautilus machine", 50], ["Chest Fly - Nautilus cable", 20], ["Bench Press - Dumbbell", 25]]))
	sessions.append(lift("h1", Dates.add_days(today, -10), [["Lat Pulldown - Single arm home", 30], ["Chest Fly - Home cable", 15]]))
	var plain = Missions.day_plan(sessions, today, {}, {})
	var names = plain.lifts.map(func(l): return str(l.name))
	ok(names.has("Lat Pulldown - Nautilus machine") and names.has("Chest Fly - Nautilus cable") and plain.get("gym") == null, "with no gym: the lifts as done last", names)
	var at_home = {"gyms": [HOME, NORTH, SOUTH], "dayGyms": {today: "home"}}
	var hp = Missions.day_plan(sessions, today, {}, at_home)
	var hn = hp.lifts.map(func(l): return str(l.name))
	ok(hn.has("Lat Pulldown - Home") and hn.has("Chest Fly - Home cable") and hn.has("Bench Press - Dumbbell"), "at home: the pulldown on the home cable, the home fly, the dumbbell bench", hn)
	ok(hp.lifts.all(func(l): return l.options.all(func(o): return Gyms.here(str(o.name), HOME) == str(o.name))), "at home: every way offered is there")
	var pull = hp.lifts.filter(func(l): return str(l.name) == "Lat Pulldown - Home")
	ok(not pull.is_empty() and str(pull[0].get("planned_as", "")) == "Lat Pulldown - Nautilus machine" and pull[0].options.any(func(o): return str(o.name) == "Lat Pulldown - Single arm home" and not bool(o.new)), "the pulldown says what it was planned as, the single arm home one among its ways", pull)
	var fly = hp.lifts.filter(func(l): return str(l.name) == "Chest Fly - Home cable")
	ok(not fly.is_empty() and str(fly[0].last.sets[0].weightKg) == "15.0", "the home fly comes with its home sets", fly)
	var sp = Missions.day_plan(sessions, today, {}, {"gyms": [HOME, NORTH, SOUTH], "dayGyms": {today: "south"}})
	var sn = sp.lifts.map(func(l): return str(l.name))
	ok(sn.has("Lat Pulldown - LF machine") and sn.has("Chest Fly - LF cable"), "at the other gym: its machines and cables, the first time there too", sn)
	var lfp = sp.lifts.filter(func(l): return str(l.name) == "Lat Pulldown - LF machine")
	ok(not lfp.is_empty() and bool(lfp[0].options[0].new) and (lfp[0].last.sets as Array).is_empty(), "never done there: no last sets", lfp)
	# The day's challenge keeps its id whatever the gym (a claim is not lost when the gym is picked).
	var data = {"sessions": sessions, "plan": hp, "settings": at_home, "marks": {}, "now": 0, "body": []}
	var ids_home = Missions.daily(today, data, {}, []).map(func(m): return str(m.id))
	data.plan = plain
	data.settings = {}
	var ids_plain = Missions.daily(today, data, {}, []).map(func(m): return str(m.id))
	ok(ids_home.filter(func(i): return i.contains(":beat:")) == ids_plain.filter(func(i): return i.contains(":beat:")), "challenge ids do not change with the gym", [ids_home, ids_plain])

	print("gyms_test: %d / %d passed" % [passed, total])
	quit(0 if passed == total else 1)
