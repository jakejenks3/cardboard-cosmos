class_name DayDeck
extends RefCounted
## THE CHALLENGE DECK (2026-12-03, the user: "make the today tab just the exercises we prep with their individual
## missions, and the challenges at the bottom having little challenges that are separate based on what we prep...
## more unique and varied challenges, like beating a few different mission types or a few of the same type or total
## tonnage or estimated 1rm things... a bunch of variations to the challenges that get pulled based off the prepped
## workouts"). Pure.
##
## A day with strength lifts planned (the prep, else the game's plan) gets DECK_SIZE cards drawn from CARDS: each a
## small challenge about the WHOLE workout, not one lift (every lift has its own mission in its Today row). The draw
## is by the date: cards are put in an order made from the date and the card, and taken in turn, at most one of
## each family and at most one of heat 3. Whether a card can be drawn depends only on the plan and the log BEFORE
## today, so the deck does not change while the day is logged (editing the prep can change it, before the workout).
## A card already claimed today is always kept.
##
## Every card is a mission (the Quests shape, Missions._mission): id `t:<date>:deck:<card>`, discipline "lift",
## plus "deck": true, "card", "family", "name", "vibe" (what it is, a line), "ask" (its target in a few words, for
## a tile), "heat" 1-3; its XP is by heat (XP). Progress is worked out from today's sets, so it ticks by itself.
## Estimated one-rep maxes are said to be estimates in the words.
##
## Families and cards (CARDS):
##   mix       Mixed Bag (two kinds of lift mission), Double <kind> (the same kind on two lifts), Hat Trick (three
##             lift missions), Clean Sweep (every lift mission), Called Shot (the goals picked in the prep)
##   tonnage   Tonnage Target (the lifts' last times added up + 5%), Bigger <Push> Day (more than the last day of
##             that kind in a split)
##   strength  Strength Surge (a new best est. 1RM), Double Surge (two), Power Total (est. 1RMs added up)
##   volume    Rep River (reps), Set Stacker (sets), Bodyweight Blitz (bodyweight reps)
##   order     Fast Start (the first lift beats last time), Strong Finish (the last), Tag Team (both lifts of a
##             superset), Hold the Line (no lift worse than last time)
##   records   Record Hunter (a record), Record Double (on two lifts), Record Spree (three)
##   shape     Pyramid (three sets climbing), Back-Off Set (lighter after the top set, more reps), Straight Shooter
##             (two lifts as straight sets)
##   complete  By the Book (every prepped lift with all its sets), Beat 'Em All (every lift beats last time), Full
##             Coverage (3 sets for each of the day's muscles)

## The first day with a deck (2026-12-03, the user, after it was published mid-day: "Just make sure it doesn't
## override my workout from today, have it start that way and allow me to prep for tomorrow for it"). A day before
## it keeps the missions it had before the deck (Show up, three lift challenges at OLD_BEAT_XP, Record hunter:
## Missions.daily), so a day under way when the game was updated keeps what it showed and paid. `from_day` is FROM
## unless a test sets it ("" = every day has a deck).
const FROM = "2026-12-04"
static var from_day: String = FROM

