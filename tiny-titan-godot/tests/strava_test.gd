extends SceneTree
## Unit test for runs from Strava: what an activity is to the log (game/strava_runs.gd), and the whole flow of
## app/strava.gd (keys, sign-in, the runs of before, new runs by themselves, best efforts, a run taken out)
## against a stand-in for Strava (tests/strava_stub.js, needs Node.js). Nothing here talks to the real Strava,
## and every name is made up.
##   TINY_TITAN_DATA=<throwaway folder> godot --headless --path . --script res://tests/strava_test.gd
## Prints STRAVA: X/Y passed and exits with 1 when anything fails.

var passed = 0
var total = 0
var app = null
var base = ""
var reels = 0


func ok(cond: bool, what: String, detail = "") -> void:
	total += 1
	if cond:
		passed += 1
	else:
		print("FAIL  %s  %s" % [what, str(detail)])


func _initialize() -> void:
	await process_frame
	app = root.get_node_or_null("App")
	_pure()
	await _flow()
	print("STRAVA: %d/%d passed" % [passed, total])
	quit(0 if passed == total else 1)


## A made-up activity as Strava lists it.
func _act(id: int, sport: String, day: String, hour: int, meters: float, secs: int, more: Dictionary = {}) -> Dictionary:
	var a = {
		"id": float(id), "name": "Morning Run" if sport == "Run" else "Something else", "type": "Run" if sport in ["Run", "TrailRun", "VirtualRun"] else sport, "sport_type": sport,
		"start_date": "%sT%02d:10:00Z" % [day, hour + 5], "start_date_local": "%sT%02d:10:00Z" % [day, hour],
		"distance": meters, "moving_time": secs, "elapsed_time": secs + 90, "total_elevation_gain": 31.4,
		"has_heartrate": true, "average_heartrate": 151.6, "average_cadence": 84.2,
	}
	a.merge(more, true)
	return a


func _efforts(meters: float, pace: float) -> Array:
	var out = []
	for d in [[400.0, "400m"], [1000.0, "1K"], [1609.0, "1 mile"], [5000.0, "5K"], [10000.0, "10K"], [16090.0, "10 mile"], [21097.0, "Half-Marathon"]]:
		if float(d[0]) <= meters:
			out.append({"name": d[1], "distance": d[0], "elapsed_time": int(float(d[0]) / 1000.0 * pace * 0.97), "moving_time": int(float(d[0]) / 1000.0 * pace * 0.97)})
	return out


# ---------------------------------------------------------------------------
# StravaRuns (pure)
# ---------------------------------------------------------------------------

