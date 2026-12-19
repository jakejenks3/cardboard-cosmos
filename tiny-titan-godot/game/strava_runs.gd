class_name StravaRuns
extends RefCounted
## Runs from Strava (the user, 2026-12-19: "Make it so I can sync my Strava for automatic uploading, as well as
## taking all my previous runs (no walks or other workouts)"). Pure: what a Strava activity is to the log.
## app/strava.gd (StravaSync) talks to Strava; ui/screens/strava_view.gd is the sheet.
##
## ONLY RUNS: an activity whose sport is one of RUN_SPORTS (a run, a trail run, a treadmill or virtual run) and
## that covered MIN_M or more. A walk, a hike, a ride, a weights session and everything else stays on Strava.
##
## A run becomes an ordinary run session:
##   id "strava_<activity id>" (the same on every device, so two devices that both bring it in hold one record),
##   source "strava", stravaId (a String: the ids are too big for a 32-bit number),
##   date = the LOCAL day it began, createdAt = the moment it began (the replay goes by createdAt, so an old run
##   is replayed in its place and not as today's), distanceM, durationSec = Strava's MOVING time (what Strava
##   shows, and what the phone note's screenshots read), elevationM, avgHr, cadence (steps a minute: Strava
##   counts one foot), title = its name on Strava unless that is one Strava made up ("Morning Run").
##   Its best efforts (the activity's details) become session.splits by RunSplits' ids.
##
## A run ALREADY IN THE LOG (typed, or read from the phone note) is not added again: `plan` pairs a Strava run
## with a logged run of the same day whose distance is within NEAR_M or NEAR_SHARE, each at most once, and that
## session is only LINKED (it gets the stravaId) and given what it LACKS: a time, the climb, heart rate,
## cadence, splits. Nothing typed is changed. A run the player took out of the log (settings.stravaGone) does
## not come back.

const RUN_SPORTS = ["Run", "TrailRun", "VirtualRun"]
## Shorter than this is a watch started by mistake, not a run.
const MIN_M = 200.0
## A Strava run and a logged run of one day are the same run when their distances are this close (the more
## generous of the two: a run typed as "4 mi" for 4.1).
const NEAR_M = 250.0
const NEAR_SHARE = 0.04
## A best effort is one of RunSplits' distances when it is within this share of it (Strava's mile is 1,609 m).
const EFFORT_SHARE = 0.005
## Names Strava gives a run by itself: not worth a title.
const PLAIN_NAMES = ["morning run", "lunch run", "afternoon run", "evening run", "night run", "run", "trail run", "virtual run", "treadmill run"]
## How many removed runs are remembered.
const GONE_KEPT = 400
const AUTH_URL = "https://www.strava.com/oauth/authorize"
const SCOPE = "read,activity:read_all"


## A number of Strava's as a whole number in words ("12345678901", never "1.23e+10"); "" for anything else.
static func id_text(v) -> String:
	if v is String:
		var t = (v as String).strip_edges()
		if t.ends_with(".0"):
			t = t.substr(0, t.length() - 2)
		return t if t.is_valid_int() else ""
	if v is int:
		return String.num_int64(v)
	if v is float:
		return String.num_int64(int(v)) if v == floor(v) and v > 0.0 else ""
	return ""


static func id_of(a: Dictionary) -> String:
	return id_text(a.get("id"))


static func _num(v) -> float:
	return float(v) if (v is int or v is float) else 0.0


## Is this activity a run worth a place in the log?
static func is_run(a) -> bool:
	if not (a is Dictionary) or id_of(a) == "":
		return false
	var sport = str(a.get("sport_type", "")) if a.get("sport_type") != null else ""
	if sport == "":
		sport = str(a.get("type", "")) if a.get("type") != null else ""
	return RUN_SPORTS.has(sport) and _num(a.get("distance")) >= MIN_M and date_of(a) != ""


## The local day the activity began ("2026-12-14"), "" when Strava gave none.
static func date_of(a: Dictionary) -> String:
	var t = str(a.get("start_date_local", "")) if a.get("start_date_local") != null else ""
	if t.length() < 10:
		t = str(a.get("start_date", "")) if a.get("start_date") != null else ""
	var d = t.substr(0, 10)
	if d.length() != 10 or d[4] != "-" or d[7] != "-" or not d.substr(0, 4).is_valid_int() or not d.substr(5, 2).is_valid_int() or not d.substr(8, 2).is_valid_int():
		return ""
	return d


