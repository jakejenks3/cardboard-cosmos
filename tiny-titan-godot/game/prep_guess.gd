class_name PrepGuess
extends RefCounted
## The day's lifts as the player really does that kind of day (2026-12-15, the user: "The prepared guessed workouts are
## also doing really poorly, I basically change them every time. If I take something out consistently stop having it
## add it, casually give me similar variations to things I like to do with maybe suggesting a change or 2. But I
## basically just go through every day and delete everything it sends and have to retype the entire thing").
##
## It was a guess from weekdays, usual gaps and the training focus's extra lifts. Now (settings.guess "recent", the
## default; Missions.day_plan):
##   - the newest DAYS days of the same kind (Missions.kind_of_day, by working sets), wherever they were;
##   - a movement is suggested when it BELONGS on that kind of day (`fit_of`: its body part's kind, or the kind it has
##     been done on lately, Missions.done_kinds) and was done on two of those days, or on the newest; a movement of any
##     day (core, forearms) on two of them; one of ANOTHER kind (squats on a push day) only when it was on OFF_SHARE of
##     them (a habit, never a one-off: 2026-12-16, the user: "it gave me a bunch of leg stuff on push day");
##     the most done first when there are more than MAX_LIFTS, in the order they are usually done;
##   - each movement the way it was done last (at the day's gym when it was done there);
##   - left out: a movement the player took out of the day's suggestion DROPS_TO_SKIP times in DROP_DAYS
##     (settings.prepDrops = {movement key: [dates]}, App.note_prep_drop) and has not logged since;
##   - `idea` on at most IDEAS lifts: a lift done the same way the last SAME_RUN times of that kind gets another
##     way to try: one of the player's own variations not done for a while, else a library one (LiftSpec style).
##     A suggestion only: the lift stays as it is.
##   - `usual(...)`: the movements of that kind of day the player does, most done first, for "add a lift" and the
##     swap lists (what to put in when one is taken out).
## Entries have the shape of Missions.likely_lifts (name, score, why, part, pt, kind, variations, last, since, gap,
## same) plus `fromDays` and `idea`. Pure: tests/prep_guess_test.gd.

const DAYS = 4
## A movement of another kind of day is suggested only when it was on this share of the days looked at.
const OFF_SHARE = 0.75
## Days of the kind `usual` looks at.
const USUAL_DAYS = 8
const MAX_LIFTS = 8
const DROP_KEY = "prepDrops"
const DROP_DAYS = 30
const DROPS_TO_SKIP = 2
const IDEAS = 2
const SAME_RUN = 3
## Kept in settings.prepDrops for this many days.
const KEPT_DAYS = 60


## The lift days of a kind before `today`, newest first: [{date, exercises (the real ones), gym (at the day's gym)}].
## Two sessions of one date and kind are one day.
static func days_of_kind(before: Array, today: String, kind: String, cycle: Array, marks: Dictionary, gym, settings: Dictionary) -> Array:
	var by_date = {}
	for s in before:
		if str(s.get("discipline", "")) != "lift" or str(s.get("date", "")) >= today:
			continue
		var exs = s.get("exercises", [])
		if Missions.kind_of_day(exs, cycle, marks) != kind:
			continue
		var d = str(s.date)
		if not by_date.has(d):
			by_date[d] = {"date": d, "exercises": [], "gym": false}
		for ex in exs:
			if not LiftTrend.real_sets(ex.get("sets", [])).is_empty():
				by_date[d].exercises.append(ex)
		if gym is Dictionary and GymKit.at_gym(s, gym, settings):
			by_date[d].gym = true
	var days = by_date.values()
	days.sort_custom(func(a, b): return str(a.date) > str(b.date))
	return days


## Does a movement belong on a day of `kind`? "in" (its body part's kind, or the kind it has been done on lately:
## `moved` = Missions.done_kinds), "any" (a lift of any day: core, forearms, a stretch) or "off".
static func fit_of(lift_name: String, kind: String, moved: Dictionary) -> String:
	var mk = Xp.normalize_exercise(Missions.move_of(lift_name))
	var lk = str(moved.get(mk, Missions.kind_of(lift_name)))
	if lk == "":
		return "any"
	return "in" if Missions.fits(lk, kind) else "off"