func _pure() -> void:
	ok(StravaRuns.id_text(12345678901.0) == "12345678901" and StravaRuns.id_text(12345678901) == "12345678901" and StravaRuns.id_text("12345678901") == "12345678901" and StravaRuns.id_text("12345678901.0") == "12345678901" and StravaRuns.id_text(null) == "" and StravaRuns.id_text("abc") == "" and StravaRuns.id_text(1.5) == "", "a Strava id is a whole number in words, however it arrives")
	var run = _act(9000000001, "Run", "2026-03-14", 7, 8046.7, 2710)
	ok(StravaRuns.is_run(run) and StravaRuns.is_run(_act(2, "TrailRun", "2026-03-14", 7, 9000.0, 3600)) and StravaRuns.is_run(_act(3, "VirtualRun", "2026-03-14", 7, 5000.0, 1500)), "a run, a trail run and a treadmill run are runs")
	var not_runs = ["Walk", "Hike", "Ride", "WeightTraining", "Workout", "Swim", "Yoga", "VirtualRide"]
	ok(not_runs.all(func(sp): return not StravaRuns.is_run(_act(5, sp, "2026-03-14", 7, 6000.0, 3600))), "a walk, a hike, a ride, weights and the rest are not")
	ok(not StravaRuns.is_run(_act(6, "Run", "2026-03-14", 7, 120.0, 60)) and not StravaRuns.is_run({"sport_type": "Run", "distance": 5000.0}) and not StravaRuns.is_run("x") and not StravaRuns.is_run(_act(7, "Run", "", 7, 5000.0, 1500, {"start_date": null, "start_date_local": null})), "a watch started by mistake, an activity with no id or no day is no run")
	ok(StravaRuns.is_run({"id": 8.0, "type": "Run", "distance": 5000.0, "start_date_local": "2020-01-05T08:00:00Z"}), "an old activity that only has `type` counts too")
	ok(StravaRuns.date_of(run) == "2026-03-14" and StravaRuns.created_ms(run) == int(Time.get_unix_time_from_datetime_string("2026-03-14T12:10:00")) * 1000, "the day is the local day, the moment the real one", [StravaRuns.date_of(run), StravaRuns.created_ms(run)])
	var late = _act(9, "Run", "2026-03-14", 22, 5000.0, 1500, {"start_date": "2026-03-15T03:10:00Z"})
	ok(StravaRuns.date_of(late) == "2026-03-14", "a late evening run stays on its local day")
	var n = StravaRuns.numbers(run)
	ok(is_equal_approx(float(n.distanceM), 8046.7) and int(n.durationSec) == 2710 and is_equal_approx(float(n.elevationM), 31.4) and int(n.avgHr) == 152 and int(n.cadence) == 168, "its numbers: metres, MOVING time, the climb, heart rate, cadence as steps a minute", n)
	var bare = StravaRuns.numbers({"distance": 5000.0, "moving_time": 0, "elapsed_time": 1505, "average_cadence": 171.0})
	ok(int(bare.durationSec) == 1505 and int(bare.cadence) == 171 and not bare.has("avgHr") and not bare.has("elevationM"), "no moving time: the elapsed one; a cadence already in steps is kept; what is not there is not made up", bare)
	ok(StravaRuns.title_of(run) == "" and StravaRuns.title_of({"name": "Lakeside Half"}) == "Lakeside Half" and StravaRuns.title_of({"name": "  evening run "}) == "", "a name Strava made up is no title; the runner's own is")
	var full = run.duplicate(true)
	full["best_efforts"] = _efforts(8046.7, 337.0)
	var sp = StravaRuns.efforts(full)
	ok(sp.has("1k") and sp.has("mile") and sp.has("5k") and not sp.has("10k") and not sp.has("half") and int(sp["mile"]) == int(1609.0 / 1000.0 * 337.0 * 0.97) and StravaRuns.efforts(run).is_empty(), "best efforts become splits by their distance (Strava's mile is 1,609 m); 400 m is not one of ours", sp)
	var mi = StravaRuns.efforts(full, "mi")
	var km = StravaRuns.efforts(full, "km")
	ok(mi.has("mile") and mi.has("5k") and not mi.has("1k") and km.has("1k") and km.has("5k") and not km.has("mile"), "a mile player gets the mile and no kilometre, a km player the kilometre and no mile", [mi, km])
	var s = StravaRuns.to_session(full)
	ok(str(s.id) == "strava_9000000001" and str(s.stravaId) == "9000000001" and str(s.discipline) == "run" and str(s.source) == "strava" and str(s.date) == "2026-03-14" and int(s.createdAt) == StravaRuns.created_ms(run) and int(s.durationSec) == 2710 and s.splits.has("5k") and not s.has("title") and float(s.bonusPct) == 0.0, "the run session", s)
	ok(JSON.parse_string(JSON.stringify(s)) is Dictionary and app.parse_saved({"sessions": [JSON.parse_string(JSON.stringify(s))]}).sessions.size() == 1, "a save keeps it")

	# --- plan ---
	var typed = {"id": "s_typed", "discipline": "run", "date": "2026-03-14", "createdAt": 5, "source": "manual", "distanceM": 8046.72, "elevationM": 0.0, "title": "Long one", "splits": {"mile": 400}}
	var other_day = {"id": "s_other", "discipline": "run", "date": "2026-03-10", "createdAt": 4, "source": "manual", "distanceM": 5000.0, "durationSec": 1500}
	var lift = {"id": "s_lift", "discipline": "lift", "date": "2026-03-14", "createdAt": 6, "exercises": []}
	var have = StravaRuns.to_session(_act(9000000003, "Run", "2026-03-01", 7, 5000.0, 1600))
	var acts = [
		full,
		_act(9000000002, "Run", "2026-03-10", 18, 3200.0, 1100),
		_act(9000000003, "Run", "2026-03-01", 7, 5000.0, 1600),
		_act(9000000004, "Walk", "2026-03-11", 7, 4000.0, 3000),
		_act(9000000005, "Ride", "2026-03-12", 7, 30000.0, 4000),
		_act(9000000006, "Run", "2026-03-16", 7, 10000.0, 3300),
		_act(9000000007, "Run", "2026-02-02", 7, 6000.0, 2000),
		_act(9000000006, "Run", "2026-03-16", 7, 10000.0, 3300),
	]
	var log = [typed, other_day, lift, have]
	var p = StravaRuns.plan(log, acts, ["9000000007"])
	ok(int(p.runs) == 5 and int(p.other) == 2 and int(p.have) == 1 and int(p.gone) == 1, "the list counted: runs, other activities, runs here already, runs taken out before", p)
	ok(p.add.map(func(x): return str(x.id)) == ["strava_9000000002", "strava_9000000006"], "new runs to add, the oldest first; a walk and a ride never", p.add.map(func(x): return str(x.id)))
	ok(p.link.size() == 1 and str(p.link[0].id) == "s_typed" and str(p.link[0].patch.stravaId) == "9000000001", "a run typed that day with the same distance is matched, not added again", p.link)
	var patch = p.link[0].patch
	ok(int(patch.durationSec) == 2710 and is_equal_approx(float(patch.elevationM), 31.4) and int(patch.avgHr) == 152 and not patch.has("distanceM") and not patch.has("title") and int(patch.splits["mile"]) == 400 and patch.splits.has("5k"), "it gets what it lacks (time, climb, heart rate, the splits it has none of); what was typed stays", patch)
	ok(not p.add.any(func(x): return str(x.date) == "2026-03-10" and is_equal_approx(float(x.distanceM), 5000.0)) and p.add.any(func(x): return str(x.date) == "2026-03-10"), "a second run of a day with another distance is its own run")
	ok(log == [typed, other_day, lift, have] and not typed.has("stravaId"), "planning changes nothing in the log")
	var two = StravaRuns.plan([{"id": "a", "discipline": "run", "date": "2026-03-14", "distanceM": 8000.0}, {"id": "b", "discipline": "run", "date": "2026-03-14", "distanceM": 8200.0}], [_act(11, "Run", "2026-03-14", 7, 8190.0, 2700), _act(12, "Run", "2026-03-14", 17, 8010.0, 2700)])
	ok(two.add.is_empty() and two.link.size() == 2 and two.link.any(func(l): return str(l.id) == "a" and str(l.stravaId) == "12") and two.link.any(func(l): return str(l.id) == "b" and str(l.stravaId) == "11"), "two runs of a day pair with the nearer one each", two.link)
	var since = StravaRuns.plan([], acts, [], "2026-03-12")
	ok(since.add.map(func(x): return str(x.date)) == ["2026-03-14", "2026-03-16"] and int(since.early) == 3, "with a first day, earlier runs are left alone", since.add.map(func(x): return str(x.date)))
	var again = StravaRuns.plan(log + p.add, acts, ["9000000007"])
	ok(int(again.have) == 3 and again.add.is_empty() and again.link.size() == 1, "runs brought in are known the next time")
	var sm = StravaRuns.summary(p.add)
	ok(int(sm.n) == 2 and is_equal_approx(float(sm.m), 13200.0) and str(sm.first) == "2026-03-10" and str(sm.last) == "2026-03-16", "a lot of runs in a few numbers", sm)

	# --- taken out ---
	var st = StravaRuns.with_gone({"weeklyGoal": 3}, 9000000002.0)
	st = StravaRuns.with_gone(st, "9000000002")
	st = StravaRuns.with_gone(st, "9000000009")
	ok(StravaRuns.gone_of(st) == ["9000000002", "9000000009"] and int(st.weeklyGoal) == 3 and StravaRuns.with_gone(st, null) == st, "a run taken out is remembered once", st)

	# --- signing in ---
	var url = StravaRuns.auth_url("54321", "https://someone.example.io/app/", "tt123456789")
	ok(url.begins_with("https://www.strava.com/oauth/authorize?") and url.contains("client_id=54321") and url.contains("redirect_uri=https%3A%2F%2Fsomeone.example.io%2Fapp%2F") and url.contains("response_type=code") and url.contains("scope=read%2Cactivity%3Aread_all") and url.contains("state=tt123456789"), "Strava's page: the id, where to come back to, read-only", url)
	ok(StravaRuns.host_of("https://someone.example.io/app/?x=1#y") == "someone.example.io" and StravaRuns.host_of("http://127.0.0.1:8765/index.html") == "127.0.0.1" and StravaRuns.host_of("Example.org") == "example.org", "the callback domain is the link's host")
	ok(StravaRuns.parse_code("  goodcode1234567890 ") == "goodcode1234567890" and StravaRuns.parse_code("https://someone.example.io/app/?state=tt1&code=goodcode1234567890&scope=read,activity:read_all") == "goodcode1234567890" and StravaRuns.parse_code("short") == "" and StravaRuns.parse_code("has spaces in the code here") == "" and StravaRuns.parse_code("") == "", "a code as pasted: alone, or in the link it came back in")
	ok(StravaRuns.form({"a": "1", "b": "two words&more"}) == "a=1&b=two%20words%26more", "a form body", StravaRuns.form({"a": "1", "b": "two words&more"}))
	var lim = StravaRuns.limits(PackedStringArray(["Content-Type: application/json", "X-RateLimit-Limit: 200,2000", "X-RateLimit-Usage: 40,400", "x-readratelimit-limit: 100,1000", "X-ReadRateLimit-Usage: 61,300"]))
	ok(lim.short == [61, 100] and lim.day == [300, 1000] and StravaRuns.limits(PackedStringArray(["X-RateLimit-Limit: 200,2000", "X-RateLimit-Usage: 5,50"])).short == [5, 200] and StravaRuns.limits(PackedStringArray([])).is_empty(), "Strava's allowance, from an answer's headers", lim)


