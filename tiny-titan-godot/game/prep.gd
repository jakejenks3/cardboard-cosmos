class_name Prep
extends RefCounted
## A day's workout PREPPED ahead (2026-11-27, the user: "I want to be able to plan my workout based on
## variation and equipment for the next day so I can look ahead at weights, reps, and equipment. I can still
## change once I go to log it, but like tomorrow the plan for me has a bunch of stuff I can't use, so mentally
## I like to know what exactly I'm going to work on and superset based on what I have and look at what I want
## to beat for goals based on that"). Pure.
##
## STORED in settings.preps = {date: {"lifts": [{"name", "sets": [{reps, weightKg[, band][, holdSec]}], "ss"}],
## "at"}}: the lifts in the order they will be done, each the exact way (variation, equipment) with the sets to
## aim for, and "ss" a superset group (0: none; lifts next to each other with the same number are done in turn).
## A prepped day's plan IS the prep (Missions.day_plan, `plan_lifts`): its lifts, its aims ("aimSets"), no
## lift of the game's own guess. The Log tab starts from it; anything can still be changed there.
##
## A GOAL (2026-11-28, the user: "be able to pick and choose each a mission ahead of time that gets put into my
## prep and then into my workout once I start it... click on chest fly dumbbell for today because that's the
## equipment I have, and then click on the heavier challenge. This will add that rep/weight scheme with a
## twinkle or highlighted overlay... to my prep and then to my workout"): a record to go for (one of
## Challenges.options) picked for a prepped lift. Stored on the lift as "goal" = the option (type, title,
## words, kg / reps / band / sec), and its LAST set becomes that record, marked "goal": true (the sets before it
## work up to it). It is the
## day's challenge mission for that lift (Missions.daily puts the lifts with a goal first), the Log tab brings
## the goal set in highlighted (LogLiftEditor), and anything can still be changed there. `with_goal`,
## `with_way` (another variation of a prepped lift, for the equipment there is) and `goal_of` do it.
##
## Also here: the lifts that work the same muscles as a workout (`area_parts`, `area_lifts`), for the Log tab's
## "same muscles" keys and the prep's "add a lift" (the user, the same message: "add a few recommended other lifts
## that cover the same area at the bottom so that I have to type less").

const KEY = "preps"
## Preps of days more than this long ago are dropped when another is saved.
const KEPT_DAYS = 14
## Sets of a lift with no history and no aim, to start from.
const START_SETS = 3
const START_REPS = 8


static func of(settings: Dictionary, date: String):
	var all = settings.get(KEY, {})
	if not (all is Dictionary):
		return null
	var p = all.get(date)
	if p is Dictionary and (p.get("lifts", []) as Array).size() > 0:
		return p
	return null


static func lifts_of(prep) -> Array:
	if not (prep is Dictionary):
		return []
	return (prep.get("lifts", []) as Array).filter(func(x): return x is Dictionary and str(x.get("name", "")).strip_edges() != "")


## The settings' preps with `date` set to `lifts` (empty: the prep taken off), days older than KEPT_DAYS dropped.
## `skipped` (names skipped that day, `without`): null keeps the day's as they were; a name back in `lifts` is
## no longer skipped.
static func with_prep(settings: Dictionary, date: String, lifts: Array, today: String, at_ms: int = 0, skipped = null) -> Dictionary:
	var out = {}
	var all = settings.get(KEY, {})
	var sk = skipped if skipped is Array else skipped_of(settings, date)
	if all is Dictionary:
		for d in all:
			if str(d) >= Dates.add_days(today, -KEPT_DAYS) and str(d) != date:
				out[d] = all[d]
	var clean = []
	for x in lifts:
		var nm = str(x.get("name", "")).strip_edges()
		if nm == "":
			continue
		var sets = []
		for one in x.get("sets", []):
			var s = {"reps": maxi(0, int(one.get("reps", 0))), "weightKg": maxf(0.0, float(one.get("weightKg", 0.0)))}
			if str(one.get("band", "")) != "":
				s["band"] = str(one.band)
			if int(one.get("holdSec", 0)) > 0:
				s["holdSec"] = int(one.holdSec)
			if bool(one.get("goal", false)):
				s["goal"] = true
			sets.append(s)
		var entry = {"name": nm, "sets": sets, "ss": int(x.get("ss", 0))}
		if x.get("goal") is Dictionary and not (x.goal as Dictionary).is_empty():
			entry["goal"] = clean_goal(x.goal)
		# (an optional lift of the plan kept in a prep the game made: still optional, Dose.mark_optional)
		if x.get("optional") is Dictionary:
			entry["optional"] = (x.optional as Dictionary).duplicate()
		# (a lift swapped in for one the day had planned: `with_swap`)
		if str(x.get("from", "")).strip_edges() != "":
			entry["from"] = str(x.from).strip_edges()
		clean.append(entry)
	if not clean.is_empty():
		out[date] = {"lifts": clean, "at": at_ms}
		var in_keys = clean.map(func(e): return Xp.normalize_exercise(str(e.name)))
		var left = []
		for n in sk:
			var k = Xp.normalize_exercise(str(n))
			if k != "" and not in_keys.has(k) and not left.any(func(o): return Xp.normalize_exercise(str(o)) == k):
				left.append(str(n))
		if not left.is_empty():
			out[date]["skipped"] = left
	return out


