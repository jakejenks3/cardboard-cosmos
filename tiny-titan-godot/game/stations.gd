class_name Stations
extends RefCounted
## Where a cable or machine lift was done (2026-11-30, the user: "I'm currently switching between a few gyms... For
## dumbbells everything is the same of course. But for machine and cable exercises there are always variations...
## give me the option to select between common machine and cable brands only when inputting those during a workout";
## their stations: Home, LF (Life Fitness) and Nautilus, "no plain cable, want all labeled").
##
## A station is a PLACE word of a lift's variation (LiftNames.VOCAB kind "place": Home, Gym and the brands): "Chest Fly
## - Nautilus cable" and "Chest Fly - LF cable" are two variations of one movement, each with its own history, records
## and aims, as "home" and "gym" already were (2026-11-21). Nothing new is stored on a session: the name says it.
## STORED: settings.stations = [said, ...], stations the player put on their list before using them; the rest of the
## list is found in the log (`listed`). Pure, no App.

const KEY = "stations"

## The stations offered to add, in this order: [said, what it is]. Every said is a place of LiftNames.VOCAB.
const COMMON = [
	["Home", "Your own setup at home"],
	["LF", "Life Fitness"],
	["Nautilus", "Nautilus"],
	["Hammer Strength", "Hammer Strength"],
	["Cybex", "Cybex"],
	["Matrix", "Matrix"],
	["Precor", "Precor"],
	["Technogym", "Technogym"],
	["Hoist", "Hoist"],
	["Freemotion", "Freemotion"],
	["Keiser", "Keiser"],
	["Star Trac", "Star Trac"],
	["Gym", "A gym's own, no brand"],
]


## The VOCAB rows that are places, by what they say: {said: [words of its first spelling]}.
static func _places() -> Dictionary:
	var out = {}
	for v in LiftNames.VOCAB:
		if str(v[2]) == "place" and not out.has(str(v[1])):
			out[str(v[1])] = Array(v[0]).duplicate()
	return out


## The station a lift's name says, or "" ("Bicep Curl - Bayesian LF cable" -> "LF").
static func of_name(lift_name: String) -> String:
	var v = str(LiftNames.split(lift_name).variation)
	if v == "":
		return ""
	var parsed = LiftNames.parse(LiftMatch.words(v))
	for vi in parsed.picked:
		if str(LiftNames.VOCAB[vi][2]) == "place":
			return str(LiftNames.VOCAB[vi][1])
	return ""


## Is it a lift whose station matters: cable or machine (by its variation's words, else its movement's equipment), or
## one whose name already says a station.
static func applies(lift_name: String) -> bool:
	if lift_name.strip_edges() == "":
		return false
	if of_name(lift_name) != "":
		return true
	var sp = LiftNames.split(lift_name)
	var g = LiftNames.gear_of(str(sp.variation))
	if g.is_empty():
		var e = LiftNames.movement(str(sp.move))
		if e != null:
			g = [str(e.get("equip", ""))]
	return g.has("cable") or g.has("machine")


## The same lift at another station: its variation's place words out, the station's in, written the one way
## (LiftNames.canon): "Chest Fly - Nautilus cable" at "LF" is "Chest Fly - LF cable". "" for a station that is no place.
static func at(lift_name: String, station: String) -> String:
	var places = _places()
	if not places.has(station):
		return ""
	var sp = LiftNames.split(lift_name)
	var words = LiftMatch.words(str(sp.variation))
	var kept = []
	var i = 0
	while i < words.size():
		var hit = -1
		var hit_len = 0
		for vi in range(LiftNames.VOCAB.size()):
			var phrase: Array = LiftNames.VOCAB[vi][0]
			if phrase.size() <= hit_len or i + phrase.size() > words.size():
				continue
			var same = true
			for k in range(phrase.size()):
				if str(words[i + k]) != str(phrase[k]):
					same = false
					break
			if same:
				hit = vi
				hit_len = phrase.size()
		if hit >= 0:
			if str(LiftNames.VOCAB[hit][2]) != "place":
				for k in range(hit_len):
					kept.append(str(words[i + k]))
			i += hit_len
		else:
			kept.append(str(words[i]))
			i += 1
	kept.append_array(places[station])
	return LiftNames.join(str(sp.move), LiftNames.canon(kept, LiftNames.movement(str(sp.move))))


