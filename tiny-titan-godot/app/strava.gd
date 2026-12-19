class_name StravaSync
extends Node
## Runs from Strava (the user, 2026-12-19: "Make it so I can sync my Strava for automatic uploading, as well as
## taking all my previous runs (no walks or other workouts)"). App adds this node (App.strava); it does nothing
## until the player has put in their keys and signed in (Settings -> Strava, or the Run tab's Strava card).
## What a Strava activity is to the log is in game/strava_runs.gd (StravaRuns, pure); the sheet is
## ui/screens/strava_view.gd.
##
## HOW IT IS SET UP. Strava only lets an "API application" read a runner's activities, and every runner can
## make one for themselves (strava.com/settings/api: a Client ID and a Client Secret). Those two keys are the
## PLAYER'S: they are typed in here, kept in strava.json next to the save, and are never in the source, a
## build, the save, a backup or the sync. The sign-in is Strava's own page: the app opens it, the runner
## allows it there, and Strava sends them back to the app's own link with a one-time code:
##   the phone app   the page comes back into the app (web/tt.js keeps the code: ttStrava.take)
##   anywhere else   the page that opens shows the code to copy, and it is pasted here (finish)
## Nothing but Strava is talked to: its sign-in (/oauth/token) and its activities (/api/v3), straight from the
## device (Strava allows pages to call it).
##
## WHAT COMES IN. Only runs (StravaRuns.is_run). First the runs of before: the whole list is read and shown as
## a count (`found`); the player's tap brings them in at once, quietly (App.add_strava_runs: the save is
## copied to the backups first, a run already in the log is linked, not doubled). After that a check a moment
## after start, when the app comes back, and every CHECK_SEC: runs of the last LOOK_BACK_DAYS not in the log
## yet come in BY THEMSELVES (cfg.auto, on unless switched off), each with its results reel kept for the Hero
## tab's notice (App.commit_sessions with `hold`), never thrown in front of what the player is doing.
## A run's best efforts (its fastest mile, 5K...) need one more request a run, and Strava allows about 100
## reads in 15 minutes and 1,000 a day: new runs get theirs at once, the runs of before in the background
## (`_details`), a share of the allowance at a time, picked up again whenever the app is open.
##
## strava.json: {clientId, clientSecret, refresh, access, expiresAt, athlete, auto, history ("" not decided |
## "all" | "new"), since (a day, for "new"), lastAt (ms), newest (the latest run's start, unix seconds),
## detailed {strava id: 1}, paused (unix seconds: no details before then)}.

signal status_changed
## A sign-in just went through: the sheet shows itself (main.gd).
signal connected_now

const HOST = "https://www.strava.com"
const PAGE = 200
const MAX_PAGES = 40
const CHECK_SEC = 600.0
const FOCUS_GAP_SEC = 180.0
const LOOK_BACK_DAYS = 14
## This many new runs or fewer come in one by one, each with its reel; more come in quietly as a lot.
const REEL_MAX = 3
const DETAIL_BATCH = 20
## The share of Strava's allowance the old runs' details may use up.
const DETAIL_SHARE = 0.6

var busy = false
var error = ""
## What the last check said, for the sheet ("3 new runs brought in").
var note = ""
## Runs waiting for the player's word: the plan of StravaRuns.plan ({add, link, have, other, ...}), or null.
var found = null
## While the list of before is read: how many activities so far.
var reading = 0
var _cfg = {}
var _base = ""
var _detailing = false
var _renewing = false
signal _renewed
## The next check reads the whole list (rescan).
var _all_once = false
var _tick: Timer


func _app():
	return get_parent()


func _ready() -> void:
	_cfg = CloudSync._load_json(_cfg_path(), {})
	# A test's pretend Strava (never with the real save: only with a data folder of the test's own).
	var fake = OS.get_environment("TINY_TITAN_STRAVA")
	if fake != "" and OS.get_environment("TINY_TITAN_DATA") != "":
		_base = fake.trim_suffix("/")
	# (a stand-in kept through the sign-in's page load, for trying the phone app: only ever one on this machine)
	var kept = str(_cfg.get("base", ""))
	if kept.begins_with("http://127.0.0.1:") or kept.begins_with("http://localhost:"):
		_base = kept
	_tick = Timer.new()
	_tick.wait_time = 60.0
	_tick.timeout.connect(_on_tick)
	add_child(_tick)
	_tick.start()
	var code = _link_code()
	if code != "":
		get_tree().create_timer(0.8).timeout.connect(func(): _finish_link(code))
	elif is_on():
		get_tree().create_timer(2.5).timeout.connect(func(): check("start"))


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN and is_on() and not _asked():
		if Time.get_unix_time_from_system() - float(_cfg.get("lastAt", 0)) / 1000.0 > FOCUS_GAP_SEC:
			check("focus")