## The lifts skipped on `date` (`without`), by name.
static func skipped_of(settings: Dictionary, date: String) -> Array:
	var all = settings.get(KEY, {})
	if not (all is Dictionary):
		return []
	var p = all.get(date)
	if not (p is Dictionary) or not (p.get("skipped") is Array):
		return []
	return (p.skipped as Array).map(func(n): return str(n))


## SWAP A LIFT (2026-11-29, the user: "For workouts I don't have equipment for, can we make a swap exercise option.
## That way on the today that it gets moved for something else instead of showing as not done at all"): the
## settings' preps with the prepped lift standing for `planned` (the same name, else the same movement) replaced
## by `to`, which keeps its place and superset and remembers the lift the day had planned (`from`; swapping back
## to that lift drops it). Its sets are the aim after `last_sets`; no goal (a goal belongs to one lift). The prep
## is made from the plan first when the day has none. Unchanged when `to` is that lift already, or is another
## lift of the prep.
## `exact`: the sets to keep for it as they are (a swap made in the Log tab: the workout's sets, so the workout and
## the prep agree), instead of the aim after `last_sets`.
static func with_swap(settings: Dictionary, date: String, planned: String, to: String, today: String, plan_lifts: Array, step_kg: float, last_sets: Array = [], at_ms: int = 0, exact: Array = []) -> Dictionary:
	var lifts = _lifts_for(settings, date, plan_lifts, step_kg)
	var i = _index_of(lifts, planned)
	var tk = Xp.normalize_exercise(to)
	if i < 0 or tk == "":
		return settings.get(KEY, {})
	for j in range(lifts.size()):
		if Xp.normalize_exercise(str(lifts[j].name)) == tk:
			return settings.get(KEY, {})
	var was = str(lifts[i].get("from", lifts[i].name))
	var x = {"name": to, "sets": aim_of(last_sets, step_kg) if LiftTrend.real_sets(exact).is_empty() else exact.duplicate(true), "ss": int(lifts[i].get("ss", 0))}
	if Xp.normalize_exercise(was) != tk:
		x["from"] = was
	lifts[i] = x
	return with_prep(settings, date, lifts, today, at_ms)


## The settings' preps with the lift standing for `lift_name` taken out of `date`'s prep and kept as skipped
## (the Today card says so, with a key to put it back). The lift the day had planned is the one remembered.
## Unchanged when it is the prep's only lift (a prep with no lifts is no prep: the day would plan it again).
static func without(settings: Dictionary, date: String, lift_name: String, today: String, plan_lifts: Array, step_kg: float, at_ms: int = 0) -> Dictionary:
	var lifts = _lifts_for(settings, date, plan_lifts, step_kg)
	var i = _index_of(lifts, lift_name)
	if i < 0 or lifts.size() < 2:
		return settings.get(KEY, {})
	var gone = str(lifts[i].get("from", lifts[i].name))
	lifts.remove_at(i)
	var sk = skipped_of(settings, date)
	sk.append(gone)
	return with_prep(settings, date, lifts, today, at_ms, sk)