const DECK_SIZE = 4
## Most cards of heat 3 in one day's deck.
const HOT_MAX = 1
const XP = {1: 150, 2: 200, 3: 300}
## [family, name, icon, heat, vibe]
const CARDS = {
	"mixed_bag": ["mix", "Mixed Bag", "dice", 2, "Variety is the spice: mix up your challenges."],
	"specialist": ["mix", "Specialist", "target", 2, "Pick your weapon and use it twice."],
	"hat_trick": ["mix", "Hat Trick", "crown", 2, "Three missions down in one session."],
	"clean_sweep": ["mix", "Clean Sweep", "star", 3, "Leave nothing on the board."],
	"called_shot": ["mix", "Called Shot", "target", 2, "You picked the goal. Now hit it."],
	"tonnage": ["tonnage", "Tonnage Target", "lift", 1, "Move more iron than last time."],
	"bigger_day": ["tonnage", "Bigger Day", "rocket", 2, "Outlift your last day of this kind."],
	"surge": ["strength", "Strength Surge", "bolt", 2, "Stronger than ever, on paper."],
	"double_surge": ["strength", "Double Surge", "bolt", 3, "Two lifts stronger than ever (estimated)."],
	"power_total": ["strength", "Power Total", "muscle", 2, "Your lifts' strength added up, beaten."],
	"rep_river": ["volume", "Rep River", "wave", 1, "Let the reps flow: more than last time."],
	"set_stacker": ["volume", "Set Stacker", "plus", 1, "Two more working sets than last time."],
	"bw_blitz": ["volume", "Bodyweight Blitz", "flame", 1, "Your own body is the weight: more reps."],
	"fast_start": ["order", "Fast Start", "arrow_up", 1, "Open strong: beat last time on the first lift."],
	"strong_finish": ["order", "Strong Finish", "flame", 1, "Save some for the end."],
	"tag_team": ["order", "Tag Team", "repeat", 2, "Both halves of your superset, better than last time."],
	"hold_line": ["order", "Hold the Line", "shield", 2, "No step back on any lift today."],
	"record_hunter": ["records", "Record Hunter", "trophy", 1, "Any record, any lift."],
	"record_double": ["records", "Record Double", "medal", 2, "Twice the bests, twice the bragging."],
	"record_spree": ["records", "Record Spree", "crown", 3, "A rampage of new bests."],
	"pyramid": ["shape", "Pyramid", "mountain", 1, "Climb: three sets, each heavier than the last."],
	"back_off": ["shape", "Back-Off Set", "arrow_down", 1, "After your top set, go lighter and beat its reps."],
	"straight_sets": ["shape", "Straight Shooter", "target", 1, "Same weight, same reps, every set: on two lifts."],
	"by_the_book": ["complete", "By the Book", "book", 2, "Your prep, done as written."],
	"beat_em_all": ["complete", "Beat 'Em All", "sword", 3, "No lift left behind."],
	"full_coverage": ["complete", "Full Coverage", "muscle", 1, "No muscle of the day left short."],
}
const FAMILIES = ["mix", "tonnage", "strength", "volume", "order", "records", "shape", "complete"]
## Tonnage Target asks for this much more than the last times added up; Rep River this share more.
const TONNAGE_MORE = 1.05
const REPS_MORE = 1.1
## A Back-Off Set is this much lighter than the top set, at least.
const BACK_OFF = 0.85
## Full Coverage: working sets a muscle of the day needs.
const COVER_SETS = 3


## The day's deck and the cards that were not drawn (the free swap takes from these first):
## {"deck": [missions], "spare": [missions]}. `lift_missions`: the day's lift challenge missions
## (Missions.daily's, with "options", "hit", "goal").
static func deal(today: String, plan: Dictionary, sessions: Array, marks: Dictionary, settings: Dictionary, lift_missions: Array, claims: Array) -> Dictionary:
	if not dealt_on(today):
		return {"deck": [], "spare": []}
	var ctx = context(today, plan, sessions, marks, settings, lift_missions)
	if ctx.rows.is_empty():
		return {"deck": [], "spare": []}
	var all = []
	for slug in CARDS:
		var m = card(str(slug), ctx, claims)
		if m != null:
			all.append(m)
	# The draw: claimed ones first (they stay), then in the order the date gives the cards.
	all.sort_custom(func(a, b):
		if bool(a.claimed) != bool(b.claimed):
			return bool(a.claimed)
		return _seed(today, str(a.card)) < _seed(today, str(b.card)))
	var deck = []
	var spare = []
	var fams = {}
	var hot = 0
	for m in all:
		var ok = deck.size() < DECK_SIZE and not fams.has(str(m.family)) and (int(m.heat) < 3 or hot < HOT_MAX)
		if ok or bool(m.claimed):
			deck.append(m)
			fams[str(m.family)] = true
			if int(m.heat) >= 3:
				hot += 1
		else:
			spare.append(m)
	return {"deck": deck, "spare": spare}


## Whether `day` has a deck (from FROM on; a day before it keeps the missions it had).
static func dealt_on(day: String) -> bool:
	return from_day == "" or day >= from_day