## The runs of before are listed and wait for the player's word: no need to read the whole list again.
func _asked() -> bool:
	return history() == "" and found != null


func _on_tick() -> void:
	if not is_on() or busy:
		return
	if not _asked() and Time.get_unix_time_from_system() - float(_cfg.get("lastAt", 0)) / 1000.0 > CHECK_SEC:
		check("poll")
	elif not _detailing and details_left() > 0:
		_details()


# ---------------------------------------------------------------------------
# Where things stand
# ---------------------------------------------------------------------------

## A test's or a walkthrough's pretend Strava. `keep`: remembered across a page load (only a stand-in on
## this machine is ever loaded again: see _ready).
func use_base(url: String, keep: bool = false) -> bool:
	_base = url.trim_suffix("/")
	if keep:
		_cfg["base"] = _base
		_save_cfg()
	return true


func host() -> String:
	return _base if _base != "" else HOST


func keys_set() -> bool:
	return str(_cfg.get("clientId", "")) != "" and str(_cfg.get("clientSecret", "")) != ""


## Signed in?
func is_on() -> bool:
	return keys_set() and str(_cfg.get("refresh", "")) != ""


func client_id() -> String:
	return str(_cfg.get("clientId", ""))


func athlete() -> String:
	return str(_cfg.get("athlete", ""))


func auto_on() -> bool:
	return bool(_cfg.get("auto", true))


## "" while the runs of before are not decided, "all" once they were brought in, "new" for only new runs.
func history() -> String:
	return str(_cfg.get("history", ""))


func last_at() -> int:
	return int(_cfg.get("lastAt", 0))


## Runs from Strava in the log.
func runs_in_log() -> int:
	var n = 0
	for s in _app().sessions():
		if StravaRuns.id_text(s.get("stravaId")) != "":
			n += 1
	return n


## The Strava ids whose details were read: ONE dictionary, kept in the config (a check and the background
## reading both mark runs in it).
func _done() -> Dictionary:
	if not (_cfg.get("detailed") is Dictionary):
		_cfg["detailed"] = {}
	return _cfg["detailed"]


## Runs of the log whose best efforts were not read yet.
func details_left() -> int:
	var done = _done()
	var n = 0
	for s in _app().sessions():
		var id = StravaRuns.id_text(s.get("stravaId"))
		if id != "" and not done.has(id):
			n += 1
	return n


## The keys as typed. False when they cannot be keys (the id is a number, the secret a long word).
func set_keys(id: String, secret: String) -> bool:
	var i = id.strip_edges()
	var sec = secret.strip_edges()
	if not i.is_valid_int() or i.length() < 3 or i.length() > 12 or sec.length() < 20 or sec.length() > 80 or sec.contains(" "):
		return false
	if i != client_id() or sec != str(_cfg.get("clientSecret", "")):
		# Other keys: the old sign-in is not theirs.
		for k in ["refresh", "access", "expiresAt", "athlete"]:
			_cfg.erase(k)
	_cfg["clientId"] = i
	_cfg["clientSecret"] = sec
	_save_cfg()
	error = ""
	status_changed.emit()
	return true


## The link Strava sends the runner back to: this app's own page.
func redirect() -> String:
	if OS.has_feature("web"):
		var s = JavaScriptBridge.get_interface("ttStrava")
		if s != null:
			return str(s.redirect())
	return CloudSync.APP_URL


## What goes into Strava's "Authorization Callback Domain".
func callback_domain() -> String:
	return StravaRuns.host_of(redirect())


## Strava's page where the runner allows this ("" without keys).
func sign_in_link(state: String = "") -> String:
	if not keys_set():
		return ""
	var url = StravaRuns.auth_url(client_id(), redirect(), state)
	return url if _base == "" else url.replace(StravaRuns.AUTH_URL, _base + "/oauth/authorize")