## The moment the activity began, in ms since 1970 (from "2026-12-14T15:04:05Z"); noon of its day without a time.
static func created_ms(a: Dictionary) -> int:
	var t = str(a.get("start_date", "")) if a.get("start_date") != null else ""
	if t.length() < 19:
		t = str(a.get("start_date_local", "")) if a.get("start_date_local") != null else ""
	if t.length() >= 19 and t[10] == "T":
		var parts = [t.substr(0, 4), t.substr(5, 2), t.substr(8, 2), t.substr(11, 2), t.substr(14, 2), t.substr(17, 2)]
		var fine = true
		for p in parts:
			if not str(p).is_valid_int():
				fine = false
		if fine:
			var sec = Time.get_unix_time_from_datetime_dict({"year": int(parts[0]), "month": int(parts[1]), "day": int(parts[2]), "hour": int(parts[3]), "minute": int(parts[4]), "second": int(parts[5])})
			return int(sec) * 1000
	var d = date_of(a)
	if d == "":
		return 0
	return int(Time.get_unix_time_from_datetime_dict({"year": int(d.substr(0, 4)), "month": int(d.substr(5, 2)), "day": int(d.substr(8, 2)), "hour": 12, "minute": 0, "second": 0})) * 1000


## The activity's numbers as session fields (no id, no date): what a session can take from it.
static func numbers(a: Dictionary) -> Dictionary:
	var out = {}
	var m = _num(a.get("distance"))
	if m > 0.0:
		out["distanceM"] = snappedf(m, 0.1)
	var sec = int(round(_num(a.get("moving_time"))))
	if sec <= 0:
		sec = int(round(_num(a.get("elapsed_time"))))
	if sec > 0:
		out["durationSec"] = sec
	var up = _num(a.get("total_elevation_gain"))
	if up > 0.0:
		out["elevationM"] = snappedf(up, 0.1)
	var hr = _num(a.get("average_heartrate"))
	if hr >= 40.0 and hr <= 230.0:
		out["avgHr"] = int(round(hr))
	var cad = _num(a.get("average_cadence"))
	# Strava counts one foot (84 a minute); a watch and the run form say both (168).
	if cad > 0.0 and cad < 130.0:
		cad *= 2.0
	if cad >= 80.0 and cad <= 260.0:
		out["cadence"] = int(round(cad))
	return out


## The run's name on Strava when the runner gave it one ("" for "Morning Run" and the like).
static func title_of(a: Dictionary) -> String:
	var n = str(a.get("name", "")).strip_edges() if a.get("name") != null else ""
	if n == "" or PLAIN_NAMES.has(n.to_lower()):
		return ""
	return n.substr(0, 60)


## The run session of an activity (see the head). `bonus` / `luck`: the gear's share for a run of today, 0 for
## an old one. `du`: the player's distance unit (see `efforts`).
static func to_session(a: Dictionary, bonus: float = 0.0, luck: float = 0.0, du: String = "") -> Dictionary:
	var s = {
		"id": "strava_" + id_of(a), "discipline": "run", "date": date_of(a), "createdAt": created_ms(a),
		"source": "strava", "stravaId": id_of(a), "bonusPct": bonus, "luckPct": luck,
		"distanceM": 0.0, "elevationM": 0.0,
	}
	s.merge(numbers(a), true)
	var t = title_of(a)
	if t != "":
		s["title"] = t
	var sp = efforts(a, du)
	if not sp.is_empty():
		s["splits"] = sp
	return s


## An activity's best efforts as RunSplits splits {id: seconds} (the activity's DETAILS have them; a summary
## has none and gives {}). With `du` ("km" | "mi") only the distances a player counting in that unit is asked
## for (RunSplits.DISTS `units`): a mile player gets the mile and the 10 mile, not the kilometre. "" = all.
static func efforts(a: Dictionary, du: String = "") -> Dictionary:
	var out = {}
	var list = a.get("best_efforts")
	if not (list is Array):
		return out
	for e in list:
		if not (e is Dictionary):
			continue
		var m = _num(e.get("distance"))
		var sec = int(round(_num(e.get("elapsed_time"))))
		if sec <= 0:
			sec = int(round(_num(e.get("moving_time"))))
		if m <= 0.0 or sec <= 0:
			continue
		for d in RunSplits.DISTS:
			if du != "" and not (d.units as Array).has(du):
				continue
			if absf(m - float(d.m)) <= float(d.m) * EFFORT_SHARE:
				var id = str(d.id)
				if not out.has(id) or sec < int(out[id]):
					out[id] = sec
	return out


