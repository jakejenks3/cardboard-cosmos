extends SceneTree
## Unit test for game/challenges.gd: the day's records to go for on a lift.
##   godot --headless --path . --script res://tests/challenges_test.gd
## Prints CHALLENGES: X/Y passed and exits with 1 when anything fails.

var passed = 0
var total = 0


func ok(cond: bool, what: String, detail = "") -> void:
	total += 1
	if cond:
		passed += 1
	else:
		print("FAIL  %s  %s" % [what, str(detail)])


func _sets(kg: float, reps: Array) -> Array:
	var out = []
	for r in reps:
		out.append({"reps": int(r), "weightKg": kg})
	return out


func _h(date: String, kg: float, reps: Array) -> Dictionary:
	return {"date": date, "sets": _sets(kg, reps)}


func _init() -> void:
	var fmt = func(kg): return "%s kg" % TTUtil.num_str(float(kg))
	# Newest first, as the game keeps a lift's history.
	var hist = [_h("2026-11-24", 62.5, [8, 7, 7]), _h("2026-11-20", 60.0, [10, 10, 9]), _h("2026-11-16", 60.0, [9, 9, 8]), _h("2026-11-12", 50.0, [12, 12])]
	var o = Challenges.options("Bench Press - Barbell", hist, "2026-11-27", 2.5, fmt)
	var types = o.map(func(x): return str(x.type))
	# (2026-11-30, the DAILY DECK: one record, then two challenges of another shape, each with a name, a vibe, a heat)
	var records = ["heavier", "reps", "ladder"]
	ok(o.size() == 3 and records.has(types[0]) and Challenges.FORMATS.has(types[1]) and Challenges.FORMATS.has(types[2]) and types[1] != types[2],
		"the deck: a record, then two challenges of another shape", types)
	ok(o.all(func(x): return str(x.get("name", "")) != "" and str(x.get("vibe", "")) != "" and int(x.get("heat", 0)) >= 1 and int(x.get("heat", 0)) <= 3 and str(x.get("tip", "")) != ""),
		"each with its name, what it is, how hot and a tip", o.map(func(x): return [x.name, x.heat]))
	# The records, whichever the day deals (the builder of the three).
	var recs = Challenges._weighted_records(hist, 7, 2.5, fmt)
	ok(str(recs[0].type) == "heavier" and is_equal_approx(float(recs[0].kg), 65.0) and int(recs[0].reps) == 6 and str(recs[0].words) == "65 kg × 6" and str(recs[0].sub) == "Your heaviest: 62.5 kg × 8",
		"heavier than ever: a step past the heaviest, two reps under its best there", recs[0])
	ok(str(recs[1].type) == "reps" and int(recs[1].reps) == int(LiftProgress.best_reps(hist).filter(func(b): return is_equal_approx(float(b.rung), float(recs[1].kg)))[0].reps) + 1, "a rep record: one more than the best at that weight", recs[1])
	var lad = recs.filter(func(x): return str(x.type) == "ladder")[0]
	ok(float(lad.kg) < 65.0 - 1e-6 + 2.5 and float(lad.kg) - 2.5 < 62.5, "a best for N is below the heaviest (else heavier than ever asks)", lad)
	# Every shape the history allows, with its target from the history.
	var fm = {}
	for f in Challenges._formats(hist, 0, 2.5, fmt):
		fm[str(f.type)] = f
	ok(fm.has("volume") and fm.has("encore") and fm.has("last_stand") and fm.has("summit") and fm.has("prove_it") and not fm.has("rep_bank"),
		"a lift done for 7 to 12 reps: every shape but Rep Bank (that is for 10 reps a set and more)", fm.keys())
	ok(is_equal_approx(float(fm.volume.kg), ceil(1740.0 * 1.05 / 5.0) * 5.0) and str(fm.volume.sub) == "Most in a day: 1740 kg", "Tonnage Quest: the best day's total (60 kg × 29), and 5% more", fm.volume)
	ok(int(fm.encore.n) == 4 and int(fm.encore.reps) == 7 and is_equal_approx(float(fm.encore.kg), 62.5), "Encore: last time's 3 working sets plus one, at its weight and its fewest reps", fm.encore)
	ok(int(fm.last_stand.reps) == 9 and is_equal_approx(float(fm.last_stand.kg), 62.5), "Last Stand: last time's final set (7) and two more", fm.last_stand)
	ok(int(fm.summit.reps) == 8 and is_equal_approx(float(fm.summit.kg), 62.5) and int(fm.prove_it.reps) == 8 and is_equal_approx(float(fm.prove_it.kg), 62.5),
		"Summit: climbing to last time's top set; Prove It: the best set, twice", [fm.summit.words, fm.prove_it.words])
	# Their hits, from the day's sets.
	ok(Challenges.hit(fm.volume, _sets(62.5, [8, 8, 8, 6])) and not Challenges.hit(fm.volume, _sets(62.5, [8, 8, 8])), "Tonnage Quest: the day's total")
	ok(Challenges.hit(fm.encore, _sets(62.5, [7, 7, 7, 7])) and not Challenges.hit(fm.encore, _sets(62.5, [7, 7, 7, 6])), "Encore: that many sets at that weight and those reps")
	ok(Challenges.hit(fm.last_stand, _sets(62.5, [6, 6, 9])) and not Challenges.hit(fm.last_stand, _sets(62.5, [9, 6, 6])), "Last Stand: the FINAL set")
	ok(Challenges.hit(fm.summit, [{"reps": 10, "weightKg": 50.0}, {"reps": 9, "weightKg": 57.5}, {"reps": 8, "weightKg": 62.5}])
		and not Challenges.hit(fm.summit, _sets(62.5, [8, 8, 8])) and not Challenges.hit(fm.summit, [{"reps": 8, "weightKg": 62.5}, {"reps": 9, "weightKg": 57.5}, {"reps": 10, "weightKg": 50.0}]),
		"Summit: three sets climbing, the top one the target")
	ok(Challenges.hit(fm.prove_it, _sets(62.5, [8, 8])) and not Challenges.hit(fm.prove_it, _sets(62.5, [8, 7])), "Prove It: two sets of the best")
	# A high-rep lift has a Rep Bank.
	var raise = [_h("2026-11-24", 10.0, [15, 14, 12]), _h("2026-11-20", 10.0, [14, 13, 12])]
	var bank = Challenges._formats(raise, 0, 2.5, fmt).filter(func(x): return str(x.type) == "rep_bank")
	ok(bank.size() == 1 and int(bank[0].reps) == 46 and Challenges.hit(bank[0], _sets(10.0, [16, 15, 15])) and not Challenges.hit(bank[0], _sets(10.0, [15, 15, 15])),
		"Rep Bank for a lift done for 12 to 15: the best day (41) and a tenth more (at least 3)", bank)
	# The deck moves with the date, and deals every shape over a couple of weeks.
	var seen = {}
	var shapes = {}
	for k in range(14):
		var d = Dates.add_days("2026-11-27", k)
		var od = Challenges.options("Bench Press - Barbell", hist, d, 2.5, fmt)
		seen[str(od.map(func(x): return str(x.type)))] = true
		for x in od:
			shapes[str(x.type)] = true
	ok(seen.size() >= 4, "the deck is not the same every day (%d different in 14 days)" % seen.size(), seen.keys())
	ok(["volume", "encore", "last_stand", "summit", "prove_it"].all(func(t): return shapes.has(t)) and shapes.has("heavier") and shapes.has("reps"),
		"over two weeks every shape and record comes up", shapes.keys())
	# Hit.
	var heavier = recs[0]
	ok(Challenges.hit(heavier, _sets(65.0, [6])) and not Challenges.hit(heavier, _sets(65.0, [5])) and not Challenges.hit(heavier, _sets(62.5, [10])), "heavier: that weight for those reps")
	ok(Challenges.hit(recs[1], _sets(float(recs[1].kg), [int(recs[1].reps)])) and Challenges.hit(recs[1], _sets(float(recs[1].kg) + 2.5, [int(recs[1].reps)])) and not Challenges.hit(recs[1], _sets(float(recs[1].kg), [int(recs[1].reps) - 1])), "a rep record: the reps at that weight or heavier")
	ok(Challenges.hits(recs, _sets(65.0, [6, 6])).has("heavier"), "hits by type")
	# A goal of several sets in a prep: all of them set up, the last the goal.
	var enc_sets = Prep.apply_goal(_sets(60.0, [8, 8]), fm.encore, 2.5)
	ok(enc_sets.size() == 4 and enc_sets.all(func(x): return is_equal_approx(float(x.weightKg), 62.5) and int(x.reps) == 7) and bool(enc_sets[3].get("goal", false)), "Encore in a prep: four sets of 7 at 62.5, the last the goal", enc_sets)
	var sum_sets = Prep.apply_goal(_sets(60.0, [8]), fm.summit, 2.5)
	ok(sum_sets.size() == 3 and Challenges.hit(fm.summit, sum_sets) and bool(sum_sets[2].get("goal", false)), "Summit in a prep: three climbing sets that meet it", sum_sets)
	ok(not Prep.apply_goal(_sets(60.0, [8, 8]), fm.volume, 2.5).any(func(x): return bool(x.get("goal", false))), "Tonnage Quest in a prep: a day's total marks no set")
	# Bodyweight, band, hold, never done.
	var bw = Challenges.options("Pull-up", [_h("2026-11-20", 0.0, [10, 8, 7]), _h("2026-11-16", 0.0, [11, 7])], "2026-11-27", 2.5, fmt)
	ok(bw.size() == 2 and int(bw[0].reps) == 12 and int(bw[1].reps) == 27 and str(bw[0].name) == "Max Set" and str(bw[1].name) == "Rep Bank", "bodyweight: one more in a set, two more in a day", bw)
	ok(Challenges.hit(bw[1], _sets(0.0, [10, 9, 8])) and not Challenges.hit(bw[0], _sets(0.0, [11, 11])), "and their hits")
	var band = Challenges.options("Face Pull - Band", [{"date": "2026-11-20", "sets": [{"reps": 15, "weightKg": 0.0, "band": "green"}]}], "2026-11-27", 2.5, fmt)
	ok(band.size() == 2 and str(band[0].type) == "band" and str(band[0].band) == Bands.LADDER[Bands.level("green")] and int(band[1].reps) == 16, "a band: the next band up, or a rep more with it", band)
	var hold = Challenges.options("Plank", [{"date": "2026-11-20", "sets": [{"reps": 3, "weightKg": 0.0, "holdSec": 30}]}], "2026-11-27", 2.5, fmt)
	ok(hold.size() == 1 and int(hold[0].sec) == 35, "a hold: five seconds longer", hold)
	ok(Challenges.options("Squat", [], "2026-11-27", 2.5, fmt).is_empty(), "never done: nothing yet")
	# Any record.
	ok(Challenges.any_record(_sets(62.5, [9]), hist) and Challenges.any_record(_sets(67.5, [1]), hist) and not Challenges.any_record(_sets(60.0, [10]), hist), "any record: a rep record or a heavier set; a tie is none")
	print("CHALLENGES: %d/%d passed" % [passed, total])
	quit(0 if passed == total else 1)