## Open Strava's page. In the phone app the page itself goes there and comes back with the code; anywhere else
## the browser opens and the code is pasted.
func sign_in() -> bool:
	if not keys_set():
		return false
	var state = "tt%d" % (randi() % 900000000 + 100000000)
	var url = sign_in_link(state)
	if OS.has_feature("web"):
		var s = JavaScriptBridge.get_interface("ttStrava")
		if s != null:
			s.begin(url, state)
			return true
		return false
	return OS.shell_open(url) == OK


## Take the code of a sign-in (as pasted: the code, or the link it came in) and sign in with it.
func finish(text: String) -> bool:
	var code = StravaRuns.parse_code(text)
	if code == "" or not keys_set() or busy:
		if code == "":
			error = "That does not read as a Strava code"
			status_changed.emit()
		return false
	busy = true
	error = ""
	status_changed.emit()
	var r = await _api_post(host() + "/oauth/token", {"client_id": client_id(), "client_secret": str(_cfg.clientSecret), "code": code, "grant_type": "authorization_code"})
	busy = false
	if not bool(r.ok):
		error = "Strava did not take the code: %s. Tap Connect and try again (a code only works once, for a few minutes)." % str(r.error) if int(r.get("code", 0)) != 0 else str(r.error)
		status_changed.emit()
		return false
	_take_tokens(r.data)
	var who = r.data.get("athlete")
	if who is Dictionary:
		var first = str(who.get("firstname", "")).strip_edges() if who.get("firstname") != null else ""
		var last = str(who.get("lastname", "")).strip_edges() if who.get("lastname") != null else ""
		_cfg["athlete"] = (first + (" " + last.substr(0, 1) + "." if last != "" else "")).strip_edges()
	_save_cfg()
	status_changed.emit()
	check("connect")
	return true


func _finish_link(code: String) -> void:
	var good = await finish(code)
	if good:
		_app().toast("Strava is connected", "good", "run")
	connected_now.emit()


## Forget the sign-in on this device; the runs brought in stay in the log. With `keys` the keys go too, and
## Strava is told, so the application's access ends there (on every device that used these keys: that is why
## a plain disconnect does not tell it).
func sign_out(keys: bool = false) -> void:
	var tok = str(_cfg.get("access", ""))
	if keys and tok != "" and int(_cfg.get("expiresAt", 0)) > int(Time.get_unix_time_from_system()):
		_api_post(host() + "/oauth/deauthorize", {"access_token": tok})
	for k in ["refresh", "access", "expiresAt", "athlete", "lastAt", "newest", "paused"]:
		_cfg.erase(k)
	if keys:
		_cfg.erase("clientId")
		_cfg.erase("clientSecret")
		_cfg.erase("base")
	found = null
	note = ""
	error = ""
	_save_cfg()
	status_changed.emit()


func set_auto(on: bool) -> void:
	_cfg["auto"] = on
	_save_cfg()
	status_changed.emit()
	if on and is_on():
		check("auto")


## One line for the screen.
func status_text() -> String:
	if not keys_set():
		return "Not set up"
	if not is_on():
		return "Keys are in. Not signed in yet."
	if busy:
		return ("Reading your runs… %d so far" % reading) if reading > 0 else "Checking Strava…"
	if error != "":
		return error
	if found != null and (found.add.size() + found.link.size()) > 0:
		return "%d run%s waiting" % [found.add.size() + found.link.size(), "" if found.add.size() + found.link.size() == 1 else "s"]
	var at = last_at()
	if at <= 0:
		return "Connected"
	var mins = int((Time.get_unix_time_from_system() - at / 1000.0) / 60.0)
	var when = "just now" if mins < 1 else ("%d min ago" % mins if mins < 60 else ("%d h ago" % int(mins / 60.0) if mins < 60 * 24 else "%d days ago" % int(mins / 1440.0)))
	return "Checked %s" % when


# ---------------------------------------------------------------------------
# Checking
# ---------------------------------------------------------------------------

## Look at Strava. With the runs of before not decided: the whole list, shown as `found`. Later: the last
## days; new runs come in by themselves (auto) or wait in `found`.
func check(_why: String = "") -> void:
	if busy or not is_on():
		return
	busy = true
	error = ""
	reading = 0
	status_changed.emit()
	var good = await _check()
	busy = false
	reading = 0
	status_changed.emit()
	if good and not _detailing and details_left() > 0:
		_details()


## Look through EVERY activity again (a run uploaded late, older than the days a check looks back).
func rescan() -> void:
	_all_once = true
	check("all")