## What a session already in the log takes from an activity: only what it lacks. {} when it has it all.
static func patch_for(s: Dictionary, a: Dictionary, du: String = "") -> Dictionary:
	var p = {}
	if id_text(s.get("stravaId")) == "":
		p["stravaId"] = id_of(a)
	var n = numbers(a)
	if n.has("durationSec") and _num(s.get("durationSec")) <= 0.0:
		p["durationSec"] = n.durationSec
	if n.has("elevationM") and _num(s.get("elevationM")) <= 0.0:
		p["elevationM"] = n.elevationM
	for k in ["avgHr", "cadence"]:
		if n.has(k) and _num(s.get(k)) <= 0.0:
			p[k] = n[k]
	var sp = efforts(a, du)
	if not sp.is_empty():
		var have = s.get("splits") if s.get("splits") is Dictionary else {}
		var merged = have.duplicate()
		var more = false
		for id in sp:
			if _num(have.get(id)) <= 0.0:
				merged[id] = sp[id]
				more = true
		if more:
			p["splits"] = merged
	return p


## The Strava ids the log already holds.
static func known_ids(sessions: Array) -> Dictionary:
	var out = {}
	for s in sessions:
		if not (s is Dictionary):
			continue
		var id = id_text(s.get("stravaId"))
		if id != "":
			out[id] = true
		var sid = str(s.get("id", ""))
		if sid.begins_with("strava_"):
			out[sid.substr(7)] = true
	return out


static func _near(a_m: float, b_m: float) -> bool:
	return absf(a_m - b_m) <= maxf(NEAR_M, maxf(a_m, b_m) * NEAR_SHARE)


## What to do with a list of Strava activities:
##   {"add": [run sessions to add, oldest first], "link": [{"id": session id, "patch": {...}, "date", "m"}],
##    "have": runs already in the log by their Strava id, "other": activities that are not runs,
##    "gone": runs the player took out before, "runs": every run in the list}
## `gone`: settings.stravaGone. `since`: a day; runs before it are left alone ("" = all). `du`: see `efforts`.
static func plan(sessions: Array, activities: Array, gone: Array = [], since: String = "", du: String = "") -> Dictionary:
	var out = {"add": [], "link": [], "have": 0, "other": 0, "gone": 0, "runs": 0, "early": 0}
	var known = known_ids(sessions)
	var left = {}
	for g in gone:
		left[id_text(g)] = true
	var fresh = []
	var seen = {}
	for a in activities:
		if not is_run(a):
			out.other += 1
			continue
		var id = id_of(a)
		if seen.has(id):
			continue
		seen[id] = true
		out.runs += 1
		if known.has(id):
			out.have += 1
		elif left.has(id):
			out.gone += 1
		elif since != "" and date_of(a) < since:
			out.early += 1
		else:
			fresh.append(a)
	# Logged runs with no Strava id, by day.
	var by_day = {}
	for s in sessions:
		if s is Dictionary and str(s.get("discipline", "")) == "run" and id_text(s.get("stravaId")) == "" and not str(s.get("id", "")).begins_with("strava_"):
			var day = str(s.get("date", ""))
			if not by_day.has(day):
				by_day[day] = []
			by_day[day].append(s)
	# Every near pair of one day, the closest first; each run and each session once.
	var pairs = []
	for i in range(fresh.size()):
		var a = fresh[i]
		for s in by_day.get(date_of(a), []):
			var am = _num(a.get("distance"))
			var sm = _num(s.get("distanceM"))
			if _near(am, sm):
				pairs.append({"i": i, "s": s, "d": absf(am - sm)})
	pairs.sort_custom(func(x, y): return float(x.d) < float(y.d))
	var used_a = {}
	var used_s = {}
	for p in pairs:
		var sid = str(p.s.get("id", ""))
		if used_a.has(int(p.i)) or used_s.has(sid):
			continue
		used_a[int(p.i)] = true
		used_s[sid] = true
		var act = fresh[int(p.i)]
		out.link.append({"id": sid, "patch": patch_for(p.s, act, du), "date": date_of(act), "m": _num(act.get("distance")), "stravaId": id_of(act)})
	for i in range(fresh.size()):
		if not used_a.has(i):
			out.add.append(to_session(fresh[i], 0.0, 0.0, du))
	out.add.sort_custom(func(x, y): return int(x.createdAt) < int(y.createdAt))
	return out