## The settings' preps with a skipped lift put back into `date`'s prep, at the end, its sets the aim after
## `last_sets`.
static func with_back(settings: Dictionary, date: String, lift_name: String, today: String, plan_lifts: Array, step_kg: float, last_sets: Array = [], at_ms: int = 0) -> Dictionary:
	var lifts = _lifts_for(settings, date, plan_lifts, step_kg)
	var k = Xp.normalize_exercise(lift_name)
	var sk = skipped_of(settings, date).filter(func(n): return Xp.normalize_exercise(str(n)) != k)
	if not lifts.any(func(x): return Xp.normalize_exercise(str(x.name)) == k):
		lifts.append({"name": lift_name, "sets": aim_of(last_sets, step_kg), "ss": 0})
	return with_prep(settings, date, lifts, today, at_ms, sk)


## A lift name typed into the prep's "Add a lift" (2026-11-28, the user: "Can't add a lift from prep session. I can
## choose previous lifts but when I type in a new lift there's no way to actually add it"): the name it gets, the
## same as the Log tab files a typed name when the workout is saved (App.absorb_pt): one of the player's lifts keeps
## its name, anything else goes through LiftNames.resolve ("banded march" is March - Band). A "(PT)" tag comes off
## (a prep has no PT mark: the Log tab's PT key gives one). {"name", "move", "variation", "kind", "closest",
## "known" (one of `own`)}; name "" when nothing is typed.
static func typed_lift(typed: String, own: Array) -> Dictionary:
	var n = str(Pt.untag(typed).name).strip_edges()
	if Xp.normalize_exercise(n) == "":
		return {"name": "", "move": "", "variation": "", "kind": "new", "closest": "", "known": false}
	var k = Xp.normalize_exercise(n)
	for o in own:
		if Xp.normalize_exercise(str(o)) == k:
			var sp = LiftNames.split(str(o))
			return {"name": str(o), "move": str(sp.move), "variation": str(sp.variation), "kind": "exact", "closest": "", "known": true}
	var r = LiftNames.resolve(n, own)
	# (resolve may come back with one of the player's own lifts written another way: "db bench")
	var rk = Xp.normalize_exercise(str(r.name))
	r["known"] = own.any(func(o): return Xp.normalize_exercise(str(o)) == rk)
	return r


## A prep to start from: the day's planned lifts (Missions.day_plan or Missions.ahead's plan), each the way it
## was done last with the aim for next time (LiftTrend.next_target), a never-done one with START_SETS x START_REPS.
static func from_plan(plan_lifts: Array, step_kg: float, keep_optional: bool = false) -> Array:
	var out = []
	for l in plan_lifts:
		if bool(l.get("pt", false)):
			continue
		# (an optional lift, Dose.mark_optional, is not prepped by itself: a prep is what the player means to do;
		# picked on its own row, it is added)
		if l.get("optional") is Dictionary and not keep_optional:
			continue
		var opts = l.get("options", [])
		var o = opts[0] if not opts.is_empty() else {"name": str(l.get("name", "")), "last": l.get("last", {}).get("sets", []), "new": false}
		# (a lift from the player's own last days, PrepGuess: the way it was done there, as the plan has it)
		if bool(l.get("fromDays", false)):
			o = {"name": str(l.name), "last": l.get("last", {}).get("sets", []), "new": bool(l.get("new", false))}
			if l.get("guess") is Dictionary:
				o["guess"] = l.guess
		if l.has("aimSets"):
			out.append({"name": str(l.name), "sets": (l.aimSets as Array).duplicate(true), "ss": int(l.get("ss", 0))})
			continue
		# (a first time at the day's gym: the guess from the other gym, Stations.guess)
		var gs = o.get("guess")
		var sets = _clean_sets(gs.sets) if gs is Dictionary else aim_of(o.get("last", []), step_kg)
		# (2026-12-15) A lift from the player's own last day of the kind starts as it was done there, every set (the
		# warm-up too: "135, 185, 225 for 5"), not as an aim ("2x6 @ 55" after a day of 10s): the user retyped every prep.
		# The step up is the Log tab's AIM line, with its Fill key.
		if bool(l.get("fromDays", false)) and not (gs is Dictionary) and not (o.get("last", []) as Array).is_empty():
			sets = LiftTrend.real_sets(o.last).map(func(x): return _clean_sets([x])[0])
			if sets.is_empty():
				sets = _clean_sets(o.last)
		out.append({"name": str(o.name), "sets": sets, "ss": 0})
		# (another way to try, PrepGuess: shown in the prep sheet, never stored)
		if l.get("idea") is Dictionary:
			out[out.size() - 1]["idea"] = (l.idea as Dictionary).duplicate()
		if l.get("optional") is Dictionary:
			out[out.size() - 1]["optional"] = (l.optional as Dictionary).duplicate()
	return out