func _check() -> bool:
	var tok = await _token()
	if tok == "":
		return false
	var app = _app()
	var whole = history() == ""
	var after = 0
	var all_now = _all_once
	_all_once = false
	if not whole and not all_now:
		var newest = int(_cfg.get("newest", 0))
		after = maxi(0, (newest if newest > 0 else int(Time.get_unix_time_from_system())) - LOOK_BACK_DAYS * 86400)
	var acts = await _list(tok, after)
	if acts == null:
		return false
	var newest_seen = int(_cfg.get("newest", 0))
	for a in acts:
		if StravaRuns.is_run(a):
			newest_seen = maxi(newest_seen, int(StravaRuns.created_ms(a) / 1000.0))
	_cfg["newest"] = newest_seen
	_cfg["lastAt"] = app.now_ms()
	var plan = StravaRuns.plan(app.sessions(), acts, StravaRuns.gone_of(app.settings()), str(_cfg.get("since", "")), app.distance_unit())
	var n = plan.add.size() + plan.link.size()
	if whole:
		found = plan
		note = ""
		if n == 0:
			# Nothing of before to bring in: from here on it is only new runs.
			_cfg["history"] = "all"
			found = null
			note = "No runs on Strava that are not in your log" if int(plan.runs) > 0 else "No runs on Strava yet"
	elif n == 0:
		found = null
	elif auto_on():
		found = null
		await _take_new(plan, acts, tok)
	else:
		found = plan
	_save_cfg()
	return true


## Every activity after `after` (unix seconds; 0 = all), or null when Strava did not answer.
func _list(tok: String, after: int):
	var out = []
	for page in range(1, MAX_PAGES + 1):
		var q = "/athlete/activities?per_page=%d&page=%d" % [PAGE, page]
		if after > 0:
			q += "&after=%d" % after
		var r = await _api_get(q, tok)
		if not bool(r.ok):
			error = str(r.error)
			return null
		if not (r.data is Array):
			error = "Strava's answer was not a list"
			return null
		out.append_array(r.data)
		reading = out.size()
		status_changed.emit()
		if (r.data as Array).size() < PAGE:
			break
	return out


## New runs, by themselves: a few come in one at a time with their best efforts and a reel kept for the Hero
## tab; many (the app was not opened for weeks) come in quietly as a lot.
func _take_new(plan: Dictionary, acts: Array, tok: String) -> void:
	var app = _app()
	var links = plan.link
	if plan.add.size() > REEL_MAX:
		var res = app.add_strava_runs(plan.add, links)
		note = "%d runs brought in" % int(res.added)
		app.toast("Strava: %d runs brought in" % int(res.added), "good", "run")
		return
	if not links.is_empty():
		var changed = links.filter(func(l): return (l.patch as Dictionary).size() > 1 or not (l.patch as Dictionary).has("stravaId"))
		app.patch_sessions(links, changed.is_empty())
	var by_id = {}
	for a in acts:
		if a is Dictionary:
			by_id[StravaRuns.id_of(a)] = a
	var n = 0
	var done = _done()
	for s in plan.add:
		var id = str(s.stravaId)
		var act = by_id.get(id, {})
		var full = await _api_get("/activities/%s" % id, tok)
		if bool(full.ok) and full.data is Dictionary:
			act = full.data
			done[id] = 1
		var ns = StravaRuns.to_session(act, 0.0, 0.0, app.distance_unit())
		# A run of the last days counts the gear's share like one typed in; an older one none.
		if Dates.days_between(str(ns.date), app.today) <= 2:
			ns["bonusPct"] = TTUtil.jsround(float(app.perks.xp.get("run", 0.0)) * 1000.0) / 1000.0
			ns["luckPct"] = TTUtil.jsround(float(app.perks.luck) * 1000.0) / 1000.0
		app.commit_sessions([ns], "Run from Strava", true)
		n += 1
		var du = app.distance_unit()
		app.toast("Strava: %s run brought in" % Fmt.fmt_distance(float(ns.get("distanceM", 0.0)), du), "good", "run")
	if n > 0:
		note = "%d new run%s brought in" % [n, "" if n == 1 else "s"]
	elif not links.is_empty():
		note = "%d run%s matched with your log" % [links.size(), "" if links.size() == 1 else "s"]


