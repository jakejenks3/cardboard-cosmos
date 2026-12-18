class_name WatchStats
extends RefCounted
## Numbers a running watch tells (a Garmin's VO2 max, its race predictions, resting heart rate...), typed in by
## the player and kept by day, so they can be seen changing over a training plan (2026-12-18, the user: "add in
## area to put in predicted v02 max and anything else my garmin might tell to keep track of if its applicable").
## Pure. No rule reads them: no XP, no trophy.
##
## STORED: saved.watch = [{id, date, at, <field id>: number...}], ONE entry a day, only the fields typed
## (SaveMerge.RECORD_LISTS). Times are seconds, a pace is seconds a kilometre.

## [id, name, short name, kind (num | time | pace), unit words, which way is better (up | down | ""), least, most,
##  main (asked first), the race's metres for a predicted time]
const FIELDS = [
	{"id": "vo2", "name": "VO2 max", "short": "VO2 MAX", "kind": "num", "unit": "", "better": "up", "min": 15.0, "max": 95.0, "main": true, "digits": 1},
	{"id": "marathonSec", "name": "Predicted marathon", "short": "MARATHON", "kind": "time", "unit": "", "better": "down", "min": 7200.0, "max": 36000.0, "main": true, "m": 42195.0},
	{"id": "halfSec", "name": "Predicted half marathon", "short": "HALF", "kind": "time", "unit": "", "better": "down", "min": 3400.0, "max": 18000.0, "main": true, "m": 21097.5},
	{"id": "restHr", "name": "Resting heart rate", "short": "RESTING HR", "kind": "num", "unit": "bpm", "better": "down", "min": 25.0, "max": 120.0, "main": true, "digits": 0},
	{"id": "hrv", "name": "HRV, overnight average", "short": "HRV", "kind": "num", "unit": "ms", "better": "up", "min": 5.0, "max": 250.0, "main": false, "digits": 0},
	{"id": "tenKSec", "name": "Predicted 10K", "short": "10K", "kind": "time", "unit": "", "better": "down", "min": 1500.0, "max": 9000.0, "main": false, "m": 10000.0},
	{"id": "fiveKSec", "name": "Predicted 5K", "short": "5K", "kind": "time", "unit": "", "better": "down", "min": 700.0, "max": 4500.0, "main": false, "m": 5000.0},
	{"id": "ltPace", "name": "Lactate threshold pace", "short": "THRESHOLD PACE", "kind": "pace", "unit": "", "better": "down", "min": 150.0, "max": 720.0, "main": false},
	{"id": "ltHr", "name": "Lactate threshold heart rate", "short": "THRESHOLD HR", "kind": "num", "unit": "bpm", "better": "", "min": 80.0, "max": 220.0, "main": false, "digits": 0},
	{"id": "endurance", "name": "Endurance score", "short": "ENDURANCE", "kind": "num", "unit": "", "better": "up", "min": 0.0, "max": 15000.0, "main": false, "digits": 0},
	{"id": "hill", "name": "Hill score", "short": "HILL", "kind": "num", "unit": "", "better": "up", "min": 0.0, "max": 100.0, "main": false, "digits": 0},
	{"id": "load", "name": "Acute load (7 days)", "short": "LOAD", "kind": "num", "unit": "", "better": "", "min": 0.0, "max": 5000.0, "main": false, "digits": 0},
]


static func field(id: String):
	for f in FIELDS:
		if str(f.id) == id:
			return f
	return null


static func ids() -> Array:
	return FIELDS.map(func(f): return str(f.id))


## The stored list as it may be kept: entries with an id and a date, only known fields with numbers in range.
static func parse(raw) -> Array:
	var out = []
	if not (raw is Array):
		return out
	for e in raw:
		if not (e is Dictionary) or not (e.get("id") is String) or not (e.get("date") is String):
			continue
		var c = {"id": str(e.id), "date": str(e.date), "at": int(e.get("at", 0)) if (e.get("at") is int or e.get("at") is float) else 0}
		for f in FIELDS:
			var v = e.get(str(f.id))
			if (v is int or v is float) and ok(f, float(v)):
				c[str(f.id)] = float(v)
		if c.size() > 3:
			out.append(c)
	out.sort_custom(func(a, b): return str(a.date) < str(b.date))
	return out


static func ok(f: Dictionary, v: float) -> bool:
	return v >= float(f.min) and v <= float(f.max)


## What was typed for a field, as its number, or null when it is not one (or out of range). A time is read as
## RacePlan.parse_goal reads a race time ("4:25" for a marathon is hours and minutes); a pace as minutes and
## seconds for a mile or a kilometre, by the player's unit.
static func read(id: String, text: String, du: String):
	var f = field(id)
	var t = text.strip_edges()
	if f == null or t == "":
		return null
	var v = 0.0
	match str(f.kind):
		"time":
			v = float(RacePlan.parse_goal(t, float(f.get("m", 0.0))))
		"pace":
			var sec = float(RunSplits.parse_time(t))
			v = sec / (RacePlan.MILE_M / 1000.0) if du == "mi" else sec
		_:
			t = t.replace(",", ".")
			if not t.is_valid_float():
				return null
			v = float(t)
	return v if v > 0.0 and ok(f, v) else null