# ---------------------------------------------------------------------------
# StravaSync against the stand-in
# ---------------------------------------------------------------------------

func _control(d: Dictionary) -> void:
	var req = HTTPRequest.new()
	req.timeout = 10.0
	root.add_child(req)
	if req.request(base + "/control", PackedStringArray(["Content-Type: application/json"]), HTTPClient.METHOD_POST, JSON.stringify(d)) == OK:
		await req.request_completed
	req.queue_free()


func _seen() -> Array:
	var req = HTTPRequest.new()
	req.timeout = 10.0
	root.add_child(req)
	var out = []
	if req.request(base + "/log") == OK:
		var r = await req.request_completed
		var d = JSON.parse_string(PackedByteArray(r[3]).get_string_from_utf8())
		if d is Array:
			out = d
	req.queue_free()
	return out


func _wait(cond: Callable, secs: float = 8.0) -> bool:
	var until = Time.get_ticks_msec() + int(secs * 1000.0)
	while Time.get_ticks_msec() < until:
		if cond.call():
			return true
		await create_timer(0.05).timeout
	return cond.call()


func _flow() -> void:
	var out = []
	if OS.execute("node", ["--version"], out) != 0:
		print("STRAVA: Node.js not found, the part against the stand-in is skipped")
		return
	var dir = OS.get_environment("TINY_TITAN_DATA")
	if app == null or dir == "":
		print("STRAVA: set TINY_TITAN_DATA to a throwaway folder")
		ok(false, "TINY_TITAN_DATA is set and App is there")
		return
	var port = 24000 + randi() % 2000
	var pid = OS.create_process("node", [ProjectSettings.globalize_path("res://tests/strava_stub.js"), str(port)])
	base = "http://127.0.0.1:%d" % port
	var st = app.strava
	st.use_base(base)
	var up = false
	for i in range(60):
		var s0 = await _seen()
		if s0 is Array:
			var req = HTTPRequest.new()
			root.add_child(req)
			if req.request(base + "/log") == OK:
				var r = await req.request_completed
				up = int(r[0]) == HTTPRequest.RESULT_SUCCESS
			req.queue_free()
			if up:
				break
		await create_timer(0.1).timeout
	ok(up, "the stand-in answers")
	if not up:
		OS.kill(pid)
		return
	app.result_ready.connect(func(_r): reels += 1)

	# --- the log before: a run typed (no time), a lift ---
	var today = str(app.today)
	var d1 = Dates.add_days(today, -40)
	var saved = app.empty_saved()
	saved.profile = {"name": "Robin", "createdAt": 1}
	saved.settings["distanceUnit"] = "mi"
	saved.sessions = [
		{"id": "s_typed", "discipline": "run", "date": d1, "createdAt": 1000, "source": "manual", "distanceM": 6437.4, "elevationM": 0.0, "title": "Typed four", "bonusPct": 0.0, "luckPct": 0.0},
		{"id": "s_lift", "discipline": "lift", "date": d1, "createdAt": 1001, "source": "manual", "exercises": [{"name": "Bench Press - Barbell", "sets": [{"reps": 5, "weightKg": 60.0}]}], "bonusPct": 0.0, "luckPct": 0.0},
	]
	app.saved = app.parse_saved(saved)
	app._commit()
	var level_was = int(app.state.levels.hero.level)

	# --- Strava's side: 30 runs over a year, one of them the typed one; walks, rides, weights ---
	var acts = []
	for i in range(30):
		var day = Dates.add_days(today, -360 + i * 12)
		var m = 5000.0 + float(i % 5) * 1700.0
		var a = _act(8000000000 + i, "TrailRun" if i % 9 == 4 else "Run", day, 7, m, int(m / 1000.0 * 340.0))
		a["best_efforts"] = _efforts(m, 340.0)
		acts.append(a)
	var same = _act(8000000100, "Run", d1, 7, 6470.0, 2188, {"name": "Typed on Strava too"})
	same["best_efforts"] = _efforts(6470.0, 338.0)
	acts.append(same)
	for i in range(6):
		acts.append(_act(8000000200 + i, ["Walk", "Ride", "WeightTraining"][i % 3], Dates.add_days(today, -100 + i * 9), 12, 4000.0 + i * 500.0, 3000))
	await _control({"set": acts})

	# --- keys ---
	ok(not st.keys_set() and not st.is_on() and st.sign_in_link() == "" and st.status_text() == "Not set up", "nothing is set up at first")
	ok(not st.set_keys("abc", "s".repeat(40)) and not st.set_keys("54321", "short") and not st.keys_set(), "keys that cannot be keys are turned down")
	ok(st.set_keys(" 54321 ", "s".repeat(40)) and st.keys_set() and not st.is_on() and st.client_id() == "54321", "the keys go in")
	var link = st.sign_in_link("tt111222333")
	ok(link.begins_with(base + "/oauth/authorize?") and link.contains("client_id=54321") and link.contains("state=tt111222333") and not link.contains("s".repeat(40)) and st.callback_domain() == StravaRuns.host_of(CloudSync.APP_URL), "the sign-in link names the id, never the secret", link)

	# --- sign in ---
	ok(not await st.finish("not a code") and st.error != "" and not st.is_on(), "words that are no code are turned down", st.error)
	ok(not await st.finish("wrongcode1234567890") and st.error.contains("did not take the code") and not st.is_on(), "a code Strava does not know is said so", st.error)
	var good = await st.finish("https://someone.example.io/app/?state=tt1&code=goodcode1234567890&scope=read")
	ok(good and st.is_on() and st.athlete() == "Robin T." and st.error == "", "the code signs in", [good, st.athlete(), st.error])
	ok(await _wait(func(): return not st.busy and st.found != null), "the runs of before are read", st.error)
	var f = st.found
	ok(f != null and int(f.runs) == 31 and f.add.size() == 30 and f.link.size() == 1 and int(f.other) == 6 and app.sessions().size() == 2, "31 runs found: 30 to bring in, 1 matched with the typed run, the walks, rides and weights left; nothing in the log yet", [f.runs, f.add.size(), f.link.size(), f.other] if f != null else null)
	ok(st.history() == "" and st.status_text() == "31 runs waiting", "it waits for the player's word", st.status_text())
	var cfg_text = FileAccess.get_file_as_string(dir.path_join("strava.json"))
	var save_text = FileAccess.get_file_as_string(dir.path_join("save.json"))
	ok(cfg_text.contains("s".repeat(40)) and cfg_text.contains("ref1") and not save_text.contains("s".repeat(40)) and not save_text.contains("ref1") and not save_text.contains("acc"), "the keys and the sign-in are in strava.json, never in the save")
	var asked = (await _seen()).filter(func(x): return str(x.url).begins_with("/api/v3/athlete/activities")).size()
	st.check("again")
	await _wait(func(): return not st.busy)
	st._on_tick()
	ok((await _seen()).filter(func(x): return str(x.url).begins_with("/api/v3/athlete/activities")).size() == asked + 1, "a tick does not read the whole list again while it waits")

	# --- bring them in ---
	var res = st.take_found()
	var runs = app.sessions().filter(func(s): return str(s.discipline) == "run")
	ok(int(res.added) == 30 and int(res.linked) == 1 and runs.size() == 31 and app.sessions().size() == 32 and st.found == null and st.history() == "all" and reels == 0, "the tap brings in 30 runs and matches one; no reel", [res.added, res.linked, runs.size(), reels])
	ok(runs.filter(func(s): return str(s.id).begins_with("strava_")).all(func(s): return str(s.source) == "strava" and float(s.distanceM) >= 5000.0 and int(s.durationSec) > 0 and str(s.date) < today), "each is a run session with its own day, distance and time")
	var typed = app.session_by_id("s_typed")
	ok(str(typed.stravaId) == "8000000100" and is_equal_approx(float(typed.distanceM), 6437.4) and str(typed.title) == "Typed four" and int(typed.durationSec) == 2188 and str(typed.source) == "manual", "the typed run kept its distance and title, and has its time and its Strava id now", typed)
	ok(int(res.level) >= level_was and int(app.state.levels.hero.level) == int(res.level) and float(res.m) > 100000.0, "the hero was worked out again with them", res)
	var first_run = runs.filter(func(s): return str(s.id) == "strava_8000000000")[0]
	var replayed = app.sessions().duplicate()
	replayed.sort_custom(func(a, b): return float(a.createdAt) < float(b.createdAt))
	ok(int(first_run.createdAt) == StravaRuns.created_ms(acts[0]) and str(first_run.date) == Dates.add_days(today, -360), "an old run is replayed in its own place (createdAt is when it was run)", first_run)
	var backups = Array(DirAccess.open(dir.path_join("backups")).get_files()).filter(func(n): return str(n).contains("before-strava"))
	ok(backups.size() == 1, "the save was copied to the backups first", backups)

	# --- best efforts follow ---
	ok(await _wait(func(): return st.details_left() == 0 and not st._detailing, 20.0), "the best efforts of all 31 are read", st.details_left())
	var with_splits = app.sessions().filter(func(s): return s.get("splits") is Dictionary and s.splits.has("5k"))
	ok(with_splits.size() == 31 and app.session_by_id("s_typed").splits.has("mile") and not app.sessions().any(func(s): return s.get("splits") is Dictionary and s.splits.has("1k")), "every run has its fastest 5K and mile now, and (a mile player) no kilometre", with_splits.size())
	ok(RunSplits.bests(app.sessions()).has("5k") and RunSplits.bests(app.sessions()).has("mile"), "the best times see them")
	ok(st.runs_in_log() == 31, "31 runs from Strava in the log")

	# --- a new run, by itself ---
	var fresh = _act(8000000300, "Run", today, 6, 8046.7, 2660, {"name": "Lakeside loop"})
	fresh["best_efforts"] = _efforts(8046.7, 330.0)
	await _control({"add": [fresh, _act(8000000301, "Walk", today, 12, 3000.0, 2400)]})
	st.check("new")
	ok(await _wait(func(): return not st.busy and app.session_by_id("strava_8000000300") != null), "a new run comes in by itself", st.error)
	var nr = app.session_by_id("strava_8000000300")
	ok(nr != null and str(nr.date) == today and str(nr.title) == "Lakeside loop" and nr.splits.has("5k") and int(nr.cadence) == 168 and app.sessions().filter(func(s): return str(s.discipline) == "run").size() == 32, "with its name, its best efforts and its numbers; the walk of that day does not", nr)
	ok(app.held_results.size() == 1 and reels == 0 and (app.held_results[0].sessions as Array) == ["strava_8000000300"], "its results wait to be asked for; nothing is put in front of the player", [app.held_results.size(), reels])
	app.play_held()
	ok(reels == 1 and app.held_results.is_empty(), "asked for, they play")
	st.check("same")
	await _wait(func(): return not st.busy)
	ok(app.sessions().filter(func(s): return str(s.discipline) == "run").size() == 32 and app.held_results.is_empty(), "the next check brings nothing twice")

	# --- taken out stays out ---
	app.delete_session("strava_8000000300")
	ok(StravaRuns.gone_of(app.settings()) == ["8000000300"] and app.session_by_id("strava_8000000300") == null, "a Strava run taken out of the log is remembered")
	st.check("gone")
	await _wait(func(): return not st.busy)
	ok(app.session_by_id("strava_8000000300") == null, "and a check does not bring it back")

	# --- not by themselves: they wait ---
	st.set_auto(false)
	await _wait(func(): return not st.busy)
	await _control({"add": [_act(8000000302, "Run", today, 17, 5000.0, 1650)]})
	st.check("wait")
	ok(await _wait(func(): return not st.busy and st.found != null), "with the switch off a new run waits", st.error)
	ok(st.found != null and st.found.add.size() == 1 and app.session_by_id("strava_8000000302") == null and st.status_text() == "1 run waiting", "it is not in the log until asked for", st.status_text())
	var r2 = st.take_found()
	ok(int(r2.added) == 1 and app.session_by_id("strava_8000000302") != null, "the tap brings it in")
	st.set_auto(true)
	await _wait(func(): return not st.busy)

	# --- many at once (the app was closed for weeks): quietly, as a lot ---
	var lot = []
	for i in range(5):
		lot.append(_act(8000000400 + i, "Run", Dates.add_days(today, -1 - i), 7, 5000.0 + i * 100.0, 1700))
	await _control({"add": lot})
	st.check("lot")
	ok(await _wait(func(): return not st.busy and app.session_by_id("strava_8000000404") != null), "five new runs come in", st.error)
	ok(app.held_results.is_empty() and reels == 1 and st.note == "5 runs brought in", "as a lot, with no reel each", [app.held_results.size(), reels, st.note])

	# --- the token runs out: a new one is asked for ---
	st._cfg["expiresAt"] = int(Time.get_unix_time_from_system()) - 10
	st.check("old token")
	await _wait(func(): return not st.busy)
	ok(st.error == "" and str(st._cfg.get("access", "")) != "" and int(st._cfg.expiresAt) > int(Time.get_unix_time_from_system()) and str(st._cfg.refresh) != "ref1", "a token that ran out is renewed, and the newest refresh word kept", st.error)

	# --- Strava says wait: details stop and go on later ---
	await _wait(func(): return not st._detailing and st.details_left() == 0, 20.0)
	var more = []
	for i in range(4):
		var a = _act(8000000500 + i, "Run", Dates.add_days(today, -20 - i), 7, 6000.0, 2000)
		a["best_efforts"] = _efforts(6000.0, 333.0)
		more.append(a)
	await _control({"add": more, "tight": 1})
	st.rescan()
	ok(await _wait(func(): return not st.busy and not st._detailing and app.session_by_id("strava_8000000503") != null), "four runs uploaded late, weeks old, are found by looking through everything again", st.error)
	ok(st.details_left() == 3 and float(st._cfg.get("paused", 0)) > Time.get_unix_time_from_system(), "Strava said wait after one: the other three wait", [st.details_left(), st._cfg.get("paused", 0)])
	await _control({"tight": -1})
	st._cfg["paused"] = 0
	st._details()
	ok(await _wait(func(): return st.details_left() == 0 and not st._detailing, 10.0), "and are read once it may go on")

	# --- the sign-in taken away on Strava's side ---
	await _control({"expire": true})
	st._cfg["expiresAt"] = int(Time.get_unix_time_from_system()) + 3600
	st.check("revoked")
	await _wait(func(): return not st.busy)
	ok(st.error != "", "a token Strava no longer knows is an error said in words", st.error)

	# --- out ---
	var n_runs = app.sessions().filter(func(s): return str(s.discipline) == "run").size()
	st.sign_out(false)
	ok(not st.is_on() and st.keys_set() and app.sessions().filter(func(s): return str(s.discipline) == "run").size() == n_runs, "disconnected: the keys stay for next time, the runs stay in the log")
	st.sign_out(true)
	ok(not st.keys_set() and not FileAccess.get_file_as_string(dir.path_join("strava.json")).contains("s".repeat(40)), "and with the keys forgotten nothing of them is left")
	var seen = await _seen()
	ok(seen.filter(func(x): return str(x.url).begins_with("/api/v3/")).all(func(x): return str(x.auth) == "Bearer"), "every read carried the token in its header, none in its link")
	OS.kill(pid)