static func _clean_sets(sets: Array) -> Array:
	var out = []
	for one in sets:
		var c = {"reps": int(one.get("reps", 0)), "weightKg": float(one.get("weightKg", 0.0))}
		for k in ["band", "holdSec"]:
			if one.has(k):
				c[k] = one[k]
		out.append(c)
	return out


## The sets to aim for after `last` (next_target), or a plain start when there is nothing to go by.
static func aim_of(last: Array, step_kg: float) -> Array:
	var real = LiftTrend.real_sets(last)
	if real.is_empty():
		var out = []
		for i in range(START_SETS):
			out.append({"reps": START_REPS, "weightKg": 0.0})
		return out
	var t = LiftTrend.next_target(real, step_kg)
	var sets = t.sets if str(t.kind) != "none" else real
	var clean = []
	for one in sets:
		var s = {"reps": int(one.get("reps", 0)), "weightKg": float(one.get("weightKg", 0.0))}
		if str(one.get("band", "")) != "":
			s["band"] = str(one.band)
		if int(one.get("holdSec", 0)) > 0:
			s["holdSec"] = int(one.holdSec)
		clean.append(s)
	return clean


## The day plan's lifts from a prep, shaped like Missions.likely_lifts' (name, why, part, kind, last, ...),
## each with "prep": true, "aimSets" (the prepped sets) and "ss". `before`: the sessions before the day.
static func plan_lifts(prep, before: Array, today: String, marks: Dictionary) -> Array:
	var hist = LiftLibrary.stats(before)
	var out = []
	var i = 0
	for x in lifts_of(prep):
		var n = str(x.name)
		var st = hist.get(Xp.normalize_exercise(n))
		var last = {"date": "", "sets": []}
		var since = 0
		if st != null and not (st.history as Array).is_empty():
			last = {"date": str(st.history[0].date), "sets": st.history[0].sets}
			since = Dates.days_between(str(st.history[0].date), today)
		var from = str(x.get("from", ""))
		# ("Instead of Bench Press": the movement alone when it is another one, so the words fit beside the part)
		var was_words = str(LiftNames.split(from).move) if Missions.move_of(from) != Missions.move_of(n) else Missions.short_name(from)
		out.append({"name": n, "score": 100.0 - i, "why": ("Instead of %s" % was_words) if from != "" else "Your prep", "part": Missions.part_of(n), "pt": Pt.is_pt(marks, n),
			"kind": Missions.kind_of(n), "variations": [n], "last": last, "since": since, "gap": 0.0, "same": 0,
			"prep": true, "aimSets": (x.get("sets", []) as Array).duplicate(true), "ss": int(x.get("ss", 0)),
			"goal": goal_of(x)})
		if x.get("optional") is Dictionary:
			out[out.size() - 1]["optional"] = (x.optional as Dictionary).duplicate()
		if from != "":
			out[out.size() - 1]["from"] = from
		i += 1
	return out


## A prep's sets in words: as LiftHistory says them, but a weighted lift prepped without a weight yet (a way
## never done) reads "3x8, pick the weight", never "bodyweight".
static func describe(sets: Array, lift_name: String, fmt_w: Callable) -> String:
	var real = LiftTrend.real_sets(sets)
	var no_weight = real.all(func(one): return float(one.get("weightKg", 0)) <= 0.0 and str(one.get("band", "")) == "" and int(one.get("holdSec", 0)) <= 0)
	if not real.is_empty() and no_weight and not Missions.gear_of_lift(lift_name).has("bodyweight"):
		var reps = real.map(func(one): return int(one.reps))
		var same = reps.all(func(r): return r == reps[0])
		return ("%d×%d" % [reps.size(), reps[0]] if same else ", ".join(PackedStringArray(reps.map(func(r): return str(r))))) + ", pick the weight"
	return LiftHistory.describe_sets(sets, fmt_w)


