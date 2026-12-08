extends SceneTree
## Unit test for bodyweight lifts counting the body weight in the weight moved (game/body_load.gd).
##   godot --headless --path . --script res://tests/body_load_test.gd   (with TINY_TITAN_DATA set to a throwaway folder)
## Prints BODYLOAD: X/Y passed and exits with 1 when anything fails.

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


func lift(id: String, date: String, exs: Dictionary) -> Dictionary:
	var out = []
	for nm in exs:
		var sets = []
		for one in exs[nm]:
			var s = {"reps": int(one[0]), "weightKg": float(one[1])}
			if one.size() > 2 and str(one[2]) == "band":
				s["band"] = "red"
			if one.size() > 2 and str(one[2]) == "hold":
				s["holdSec"] = 20
			sets.append(s)
		out.append({"name": nm, "sets": sets})
	return {"id": id, "date": date, "discipline": "lift", "exercises": out, "createdAt": 1}


func _run() -> void:
	# --- which lifts, and how much of the body ---
	ok(is_equal_approx(BodyLoad.share("Pull-up"), 1.0) and is_equal_approx(BodyLoad.share("Chin-up - Wide grip"), 1.0) and is_equal_approx(BodyLoad.share("Dip - Weighted"), 1.0), "a pull-up, a chin-up, a dip: all of the body")
	ok(is_equal_approx(BodyLoad.share("Push-up"), 0.65) and is_equal_approx(BodyLoad.share("Inverted Row"), 0.6), "a push-up about two thirds, an inverted row 60%")
	ok(BodyLoad.share("Bench Press - Barbell") == 0.0 and BodyLoad.share("Squat - Bodyweight") == 0.0 and BodyLoad.share("Sit-up") == 0.0 and BodyLoad.share("Plank") == 0.0, "a barbell lift, leg and core work: none")
	ok(BodyLoad.share("Pull-up - Assisted") == 0.0, "an assisted lift is not counted")
	ok(BodyLoad.share_words("Pull-up") == "your full body weight" and BodyLoad.share_words("Push-up") == "about 65% of your body weight" and BodyLoad.share_words("Squat") == "", "said in words")

	# --- the body weight on a day ---
	var body = [{"id": "b2", "date": "2026-11-10", "weightKg": 82.0, "createdAt": 2}, {"id": "b1", "date": "2026-11-01", "weightKg": 80.0, "createdAt": 1}, {"id": "b3", "date": "2026-11-12", "note": "no weight", "createdAt": 3}]
	var ws = BodyLoad.weights_of(body)
	ok(ws.size() == 2 and str(ws[0][0]) == "2026-11-01", "the check-ins with a weight, by date", ws)
	ok(is_equal_approx(BodyLoad.kg_in(ws, "2026-11-05"), 80.0) and is_equal_approx(BodyLoad.kg_in(ws, "2026-11-10"), 82.0) and is_equal_approx(BodyLoad.kg_in(ws, "2026-11-20"), 82.0), "the weigh-in on or before the day")
	ok(is_equal_approx(BodyLoad.kg_in(ws, "2026-10-01"), 80.0), "before the first weigh-in: the first one")
	ok(BodyLoad.kg_in([], "2026-11-05") == 0.0, "no weigh-in: nothing")

	# --- off (parity, any test without App): nothing is added ---
	BodyLoad.off()
	var s1 = lift("a", "2026-11-05", {"Pull-up": [[10, 0.0], [8, 0.0]], "Bench Press - Barbell": [[5, 60.0]]})
	var st0 = Xp.session_stats(s1)
	ok(st0.bodyVolumeKg == null and is_equal_approx(float(st0.volumeKg), 300.0) and is_equal_approx(float(Xp.moved_kg(st0)), 300.0) and int(st0.bwReps) == 18, "off: as it always was", st0)

	# --- on ---
	BodyLoad.use(body)
	var st1 = Xp.session_stats(s1)
	ok(is_equal_approx(float(st1.bodyVolumeKg), 18 * 80.0) and is_equal_approx(float(st1.volumeKg), 300.0) and int(st1.bwReps) == 18, "on: the pull-ups' body weight apart from the volume", st1)
	ok(is_equal_approx(float(Xp.moved_kg(st1)), 300.0 + 1440.0), "the weight moved counts it")
	var xp0 = Xp.base_session_xp(s1)
	BodyLoad.off()
	var xp_off = Xp.base_session_xp(s1)
	BodyLoad.use(body)
	ok(int(xp0.xp) == int(xp_off.xp), "the XP is as it was (a bodyweight rep has its own)", [xp0.xp, xp_off.xp])
	# added weight on top; a push-up's share; what does not count
	var s2 = lift("b", "2026-11-11", {"Pull-up - Weighted": [[5, 10.0]], "Push-up": [[20, 0.0]], "Pull-up": [[6, 0.0, "band"]], "Dip": [[1, 0.0, "hold"]], "Sit-up": [[30, 0.0]]})
	var st2 = Xp.session_stats(s2)
	ok(is_equal_approx(float(st2.volumeKg), 50.0) and is_equal_approx(float(st2.bodyVolumeKg), 5 * 82.0 + 20 * 0.65 * 82.0), "added weight is the volume, the body on top; a band on a pull-up, a hold and sit-ups add none", st2)
	ok(is_equal_approx(BodyLoad.of_exercise(s2.exercises[1], "2026-11-11"), 20 * 0.65 * 82.0), "an exercise's own body weight moved")
	# the rules: lifetime and the most in a session
	var st = Derive.derive({"sessions": [s1, s2], "claims": [], "body": body, "weeklyGoal": 3, "today": "2026-11-12"})
	var want = 300.0 + 1440.0 + 50.0 + 5 * 82.0 + 20 * 0.65 * 82.0
	ok(is_equal_approx(float(st.totals.liftVolumeKg), want) and is_equal_approx(float(st.bests.sessionVolumeKg), 1740.0), "the rules: lifetime weight lifted and the most in a session count the body", [st.totals.liftVolumeKg, st.bests.sessionVolumeKg])
	ok(is_equal_approx(float(st.quirks.get("maxSetVolumeKg", 0)), 20 * 0.65 * 82.0), "the most moved in one set counts it too (20 push-ups)", st.quirks.get("maxSetVolumeKg"))
	# a lift's stats
	var ls = LiftLibrary.stats([s1, s2])
	var pu = ls.get(Xp.normalize_exercise("Pull-up"))
	ok(pu != null and is_equal_approx(float(pu.volumeKg), 18 * 80.0) and float(pu.bestKg) == 0.0, "a lift's stats: lifted in all counts the body (not the banded set)", pu)
	ok(not (pu.history[0].sets[0] as Dictionary).has(BodyLoad.TAG), "and its history is not tagged")
	# sets that only know themselves read the tag on copies
	var sets = s1.exercises[0].sets
	var tagged = BodyLoad.tag_sets(sets, "Pull-up", "2026-11-05")
	ok(is_equal_approx(float(LiftTrend.day(tagged).volumeKg), 1440.0) and float(LiftTrend.day(sets).volumeKg) == 0.0, "a day of tagged sets: its weight moved")
	ok(is_equal_approx(LiftHistory.volume_kg(tagged), 1440.0) and LiftHistory.volume_kg(sets) == 0.0, "LiftHistory.volume_kg reads the tag")
	ok(not (sets[0] as Dictionary).has(BodyLoad.TAG), "the stored sets are never tagged")
	var hist = BodyLoad.tagged([{"date": "2026-11-11", "id": "x", "sets": sets}, {"date": "2026-11-05", "id": "a", "sets": sets}], "Pull-up")
	ok(is_equal_approx(float(hist[0].sets[0][BodyLoad.TAG]), 82.0) and is_equal_approx(float(hist[1].sets[0][BodyLoad.TAG]), 80.0), "a tagged history goes by each day's weigh-in")
	ok(BodyLoad.tag_sets(s2.exercises[2].sets, "Pull-up", "2026-11-11").all(func(x): return not x.has(BodyLoad.TAG)), "a banded pull-up set is not tagged")
	# the training summary (pure: from the save's own check-ins)
	BodyLoad.off()
	var saved = {"sessions": [s1], "pt": {}, "settings": {"weightUnit": "kg"}, "body": body}
	var f = Dosage.figures(saved, "2026-11-06")
	ok(f.bodyLifts == ["Pull-up"] and is_equal_approx(float(f.parts.back.vol), 1440.0), "the training summary counts it from the save's own check-ins", [f.bodyLifts, f.parts.get("back")])
	ok(Dosage.text(saved, "2026-11-06").contains("my body weight of that day"), "and says so")

	# --- the app switches it on before a replay ---
	await process_frame
	var app = root.get_node_or_null("App")
	if app == null:
		print("SKIP  the app: no App")
	else:
		app.saved = app.empty_saved()
		app.saved.body = body.duplicate(true)
		app.saved.sessions = [lift("c", "2026-11-05", {"Chin-up": [[10, 0.0]]})]
		app._recompute()
		ok(BodyLoad.active and is_equal_approx(float(app.state.totals.liftVolumeKg), 800.0), "the game counts it", app.state.totals.liftVolumeKg)
		ok(is_equal_approx(float(app.receipt_of(app.saved.sessions[0], []).volKg), 800.0) if app.receipt_of(app.saved.sessions[0], []) != null else true, "the workout's receipt counts it")
	BodyLoad.off()
	Pairs.off()
	print("BODYLOAD: %d/%d passed" % [passed, total])
	quit(0 if passed == total else 1)