## Runs in a few numbers, for a line on screen: {"n", "m", "first", "last"} (days; "" with none).
static func summary(run_sessions: Array) -> Dictionary:
	var out = {"n": run_sessions.size(), "m": 0.0, "first": "", "last": ""}
	for s in run_sessions:
		out.m += _num(s.get("distanceM"))
		var d = str(s.get("date", ""))
		if d != "" and (out.first == "" or d < str(out.first)):
			out.first = d
		if d > str(out.last):
			out.last = d
	return out


## settings with a Strava run remembered as taken out of the log (so a sync does not bring it back).
static func with_gone(settings: Dictionary, strava_id) -> Dictionary:
	var id = id_text(strava_id)
	if id == "":
		return settings
	var out = settings.duplicate()
	var list = []
	if settings.get("stravaGone") is Array:
		for g in settings.stravaGone:
			if id_text(g) != "" and id_text(g) != id:
				list.append(id_text(g))
	list.append(id)
	if list.size() > GONE_KEPT:
		list = list.slice(list.size() - GONE_KEPT)
	out["stravaGone"] = list
	return out


static func gone_of(settings: Dictionary) -> Array:
	var out = []
	if settings.get("stravaGone") is Array:
		for g in settings.stravaGone:
			if id_text(g) != "":
				out.append(id_text(g))
	return out


# ---------------------------------------------------------------------------
# Signing in
# ---------------------------------------------------------------------------

static func _enc(s: String) -> String:
	return s.uri_encode()


## The page on Strava where the runner allows the app to read their activities. It comes back to `redirect`
## with ?state=...&code=...
static func auth_url(client_id: String, redirect: String, state: String) -> String:
	return "%s?client_id=%s&redirect_uri=%s&response_type=code&approval_prompt=auto&scope=%s&state=%s" % [AUTH_URL, _enc(client_id.strip_edges()), _enc(redirect), _enc(SCOPE), _enc(state)]


## The host of a link ("you.github.io" of "https://you.github.io/app/"): Strava's "Authorization Callback
## Domain".
static func host_of(url: String) -> String:
	var u = url.strip_edges()
	var at = u.find("://")
	if at >= 0:
		u = u.substr(at + 3)
	for stop in ["/", "?", "#"]:
		var k = u.find(stop)
		if k >= 0:
			u = u.substr(0, k)
	var colon = u.find(":")
	if colon >= 0:
		u = u.substr(0, colon)
	return u.to_lower()


## The code of a sign-in from what was pasted: the code alone, or the whole link it came back in. "" when
## there is none.
static func parse_code(text: String) -> String:
	var t = text.strip_edges()
	var at = t.find("code=")
	if at >= 0:
		t = t.substr(at + 5)
		for stop in ["&", "#", " ", "\n"]:
			var k = t.find(stop)
			if k >= 0:
				t = t.substr(0, k)
	if t.length() < 12 or t.length() > 200:
		return ""
	for i in range(t.length()):
		var c = t[i]
		if not ((c >= "a" and c <= "z") or (c >= "A" and c <= "Z") or (c >= "0" and c <= "9") or c == "_" or c == "-"):
			return ""
	return t


## A form body ("a=1&b=two").
static func form(fields: Dictionary) -> String:
	var parts = PackedStringArray()
	for k in fields:
		parts.append("%s=%s" % [_enc(str(k)), _enc(str(fields[k]))])
	return "&".join(parts)


## Strava's "used so far" headers of an answer: {"short": [used, limit], "day": [used, limit]} (the limits for
## reading: 15 minutes and a day), {} when the answer has none.
static func limits(headers) -> Dictionary:
	var use = ""
	var lim = ""
	var use_all = ""
	var lim_all = ""
	for h in headers:
		var line = str(h)
		var low = line.to_lower()
		var colon = line.find(":")
		if colon < 0:
			continue
		var v = line.substr(colon + 1).strip_edges()
		if low.begins_with("x-readratelimit-usage:"):
			use = v
		elif low.begins_with("x-readratelimit-limit:"):
			lim = v
		elif low.begins_with("x-ratelimit-usage:"):
			use_all = v
		elif low.begins_with("x-ratelimit-limit:"):
			lim_all = v
	if use == "" or lim == "":
		use = use_all
		lim = lim_all
	var u = use.split(",")
	var l = lim.split(",")
	if u.size() < 2 or l.size() < 2:
		return {}
	return {"short": [int(u[0]), int(l[0])], "day": [int(u[1]), int(l[1])]}