## The days to go by: the newest `n`, wherever they were (habits change: older days at the day's gym were picked
## first before 2026-12-16 and brought back a month-old pull day). The gym decides the WAY of each lift, not the days.
static func _pick_days(all_days: Array, _gym, n: int) -> Array:
	return all_days.slice(0, n)


## {movement key: {name (as first met, newest day first), days: [index...], pos (its usual place, 0 first .. 1
## last), fit}} over `days`. PT lifts are left out.
static func _tally(days: Array, kind: String, marks: Dictionary, moved: Dictionary) -> Dictionary:
	var moves = {}
	for di in range(days.size()):
		var exs: Array = days[di].exercises
		var seen = {}
		for pi in range(exs.size()):
			var n = str(exs[pi].get("name", "")).strip_edges()
			if n == "" or Pt.is_pt(marks, n):
				continue
			var mk = Xp.normalize_exercise(Missions.move_of(n))
			if seen.has(mk):
				continue
			seen[mk] = true
			if not moves.has(mk):
				moves[mk] = {"name": n, "days": [], "places": [], "fit": fit_of(n, kind, moved)}
			moves[mk].days.append(di)
			moves[mk].places.append(float(pi) / float(maxi(1, exs.size() - 1)))
	for mk in moves:
		var ps: Array = moves[mk].places
		moves[mk]["pos"] = ps.reduce(func(a, b): return a + b, 0.0) / float(ps.size())
	return moves


## The day's lifts, or [] when there is no day of this kind to go by (Missions.day_plan then guesses as before).
static func likely(before: Array, today: String, marks: Dictionary, kind: String, cycle: Array, settings: Dictionary, gym = null, stats = null) -> Array:
	if kind == "":
		return []
	var all_days = days_of_kind(before, today, kind, cycle, marks, gym, settings)
	if all_days.is_empty():
		return []
	var days = _pick_days(all_days, gym, DAYS)
	var newest = days[0]
	var n_days = days.size()
	var skip = skipped(settings, before, today)
	var moves = _tally(days, kind, marks, Missions.done_kinds(before, today, marks))
	var picked = []
	for mk in moves:
		var m = moves[mk]
		var times = (m.days as Array).size()
		var on_newest = (m.days as Array).has(0)
		var ok = false
		match str(m.fit):
			"in":
				ok = on_newest or times >= 2
			"any":
				ok = times >= (1 if n_days == 1 else 2)
			_:
				ok = n_days >= 2 and float(times) >= ceilf(float(n_days) * OFF_SHARE)
		if ok and not skip.has(mk):
			picked.append(mk)
	# The most done first when there are too many (one on the newest day a little ahead), then in their usual order.
	var score = func(mk): return float((moves[mk].days as Array).size()) + (0.5 if (moves[mk].days as Array).has(0) else 0.0)
	TTUtil.stable_sort(picked, func(a, b): return float(score.call(a)) > float(score.call(b)))
	picked = picked.slice(0, MAX_LIFTS)
	TTUtil.stable_sort(picked, func(a, b): return float(moves[a].pos) < float(moves[b].pos))
	# The way to do each: as done last at the day's gym, else as done last.
	# (`stats`: LiftLibrary.stats(before) when the caller has it already)
	var hist = stats if stats is Dictionary else LiftLibrary.stats(before)
	var out = []
	var since_newest = Dates.days_between(str(newest.date), today)
	var kind_word = str(Missions.KIND_NAMES.get(kind, kind)).to_lower()
	var why = ("Your last %s: %s" % [kind_word, Missions.when_text(str(newest.date), today)]) if n_days == 1 else ("Your last %d %ss" % [n_days, kind_word])
	var used = picked.duplicate()
	for mk in picked:
		var n = _latest_way(mk, all_days, gym)
		# (a movement the day's gym cannot do, done elsewhere: its family's movement done at this gym, a seated row on
		# a machine becoming the bent over row done at home)
		if gym is Dictionary and Gyms.here(n, gym) == "":
			var alt = _family_here(n, all_days, used)
			if alt != "":
				n = alt
				used.append(Xp.normalize_exercise(Missions.move_of(alt)))
		var st = hist.get(Xp.normalize_exercise(n))
		var last = {"date": str(newest.date), "sets": []}
		if st != null and not (st.history as Array).is_empty():
			last = {"date": str(st.history[0].date), "sets": st.history[0].sets}
		var ds = []
		for d in all_days:
			if d.exercises.any(func(ex): return Xp.normalize_exercise(Missions.move_of(str(ex.get("name", "")))) == mk):
				ds.append(str(d.date))
		out.append({"name": n, "score": 10.0 - float(out.size()) * 0.1, "why": why,
			"part": Missions.part_of(n), "pt": false, "kind": Missions.kind_of(n), "variations": [n],
			"last": last, "since": Dates.days_between(str(last.date), today) if str(last.date) != "" else since_newest,
			"gap": 0.0, "same": 0, "fromDays": true, "kindDays": ds.size()})
	_ideas(out, before, today, all_days, gym)
	return out