static func _seed(today: String, slug: String) -> int:
	return absi(("deck|%s|%s" % [today, slug]).hash())


## What the cards are worked out from: the plan's strength lifts as rows, today's exercises, the log before today.
static func context(today: String, plan: Dictionary, sessions: Array, marks: Dictionary, settings: Dictionary, lift_missions: Array) -> Dictionary:
	var before = sessions.filter(func(s): return str(s.get("date", "")) < today)
	var st = LiftLibrary.stats(before)
	var wu = str(settings.get("weightUnit", "kg"))
	var rows = []
	if not bool(plan.get("off", false)):
		for l in plan.get("lifts", []):
			if bool(l.get("pt", false)) or Missions.is_optional(l) or not (l.get("options") is Array) or (l.options as Array).is_empty():
				continue
			var main = l.options[0]
			var nm = str(main.name)
			var hist = _hist(st, settings, nm)
			var mode = LiftProgress.mode_of_sets(hist[0].get("sets", [])) if not hist.is_empty() else ""
			var done_as = Missions.lift_done(l, plan, sessions, today)
			var dn = done_as if done_as != "" else nm
			var sets = Sides.tag_sets(Missions.sets_on(sessions, dn, today), Sides.n(settings, dn))
			rows.append({"lift": l, "name": nm, "move": str(main.get("move", nm)), "hist": hist, "mode": mode,
				"done": done_as != "", "as": dn, "sets": sets, "dhist": hist if dn == nm else _hist(st, settings, dn),
				"ss": int(l.get("ss", 0)), "aim": l.get("aimSets", [])})
	# Today's strength exercises (PT and stretches aside), each with its sets (sides tagged) and its history.
	var ex = []
	for s in sessions:
		if str(s.get("date", "")) != today or str(s.get("discipline", "")) != "lift":
			continue
		for e in s.get("exercises", []):
			if Dosage.is_mobility(e, marks):
				continue
			var en = str(e.get("name", ""))
			var real = LiftTrend.real_sets(e.get("sets", []))
			if real.is_empty():
				continue
			ex.append({"name": en, "sets": Sides.tag_sets(real, Sides.n(settings, en)), "pairs": Pairs.n_ex(e), "hist": _hist(st, settings, en)})
	return {"today": today, "plan": plan, "rows": rows, "ex": ex, "sessions": sessions, "before": before, "marks": marks,
		"settings": settings, "wu": wu, "missions": lift_missions.filter(func(m): return not (m.get("options", []) as Array).is_empty())}


static func _hist(st: Dictionary, settings: Dictionary, nm: String) -> Array:
	var h = st.get(Xp.normalize_exercise(nm))
	if h == null:
		return []
	var out = []
	for d in h.history:
		if not LiftTrend.real_sets(d.get("sets", [])).is_empty():
			out.append(d)
	var k = Sides.n(settings, nm)
	return Sides.tagged(out, k) if k > 1 else out


# ---------------------------------------------------------------------------
# What a row did today
# ---------------------------------------------------------------------------

## Did the row's lift (as done today) beat its last time, or set a record?
static func beat(r: Dictionary) -> bool:
	if (r.sets as Array).is_empty() or (r.dhist as Array).is_empty():
		return false
	return str(LiftTrend.compare(r.sets, r.dhist).kind) == "up" or not LiftTrend.records(r.sets, r.dhist).is_empty()


## As good as last time or better (done, not lighter or fewer).
static func held(r: Dictionary) -> bool:
	if (r.sets as Array).is_empty() or (r.dhist as Array).is_empty():
		return false
	var k = str(LiftTrend.compare(r.sets, r.dhist).kind)
	return k == "up" or k == "same" or not LiftTrend.records(r.sets, r.dhist).is_empty()


static func best_e1rm(hist: Array) -> float:
	var best = 0.0
	for h in hist:
		best = maxf(best, float(LiftTrend.day(h.get("sets", [])).e1rm))
	return best


## The weight on the bar or in the hands, times reps (dumbbells typed per dumbbell count both: `pairs`).
static func lifted(sets: Array, pairs: int = 1) -> float:
	var t = 0.0
	for one in sets:
		t += float(one.get("reps", 0)) * maxf(0.0, float(one.get("weightKg", 0))) * float(pairs)
	return t