## The prepped entry of a lift on `date` ({name, sets, ss}), or null.
static func lift_on(settings: Dictionary, date: String, lift_name: String):
	var k = Xp.normalize_exercise(lift_name)
	for x in lifts_of(of(settings, date)):
		if Xp.normalize_exercise(str(x.name)) == k:
			return x
	return null


# ---------------------------------------------------------------------------
# The same muscles
# ---------------------------------------------------------------------------

## The body parts a workout works: those of its lifts, and those of the day's kind ("push": chest,
## shoulders, triceps) when it has one. Mobility and full-body work name none.
static func area_parts(lift_names: Array, kind: String = "") -> Array:
	var out = []
	for p in Missions.KIND_PARTS.get(kind, []):
		if not out.has(p):
			out.append(p)
	if kind == "upper":
		for k in ["push", "pull"]:
			for p in Missions.KIND_PARTS[k]:
				if not out.has(p):
					out.append(p)
	elif kind == "lower":
		for p in Missions.KIND_PARTS["legs"]:
			if not out.has(p):
				out.append(p)
	for n in lift_names:
		var p = Missions.part_of(str(n))
		# (on a day of a kind, a lift of another kind adds nothing: squats in a push day's prep made "same muscles"
		# offer leg lifts, 2026-12-16)
		var lk = Missions.kind_of(str(n))
		if kind != "" and lk != "" and not Missions.fits(lk, kind):
			continue
		if p != "" and p != "mobility" and p != "full" and not out.has(p):
			out.append(p)
	return out


## Lifts for those parts, to add with one tap: the player's own first (the most done first, one variation a
## movement: the one done last), then the library's staples of those areas (Missions.STAPLES). Never a
## movement already in `taken` (lift names), never physical therapy. [{"name", "part", "own": bool}].
static func area_lifts(parts: Array, sessions: Array, taken: Array, marks: Dictionary = {}, limit: int = 8) -> Array:
	if parts.is_empty():
		return []
	var taken_moves = {}
	for n in taken:
		taken_moves[Xp.normalize_exercise(Missions.move_of(str(n)))] = true
	var count = {}
	var last = {}
	for s in sessions:
		if str(s.get("discipline", "")) != "lift":
			continue
		for ex in s.get("exercises", []):
			var n = str(ex.get("name", ""))
			if LiftTrend.real_sets(ex.get("sets", [])).is_empty() or Pt.is_pt(marks, n):
				continue
			count[n] = int(count.get(n, 0)) + 1
			if str(s.get("date", "")) > str(last.get(n, "")):
				last[n] = str(s.get("date", ""))
	var own = count.keys().filter(func(n): return parts.has(Missions.part_of(str(n))))
	# One variation a movement: the one done last; then the movements done most.
	var best_of = {}
	for n in own:
		var mk = Xp.normalize_exercise(Missions.move_of(str(n)))
		if not best_of.has(mk) or str(last[n]) > str(last[best_of[mk]]):
			best_of[mk] = n
	var moves = best_of.keys()
	var total = {}
	for n in own:
		var mk2 = Xp.normalize_exercise(Missions.move_of(str(n)))
		total[mk2] = int(total.get(mk2, 0)) + int(count[n])
	moves.sort_custom(func(a, b): return int(total[a]) > int(total[b]) or (int(total[a]) == int(total[b]) and str(a) < str(b)))
	var out = []
	for mk3 in moves:
		if out.size() >= limit:
			break
		if taken_moves.has(mk3):
			continue
		taken_moves[mk3] = true
		out.append({"name": str(best_of[mk3]), "part": Missions.part_of(str(best_of[mk3])), "own": true})
	# The library's staples of those areas, taken in turn.
	var groups = []
	for p in parts:
		var g = str(Missions.GROUP.get(p, ""))
		if g != "" and not groups.has(g):
			groups.append(g)
	var longest = 0
	for g in groups:
		longest = maxi(longest, (Missions.STAPLES.get(g, []) as Array).size())
	for i in range(longest):
		for g in groups:
			if out.size() >= limit:
				return out
			var staples = Missions.STAPLES.get(g, [])
			if i >= staples.size():
				continue
			var e = LiftNames.movement(str(staples[i]))
			if e == null or not parts.has(str(e.part)):
				continue
			var mk4 = Xp.normalize_exercise(str(e.name))
			if taken_moves.has(mk4):
				continue
			taken_moves[mk4] = true
			out.append({"name": LiftNames.join(str(e.name), Missions.variation_for(e)), "part": str(e.part), "own": false})
	return out