## The movements the player does on days of `kind` (the last USUAL_DAYS of them), most done first: each the way it
## was done last (at the gym first, one the gym has), none of `taken` (lift names: their movements) and none taken
## out of suggestions lately. Lifts of another kind only when they are a habit there. For "add a lift" and swaps.
static func usual(before: Array, today: String, marks: Dictionary, kind: String, cycle: Array, settings: Dictionary, gym = null, taken: Array = [], limit: int = 8) -> Array:
	if kind == "":
		return []
	var all_days = days_of_kind(before, today, kind, cycle, marks, gym, settings)
	if all_days.is_empty():
		return []
	var days = _pick_days(all_days, gym, USUAL_DAYS)
	var moves = _tally(days, kind, marks, Missions.done_kinds(before, today, marks))
	var skip = skipped(settings, before, today)
	var out_keys = taken.map(func(x): return Xp.normalize_exercise(Missions.move_of(str(x))))
	var keys = []
	for mk in moves:
		var m = moves[mk]
		var times = (m.days as Array).size()
		if out_keys.has(mk) or skip.has(mk):
			continue
		if str(m.fit) == "off" and float(times) < ceilf(float(days.size()) * OFF_SHARE):
			continue
		keys.append(mk)
	TTUtil.stable_sort(keys, func(a, b): return (moves[a].days as Array).size() > (moves[b].days as Array).size())
	var out = []
	for mk in keys:
		var n = _latest_way(mk, all_days, gym)
		if gym is Dictionary and Gyms.here(n, gym) == "":
			continue
		out.append(n)
		if out.size() >= limit:
			break
	return out


## A movement of the same family as this lift's (Missions.FAMILIES) done on a day at the day's gym, the newest first,
## not one of `taken` (movement keys); "" when there is none.
static func _family_here(lift_name: String, days: Array, taken: Array) -> String:
	var fam = Missions.family_of(Missions.move_of(lift_name)).map(func(m): return Xp.normalize_exercise(str(m)))
	if fam.is_empty():
		return ""
	for d in days:
		if not bool(d.gym):
			continue
		for ex in d.exercises:
			var n = str(ex.get("name", ""))
			var k = Xp.normalize_exercise(Missions.move_of(n))
			if fam.has(k) and not taken.has(k):
				return n
	return ""


## The way a movement was done last on these days: at the gym first.
static func _latest_way(mk: String, days: Array, gym) -> String:
	var any = ""
	for d in days:
		for ex in d.exercises:
			var n = str(ex.get("name", ""))
			if Xp.normalize_exercise(Missions.move_of(n)) != mk:
				continue
			if any == "":
				any = n
			if gym == null or bool(d.gym):
				return n
	return any


## Another way to try on a lift or two done the same way every time lately (`idea` = {name, why}).
static func _ideas(out: Array, before: Array, today: String, days: Array, gym) -> void:
	var given = 0
	for l in out:
		if given >= IDEAS:
			break
		var mk = Xp.normalize_exercise(Missions.move_of(str(l.name)))
		var nk = Xp.normalize_exercise(str(l.name))
		var run = 0
		for d in days:
			var hit = d.exercises.filter(func(ex): return Xp.normalize_exercise(Missions.move_of(str(ex.get("name", "")))) == mk)
			if hit.is_empty():
				continue
			if Xp.normalize_exercise(str(hit[0].get("name", ""))) != nk:
				break
			run += 1
		if run < SAME_RUN:
			continue
		var pick = _other_way(str(l.name), before, today, gym)
		if pick != "":
			l["idea"] = {"name": pick, "why": "Same way %d times in a row" % run}
			given += 1