## Three sets in a row, each heavier than the one before.
static func climbs(sets: Array) -> bool:
	var run = 1
	for i in range(1, sets.size()):
		if float(sets[i].get("weightKg", 0)) > float(sets[i - 1].get("weightKg", 0)) + LiftTrend.SAME_KG:
			run += 1
			if run >= 3:
				return true
		else:
			run = 1
	return false


## A set after the heaviest one, at least BACK_OFF lighter, with more reps than the heaviest.
static func backs_off(sets: Array) -> bool:
	var top = -1
	for i in range(sets.size()):
		if top < 0 or float(sets[i].get("weightKg", 0)) > float(sets[top].get("weightKg", 0)) + LiftTrend.SAME_KG:
			top = i
	if top < 0 or float(sets[top].get("weightKg", 0)) <= 0.0:
		return false
	var tk = float(sets[top].get("weightKg", 0))
	for i in range(top + 1, sets.size()):
		var w = float(sets[i].get("weightKg", 0))
		if w > 0.0 and w <= tk * BACK_OFF + 1e-6 and int(sets[i].get("reps", 0)) > int(sets[top].get("reps", 0)):
			return true
	return false


## Three sets or more, all at one weight (over nothing) and one number of reps.
static func straight(sets: Array) -> bool:
	if sets.size() < 3 or float(sets[0].get("weightKg", 0)) <= 0.0:
		return false
	for one in sets:
		if absf(float(one.get("weightKg", 0)) - float(sets[0].get("weightKg", 0))) > LiftTrend.SAME_KG or int(one.get("reps", 0)) != int(sets[0].get("reps", 0)):
			return false
	return true


static func _bw_reps(sets: Array) -> int:
	var n = 0
	for one in sets:
		if float(one.get("weightKg", 0)) <= 0.0 and not Bands.is_band(one) and not LiftTrend.is_hold(one):
			n += int(one.get("reps", 0))
	return n


static func _w(ctx: Dictionary, kg: float) -> String:
	return Fmt.fmt_weight(kg, str(ctx.wu), 0)


## A weight in the player's unit rounded up to `step` of that unit, back in kg.
static func _round_up(kg: float, wu: String, step: float) -> float:
	var v = Fmt.kg_to_unit(kg, wu)
	return Fmt.unit_to_kg(ceilf(v / step) * step, wu)


static func _names(rows: Array, most: int = 3) -> String:
	var n = rows.map(func(r): return Missions.short_name(str(r.name)))
	if n.size() > most:
		return ", ".join(PackedStringArray(n.slice(0, most))) + " and %d more" % (n.size() - most)
	return ", ".join(PackedStringArray(n))


# ---------------------------------------------------------------------------
# The cards
# ---------------------------------------------------------------------------