## The player's word on `found`: bring the runs in. Returns App.add_strava_runs' numbers (added 0 when there
## was nothing).
func take_found() -> Dictionary:
	if found == null:
		return {"added": 0, "linked": 0}
	var plan = found
	found = null
	var res = _app().add_strava_runs(plan.add, plan.link)
	if history() == "":
		_cfg["history"] = "all"
		_cfg.erase("since")
	note = "%d run%s brought in" % [int(res.added), "" if int(res.added) == 1 else "s"]
	_save_cfg()
	status_changed.emit()
	if not _detailing and details_left() > 0:
		_details()
	return res


## The player's word on the runs of before: leave them, only runs from today on.
func only_new() -> void:
	found = null
	_cfg["history"] = "new"
	_cfg["since"] = _app().today
	note = "Only runs from today on"
	_save_cfg()
	status_changed.emit()


## After "only new": look at the runs of before again (the next check lists them all).
func ask_history() -> void:
	_cfg["history"] = ""
	_cfg.erase("since")
	_save_cfg()
	check("history")


# ---------------------------------------------------------------------------
# The best efforts of runs already in the log
# ---------------------------------------------------------------------------

func _details() -> void:
	if _detailing or not is_on():
		return
	if Time.get_unix_time_from_system() < float(_cfg.get("paused", 0)):
		return
	_detailing = true
	var app = _app()
	var batch = []
	var any = false
	var done = _done()
	while true:
		var todo = null
		var list = app.sessions().filter(func(s): return StravaRuns.id_text(s.get("stravaId")) != "" and not done.has(StravaRuns.id_text(s.get("stravaId"))))
		if list.is_empty():
			break
		list.sort_custom(func(a, b): return str(a.date) > str(b.date))
		todo = list[0]
		var id = StravaRuns.id_text(todo.get("stravaId"))
		var tok = await _token()
		if tok == "":
			break
		var r = await _api_get("/activities/%s" % id, tok)
		if int(r.get("code", 0)) == 429:
			_pause(r.get("headers", []), true)
			break
		if int(r.get("code", 0)) == 404:
			done[id] = 1
			continue
		if not bool(r.ok) or not (r.data is Dictionary):
			break
		done[id] = 1
		var patch = StravaRuns.patch_for(todo, r.data, app.distance_unit())
		# (only what no rule reads: nothing is worked out again for it)
		var quiet = {}
		for k in ["splits", "avgHr", "cadence"]:
			if patch.has(k):
				quiet[k] = patch[k]
		if not quiet.is_empty():
			batch.append({"id": str(todo.id), "patch": quiet})
		if batch.size() >= DETAIL_BATCH:
			app.patch_sessions(batch, true)
			any = true
			batch = []
			_save_cfg()
			status_changed.emit()
		if _pause(r.get("headers", []), false):
			break
	if not batch.is_empty():
		app.patch_sessions(batch, true)
		any = true
	_save_cfg()
	_detailing = false
	status_changed.emit()
	if any and details_left() == 0:
		# The best times are all in: the screens that show them draw again.
		app.changed.emit()


## Strava's allowance, from an answer's headers: stop reading details when the old runs' share of it is used
## (`hit`: Strava itself said stop). Returns whether to stop.
func _pause(headers, hit: bool) -> bool:
	var lim = StravaRuns.limits(headers)
	var now = Time.get_unix_time_from_system()
	var until = 0.0
	if not lim.is_empty():
		if float(lim.day[0]) >= float(lim.day[1]) * (1.0 if hit else DETAIL_SHARE):
			until = (floor(now / 86400.0) + 1.0) * 86400.0 + 60.0
		elif hit or float(lim.short[0]) >= float(lim.short[1]) * DETAIL_SHARE:
			until = (floor(now / 900.0) + 1.0) * 900.0 + 20.0
	elif hit:
		until = (floor(now / 900.0) + 1.0) * 900.0 + 20.0
	if until <= 0.0:
		return false
	_cfg["paused"] = int(until)
	return true


# ---------------------------------------------------------------------------
# Talking to Strava
# ---------------------------------------------------------------------------

func _take_tokens(d: Dictionary) -> void:
	if d.get("access_token") is String:
		_cfg["access"] = d.access_token
	if d.get("refresh_token") is String and str(d.refresh_token) != "":
		_cfg["refresh"] = d.refresh_token
	if d.get("expires_at") is int or d.get("expires_at") is float:
		_cfg["expiresAt"] = int(d.expires_at)


