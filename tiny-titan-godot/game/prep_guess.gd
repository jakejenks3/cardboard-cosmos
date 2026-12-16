class_name PrepGuess
extends RefCounted
## The day's lifts as the player really does that kind of day (2026-12-15, the user: "The prepared guessed workouts are
## also doing really poorly, I basically change them every time. If I take something out consistently stop having it
## add it, casually give me similar variations to things I like to do with maybe suggesting a change or 2. But I
## basically just go through every day and delete everything it sends and have to retype the entire thing").
##
## It was a guess from weekdays, usual gaps and the training focus's extra lifts. Now (settings.guess "recent", the
## default; Missions.day_plan):
##   - the days of the same kind (a pull day after a pull day: Missions.kind_of_day by session), newest first, those
##     at the day's gym first when there are some (GymKit.at_gym), DAYS of them;
##   - every movement of the newest of them, in its order, and any movement done on both of the two before it that
##     the newest did not replace (nothing of its body part came in new on the newest day); at most MAX_LIFTS;
##   - each movement the way it was done last (at the day's gym when it was done there);
##   - left out: a movement the player took out of the day's suggestion DROPS_TO_SKIP times in DROP_DAYS
##     (settings.prepDrops = {movement key: [dates]}, App.note_prep_drop) and has not logged since;
##   - `idea` on at most IDEAS lifts: a lift done the same way the last SAME_RUN times of that kind gets another
##     way to try: one of the player's own variations not done for a while, else a library one (LiftSpec style).
##     A suggestion only: the lift stays as it is.
## Entries have the shape of Missions.likely_lifts (name, score, why, part, pt, kind, variations, last, since, gap,
## same) plus `fromDays` and `idea`. Pure: tests/prep_guess_test.gd.

const DAYS = 3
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


## The day's lifts, or [] when there is no day of this kind to go by (Missions.day_plan then guesses as before).
static func likely(before: Array, today: String, marks: Dictionary, kind: String, cycle: Array, settings: Dictionary, gym = null) -> Array:
	if kind == "":
		return []
	var all_days = days_of_kind(before, today, kind, cycle, marks, gym, settings)
	if all_days.is_empty():
		return []
	# (at the day's gym: its days of this kind first, when the last few months have one)
	var days = all_days
	if gym is Dictionary:
		var here = all_days.filter(func(d): return bool(d.gym))
		if not here.is_empty():
			days = here + all_days.filter(func(d): return not bool(d.gym))
	days = days.slice(0, DAYS)
	var newest = days[0]
	var skip = skipped(settings, before, today)
	# movement key -> {name (the way to do it), pos, days: [index...]}
	var moves = {}
	var order = []
	for di in range(days.size()):
		var exs: Array = days[di].exercises
		for pi in range(exs.size()):
			var n = str(exs[pi].get("name", "")).strip_edges()
			if n == "" or Pt.is_pt(marks, n):
				continue
			var mk = Xp.normalize_exercise(Missions.move_of(n))
			if not moves.has(mk):
				moves[mk] = {"name": n, "days": [], "pos": float(pi) + di * 100.0, "part": Missions.part_of(n)}
				order.append(mk)
			if not moves[mk].days.has(di):
				moves[mk].days.append(di)
	# What came in new on the newest day (not on the days before it): its body parts replaced something.
	var new_parts = {}
	for mk in order:
		var m = moves[mk]
		if m.days == [0] and days.size() > 1:
			new_parts[str(m.part)] = true
	var picked = []
	for mk in order:
		var m = moves[mk]
		var on_newest = m.days.has(0)
		var on_both_older = days.size() >= 3 and m.days.has(1) and m.days.has(2)
		if not on_newest and not (on_both_older and not new_parts.has(str(m.part))):
			continue
		if skip.has(mk):
			continue
		picked.append(mk)
	TTUtil.stable_sort(picked, func(a, b): return float(moves[a].pos) < float(moves[b].pos))
	picked = picked.slice(0, MAX_LIFTS)
	# The way to do each: as done last at the day's gym, else as done last.
	var hist = LiftLibrary.stats(before)
	var out = []
	var since_newest = Dates.days_between(str(newest.date), today)
	for mk in picked:
		var n = _latest_way(mk, all_days, gym)
		var st = hist.get(Xp.normalize_exercise(n))
		var last = {"date": str(newest.date), "sets": []}
		if st != null and not (st.history as Array).is_empty():
			last = {"date": str(st.history[0].date), "sets": st.history[0].sets}
		var ds = []
		for d in all_days:
			if d.exercises.any(func(ex): return Xp.normalize_exercise(Missions.move_of(str(ex.get("name", "")))) == mk):
				ds.append(str(d.date))
		out.append({"name": n, "score": 10.0 - float(out.size()) * 0.1, "why": "Your last %s: %s" % [str(Missions.KIND_NAMES.get(kind, kind)).to_lower(), Missions.when_text(str(newest.date), today)],
			"part": Missions.part_of(n), "pt": false, "kind": Missions.kind_of(n), "variations": [n],
			"last": last, "since": Dates.days_between(str(last.date), today) if str(last.date) != "" else since_newest,
			"gap": 0.0, "same": 0, "fromDays": true, "kindDays": ds.size()})
	_ideas(out, before, today, all_days, gym)
	return out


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