## One card as a mission, or null when the day does not allow it.
static func card(slug: String, ctx: Dictionary, claims: Array):
	var today = str(ctx.today)
	var rows: Array = ctx.rows
	var had = rows.filter(func(r): return not (r.hist as Array).is_empty())
	var heavy = had.filter(func(r): return str(r.mode) == "kg")
	var lm: Array = ctx.missions
	var title = str(CARDS[slug][1])
	var heat = int(CARDS[slug][3])
	var ask = ""
	var desc = ""
	var target = 1.0
	var progress = 0.0
	var unit = ""
	match slug:
		"mixed_bag":
			var offered = {}
			for m in lm:
				for o in m.options:
					offered[str(o.type)] = true
			if lm.size() < 2 or offered.size() < 2:
				return null
			var hit = {}
			for m in lm:
				for ht in m.get("hit", []):
					if str(ht) != "other":
						hit[str(ht)] = true
			var two = offered.keys().slice(0, 2).map(func(t): return str(Challenges.NAMES.get(str(t), t)))
			target = 2
			progress = mini(2, hit.size())
			ask = "2 kinds of lift mission"
			desc = "Finish lift missions of two different kinds: say a %s on one lift and a %s on another." % [two[0], two[1]]
		"specialist":
			var per = {}
			for m in lm:
				var seen = {}
				for o in m.options:
					var ot = str(o.type)
					if not seen.has(ot):
						seen[ot] = true
						per[ot] = int(per.get(ot, 0)) + 1
			var types = per.keys().filter(func(k): return int(per[k]) >= 2)
			if types.is_empty():
				return null
			types.sort()
			var t = str(types[_seed(today, "specialist") % types.size()])
			var nm = str(Challenges.NAMES.get(t, t))
			var on = lm.filter(func(m): return (m.options as Array).any(func(o): return str(o.type) == t))
			title = "Double %s" % nm
			heat = 3 if int(Challenges.HEAT.get(t, 2)) >= 3 else 2
			target = 2
			progress = mini(2, on.filter(func(m): return (m.get("hit", []) as Array).has(t)).size())
			ask = "%s on 2 lifts" % nm
			desc = "Do the %s challenge on two lifts. It is offered on %s." % [nm, ", ".join(PackedStringArray(on.map(func(m): return Missions.short_name(str(m.lift)))))]
		"hat_trick":
			if lm.size() < 3:
				return null
			target = 3
			progress = mini(3, lm.filter(func(m): return bool(m.done)).size())
			ask = "3 lift missions done"
			desc = "Finish three of today's lift missions (any record of each)."
		"clean_sweep":
			if lm.size() < 4:
				return null
			target = lm.size()
			progress = lm.filter(func(m): return bool(m.done)).size()
			ask = "All %d lift missions" % lm.size()
			desc = "Finish every lift mission of the day: all %d." % lm.size()
		"called_shot":
			var goals = lm.filter(func(m): return m.get("goal") is Dictionary and not (m.goal as Dictionary).is_empty())
			if goals.is_empty():
				return null
			heat = 2 if goals.size() == 1 else 3
			target = goals.size()
			progress = goals.filter(func(m): return (m.get("hit", []) as Array).has(str(m.goal.get("type", "")))).size()
			ask = "Hit your goal" if goals.size() == 1 else "Hit your %d goals" % goals.size()
			desc = "Hit the goal%s you picked in your prep: %s." % ["" if goals.size() == 1 else "s", "; ".join(PackedStringArray(goals.map(func(m): return "%s, %s" % [Missions.short_name(str(m.lift)), str(m.goal.get("words", m.goal.get("title", "")))])))]
		"tonnage":
			var planned = 0.0
			for r in heavy:
				planned += lifted(LiftTrend.real_sets(r.hist[0].get("sets", [])), Pairs.n_of(str(r.name)))
			if planned < 300.0:
				return null
			var step = 500.0 if Fmt.kg_to_unit(planned, str(ctx.wu)) >= 5000.0 else 100.0
			target = _round_up(planned * TONNAGE_MORE, str(ctx.wu), step)
			for e in ctx.ex:
				progress += lifted(e.sets, int(e.pairs))
			unit = "kg"
			ask = "Lift %s in all" % _w(ctx, target)
			desc = "Lift %s in all today: last time's sets of %s added up, and 5%% more. Bars, plates, dumbbells and stacks count; your body weight does not." % [_w(ctx, target), _names(heavy)]
		"bigger_day":
			var kind = str(ctx.plan.get("kind", ""))
			var cycle = ctx.plan.get("cycle", [])
			if kind == "" or not (cycle is Array) or cycle.is_empty():
				return null
			var by_day = {}
			for s in ctx.before:
				if str(s.get("discipline", "")) == "lift":
					var d = str(s.get("date", ""))
					if not by_day.has(d):
						by_day[d] = []
					by_day[d].append_array(s.get("exercises", []))
			var days = by_day.keys()
			days.sort()
			days.reverse()
			var last_day = ""
			var moved = 0.0
			for d in days:
				if Missions.kind_of_day(by_day[d], cycle, ctx.marks) == kind:
					for e in by_day[d]:
						if not Dosage.is_mobility(e, ctx.marks):
							moved += lifted(LiftTrend.real_sets(e.get("sets", [])), Pairs.n_ex(e))
					last_day = str(d)
					break
			if last_day == "" or moved < 300.0:
				return null
			title = "Bigger %s" % str(Missions.KIND_NAMES.get(kind, "Day")).capitalize()
			target = _round_up(moved + 1.0, str(ctx.wu), 10.0)
			for e in ctx.ex:
				progress += lifted(e.sets, int(e.pairs))
			unit = "kg"
			ask = "Over %s" % _w(ctx, target)
			desc = "Lift more than your last %s (%s: %s in all). Bars, plates, dumbbells and stacks count." % [str(Missions.KIND_NAMES.get(kind, "day")).to_lower(), Dates.format_date(last_day, {"weekday": "short", "month": "short", "day": "numeric"}), _w(ctx, moved)]
		"surge", "double_surge":
			var need = 1 if slug == "surge" else 2
			if heavy.size() < (1 if need == 1 else 3):
				return null
			var n = 0
			for r in heavy:
				var b = best_e1rm(r.dhist)
				if b > 0.0 and float(LiftTrend.day(r.sets).e1rm) > b + 0.01:
					n += 1
			target = need
			progress = mini(need, n)
			ask = "New best est. 1RM" if need == 1 else "2 new best est. 1RMs"
			desc = ("A new best estimated one-rep max on %s of today's lifts (%s). It is worked out from a set's weight and reps: an estimate, not a lift." %
				["one" if need == 1 else "two", _names(heavy)])
		"power_total":
			if heavy.size() < 2:
				return null
			var three = heavy.slice(0, 3)
			var last_sum = 0.0
			for r in three:
				last_sum += float(LiftTrend.day(r.hist[0].get("sets", [])).e1rm)
			if last_sum <= 0.0:
				return null
			target = _round_up(last_sum + 0.5, str(ctx.wu), 1.0)
			for r in three:
				progress += float(LiftTrend.day(r.sets).e1rm)
			unit = "kg"
			ask = "Est. 1RMs over %s" % _w(ctx, target)
			desc = "Estimated one-rep maxes of %s added up: more than last time's %s. Estimates from your sets' weight and reps, not lifts." % [_names(three), _w(ctx, last_sum)]
		"rep_river":
			var planned_r = 0
			for r in had:
				if str(r.mode) != "sec":
					planned_r += int(LiftTrend.day(r.hist[0].get("sets", [])).reps)
			if planned_r < 30:
				return null
			target = ceilf(planned_r * REPS_MORE / 5.0) * 5.0
			for e in ctx.ex:
				for one in e.sets:
					if not LiftTrend.is_hold(one):
						progress += float(one.get("reps", 0))
			unit = "reps"
			ask = "%d reps in all" % int(target)
			desc = "Do %d reps in all today: last time's reps on these lifts, and 10%% more." % int(target)
		"set_stacker":
			var planned_s = 0
			for r in had:
				planned_s += int(LiftTrend.day(r.hist[0].get("sets", [])).sets)
			if planned_s < 6:
				return null
			target = planned_s + 2
			for e in ctx.ex:
				progress += float(e.sets.size())
			unit = "sets"
			ask = "%d working sets" % int(target)
			desc = "Do %d working sets today, two more than last time's on these lifts." % int(target)
		"bw_blitz":
			var bw = had.filter(func(r): return str(r.mode) == "bw")
			if bw.is_empty():
				return null
			var last_r = 0
			for r in bw:
				last_r += _bw_reps(LiftTrend.real_sets(r.hist[0].get("sets", [])))
			target = last_r + 5
			for e in ctx.ex:
				progress += float(_bw_reps(e.sets))
			unit = "reps"
			ask = "%d bodyweight reps" % int(target)
			desc = "Do %d bodyweight reps today (%s): five more than last time." % [int(target), _names(bw)]
		"fast_start", "strong_finish":
			if had.size() < 2:
				return null
			var r = had[0] if slug == "fast_start" else had[had.size() - 1]
			progress = 1 if beat(r) else 0
			ask = "Beat %s" % Missions.short_name(str(r.name))
			desc = ("Beat last time on your first lift, %s: more weight, more reps or a record." if slug == "fast_start" else "Beat last time on your last lift, %s: finish strong.") % Missions.short_name(str(r.name))
		"tag_team":
			var pair = []
			for i in range(had.size() - 1):
				if int(had[i].ss) > 0 and int(had[i].ss) == int(had[i + 1].ss):
					pair = [had[i], had[i + 1]]
					break
			if pair.is_empty():
				return null
			target = 2
			progress = pair.filter(func(r): return beat(r)).size()
			ask = "Both beat last time"
			desc = "Beat last time on both lifts of your superset: %s and %s." % [Missions.short_name(str(pair[0].name)), Missions.short_name(str(pair[1].name))]
		"hold_line":
			if had.size() < 3:
				return null
			target = had.size()
			progress = had.filter(func(r): return held(r)).size()
			ask = "All %d at last time or better" % had.size()
			desc = "No step back: every lift today (%s) as good as last time or better." % _names(had)
		"record_hunter", "record_double", "record_spree":
			var need_r = {"record_hunter": 1, "record_double": 2, "record_spree": 3}[slug]
			if had.size() < {"record_hunter": 1, "record_double": 3, "record_spree": 4}[slug]:
				return null
			var n_r = 0
			for e in ctx.ex:
				if Challenges.any_record(e.sets, e.hist):
					n_r += 1
			target = need_r
			progress = mini(need_r, n_r)
			ask = "A record" if need_r == 1 else "Records on %d lifts" % need_r
			desc = ("Set any record today: heavier than ever, or more reps at a weight than ever, on any lift." if need_r == 1
				else "Set a record on %d different lifts today: heavier than ever, or more reps at a weight than ever." % need_r)
		"pyramid", "back_off":
			if heavy.is_empty():
				return null
			progress = 1 if ctx.ex.any(func(e): return climbs(e.sets) if slug == "pyramid" else backs_off(e.sets)) else 0
			ask = "3 sets climbing" if slug == "pyramid" else "A back-off set"
			desc = ("On any lift, three sets in a row, each heavier than the one before." if slug == "pyramid"
				else "After your heaviest set on a lift, drop the weight by 15% or more and do more reps than that set.")
		"straight_sets":
			if heavy.size() < 3:
				return null
			target = 2
			progress = mini(2, ctx.ex.filter(func(e): return straight(e.sets)).size())
			ask = "2 lifts as straight sets"
			desc = "Two lifts done as straight sets: three sets or more, all at one weight and one number of reps."
		"by_the_book":
			if not bool(ctx.plan.get("prepped", false)) or rows.size() < 2:
				return null
			target = rows.size()
			progress = rows.filter(func(r): return (r.sets as Array).size() >= maxi(1, LiftTrend.real_sets(r.aim if r.aim is Array else []).size())).size()
			ask = "All %d prepped lifts" % rows.size()
			desc = "Every lift of your prep, with all its sets: %s." % _names(rows)
		"beat_em_all":
			if had.size() < 3:
				return null
			target = had.size()
			progress = had.filter(func(r): return beat(r)).size()
			ask = "All %d beat last time" % had.size()
			desc = "Beat last time on every lift today: %s." % _names(had)
		"full_coverage":
			var parts = []
			for r in rows:
				var p = Dose.main_part(str(r.name))
				if p != "" and not parts.has(p):
					parts.append(p)
			if parts.size() < 2:
				return null
			var got = {}
			for e in ctx.ex:
				var p2 = Dose.main_part(str(e.name))
				got[p2] = int(got.get(p2, 0)) + (e.sets as Array).size()
			target = parts.size()
			progress = parts.filter(func(p): return int(got.get(p, 0)) >= COVER_SETS).size()
			ask = "%d sets for each muscle" % COVER_SETS
			desc = "At least %d working sets for each of today's muscles: %s." % [COVER_SETS, ", ".join(PackedStringArray(parts.map(func(p): return Dose.part_name(str(p)).to_lower())))]
		_:
			return null
	return Missions._mission("t:%s:deck:%s" % [today, slug], "daily", today, title, desc, str(CARDS[slug][2]), "lift",
		target, progress, unit, int(XP.get(heat, 200)), claims,
		{"deck": true, "card": slug, "family": str(CARDS[slug][0]), "name": str(CARDS[slug][1]), "vibe": str(CARDS[slug][4]), "ask": ask, "heat": heat})