## A token that works, a new one when the old one is about to run out; "" when Strava will not give one.
## One renewal at a time: a renewal makes the old refresh word worthless, so a check and the details reading
## must never both ask with it.
func _token() -> String:
	while _renewing:
		await _renewed
	var now = int(Time.get_unix_time_from_system())
	if str(_cfg.get("access", "")) != "" and int(_cfg.get("expiresAt", 0)) - now > 300:
		return str(_cfg.access)
	if str(_cfg.get("refresh", "")) == "":
		return ""
	_renewing = true
	var r = await _api_post(host() + "/oauth/token", {"client_id": client_id(), "client_secret": str(_cfg.get("clientSecret", "")), "grant_type": "refresh_token", "refresh_token": str(_cfg.get("refresh", ""))})
	_renewing = false
	if not bool(r.ok):
		if int(r.get("code", 0)) in [400, 401]:
			# Strava no longer knows this sign-in (it was taken away there): sign in again.
			for k in ["refresh", "access", "expiresAt"]:
				_cfg.erase(k)
			_save_cfg()
			error = "Strava asks you to sign in again"
		else:
			error = str(r.error)
		_renewed.emit()
		return ""
	_take_tokens(r.data)
	_save_cfg()
	_renewed.emit()
	return str(_cfg.get("access", ""))


func _api_get(path: String, tok: String) -> Dictionary:
	var r = await _http(HTTPClient.METHOD_GET, host() + "/api/v3" + path, PackedStringArray(["Authorization: Bearer " + tok]), "")
	var out = _read(r)
	if int(out.code) == 401 and str(_cfg.get("access", "")) == tok:
		# The token is no longer good though its time is not up (access was taken away on Strava's side):
		# the next call asks for a new one, and Strava says there whether the sign-in still stands.
		_cfg["expiresAt"] = 0
	return out


func _api_post(url: String, fields: Dictionary) -> Dictionary:
	var r = await _http(HTTPClient.METHOD_POST, url, PackedStringArray(["Content-Type: application/x-www-form-urlencoded"]), StravaRuns.form(fields))
	return _read(r)


## {"ok", "code", "data", "headers", "error"} of an answer.
func _read(r: Dictionary) -> Dictionary:
	if not bool(r.get("sent", false)):
		return {"ok": false, "code": 0, "data": null, "headers": [], "error": str(r.get("error", "no connection"))}
	var code = int(r.code)
	var data = JSON.parse_string(PackedByteArray(r.body).get_string_from_utf8())
	if code >= 200 and code < 300 and data != null:
		return {"ok": true, "code": code, "data": data, "headers": r.headers, "error": ""}
	var why = "Strava answered %d" % code
	if code == 429:
		why = "Strava asks to wait a little (too many requests)"
	elif code == 401:
		why = "Strava did not accept the sign-in"
	elif data is Dictionary and data.get("message") is String:
		why = "Strava: %s" % str(data.message)
	return {"ok": false, "code": code, "data": data, "headers": r.headers, "error": why}


func _http(method: int, url: String, headers: PackedStringArray, body: String) -> Dictionary:
	var req = HTTPRequest.new()
	req.timeout = 30.0
	add_child(req)
	var err = req.request(url, headers, method, body)
	if err != OK:
		req.queue_free()
		return {"sent": false, "error": "could not start (%d)" % err}
	var r = await req.request_completed
	req.queue_free()
	if int(r[0]) != HTTPRequest.RESULT_SUCCESS:
		return {"sent": false, "error": "no connection" if int(r[0]) in [HTTPRequest.RESULT_CANT_CONNECT, HTTPRequest.RESULT_CANT_RESOLVE, HTTPRequest.RESULT_CONNECTION_ERROR, HTTPRequest.RESULT_TIMEOUT] else "request failed (%d)" % int(r[0])}
	return {"sent": true, "code": int(r[1]), "headers": r[2], "body": r[3]}


## The code a sign-in came back with (the phone app's page kept it: web/tt.js).
func _link_code() -> String:
	if not OS.has_feature("web"):
		return ""
	var s = JavaScriptBridge.get_interface("ttStrava")
	if s == null:
		return ""
	return StravaRuns.parse_code(str(s.take()))


func _cfg_path() -> String:
	return _app().DATA_DIR + "strava.json"


func _save_cfg() -> void:
	CloudSync._save_json(_cfg_path(), _cfg)