# ---------------------------------------------------------------------------
# Goals: a record picked for a prepped lift (see the top)
# ---------------------------------------------------------------------------

## The goal of a prepped lift entry ({} when none).
static func goal_of(x) -> Dictionary:
	if x is Dictionary and x.get("goal") is Dictionary:
		return x.goal
	return {}


## What of a Challenges option is kept as a goal (not the tip or the chip's words).
static func clean_goal(o: Dictionary) -> Dictionary:
	var out = {}
	for k in ["type", "kind", "title", "name", "vibe", "words", "sub", "kg", "reps", "band", "sec", "n"]:
		if o.has(k):
			out[k] = o[k]
	return out


## `sets` with the goal `o` as the LAST set, marked "goal": true: the sets before it work up to it (2026-11-28,
## the user: "It should become the last set not the first... the first 2 sets should work towards it"). The other
## sets keep their numbers and lose any older mark, except that one which would ALREADY meet the goal is eased just
## under it (`ease_under`: a step lighter, or two reps fewer), so the last set is the one that goes for it.
## A day's total ("day_reps") has no one set: nothing is marked.
static func apply_goal(sets: Array, o: Dictionary, step_kg: float = 2.5) -> Array:
	var out = []
	for one in sets:
		var c = (one as Dictionary).duplicate()
		c.erase("goal")
		out.append(c)
	var type = str(o.get("type", ""))
	if Challenges.DAY_TYPES.has(type):
		return out
	if out.is_empty():
		out.append({"reps": START_REPS, "weightKg": 0.0})
	# (2026-11-30, the daily deck: a challenge of several sets sets them all up)
	var kg = float(o.get("kg", 0.0))
	var reps = int(o.get("reps", 0))
	var need = {"encore": maxi(2, int(o.get("n", 2))), "summit": 3, "prove_it": 2}.get(type, 0)
	if need > 0 and kg > 0.0:
		while out.size() < need:
			out.append((out[out.size() - 1] as Dictionary).duplicate())
		for k in range(out.size() - need, out.size()):
			var c: Dictionary = out[k]
			c.erase("band")
			c.erase("holdSec")
			var from_top = out.size() - 1 - k
			if type == "summit":
				# light, medium, the top: each a step or a tenth lighter, two reps more a step down
				var down = maxf(step_kg, kg * 0.1)
				c["weightKg"] = maxf(step_kg, kg - down * float(from_top))
				c["reps"] = reps + 2 * from_top
			else:
				c["weightKg"] = kg
				c["reps"] = reps
		out[out.size() - 1]["goal"] = true
		return out
	var last: Dictionary = out[out.size() - 1]
	match str(o.get("type", "")):
		"hold":
			last["holdSec"] = int(o.get("sec", 0))
		"set_reps":
			last["reps"] = int(o.get("reps", last.get("reps", 0)))
		_:
			last["reps"] = int(o.get("reps", last.get("reps", 0)))
			if str(o.get("band", "")) != "":
				last["band"] = str(o.band)
				last["weightKg"] = 0.0
			elif float(o.get("kg", 0.0)) > 0.0:
				last["weightKg"] = float(o.kg)
	last["goal"] = true
	for k in range(out.size() - 1):
		out[k] = ease_under(out[k], o, step_kg)
	return out


## A set that would meet the goal `o` on its own, eased just under it (a set before the goal set works up to it):
## a weight goal one step lighter (or a rep fewer when that is no weight at all), a rep record two reps fewer, a band
## goal two reps fewer, a hold five seconds shorter. Any other set comes back as it was.
static func ease_under(one: Dictionary, o: Dictionary, step_kg: float) -> Dictionary:
	var c = one.duplicate()
	if not Challenges.hit(o, [c]):
		return c
	match str(o.get("type", "")):
		"heavier", "ladder":
			if str(o.get("band", "")) == "" and float(o.get("kg", 0.0)) - step_kg > 0.0:
				c["weightKg"] = float(o.kg) - step_kg
			else:
				c["reps"] = maxi(1, int(o.get("reps", 1)) - 1)
		"hold":
			c["holdSec"] = maxi(5, int(o.get("sec", 10)) - 5)
		_:
			c["reps"] = maxi(1, int(o.get("reps", 2)) - 2)
	return c


