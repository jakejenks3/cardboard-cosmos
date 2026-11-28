extends SceneTree
## Unit test for dumbbell lifts typed per dumbbell (game/pairs.gd): which lifts are two dumbbells, the marks, and
## that everything that adds up weight lifted counts both while the heaviest set and the records stay per dumbbell.
##   godot --headless --path . --script res://tests/pairs_test.gd   (with TINY_TITAN_DATA set to a throwaway folder)
## Prints PAIRS: X/Y passed and exits with 1 when anything fails.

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
			sets.append({"reps": int(one[0]), "weightKg": float(one[1])})
		out.append({"name": nm, "sets": sets})
	return {"id": id, "date": date, "discipline": "lift", "exercises": out, "createdAt": 1}


func _run() -> void:
	var none = {}
	# --- which lifts are two dumbbells ---
	for nm in ["Bench Press - Dumbbell", "Bench Press - Incline dumbbell", "Lateral Raise - Dumbbell", "Hammer Curl - Dumbbell", "Tricep Extension - Lying dumbbell", "Romanian Deadlift - Dumbbell", "Lunge - Dumbbell"]:
		ok(Pairs.usual(none, nm), "two dumbbells: %s" % nm)
	for nm in ["Pullover - Dumbbell", "Squat - Dumbbell", "Hip Thrust - Dumbbell", "Bent Over Row - Single arm dumbbell", "Tricep Extension - Overhead dumbbell", "Bicep Curl - Concentration dumbbell", "Romanian Deadlift - Single leg dumbbell", "Bench Press - Barbell", "Lat Pulldown", "Bicep Curl - Cable"]:
		ok(not Pairs.usual(none, nm), "not two dumbbells: %s" % nm)
	ok(Pairs.is_dumbbell("Bench Press - Dumbbell") and not Pairs.is_dumbbell("Bench Press - Barbell") and Pairs.is_dumbbell("Curl - DB"), "a dumbbell lift is one whose variation names dumbbells")
	# a movement whose usual equipment is dumbbells, written without an equipment word
	for nm in ["Lateral Raise", "Lateral Raise - Seated", "Lateral Raise - Home", "Hammer Curl - Alternating", "Lunge - Walking"]:
		ok(Pairs.is_dumbbell(nm) and Pairs.usual(none, nm), "a dumbbell lift by its movement: %s" % nm)
	for nm in ["Lateral Raise - Cable", "Squat - Front", "Pullover - Seated"]:
		ok(not Pairs.usual(none, nm), "not two dumbbells: %s" % nm)
	# an alternating curl typed as left + right moved one dumbbell a rep
	var lr = {Sides.KEY: Sides.with_mark({}, "Bicep Curl - Alternating dumbbell", true)}
	ok(Pairs.usual(none, "Bicep Curl - Alternating dumbbell") and not Pairs.usual(lr, "Bicep Curl - Alternating dumbbell"), "a dumbbell lift whose reps are both sides added up counts its weight once")

	# --- the marks ---
	var m1 = {Pairs.KEY: Pairs.with_mark(none, "Squat - Dumbbell", true)}
	ok(Pairs.on(m1, "Squat - Dumbbell") and Pairs.n(m1, "squat - dumbbell") == 2 and Pairs.marks(m1).size() == 1, "a lift switched on is two dumbbells", m1)
	var m2 = {Pairs.KEY: Pairs.with_mark(m1, "Squat - Dumbbell", false)}
	ok(not Pairs.on(m2, "Squat - Dumbbell") and Pairs.marks(m2).is_empty(), "switched back to what it usually is: no mark kept", m2)
	var m3 = {Pairs.KEY: Pairs.with_mark(none, "Bench Press - Dumbbell", false)}
	ok(Pairs.n(m3, "Bench Press - Dumbbell") == 1 and Pairs.marks(m3).size() == 1, "a dumbbell bench switched off counts once, and that sticks")
	var rn = Pairs.renamed(m3, "Bench Press - Dumbbell", "Bench Press - Incline dumbbell", false)
	ok(not Pairs.on({Pairs.KEY: rn}, "Bench Press - Incline dumbbell") and not rn.has(Pairs.key("Bench Press - Dumbbell")), "renamed, a lift stays what it was", rn)

	# --- off (the parity fixtures, any test without App): every weight counts once ---
	Pairs.off()
	var s1 = lift("a", "2026-11-20", {"Bench Press - Dumbbell": [[10, 20.0], [10, 20.0]], "Bench Press - Barbell": [[5, 60.0]]})
	var st0 = Xp.session_stats(s1)
	ok(is_equal_approx(float(st0.volumeKg), 400.0 + 300.0) and is_equal_approx(float(st0.maxSetKg), 60.0), "off: as it always was", st0)
	ok(Pairs.n_of("Bench Press - Dumbbell") == 1 and Pairs.n_ex({"name": "Bench Press - Dumbbell"}) == 1, "off: nothing counts twice")

	# --- on (App): the weight lifted counts both dumbbells, the heaviest set does not ---
	Pairs.use({"weightUnit": "kg"})
	var st1 = Xp.session_stats(s1)
	ok(is_equal_approx(float(st1.volumeKg), 800.0 + 300.0) and is_equal_approx(float(st1.maxSetKg), 60.0) and int(st1.reps) == 25, "on: the dumbbell bench's volume counts both; the heaviest set and the reps are as typed", st1)
	var x0 = Xp.base_session_xp(lift("b", "2026-11-20", {"Bench Press - Dumbbell": [[10, 20.0]]}))
	ok(str(x0.parts[0].label).begins_with("400 kg volume"), "the XP for volume is for both dumbbells", x0)
	var flagged = lift("c", "2026-11-20", {"Bench Press - Dumbbell": [[10, 20.0]]})
	flagged.exercises[0][Pairs.KEY] = false
	ok(is_equal_approx(float(Xp.session_stats(flagged).volumeKg), 200.0), "an exercise's own flag (the Log tab's ×2 key, before it is saved) wins")
	# "Ton Up": the most weight moved in one set counts both dumbbells
	var ton = lift("t", "2026-11-20", {"Bench Press - Dumbbell": [[10, 50.0]]})
	var qt = Derive.derive({"sessions": [ton], "claims": [], "body": [], "weeklyGoal": 3, "today": "2026-11-21"})
	ok(is_equal_approx(float(qt.quirks.get("maxSetVolumeKg", 0)), 1000.0), "a set's weight moved (Ton Up) counts both", qt.quirks.get("maxSetVolumeKg"))
	# the rules: lifetime weight lifted and the session volume record count both, the lift's record does not
	var st = Derive.derive({"sessions": [s1], "claims": [], "body": [], "weeklyGoal": 3, "today": "2026-11-21"})
	ok(is_equal_approx(float(st.totals.liftVolumeKg), 1100.0) and is_equal_approx(float(st.bests.sessionVolumeKg), 1100.0), "the rules: lifetime weight lifted and the most in a session count both", [st.totals.liftVolumeKg, st.bests.sessionVolumeKg])
	# a lift's stats: "lifted in all" counts both, the heaviest stays per dumbbell
	var ls = LiftLibrary.stats([s1])
	var db = ls.get(Xp.normalize_exercise("Bench Press - Dumbbell"))
	ok(db != null and is_equal_approx(float(db.volumeKg), 800.0) and is_equal_approx(float(db.bestKg), 20.0), "a lift's stats: weight lifted counts both, the heaviest is one dumbbell", db)
	ok(not (db.history[0].sets[0] as Dictionary).has(Pairs.KEY), "and its history is not tagged (only the lift's page tags copies)")
	# sets that only know themselves read the tag on copies
	var sets = s1.exercises[0].sets
	var tagged = Pairs.tag_sets(sets, 2)
	ok(is_equal_approx(float(LiftTrend.day(tagged).volumeKg), 800.0) and is_equal_approx(float(LiftTrend.day(sets).volumeKg), 400.0) and is_equal_approx(float(LiftTrend.day(tagged).topKg), 20.0), "a day of tagged sets: weight moved x2, the top set per dumbbell")
	ok(is_equal_approx(LiftHistory.volume_kg(tagged), 800.0) and is_equal_approx(LiftHistory.volume_kg(sets), 400.0), "LiftHistory.volume_kg reads the tag")
	ok(not (sets[0] as Dictionary).has(Pairs.KEY) and not (s1.exercises[0].sets[0] as Dictionary).has(Pairs.KEY), "the stored sets are never tagged")
	var hist = Pairs.tagged([{"date": "2026-11-20", "id": "a", "sets": sets}], 2)
	ok(int(hist[0].sets[0].get(Pairs.KEY, 0)) == 2 and not (sets[0] as Dictionary).has(Pairs.KEY), "a tagged history is new rows and new sets")
	ok(Pairs.tag_sets(Sides.tag_sets(sets, 2), 2)[0].get("sides") == 2, "tagging keeps the both-sides tag")
	# the training summary
	var saved = {"sessions": [s1], "pt": {}, "settings": {"weightUnit": "kg"}, "body": []}
	var f = Dosage.figures(saved, "2026-11-21")
	ok(f.pairs == ["Bench Press - Dumbbell"] and is_equal_approx(float(f.parts.chest.vol), 1100.0), "the training summary: weight moved counts both", [f.pairs, f.parts.chest])
	ok(Dosage.text(saved, "2026-11-21").contains("Bench Press - Dumbbell [chest, per DB]"), "and it marks the lift per DB")

	# --- the app: the Log tab's key is stored for the lift, the switch works the hero out again ---
	await process_frame
	var app = root.get_node_or_null("App")
	if app == null:
		print("SKIP  the app: no App")
	else:
		app.saved = app.empty_saved()
		app.saved.settings["focus"] = ""
		var s2 = lift("d", app.today, {"Squat - Dumbbell": [[10, 30.0]], "Bench Press - Dumbbell": [[10, 20.0]]})
		s2.exercises[0][Pairs.KEY] = true
		app.absorb_pt(s2)
		ok(not s2.exercises[0].has(Pairs.KEY) and Pairs.on(app.saved.settings, "Squat - Dumbbell"), "the ×2 key on a goblet-style squat is stored for the lift, the flag taken off the exercise", app.saved.settings.get(Pairs.KEY))
		app.saved.sessions = [s2]
		app._recompute()
		var v1 = float(app.state.totals.liftVolumeKg)
		ok(is_equal_approx(v1, 600.0 + 400.0), "both lifts count twice now", v1)
		app.set_pairs("Bench Press - Dumbbell", false)
		ok(is_equal_approx(float(app.state.totals.liftVolumeKg), 600.0 + 200.0) and Pairs.marks(app.saved.settings).size() == 2, "switching the bench off works the hero out again", app.state.totals.liftVolumeKg)
		var r = app.rename_lift("Squat - Dumbbell", "Squat - Goblet")
		ok(Pairs.on(app.saved.settings, "Squat - Goblet") and not Pairs.marks(app.saved.settings).has(Pairs.key("Squat - Dumbbell")), "renamed, the squat is still two dumbbells", [r, app.saved.settings.get(Pairs.KEY)])
		# L+R on a dumbbell lift: it counts one dumbbell a rep, and the hero is worked out again at once
		var curl = lift("e", app.today, {"Bicep Curl - Alternating dumbbell": [[20, 10.0]]})
		app.saved.sessions.append(curl)
		app._recompute()
		var v2 = float(app.state.totals.liftVolumeKg)
		app.set_both_sides("Bicep Curl - Alternating dumbbell", true)
		ok(not Pairs.on(app.saved.settings, "Bicep Curl - Alternating dumbbell") and is_equal_approx(float(app.state.totals.liftVolumeKg), v2 - 200.0), "L+R switched on: counted once, and the totals follow at once", [v2, app.state.totals.liftVolumeKg])
		# renamed, an L+R dumbbell lift stays counted once (the marks move in order)
		app.rename_lift("Bicep Curl - Alternating dumbbell", "Bicep Curl - Alternating home dumbbell")
		ok(not Pairs.on(app.saved.settings, "Bicep Curl - Alternating home dumbbell") and Sides.both(app.saved.settings, "Bicep Curl - Alternating home dumbbell"), "renamed, the L+R curl is still counted once", [app.saved.settings.get(Pairs.KEY), app.saved.settings.get(Sides.KEY)])
	Pairs.off()
	print("PAIRS: %d/%d passed" % [passed, total])
	quit(0 if passed == total else 1)
