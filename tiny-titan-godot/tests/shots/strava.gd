extends RefCounted
## Runs from Strava (2026-12-19; year data, also with --fingers after it), against a stand-in for Strava that this
## walkthrough starts itself (tests/strava_stub.js, needs Node.js; nothing real is talked to, every name is made
## up). The Run tab's Strava card before anything is set up; the sheet's three steps and the keys typed in; the
## sign-in by a pasted code; the runs of before listed (runs only: walks, rides and weights are left) with one
## matched to a run already in the log; "Bring in" and what it did; the Run tab after; a new run coming in by
## itself as a notice on the Hero tab, its results played when asked for; the STRAVA tag on a run's sheet; the
## sheet once connected; Settings' card; disconnecting with the runs kept.
## Keys are pressed by their signal, so it also runs without a window. Prints CHECK lines.

var main: Node
var tree: SceneTree
var fails = 0
var today = ""
var base = ""


func check(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
	print("CHECK %s  %s" % ["ok  " if cond else "FAIL", what])


func _all(meta: String, root = null) -> Array:
	var out = []
	for n in ShotHelper.walk(main if root == null else root):
		if n.has_meta(meta) and n is Control and n.is_visible_in_tree() and not n.is_queued_for_deletion():
			out.append(n)
	return out


func _find(meta: String, root = null, value = null):
	for n in _all(meta, root):
		if value == null or str(n.get_meta(meta)) == str(value):
			return n
	return null


func _sheet():
	var top = null
	for c in Kit.overlay_root.get_children():
		if c is Sheet and not c._closing:
			top = c
	return top


func _close_sheets() -> void:
	for c in Kit.overlay_root.get_children():
		if c is Sheet:
			c.close()
	await ShotHelper.wait(tree, 0.6)


func _dismiss_reels() -> void:
	for k in range(8):
		var b = null
		for i in range(30):
			await ShotHelper.wait(tree, 0.4)
			for n in ShotHelper.walk(main):
				if n is Button and n.is_visible_in_tree() and str(n.text) == "Continue":
					b = n
			if b != null and not b.disabled:
				break
		if b == null:
			return
		ShotHelper.press(b)
		await ShotHelper.wait(tree, 0.5)


func _wait_for(cond: Callable, secs: float = 10.0) -> bool:
	var until = Time.get_ticks_msec() + int(secs * 1000.0)
	while Time.get_ticks_msec() < until:
		if cond.call():
			return true
		await ShotHelper.wait(tree, 0.1)
	return cond.call()


func _control(d: Dictionary) -> void:
	var req = HTTPRequest.new()
	req.timeout = 10.0
	main.add_child(req)
	if req.request(base + "/control", PackedStringArray(["Content-Type: application/json"]), HTTPClient.METHOD_POST, JSON.stringify(d)) == OK:
		await req.request_completed
	req.queue_free()


func _up() -> bool:
	var req = HTTPRequest.new()
	req.timeout = 3.0
	main.add_child(req)
	var good = false
	if req.request(base + "/log") == OK:
		var r = await req.request_completed
		good = int(r[0]) == HTTPRequest.RESULT_SUCCESS
	req.queue_free()
	return good


func _act(id: int, sport: String, day: String, hour: int, meters: float, pace: float, name: String = "") -> Dictionary:
	var secs = int(meters / 1000.0 * pace)
	var a = {
		"id": float(id), "name": name if name != "" else ("Morning Run" if sport == "Run" else "Lunch " + sport), "type": sport, "sport_type": sport,
		"start_date": "%sT%02d:20:00Z" % [day, hour + 5], "start_date_local": "%sT%02d:20:00Z" % [day, hour],
		"distance": meters, "moving_time": secs, "elapsed_time": secs + 75, "total_elevation_gain": snappedf(meters / 160.0, 0.1),
		"has_heartrate": true, "average_heartrate": 149.0 + float(id % 9), "average_cadence": 83.0 + float(id % 4),
	}
	var efforts = []
	for d in [[1000.0, "1K"], [1609.0, "1 mile"], [5000.0, "5K"], [10000.0, "10K"], [16090.0, "10 mile"], [21097.0, "Half-Marathon"]]:
		if float(d[0]) <= meters:
			efforts.append({"name": d[1], "distance": d[0], "elapsed_time": int(float(d[0]) / 1000.0 * pace * 0.96), "moving_time": int(float(d[0]) / 1000.0 * pace * 0.96)})
	a["best_efforts"] = efforts
	return a


func run(p_main: Node, p_tree: SceneTree) -> void:
	main = p_main
	tree = p_tree
	await ShotHelper.wait(tree, 1.0)
	today = App.today
	var out = []
	if OS.execute("node", ["--version"], out) != 0:
		check(false, "Node.js is here (the stand-in for Strava needs it)")
		return
	var port = 26000 + randi() % 2000
	var pid = OS.create_process("node", [ProjectSettings.globalize_path("res://tests/strava_stub.js"), str(port)])
	base = "http://127.0.0.1:%d" % port
	var up = false
	for i in range(50):
		if await _up():
			up = true
			break
		await ShotHelper.wait(tree, 0.1)
	check(up, "the stand-in for Strava answers")
	if not up:
		OS.kill(pid)
		return
	var st = App.strava
	st.use_base(base)
	App.update_settings({"distanceUnit": "mi", "weightUnit": "lb"})
	# (nothing logged today: the new run of today is Strava's)
	var clean = App.saved.duplicate(true)
	clean.sessions = clean.sessions.filter(func(s): return str(s.date) != today)
	App.replace_all(clean)
	await ShotHelper.wait(tree, 0.4)
	var runs_was = App.sessions().filter(func(s): return str(s.discipline) == "run")
	var all_was = App.sessions().size()
	var newest = runs_was.duplicate()
	newest.sort_custom(func(a, b): return str(a.date) > str(b.date))
	var twin = newest[0]

	# --- Strava's side: 48 runs of the two years before the log, the twin of a logged run, other activities -------
	var acts = []
	for i in range(48):
		var day = Dates.add_days(today, -1100 + i * 15)
		var m = [5000.0, 8050.0, 6440.0, 10000.0, 16100.0, 4830.0, 21100.0, 12900.0][i % 8]
		acts.append(_act(7000000000 + i, "TrailRun" if i % 11 == 5 else "Run", day, 7, m, 352.0 - float(i) * 0.8, "Lakeside Half" if i == 46 else ""))
	acts.append(_act(7000000100, "Run", str(twin.date), 7, float(twin.distanceM) + 35.0, 345.0))
	for i in range(9):
		acts.append(_act(7000000200 + i, ["Walk", "Ride", "WeightTraining"][i % 3], Dates.add_days(today, -300 + i * 20), 12, 4200.0 + i * 300.0, 700.0))
	await _control({"set": acts})

	# --- the Run tab's card, nothing set up ---------------------------------------------------------------------
	App.go("run", "stats")
	await ShotHelper.wait(tree, 0.8)
	var card = _find("section", null, "strava")
	check(card != null and str(card.get_meta("strava_state")) == "none" and _find("strava_open", card) != null, "Run -> Stats has a Strava card that offers to set it up")
	await ShotHelper.snap(tree, "strava_0_card")
	ShotHelper.press(_find("strava_open", card))
	await ShotHelper.wait(tree, 0.7)
	var sh = _sheet()
	check(sh != null and str(sh.get_meta("strava_sheet", "")) == "none", "its sheet opens on the set-up steps")
	var dom = _find("strava_domain", sh)
	check(dom != null and str(dom.get_meta("strava_domain")) == StravaRuns.host_of(CloudSync.APP_URL) and str(dom.text) == str(dom.get_meta("strava_domain")), "it says the callback domain to type: %s" % (str(dom.text) if dom != null else "?"))
	check(_find("strava_api_link", sh) != null and _find("strava_id_box", sh) != null and _find("strava_secret_box", sh) != null and _find("strava_keys_save", sh) != null, "a key to Strava's page, the two boxes and Save")
	await ShotHelper.snap(tree, "strava_1_setup")
	ShotHelper.type_into(_find("strava_id_box", sh), "54321")
	ShotHelper.type_into(_find("strava_secret_box", sh), "nope")
	ShotHelper.press(_find("strava_keys_save", sh))
	await ShotHelper.wait(tree, 0.4)
	check(str(sh.get_meta("strava_sheet", "")) == "none" and not st.keys_set(), "a secret that cannot be one is turned down")
	ShotHelper.type_into(_find("strava_secret_box", sh), "s".repeat(40))
	ShotHelper.press(_find("strava_keys_save", sh))
	await ShotHelper.wait(tree, 0.5)
	check(st.keys_set() and str(sh.get_meta("strava_sheet", "")) == "keys" and _find("strava_connect", sh) != null and _find("strava_code_box", sh) != null, "with the keys in, the sheet asks to connect (or to paste a code)")
	check(not ShotHelper.all_text(sh).contains("s".repeat(40)), "the secret is not shown again")
	await ShotHelper.snap(tree, "strava_2_connect")

	# --- sign in by a pasted code -------------------------------------------------------------------------------
	ShotHelper.type_into(_find("strava_code_box", sh), "short")
	ShotHelper.press(_find("strava_code_use", sh))
	await ShotHelper.wait(tree, 0.4)
	check(not st.is_on(), "words that are no code do nothing")
	ShotHelper.type_into(_find("strava_code_box", sh), "https://someone.example.io/app/?state=tt1&code=goodcode1234567890&scope=read,activity:read_all")
	ShotHelper.press(_find("strava_code_use", sh))
	check(await _wait_for(func(): return st.is_on() and not st.busy and st.found != null), "the code signs in and the runs of before are read (%s)" % st.error)
	await ShotHelper.wait(tree, 0.5)
	sh = _sheet()
	var slot = _find("strava_found", sh)
	check(sh != null and str(sh.get_meta("strava_sheet", "")) == "on" and slot != null and int(slot.get_meta("strava_found")) == 49, "the sheet says 49 runs wait")
	var said = ShotHelper.all_text(sh)
	check(said.contains("49 runs on Strava") and said.contains("48 to bring in") and said.contains("1 already in your log") and said.contains("9 other activities left on Strava"), "48 to bring in, 1 already in the log, 9 other activities left on Strava")
	check(_find("strava_take", sh) != null and str(_find("strava_take", sh).text).contains("Bring in 48 runs") and _find("strava_only_new", sh) != null and App.sessions().size() == all_was, "a key to bring the 48 in and one to leave them; nothing is in the log yet")
	App.go("run", "stats")
	await ShotHelper.wait(tree, 0.5)
	var c2 = _find("section", null, "strava")
	check(c2 != null and str(c2.get_meta("strava_state")) == "on" and _find("strava_take", c2) != null, "the Run tab's card followed along by itself: connected, runs waiting")
	check(str(_find("strava_who", sh).get_meta("strava_who")) == "Robin T.", "it says who is connected")
	await ShotHelper.snap(tree, "strava_3_found")

	# --- bring them in ------------------------------------------------------------------------------------------
	var take_y = _find("strava_take", sh).get_global_rect().position.y
	ShotHelper.press(_find("strava_take", sh))
	await ShotHelper.wait(tree, 1.6)
	var runs_now = App.sessions().filter(func(s): return str(s.discipline) == "run")
	check(runs_now.size() == runs_was.size() + 48 and App.sessions().size() == all_was + 48, "48 runs are in the log (%d runs now); the matched one was not doubled" % runs_now.size())
	check(App.sessions().filter(func(s): return str(s.discipline) != "run" and str(s.get("source", "")) == "strava").is_empty(), "no walk, ride or weights came in")
	var tw = App.session_by_id(str(twin.id))
	check(str(tw.get("stravaId", "")) == "7000000100" and is_equal_approx(float(tw.distanceM), float(twin.distanceM)), "the run already in the log is linked and keeps its distance")
	var pops = Kit.overlay_root.get_children().filter(func(c): return c is LootPop)
	check(pops.size() == 1, "a pop says what came in")
	await ShotHelper.wait(tree, 2.2)
	await ShotHelper.snap(tree, "strava_4_brought_in")
	LootPop.close_all()
	await _close_sheets()
	check(await _wait_for(func(): return st.details_left() == 0 and not st._detailing, 25.0), "their best efforts are read in the background")
	var bests = RunSplits.bests(App.sessions())
	check(bests.has("half") and bests.has("10mi") and bests.has("5k"), "the best times include the old runs (a half marathon among them)")
	App.go("run", "stats")
	await ShotHelper.wait(tree, 0.8)
	card = _find("section", null, "strava")
	check(card != null and str(card.get_meta("strava_state")) == "on" and ShotHelper.all_text(card).contains("49 runs from Strava"), "the card: connected, 49 runs from Strava")
	var best_rows = _all("best_row")
	check(best_rows.any(func(r): return str(r.get_meta("best_row")) == "half"), "the Run tab's best times list the half marathon (with no race plan they are on Stats)")
	await ShotHelper.snap(tree, "strava_5_stats")
	ShotHelper.scroll_main(main, 520)
	await ShotHelper.wait(tree, 0.4)
	await ShotHelper.snap(tree, "strava_5b_bests")

	# --- a new run, by itself -----------------------------------------------------------------------------------
	await _control({"add": [_act(7000000300, "Run", today, 6, 6437.4, 331.0, "Before work"), _act(7000000301, "Walk", today, 12, 3000.0, 800.0)]})
	App.go("home")
	await ShotHelper.wait(tree, 0.6)
	st.check("new")
	check(await _wait_for(func(): return not st.busy and App.session_by_id("strava_7000000300") != null), "a run uploaded today comes in by itself (%s)" % st.error)
	await ShotHelper.wait(tree, 0.6)
	var note = _find("strava_notice")
	check(note != null and ShotHelper.all_text(note).contains("New run from Strava") and ShotHelper.all_text(note).contains("4 mi"), "the Hero tab says so in a notice: %s" % (ShotHelper.all_text(note).replace("\n", " · ") if note != null else "?"))
	check(Kit.overlay_root.get_children().filter(func(c): return c is ResultsOverlay).is_empty(), "no results screen was put in front of the player")
	check(App.session_by_id("strava_7000000301") == null, "the walk of today did not come in")
	await ShotHelper.snap(tree, "strava_6_notice")
	var see = null
	for n in ShotHelper.walk(note):
		if n is Button and str(n.text) == "See it":
			see = n
	ShotHelper.press(see)
	await ShotHelper.wait(tree, 1.5)
	check(not Kit.overlay_root.get_children().filter(func(c): return c is ResultsOverlay).is_empty() or ShotHelper.find_button(main, "Continue") != null, "See it plays the run's results")
	await ShotHelper.snap(tree, "strava_7_reel")
	await _dismiss_reels()
	await ShotHelper.wait(tree, 0.5)
	check(_find("strava_notice") == null, "and the notice is gone")

	# --- the run's sheet says where it came from -----------------------------------------------------------------
	SessionView.open(App.session_by_id("strava_7000000300"))
	await ShotHelper.wait(tree, 0.7)
	sh = _sheet()
	check(sh != null and _find("session_strava", sh) != null and ShotHelper.all_text(sh).contains("Before work") and _find("split_rows", sh) != null, "its sheet: the name from Strava, a STRAVA tag, its best splits")
	check(ShotHelper.all_text(sh).contains("Mile") and not ShotHelper.all_text(sh).contains("1 km"), "a mile player's splits: the mile, no kilometre")
	await ShotHelper.snap(tree, "strava_8_run_sheet")
	await _close_sheets()

	# --- the sheet once connected -------------------------------------------------------------------------------
	StravaView.open()
	await ShotHelper.wait(tree, 0.7)
	sh = _sheet()
	check(sh != null and str(sh.get_meta("strava_sheet", "")) == "on" and _find("strava_auto", sh) != null and bool(_find("strava_auto", sh).get_meta("strava_auto")) and _find("strava_sync", sh) != null and _find("strava_out", sh) != null and _find("strava_rescan", sh) != null, "connected: Sync now, the switch (on), look through all again, Disconnect")
	check(ShotHelper.all_text(sh).contains("50 runs from Strava in your log") and ShotHelper.all_text(sh).contains("all read"), "50 runs from Strava, their best times all read")
	var sync_y = _find("strava_sync", sh).get_global_rect().position.y
	ShotHelper.press(_find("strava_sync", sh))
	await _wait_for(func(): return not st.busy)
	await ShotHelper.wait(tree, 0.4)
	sh = _sheet()
	check(absf(_find("strava_sync", sh).get_global_rect().position.y - sync_y) < 1.0 and App.sessions().filter(func(s): return str(s.get("source", "")) == "strava").size() == 49, "Sync now stays where it is and brings nothing twice")
	await ShotHelper.snap(tree, "strava_9_connected")

	# --- a run taken out stays out -------------------------------------------------------------------------------
	App.delete_session("strava_7000000300")
	st.check("gone")
	await _wait_for(func(): return not st.busy)
	await ShotHelper.wait(tree, 0.3)
	check(App.session_by_id("strava_7000000300") == null, "a Strava run taken out of the log does not come back")

	# --- Settings has the card too; disconnect ---------------------------------------------------------------------
	sh = _sheet()
	ShotHelper.press(_find("strava_out", sh))
	await ShotHelper.wait(tree, 0.6)
	var ask = _sheet()
	check(ask != null and ask.has_meta("strava_out_sheet") and ShotHelper.all_text(ask).contains("stay in your log"), "Disconnect asks first and says the runs stay")
	ShotHelper.press(_find("strava_out_yes", ask))
	await ShotHelper.wait(tree, 0.8)
	var kept = App.sessions().filter(func(s): return str(s.get("source", "")) == "strava").size()
	check(not st.is_on() and st.keys_set() and kept == 48, "disconnected; the 48 runs stay (%d)" % kept)
	sh = _sheet()
	check(sh != null and str(sh.get_meta("strava_sheet", "")) == "keys", "the sheet is back at Connect")
	await _close_sheets()
	SettingsSheet.open()
	await ShotHelper.wait(tree, 0.8)
	var in_settings = false
	for n in _all("section", Kit.overlay_root):
		if str(n.get_meta("section")) == "strava":
			in_settings = true
	check(in_settings, "Settings has the Strava card too")
	await _close_sheets()
	st.sign_out(true)
	OS.kill(pid)
	print("STRAVA WALK: %d failed" % fails)