## The day's prepped lifts to change: the prep there is, else one made from the day's plan (`plan_lifts`,
## as Missions.day_plan / Missions.ahead give them).
static func _lifts_for(settings: Dictionary, date: String, plan_lifts: Array, step_kg: float) -> Array:
	var have = lifts_of(of(settings, date))
	if not have.is_empty():
		return have.duplicate(true)
	# (`step_kg` is ONE lift's own jump (App.prep_goal / prep_way): the plan's other lifts are made with the usual
	# step, and a lift with a jump of its own carries it on its sets, Missions._tag_steps. A prep the game makes for
	# a way or a goal tapped on the Today card keeps the optional lifts, with their mark.)
	return from_plan(plan_lifts, Missions._step_kg("lb" if str(settings.get("weightUnit", "kg")) == "lb" else "kg"), true)


## The index of the prepped lift `lift_name` stands for: the same name, else the same movement
## (Missions.move_of); -1 when none.
static func _index_of(lifts: Array, lift_name: String) -> int:
	var k = Xp.normalize_exercise(lift_name)
	for i in range(lifts.size()):
		if Xp.normalize_exercise(str(lifts[i].name)) == k:
			return i
	var mk = Xp.normalize_exercise(Missions.move_of(lift_name))
	for i in range(lifts.size()):
		if Xp.normalize_exercise(Missions.move_of(str(lifts[i].name))) == mk:
			return i
	return -1


## The settings' preps with `o` (a Challenges option) as the goal of `lift_name` on `date` (the lift added to
## the prep when it is not in it); `o` empty takes the goal off again. The prep is made from the plan first
## when the day has none.
static func with_goal(settings: Dictionary, date: String, lift_name: String, o: Dictionary, today: String, plan_lifts: Array, step_kg: float, last_sets: Array = [], at_ms: int = 0) -> Dictionary:
	var lifts = _lifts_for(settings, date, plan_lifts, step_kg)
	var i = _index_of(lifts, lift_name)
	if i < 0:
		lifts.append({"name": lift_name, "sets": aim_of(last_sets, step_kg), "ss": 0})
		i = lifts.size() - 1
	var x: Dictionary = lifts[i]
	if Xp.normalize_exercise(str(x.name)) != Xp.normalize_exercise(lift_name):
		# Another variation of the movement was prepped: the goal is for this one.
		x = {"name": lift_name, "sets": aim_of(last_sets, step_kg), "ss": int(x.get("ss", 0))}
	if o.is_empty():
		x.erase("goal")
		var plain = []
		for one in x.get("sets", []):
			var c = (one as Dictionary).duplicate()
			c.erase("goal")
			plain.append(c)
		x["sets"] = plain
	else:
		x["goal"] = clean_goal(o)
		x["sets"] = apply_goal(x.get("sets", []), o, step_kg)
	lifts[i] = x
	return with_prep(settings, date, lifts, today, at_ms)


## The settings' preps with the prepped lift of `planned`'s movement done as `way` on `date` (its sets the
## aim after `last_sets`, its goal dropped: a goal belongs to one way). The prep is made from the plan first
## when the day has none; a lift not in it is added.
static func with_way(settings: Dictionary, date: String, planned: String, way: String, today: String, plan_lifts: Array, step_kg: float, last_sets: Array = [], at_ms: int = 0) -> Dictionary:
	var lifts = _lifts_for(settings, date, plan_lifts, step_kg)
	var i = _index_of(lifts, planned)
	var x = {"name": way, "sets": aim_of(last_sets, step_kg), "ss": 0}
	if i < 0:
		lifts.append(x)
	else:
		if Xp.normalize_exercise(str(lifts[i].name)) == Xp.normalize_exercise(way):
			return settings.get(KEY, {})
		x["ss"] = int(lifts[i].get("ss", 0))
		lifts[i] = x
	return with_prep(settings, date, lifts, today, at_ms)