## How many times each station was used: {said: lift sessions with a lift there}.
static func uses(sessions: Array) -> Dictionary:
	var out = {}
	for s in sessions:
		if str(s.get("discipline", "")) != "lift":
			continue
		var seen = {}
		for ex in s.get("exercises", []):
			var st = of_name(str(ex.get("name", "")))
			if st != "" and not seen.has(st):
				seen[st] = true
				out[st] = int(out.get(st, 0)) + 1
	return out


## The player's stations, in an order that does not move: Home first, then by name, Gym last. Those on the stored
## list and those found in the log.
static func listed(settings: Dictionary, sessions: Array) -> Array:
	var all = {}
	var places = _places()
	for st in settings.get(KEY, []):
		if places.has(str(st)):
			all[str(st)] = true
	# (and the stations of the player's named gyms: Gyms)
	var gyms = settings.get("gyms", [])
	if gyms is Array:
		for g in gyms:
			if g is Dictionary and places.has(str(g.get("station", ""))):
				all[str(g.station)] = true
	for st in uses(sessions).keys():
		all[str(st)] = true
	var out = all.keys()
	out.sort_custom(func(a, b): return _rank(str(a)) < _rank(str(b)))
	return out


static func _rank(st: String) -> String:
	if st == "Home":
		return "0"
	if st == "Gym":
		return "2"
	return "1" + st.to_lower()


## The stored list with a station added (or taken off with `on` false).
static func with_station(settings: Dictionary, station: String, on: bool = true) -> Array:
	var out = []
	for st in settings.get(KEY, []):
		if str(st) != station:
			out.append(str(st))
	if on and _places().has(station):
		out.append(station)
	return out


## What a station is, in words ("LF" -> "Life Fitness").
static func full_name(station: String) -> String:
	for c in COMMON:
		if str(c[0]) == station:
			return str(c[1])
	return station



## How heavy one station's cables and machines feel against another's (2026-11-30, the user picked "cross-gym
## equivalents"): over every lift done at both (the same lift written with each station), the median of its best
## estimated one-rep max at `to` over that at `from`. {r (1.0 when nothing was done at both; kept within 0.5 to 2),
## n (lifts compared)}. `hist`: LiftLibrary.stats.
static func ratio(hist: Dictionary, from: String, to: String) -> Dictionary:
	var rs = []
	for k in hist:
		var n = str(hist[k].name)
		if of_name(n) != from:
			continue
		var h2 = hist.get(Xp.normalize_exercise(at(n, to)))
		if h2 == null:
			continue
		var a = _strength(hist[k])
		var b = _strength(h2)
		if a > 0.0 and b > 0.0:
			rs.append(b / a)
	if rs.is_empty():
		return {"r": 1.0, "n": 0}
	rs.sort()
	var mid = rs.size() / 2
	var med = float(rs[mid]) if rs.size() % 2 == 1 else (float(rs[mid - 1]) + float(rs[mid])) / 2.0
	return {"r": clampf(med, 0.5, 2.0), "n": rs.size()}


static func _strength(h: Dictionary) -> float:
	var best = 0.0
	for x in h.get("history", []):
		best = maxf(best, float(LiftTrend.day(x.get("sets", [])).e1rm))
	return best


## A first time at a station: the same lift's latest sets at the station it was done at last, the weights scaled by how
## the two compare (`ratio`) and snapped to `step_kg`. {from (station), ratio, n, sets, name (the lift it came from)}, or
## null (done here before, no station, or never done at another).
static func guess(lift_name: String, hist: Dictionary, step_kg: float = 0.0):
	var st = of_name(lift_name)
	var key = Xp.normalize_exercise(lift_name)
	if st == "" or hist.has(key):
		return null
	var best = null
	var best_st = ""
	for k in hist:
		var n = str(hist[k].name)
		var s2 = of_name(n)
		if s2 == "" or s2 == st or Xp.normalize_exercise(at(n, st)) != key:
			continue
		if best == null or str(hist[k].last) > str(best.last):
			best = hist[k]
			best_st = s2
	if best == null or (best.history as Array).is_empty():
		return null
	var rr = ratio(hist, best_st, st)
	var sets = []
	for one in LiftTrend.real_sets(best.history[0].sets):
		var c = one.duplicate()
		var w = float(c.get("weightKg", 0.0))
		if w > 0.0:
			w *= float(rr.r)
			if step_kg > 0.0:
				w = maxf(step_kg, snappedf(w, step_kg))
			c["weightKg"] = w
		sets.append(c)
	return {"from": best_st, "ratio": float(rr.r), "n": int(rr.n), "sets": sets, "name": str(best.name)}
