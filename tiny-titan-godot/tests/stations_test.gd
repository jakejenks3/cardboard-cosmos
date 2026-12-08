extends SceneTree
## Unit test for game/stations.gd and the gym brands in LiftNames: where a cable or machine lift was done is a place
## word of its variation, said one way, and the same lift can be moved to another station. Made-up data.
##   godot --headless --path . --script res://tests/stations_test.gd

var passed = 0
var total = 0


func ok(cond: bool, what: String, detail = "") -> void:
	total += 1
	if cond:
		passed += 1
	else:
		print("FAIL  %s  %s" % [what, str(detail)])


func lift(id: String, date: String, names: Array) -> Dictionary:
	var ex = []
	for n in names:
		ex.append({"name": n, "sets": [{"reps": 10, "weightKg": 20.0}]})
	return {"id": id, "discipline": "lift", "date": date, "exercises": ex}


func _init() -> void:
	# The brands are written one way, their capitals kept after the first word.
	var canon = func(t, mv = ""): return LiftNames.canon(LiftMatch.words(t), LiftNames.movement(mv) if mv != "" else null)
	ok(canon.call("nautilus cable", "Chest Fly") == "Nautilus cable", "Nautilus cable", canon.call("nautilus cable", "Chest Fly"))
	ok(canon.call("cable bayesian nautilus") == "Bayesian Nautilus cable", "a brand after a position keeps its capital", canon.call("cable bayesian nautilus"))
	ok(canon.call("lf cable") == "LF cable" and canon.call("life fitness cable") == "LF cable", "Life Fitness is LF", canon.call("life fitness cable"))
	ok(canon.call("single arm lf", "Lat Pulldown") == "Single arm LF", "a lat pulldown's cable is not said", canon.call("single arm lf", "Lat Pulldown"))
	ok(canon.call("hammer strength machine") == "Hammer Strength machine", "a two-word brand", canon.call("hammer strength machine"))
	ok(canon.call("single arm home") == "Single arm home", "home is still written small after the first word", canon.call("single arm home"))
	# Typed names are filed with the station.
	var r = LiftNames.resolve("lf chest fly cable", [])
	ok(str(r.name) == "Chest Fly - LF cable", "a typed name with LF in it", r.name)
	r = LiftNames.resolve("nautilus lat pulldown", [])
	ok(str(r.name) == "Lat Pulldown - Nautilus", "a typed name with Nautilus in it", r.name)

	# of_name
	ok(Stations.of_name("Bicep Curl - Bayesian LF cable") == "LF", "of_name: LF")
	ok(Stations.of_name("Bent Over Row - LF 1/2 kneel cable") == "LF", "of_name: LF written first")
	ok(Stations.of_name("Chest Fly - Nautilus cable") == "Nautilus", "of_name: Nautilus")
	ok(Stations.of_name("Lat Pulldown - Single arm home") == "Home", "of_name: home")
	ok(Stations.of_name("Chest Fly - Cable") == "" and Stations.of_name("Squat") == "", "of_name: none")

	# applies: cable and machine lifts, or a name that says a station
	ok(Stations.applies("Chest Fly - Cable") and Stations.applies("Lat Pulldown") and Stations.applies("Leg Press"), "cable and machine lifts have a station", [Stations.applies("Lat Pulldown"), Stations.applies("Leg Press")])
	ok(not Stations.applies("Bench Press - Dumbbell") and not Stations.applies("Squat - Barbell") and not Stations.applies("Pull-up"), "dumbbells, barbells and bodyweight do not")
	ok(Stations.applies("Hip Thing - LF"), "an own lift with a station in its name does")

	# at: the same lift at another station
	ok(Stations.at("Chest Fly - Nautilus cable", "LF") == "Chest Fly - LF cable", "Nautilus to LF", Stations.at("Chest Fly - Nautilus cable", "LF"))
	ok(Stations.at("Chest Fly - LF cable", "Home") == "Chest Fly - Home cable", "LF to Home", Stations.at("Chest Fly - LF cable", "Home"))
	ok(Stations.at("Bicep Curl - Bayesian LF cable", "Nautilus") == "Bicep Curl - Bayesian Nautilus cable", "the position stays", Stations.at("Bicep Curl - Bayesian LF cable", "Nautilus"))
	ok(Stations.at("Lat Pulldown - Single arm home", "Nautilus") == "Lat Pulldown - Single arm Nautilus", "a single arm pulldown", Stations.at("Lat Pulldown - Single arm home", "Nautilus"))
	ok(Stations.at("Chest Fly - Cable", "LF") == "Chest Fly - LF cable", "an unlabelled cable gets one", Stations.at("Chest Fly - Cable", "LF"))
	ok(Stations.at("Tricep Pushdown - Nautilus rope", "Home") == "Tricep Pushdown - Home rope", "a rope's cable is not said", Stations.at("Tricep Pushdown - Nautilus rope", "Home"))
	ok(Stations.at("Core Leg Lift - LF machine", "Nautilus") == "Core Leg Lift - Nautilus machine", "an own movement", Stations.at("Core Leg Lift - LF machine", "Nautilus"))
	ok(Stations.at("Chest Fly - Cable", "Nowhere") == "", "a station that is no place")
	ok(Stations.at(Stations.at("Chest Fly - Nautilus cable", "LF"), "Nautilus") == "Chest Fly - Nautilus cable", "there and back again")

	# listed: stored and found in the log, in an order that does not move
	var sessions = [lift("a", "2026-11-20", ["Chest Fly - Nautilus cable", "Lateral Raise - Nautilus cable"]),
		lift("b", "2026-11-21", ["Chest Fly - LF cable", "Squat - Barbell"]),
		lift("c", "2026-11-22", ["Lat Pulldown - Single arm home"])]
	var u = Stations.uses(sessions)
	ok(int(u.get("Nautilus", 0)) == 1 and int(u.get("LF", 0)) == 1 and int(u.get("Home", 0)) == 1, "uses: once a session", u)
	var st = {"stations": ["Cybex", "Bogus"]}
	ok(Stations.listed(st, sessions) == ["Home", "Cybex", "LF", "Nautilus"], "listed: Home first, then by name; a stored word that is no place left out", Stations.listed(st, sessions))
	ok(Stations.with_station(st, "Matrix") == ["Cybex", "Bogus", "Matrix"] and Stations.with_station(st, "Cybex", false) == ["Bogus"], "with_station adds and takes off")
	ok(Stations.full_name("LF") == "Life Fitness", "LF is Life Fitness")

	# How two stations compare, and a first time at one.
	var hist_sessions = [
		{"id": "r1", "discipline": "lift", "date": "2026-11-20", "exercises": [
			{"name": "Lateral Raise - Nautilus cable", "sets": [{"reps": 10, "weightKg": 10.0}]},
			{"name": "Bicep Curl - Nautilus cable", "sets": [{"reps": 10, "weightKg": 20.0}]},
			{"name": "Chest Fly - Nautilus cable", "sets": [{"reps": 10, "weightKg": 30.0}, {"reps": 8, "weightKg": 30.0}]}]},
		{"id": "r2", "discipline": "lift", "date": "2026-11-22", "exercises": [
			{"name": "Lateral Raise - LF cable", "sets": [{"reps": 10, "weightKg": 8.0}]},
			{"name": "Bicep Curl - LF cable", "sets": [{"reps": 10, "weightKg": 16.0}]}]}]
	var hist = LiftLibrary.stats(hist_sessions)
	var rr = Stations.ratio(hist, "Nautilus", "LF")
	ok(int(rr.n) == 2 and absf(float(rr.r) - 0.8) < 0.001, "LF feels 0.8 of Nautilus (two lifts done at both)", rr)
	ok(int(Stations.ratio(hist, "Nautilus", "Cybex").n) == 0 and float(Stations.ratio(hist, "Nautilus", "Cybex").r) == 1.0, "never compared: 1.0")
	var gs = Stations.guess("Chest Fly - LF cable", hist, 2.5)
	ok(gs != null and str(gs.from) == "Nautilus" and gs.sets.size() == 2 and absf(float(gs.sets[0].weightKg) - 25.0) < 0.001 and int(gs.sets[1].reps) == 8, "the LF fly, never done: Nautilus's 30 kg × 0.8 = 24, snapped to 25", gs)
	ok(Stations.guess("Lateral Raise - LF cable", hist, 2.5) == null and Stations.guess("Squat - Barbell", hist, 2.5) == null and Stations.guess("Rear Delt Fly - LF cable", hist, 2.5) == null, "no guess when done there, with no station, or never done elsewhere")

	print("stations_test: %d / %d passed" % [passed, total])
	quit(0 if passed == total else 1)