## A field's value in words: "47.5", "4:25:10", "9:45 /mi", "48 bpm".
static func said(id: String, v: float, du: String) -> String:
	var f = field(id)
	if f == null:
		return ""
	match str(f.kind):
		"time":
			return RunSplits.fmt_time(int(round(v)))
		"pace":
			return Fmt.fmt_pace(v, du)
	var digits = int(f.get("digits", 0))
	var n = Fmt.fmt_num(v, digits if absf(v - roundf(v)) > 0.001 else 0)
	return n + (" " + str(f.unit) if str(f.unit) != "" else "")


## What to show in the box for a value already kept (a time or pace as it would be typed, a number plainly).
static func typed(id: String, v: float, du: String) -> String:
	var f = field(id)
	if f == null:
		return ""
	match str(f.kind):
		"time":
			return RunSplits.fmt_time(int(round(v)))
		"pace":
			return RunSplits.fmt_time(int(round(v * (RacePlan.MILE_M / 1000.0) if du == "mi" else v)))
	return Fmt.fmt_num(v, int(f.get("digits", 0)) if absf(v - roundf(v)) > 0.001 else 0).replace(",", "")


## The entry of a day, or null.
static func on_day(entries: Array, day: String):
	for e in entries:
		if str(e.date) == day:
			return e
	return null


## A field's values oldest first: [{date, v}].
static func series(entries: Array, id: String) -> Array:
	var out = []
	for e in entries:
		if e.has(id):
			out.append({"date": str(e.date), "v": float(e[id])})
	out.sort_custom(func(a, b): return str(a.date) < str(b.date))
	return out


## A field's latest value against its first: {"now", "date", "was", "wasDate", "delta", "n", "good" (the change
## went the better way; null when no way is better or nothing changed)} or null when never typed.
static func change(entries: Array, id: String):
	var s = series(entries, id)
	if s.is_empty():
		return null
	var f = field(id)
	var last = s[s.size() - 1]
	var first = s[0]
	var delta = float(last.v) - float(first.v)
	var good = null
	if s.size() > 1 and absf(delta) > 0.0001 and str(f.better) != "":
		good = (delta > 0.0) == (str(f.better) == "up")
	return {"now": float(last.v), "date": str(last.date), "was": float(first.v), "wasDate": str(first.date), "delta": delta, "n": s.size(), "good": good}


## A change in words: "+1.5 since Dec 20", "6:10 quicker since Dec 20", "the same since Dec 20".
static func change_words(id: String, c: Dictionary, du: String) -> String:
	if int(c.n) < 2:
		return ""
	var f = field(id)
	var since = "since " + Dates.format_date(str(c.wasDate), {"month": "short", "day": "numeric"})
	var d = float(c.delta)
	if absf(d) < 0.0001:
		return "the same " + since
	match str(f.kind):
		"time":
			return "%s %s %s" % [RunSplits.fmt_time(int(round(absf(d)))), "quicker" if d < 0.0 else "slower", since]
		"pace":
			var per = (RacePlan.MILE_M / 1000.0) if du == "mi" else 1.0
			return "%s %s %s" % [RunSplits.fmt_time(int(round(absf(d) * per))), "quicker" if d < 0.0 else "slower", since]
	var digits = int(f.get("digits", 0)) if absf(d - roundf(d)) > 0.001 else 0
	return "%s%s %s" % ["+" if d > 0.0 else "-", Fmt.fmt_num(absf(d), digits), since]


## The list with a day's numbers set: `values` = {field id: number, or null to take it off}. The day's entry is
## changed in place of a second one; an entry left with no number goes. `id` is used for a new entry.
static func with_day(entries: Array, day: String, values: Dictionary, id: String, at: int) -> Array:
	var out = []
	var mine = null
	for e in entries:
		if str(e.date) == day and mine == null:
			mine = (e as Dictionary).duplicate(true)
		else:
			out.append(e)
	if mine == null:
		mine = {"id": id, "date": day, "at": at}
	for k in values:
		var f = field(str(k))
		if f == null:
			continue
		var v = values[k]
		if (v is int or v is float) and ok(f, float(v)):
			mine[str(k)] = float(v)
			mine["at"] = at
		else:
			mine.erase(str(k))
	if mine.size() > 3:
		out.append(mine)
	out.sort_custom(func(a, b): return str(a.date) < str(b.date))
	return out


static func without(entries: Array, id: String) -> Array:
	return entries.filter(func(e): return str(e.get("id", "")) != id)


## How many numbers an entry holds.
static func count(e: Dictionary) -> int:
	var n = 0
	for f in FIELDS:
		if e.has(str(f.id)):
			n += 1
	return n