## Another way of a lift's movement: one of the player's own not done in 3 weeks (the oldest first), else a library
## style on the same equipment, else on other equipment; one the day's gym has. "" when there is none.
static func _other_way(lift_name: String, before: Array, today: String, gym) -> String:
	var spec = LiftSpec.of(lift_name)
	var mk = Xp.normalize_exercise(str(spec.move))
	var last_of = {}
	for s in before:
		if str(s.get("discipline", "")) != "lift":
			continue
		for ex in s.get("exercises", []):
			var n = str(ex.get("name", ""))
			if Xp.normalize_exercise(str(LiftSpec.of(n).move)) == mk and Xp.normalize_exercise(n) != Xp.normalize_exercise(lift_name):
				if str(s.date) > str(last_of.get(n, "")):
					last_of[n] = str(s.date)
	var mine = []
	for n in last_of:
		if Dates.days_between(str(last_of[n]), today) >= 21 and (gym == null or Gyms.here(str(n), gym) != ""):
			mine.append([str(n), str(last_of[n])])
	mine.sort_custom(func(a, b): return str(a[1]) < str(b[1]))
	if not mine.is_empty():
		return str(mine[0][0])
	var e = LiftNames.movement(str(spec.move))
	if e == null:
		return ""
	var same_gear = []
	var other = []
	for v in e.get("vars", []):
		var n = LiftNames.join(str(e.name), str(v))
		if Xp.normalize_exercise(n) == Xp.normalize_exercise(lift_name) or last_of.has(n):
			continue
		if gym != null and Gyms.here(n, gym) == "":
			continue
		var sp = LiftSpec.of(n)
		if str(sp.style) == str(spec.style):
			continue
		if str(sp.equip) == str(spec.equip):
			same_gear.append(n)
		else:
			other.append(n)
	var pool = same_gear if not same_gear.is_empty() else other
	if pool.is_empty():
		return ""
	var n2 = str(pool[int(Rng.make_rng("idea:" + today + ":" + mk).next() * pool.size()) % pool.size()])
	return Gyms.here(n2, gym) if gym != null and Gyms.here(n2, gym) != "" else n2


## Movements to leave out: taken out of the suggestion DROPS_TO_SKIP times in the last DROP_DAYS, and not logged since
## the last time: {movement key: true}.
static func skipped(settings: Dictionary, before: Array, today: String) -> Dictionary:
	var out = {}
	var drops = settings.get(DROP_KEY, {})
	if not (drops is Dictionary):
		return out
	var from = Dates.add_days(today, -DROP_DAYS)
	var last_done = {}
	for s in before:
		if str(s.get("discipline", "")) != "lift":
			continue
		for ex in s.get("exercises", []):
			var mk = Xp.normalize_exercise(Missions.move_of(str(ex.get("name", ""))))
			if str(s.date) > str(last_done.get(mk, "")):
				last_done[mk] = str(s.date)
	for mk in drops:
		var ds = Array(drops[mk]).filter(func(d): return str(d) >= from and str(d) <= today)
		if ds.size() < DROPS_TO_SKIP:
			continue
		ds.sort()
		if str(last_done.get(str(mk), "")) >= str(ds[ds.size() - 1]):
			continue
		out[str(mk)] = true
	return out


## settings.prepDrops with `lift_name` taken out of the suggestion on `date` (once a date), old dates dropped.
static func with_drop(settings: Dictionary, lift_name: String, date: String, today: String) -> Dictionary:
	var drops = settings.get(DROP_KEY, {})
	drops = drops.duplicate(true) if drops is Dictionary else {}
	var mk = Xp.normalize_exercise(Missions.move_of(lift_name))
	if mk == "":
		return drops
	var ds = Array(drops.get(mk, [])).duplicate()
	if not ds.has(date):
		ds.append(date)
	drops[mk] = ds
	var oldest = Dates.add_days(today, -KEPT_DAYS)
	for k in drops.keys():
		drops[k] = Array(drops[k]).filter(func(d): return str(d) >= oldest)
		if (drops[k] as Array).is_empty():
			drops.erase(k)
	return drops
