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
## THE CARDS, REMADE (2026-12-04, the user: "Your challenge additions didn't really do anything, all they were was
## 'be better', which is already what daily missions are for individual ones. Get more creative with them, do some
## research and look at video games etc as examples"). No card asks to beat last time, a record or an estimate any
## more: every lift's own mission does that. Each card asks for a SHAPE of workout, the way a game gives a run a
## twist: Balatro's poker hands and boss rules, darts' exact scores, Hitman's discoveries, a fighting game's combos,
## Slay the Spire's daily modifiers, Monster Hunter's parts (the weekly boss). Families and cards (CARDS):
##   poker      the rep counts of the day's sets as hands: Full House (3 sets of one rep count and 2 of another on
##              a lift), Straight (five rep counts in a row across the day), Four of a Kind (four sets at one weight
##              and one rep count), Blackjack (a lift's reps add up to exactly 21), Flush (three lifts, every set
##              at the same rep count)
##   bullseye   exact numbers, over is a bust: Hundred Club (exactly 100 reps in the workout), Half Century (one
##              lift, exactly 50 reps), Lucky Sevens (a set of 7 on three lifts), Copycat (a lift exactly as last time)
##   rule       a rule for the day: Free Weight Day (four lifts with free weights or the body), One Side at a Time
##              (a single-arm or single-leg lift), Iron Twins (two lifts at the same top weight), Odd Squad (nine
##              sets of an odd number of reps), By the Book (the prep as written)
##   explore    Explorer (a movement never done), New Angle (a new variation of one done), Old Friend (a lift not
##              done in OLD_DAYS), Wild Card (a lift not on today's plan)
##   combo      supersets: Push-Pull Combo, Giant Set (three lifts in one), Combo Chain (two supersets)
##   shape      Pyramid (three sets climbing), Back-Off Set, Drop Set (three sets going lighter, reps holding),
##              Five by Five
##   endurance  Century (100 reps of one movement), Deep Water (a set of 20+), Full Coverage (3 sets a muscle)
##   hunt       the weekly boss (WeeklyBoss): Boss Hunt (hit two of its parts today), Part Breaker (break one today)
## What can be drawn still depends only on the plan and the log before today (and the boss's parts as the day
## began). Progress is read from today's sets; an exact card (Hundred Club, Half Century, Blackjack) shows how close
## it is and goes back to 0 once it is over (a bust).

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
	"full_house": ["poker", "Full House", "crown", 2, "Poker night: three sets of one rep count, two of another."],
	"straight": ["poker", "Straight", "road", 2, "Five rep counts in a row today, like 6, 7, 8, 9, 10."],
	"four_kind": ["poker", "Four of a Kind", "gem", 1, "Four sets on one lift, one weight, one rep count."],
	"blackjack": ["poker", "Blackjack", "dice", 1, "A lift's reps add up to exactly 21. Over is a bust."],
	"flush": ["poker", "Flush", "star", 2, "Three lifts, every set at one rep count."],
	"hundred": ["bullseye", "Hundred Club", "target", 3, "Exactly 100 reps in the whole workout. Not 99, not 101."],
	"half_century": ["bullseye", "Half Century", "target", 2, "One lift, exactly 50 reps. Plan the last set."],
	"sevens": ["bullseye", "Lucky Sevens", "star", 1, "A set of exactly 7 reps on three different lifts."],
	"copycat": ["bullseye", "Copycat", "repeat", 1, "One lift done exactly as last time: every weight, every rep."],
	"free_weights": ["rule", "Free Weight Day", "lift", 2, "Today's rule: dumbbells, barbells, kettlebells and your body."],
	"one_side": ["rule", "One Side at a Time", "body", 1, "Today's rule: one lift done one arm or one leg at a time."],
	"iron_twins": ["rule", "Iron Twins", "scale", 2, "Two different lifts at the same top weight."],
	"odd_squad": ["rule", "Odd Squad", "dice", 1, "Odd numbers only: 5, 7, 9 reps a set."],
	"by_the_book": ["rule", "By the Book", "book", 2, "Your prep, done as written."],
	"explorer": ["explore", "Explorer", "map", 2, "A movement you have never done. Go find one."],
	"new_angle": ["explore", "New Angle", "globe", 1, "A new variation of a movement you know."],
	"old_friend": ["explore", "Old Friend", "heart", 1, "Bring back a lift you have not done in a month."],
	"wild_card": ["explore", "Wild Card", "question", 1, "Go off script: a lift that is not on today's plan."],
	"push_pull": ["combo", "Push-Pull Combo", "repeat", 1, "Superset a push with a pull."],
	"giant_set": ["combo", "Giant Set", "rocket", 2, "Three lifts in one superset, round after round."],
	"combo_chain": ["combo", "Combo Chain", "flame", 2, "Two supersets in one workout."],
	"pyramid": ["shape", "Pyramid", "mountain", 1, "Climb: three sets, each heavier than the last."],
	"back_off": ["shape", "Back-Off Set", "arrow_down", 1, "After your top set, go lighter and beat its reps."],
	"drop_set": ["shape", "Drop Set", "wave", 1, "Three sets going lighter, the reps holding or climbing."],
	"five_by_five": ["shape", "Five by Five", "plate", 2, "The classic: five sets of five at one weight."],
	"century": ["endurance", "Century", "medal", 2, "100 reps of one movement today."],
	"deep_water": ["endurance", "Deep Water", "wave", 1, "One long set: 20 reps or more."],
	"full_coverage": ["endurance", "Full Coverage", "muscle", 1, "No muscle of the day left short."],
	"boss_hunt": ["hunt", "Boss Hunt", "sword", 2, "Chip two parts of this week's boss today."],
	"boss_break": ["hunt", "Part Breaker", "skull", 3, "Break a part of this week's boss today."],
}
const FAMILIES = ["poker", "bullseye", "rule", "explore", "combo", "shape", "endurance", "hunt"]
## A Back-Off Set is this much lighter than the top set, at least.
const BACK_OFF = 0.85
## Full Coverage: working sets a muscle of the day needs.
const COVER_SETS = 3
## Old Friend: a lift last done this many days ago or more (and done at least twice).
const OLD_DAYS = 30
## Words in a lift's name that say it is done one arm or one leg at a time.
const ONE_SIDE_WORDS = ["single", "one arm", "one-arm", "1 arm", "one leg", "split squat", "lunge", "step-up", "step up", "bulgarian", "pistol", "unilateral", "kickstand", "staggered"]
## What a lift needs (GymKit) that makes it no free-weight lift.
const NOT_FREE = ["cable", "machines", "smith", "leg_press", "ghd"]


## The day's deck and the cards that were not drawn (the free swap takes from these first):
## {"deck": [missions], "spare": [missions]}. `lift_missions`: the day's lift challenge missions
## (Missions.daily's, with "options", "hit", "goal").
## `boss`: the weekly boss's record of today's week (WeeklyBoss.record), or null: the hunt cards need it.
static func deal(today: String, plan: Dictionary, sessions: Array, marks: Dictionary, settings: Dictionary, lift_missions: Array, claims: Array, boss = null) -> Dictionary:
	if not dealt_on(today):
		return {"deck": [], "spare": []}
	var ctx = context(today, plan, sessions, marks, settings, lift_missions, boss)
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
static func context(today: String, plan: Dictionary, sessions: Array, marks: Dictionary, settings: Dictionary, lift_missions: Array, boss = null) -> Dictionary:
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
			var ss = str(e.get("superset", ""))
			ex.append({"name": en, "sets": Sides.tag_sets(real, Sides.n(settings, en)), "pairs": Pairs.n_ex(e), "hist": _hist(st, settings, en),
				"group": ("%s|%s" % [str(s.get("id", "")), ss]) if ss != "" else ""})
	# What was done before today: every lift's last day and times, every movement.
	var known = {}
	var moves = {}
	for k in st:
		var row = st[k]
		known[k] = {"name": str(row.name), "last": str(row.last), "count": int(row.count)}
		moves[Xp.normalize_exercise(Missions.move_of(str(row.name)))] = true
	return {"today": today, "plan": plan, "rows": rows, "ex": ex, "sessions": sessions, "before": before, "marks": marks,
		"settings": settings, "wu": wu, "missions": lift_missions.filter(func(m): return not (m.get("options", []) as Array).is_empty()),
		"known": known, "moves": moves, "boss": boss}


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


## Was a row's lift done as the prep wrote it: not swapped in for another (`from`), and done as itself, not another way?
static func as_prepped(r: Dictionary) -> bool:
	return str(r.lift.get("from", "")) == "" and bool(r.done) and Xp.normalize_exercise(str(r.as)) == Xp.normalize_exercise(str(r.name))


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
	var ex: Array = ctx.ex
	var title = str(CARDS[slug][1])
	var heat = int(CARDS[slug][3])
	var ask = ""
	var desc = ""
	var target = 1.0
	var progress = 0.0
	var unit = ""
	var planned_sets = 0
	var planned_reps = 0
	for r in had:
		var last = LiftTrend.real_sets(r.hist[0].get("sets", []))
		planned_sets += last.size()
		if str(r.mode) != "sec":
			planned_reps += int(LiftTrend.day(last).reps)
	match slug:
		"full_house":
			if had.is_empty():
				return null
			progress = 1 if ex.any(func(e): return full_house(e.sets)) else 0
			ask = "3 sets of one rep count + 2 of another"
			desc = "On one lift: three sets of one rep count and two of another, like 8, 8, 8 and then 6, 6 (heavier for the last two)."
		"straight":
			if planned_sets < 5:
				return null
			target = 5
			progress = mini(5, run_of_reps(ex))
			ask = "5 rep counts in a row"
			desc = "Across today's sets, five rep counts in a row: 6, 7, 8, 9 and 10 reps, or 4 to 8, or 10 to 14. Any lifts, any order."
		"four_kind":
			if heavy.is_empty():
				return null
			progress = 1 if ex.any(func(e): return of_a_kind(e.sets) >= 4) else 0
			ask = "4 sets, one weight, one rep count"
			desc = "Four sets on one lift at the same weight and the same reps: 4 x 8 at one weight, say."
		"blackjack":
			if had.is_empty():
				return null
			target = 21
			progress = _closest(ex, 21)
			unit = "reps"
			ask = "A lift's reps add to exactly 21"
			desc = "Pick a lift and make its reps add up to exactly 21: 7, 7, 7, or 10, 6, 5. Over 21 is a bust."
		"flush":
			if had.size() < 3:
				return null
			target = 3
			progress = mini(3, flush_count(ex))
			ask = "3 lifts, every set one rep count"
			desc = "Three lifts where every set has the same number of reps, and the same number on all three: all 8s, or all 10s."
		"hundred":
			if planned_reps < 60 or planned_reps > 220:
				return null
			target = 100
			var total = 0
			for e in ex:
				total += _reps(e.sets)
			progress = total if total <= 100 else 0
			unit = "reps"
			ask = "Exactly 100 reps in all"
			desc = "Exactly 100 reps in the whole workout (holds aside). Count as you go and make the last set land it. Over 100 is a bust."
		"half_century":
			if had.is_empty():
				return null
			target = 50
			progress = _closest(ex, 50)
			unit = "reps"
			ask = "One lift, exactly 50 reps"
			desc = "Make one lift's reps add up to exactly 50: 5 sets of 10, or 12, 12, 10, 8, 8. Over is a bust."
		"sevens":
			if had.size() < 3:
				return null
			target = 3
			progress = mini(3, ex.filter(func(e): return (e.sets as Array).any(func(one): return int(one.get("reps", 0)) == 7 and not LiftTrend.is_hold(one))).size())
			ask = "A set of 7 on 3 lifts"
			desc = "A set of exactly 7 reps on three different lifts."
		"copycat":
			var cands = had.filter(func(r): return str(r.mode) == "kg" or str(r.mode) == "bw")
			if cands.is_empty():
				return null
			progress = 1 if cands.any(func(r): return same_sets(r.sets, LiftTrend.real_sets(r.dhist[0].get("sets", [])) if not (r.dhist as Array).is_empty() else [])) else 0
			ask = "A lift exactly as last time"
			desc = "Do one lift exactly as last time: as many sets, every weight and every rep the same. Control, not more. (%s)" % _names(cands)
		"free_weights":
			if rows.size() < 3:
				return null
			target = 4
			progress = mini(4, ex.filter(func(e): return is_free(str(e.name))).size())
			ask = "4 free-weight lifts"
			desc = "Four lifts with dumbbells, barbells, kettlebells or your body weight today. Cables and machines do not count (swap one for its free-weight way)."
		"one_side":
			if had.is_empty():
				return null
			progress = 1 if ex.any(func(e): return one_sided(str(e.name), ctx.settings)) else 0
			ask = "A one-arm or one-leg lift"
			desc = "One lift done one side at a time: a single-arm row or press, a lunge, a split squat, a step-up, a single-leg RDL..."
		"iron_twins":
			if heavy.size() < 2:
				return null
			progress = 1 if twins(ex) else 0
			ask = "2 lifts at one top weight"
			desc = "Two different lifts whose heaviest set is the same weight (each dumbbell as typed)."
		"odd_squad":
			if planned_sets < 9:
				return null
			target = 9
			var odd = 0
			for e in ex:
				for one in e.sets:
					if int(one.get("reps", 0)) % 2 == 1 and not LiftTrend.is_hold(one):
						odd += 1
			progress = mini(9, odd)
			unit = "sets"
			ask = "9 sets of odd reps"
			desc = "Nine sets of an odd number of reps today: 5, 7, 9, 11..."
		"by_the_book":
			if not bool(ctx.plan.get("prepped", false)) or rows.size() < 2:
				return null
			target = rows.size()
			# (2026-12-05, the user, after a swap: "And I got the mission for doing my lifts as prepped") The prep AS
			# WRITTEN: a lift swapped in for the prepped one (Prep.with_swap, `from`) or the lift done another way
			# does not count.
			progress = rows.filter(func(r): return as_prepped(r) and (r.sets as Array).size() >= maxi(1, LiftTrend.real_sets(r.aim if r.aim is Array else []).size())).size()
			ask = "All %d prepped lifts" % rows.size()
			desc = "Every lift of your prep as written, with all its sets: %s. A lift swapped or done another way does not count." % _names(rows)
			var swapped = rows.filter(func(r): return str(r.lift.get("from", "")) != "")
			if not swapped.is_empty():
				desc += " Swapped today: %s." % ", ".join(PackedStringArray(swapped.map(func(r): return "%s for %s" % [Missions.short_name(str(r.name)), Missions.short_name(str(r.lift.from))])))
		"explorer":
			if rows.is_empty():
				return null
			progress = 1 if ex.any(func(e): return not ctx.moves.has(Xp.normalize_exercise(Missions.move_of(str(e.name))))) else 0
			ask = "A movement never done"
			var nw = ctx.plan.get("new")
			desc = "A movement you have never logged%s. Any variation counts." % ((", like %s" % Missions.short_name(str(nw.name))) if nw is Dictionary and str(nw.get("name", "")) != "" else "")
		"new_angle":
			if had.is_empty():
				return null
			progress = 1 if ex.any(func(e): return ctx.moves.has(Xp.normalize_exercise(Missions.move_of(str(e.name)))) and not ctx.known.has(Xp.normalize_exercise(str(e.name)))) else 0
			ask = "A new variation"
			desc = "A movement you know, done a way you have never logged: another grip, angle, bench, cable or dumbbell. %s" % _ways_hint(had)
		"old_friend":
			var olds = old_friends(ctx)
			if olds.is_empty():
				return null
			var keys = olds.map(func(o): return Xp.normalize_exercise(str(o.name)))
			progress = 1 if ex.any(func(e): return keys.has(Xp.normalize_exercise(str(e.name)))) else 0
			ask = "A lift from a month ago"
			desc = "Bring back a lift you have not done in %d days or more: %s." % [OLD_DAYS, ", ".join(PackedStringArray(olds.slice(0, 3).map(func(o): return "%s (%s)" % [Missions.short_name(str(o.name)), Dates.format_date(str(o.last), {"month": "short", "day": "numeric"})])))]
		"wild_card":
			if rows.size() < 2:
				return null
			var planned = {}
			for r in rows:
				planned[Xp.normalize_exercise(Missions.move_of(str(r.name)))] = true
				for o in r.lift.get("options", []):
					planned[Xp.normalize_exercise(Missions.move_of(str(o.name)))] = true
			progress = 1 if ex.any(func(e): return not planned.has(Xp.normalize_exercise(Missions.move_of(str(e.name))))) else 0
			ask = "A lift not on the plan"
			desc = "Add a lift that is not on today's plan, nor a way of one: something you feel like, or what the gym has free."
		"push_pull", "giant_set", "combo_chain":
			var need = {"push_pull": 2, "giant_set": 3, "combo_chain": 4}[slug]
			if had.size() < need:
				return null
			var groups = supersets(ex)
			if slug == "push_pull":
				progress = 1 if groups.any(func(g): return g.any(func(n): return Missions.kind_of(str(n)) == "push") and g.any(func(n): return Missions.kind_of(str(n)) == "pull")) else 0
				ask = "Superset a push and a pull"
				desc = "A superset with a push lift and a pull lift, one set of each in turn (link them with the card's More key in the Log tab)."
			elif slug == "giant_set":
				progress = 1 if groups.any(func(g): return g.size() >= 3) else 0
				ask = "3 lifts in one superset"
				desc = "Three lifts linked in one superset, a set of each in turn (link them with the card's More key in the Log tab)."
			else:
				target = 2
				progress = mini(2, groups.size())
				ask = "2 supersets"
				desc = "Two supersets in one workout (link lifts with the card's More key in the Log tab)."
		"pyramid", "back_off", "drop_set", "five_by_five":
			if heavy.is_empty():
				return null
			match slug:
				"pyramid":
					progress = 1 if ex.any(func(e): return climbs(e.sets)) else 0
					ask = "3 sets climbing"
					desc = "On any lift, three sets in a row, each heavier than the one before."
				"back_off":
					progress = 1 if ex.any(func(e): return backs_off(e.sets)) else 0
					ask = "A back-off set"
					desc = "After your heaviest set on a lift, drop the weight by 15% or more and do more reps than that set."
				"drop_set":
					progress = 1 if ex.any(func(e): return drops(e.sets)) else 0
					ask = "3 sets going lighter"
					desc = "On any lift, three sets in a row, each lighter than the one before, with the reps holding or climbing."
				_:
					progress = 1 if ex.any(func(e): return five_fives(e.sets)) else 0
					ask = "5 x 5 at one weight"
					desc = "One lift done five sets of five at one weight. Pick a weight you can keep for all five."
		"century":
			if had.is_empty():
				return null
			target = 100
			var by_move = {}
			for e in ex:
				var mk = Xp.normalize_exercise(Missions.move_of(str(e.name)))
				by_move[mk] = int(by_move.get(mk, 0)) + _reps(e.sets)
			for mk in by_move:
				progress = maxf(progress, float(by_move[mk]))
			unit = "reps"
			ask = "100 reps of one movement"
			desc = "100 reps of one movement today, in as many sets as it takes: push-ups, curls, raises, any variations of it."
		"deep_water":
			if had.is_empty():
				return null
			progress = 1 if ex.any(func(e): return (e.sets as Array).any(func(one): return int(one.get("reps", 0)) >= 20 and not LiftTrend.is_hold(one))) else 0
			ask = "A set of 20 reps"
			desc = "One set of 20 reps or more, on any lift: a lighter weight, all the way."
		"full_coverage":
			var parts = []
			for r in rows:
				var p = Dose.main_part(str(r.name))
				if p != "" and not parts.has(p):
					parts.append(p)
			if parts.size() < 2:
				return null
			var got = {}
			for e in ex:
				var p2 = Dose.main_part(str(e.name))
				got[p2] = int(got.get(p2, 0)) + (e.sets as Array).size()
			target = parts.size()
			progress = parts.filter(func(p): return int(got.get(p, 0)) >= COVER_SETS).size()
			ask = "%d sets for each muscle" % COVER_SETS
			desc = "At least %d working sets for each of today's muscles: %s." % [COVER_SETS, ", ".join(PackedStringArray(parts.map(func(p): return Dose.part_name(str(p)).to_lower())))]
		"boss_hunt", "boss_break":
			var rec = ctx.get("boss")
			if not (rec is Dictionary):
				return null
			var start = boss_start(rec, today)
			var open = []
			for p in rec.parts:
				if float(start.get(str(p.id), 0.0)) < float(p.need) - 0.0001:
					open.append(p)
			if open.size() < (2 if slug == "boss_hunt" else 1):
				return null
			var names = ", ".join(PackedStringArray(open.map(func(p): return str(p.name))))
			if slug == "boss_hunt":
				target = 2
				progress = mini(2, boss_hit_today(rec, today).size())
				ask = "Hit 2 parts of the boss"
				desc = "Hit two parts of %s today (still standing: %s). Each part says what breaks it in WEEKLY BOSS." % [str(rec.name), names]
			else:
				progress = open.filter(func(p): return bool(p.done)).size()
				progress = mini(1, int(progress))
				ask = "Break a boss part"
				desc = "Break one more part of %s today (still standing: %s). Each part says what breaks it in WEEKLY BOSS." % [str(rec.name), names]
		_:
			return null
	return Missions._mission("t:%s:deck:%s" % [today, slug], "daily", today, title, desc, str(CARDS[slug][2]), "lift",
		target, progress, unit, int(XP.get(heat, 200)), claims,
		{"deck": true, "card": slug, "family": str(CARDS[slug][0]), "name": str(CARDS[slug][1]), "vibe": str(CARDS[slug][4]), "ask": ask, "heat": heat})


# ---------------------------------------------------------------------------
# What today's sets make
# ---------------------------------------------------------------------------

## Reps of a lift's sets (holds aside).
static func _reps(sets: Array) -> int:
	var n = 0
	for one in sets:
		if not LiftTrend.is_hold(one):
			n += int(one.get("reps", 0))
	return n


## The lift whose reps come closest to `n` without going over (0 when every lift is over: a bust).
static func _closest(ex: Array, n: int) -> float:
	var best = 0
	for e in ex:
		var r = _reps(e.sets)
		if r <= n and r > best:
			best = r
	return float(best)


## Three sets of one rep count and two of another (a lift's sets, holds aside).
static func full_house(sets: Array) -> bool:
	var count = {}
	for one in sets:
		if not LiftTrend.is_hold(one) and int(one.get("reps", 0)) > 0:
			count[int(one.reps)] = int(count.get(int(one.reps), 0)) + 1
	var three = -1
	for r in count:
		if int(count[r]) >= 3:
			three = int(r)
	if three < 0:
		return false
	for r in count:
		if int(r) != three and int(count[r]) >= 2:
			return true
	return false


## The longest run of rep counts in a row among all of today's sets (6, 7, 8 is 3).
static func run_of_reps(ex: Array) -> int:
	var have = {}
	for e in ex:
		for one in e.sets:
			if not LiftTrend.is_hold(one) and int(one.get("reps", 0)) > 0:
				have[int(one.reps)] = true
	var best = 0
	for r in have:
		if have.has(int(r) - 1):
			continue
		var n = 0
		while have.has(int(r) + n):
			n += 1
		best = maxi(best, n)
	return best


## The most sets of a lift at one weight and one rep count.
static func of_a_kind(sets: Array) -> int:
	var best = 0
	for a in sets:
		if LiftTrend.is_hold(a):
			continue
		var n = 0
		for b in sets:
			if int(b.get("reps", 0)) == int(a.get("reps", 0)) and absf(float(b.get("weightKg", 0)) - float(a.get("weightKg", 0))) <= LiftTrend.SAME_KG and str(b.get("band", "")) == str(a.get("band", "")):
				n += 1
		best = maxi(best, n)
	return best


## The most lifts (of two sets or more) whose every set has the same rep count, that count shared.
static func flush_count(ex: Array) -> int:
	var by = {}
	for e in ex:
		var sets = (e.sets as Array).filter(func(one): return not LiftTrend.is_hold(one))
		if sets.size() < 2:
			continue
		var r = int(sets[0].get("reps", 0))
		if sets.all(func(one): return int(one.get("reps", 0)) == r):
			by[r] = int(by.get(r, 0)) + 1
	var best = 0
	for r in by:
		best = maxi(best, int(by[r]))
	return best


## The same sets as `last`: as many, each at the same weight (or band) and reps, in order.
static func same_sets(sets: Array, last: Array) -> bool:
	if sets.is_empty() or sets.size() != last.size():
		return false
	for i in range(sets.size()):
		if int(sets[i].get("reps", 0)) != int(last[i].get("reps", 0)) or absf(float(sets[i].get("weightKg", 0)) - float(last[i].get("weightKg", 0))) > LiftTrend.SAME_KG or str(sets[i].get("band", "")) != str(last[i].get("band", "")):
			return false
	return true


## A lift with free weights or the body: nothing it needs is a cable or a machine.
static func is_free(lift: String) -> bool:
	for n in GymKit.needs(lift):
		if NOT_FREE.has(str(n)):
			return false
	return true


## A lift done one arm or one leg at a time (its words, or reps logged as both sides added up).
static func one_sided(lift: String, settings: Dictionary) -> bool:
	if Sides.n(settings, lift) > 1:
		return true
	var low = lift.to_lower()
	for w in ONE_SIDE_WORDS:
		if low.contains(w):
			return true
	return false


## Two different lifts whose heaviest set is the same weight.
static func twins(ex: Array) -> bool:
	var tops = []
	for e in ex:
		var t = 0.0
		for one in e.sets:
			t = maxf(t, float(one.get("weightKg", 0.0)))
		if t > 0.0:
			tops.append([Xp.normalize_exercise(str(e.name)), t])
	for i in range(tops.size()):
		for j in range(i + 1, tops.size()):
			if tops[i][0] != tops[j][0] and absf(float(tops[i][1]) - float(tops[j][1])) <= LiftTrend.SAME_KG:
				return true
	return false


## Three sets in a row, each lighter than the one before, the reps the same or more.
static func drops(sets: Array) -> bool:
	var run = 1
	for i in range(1, sets.size()):
		var lighter = float(sets[i].get("weightKg", 0)) < float(sets[i - 1].get("weightKg", 0)) - LiftTrend.SAME_KG and float(sets[i].get("weightKg", 0)) > 0.0
		if lighter and int(sets[i].get("reps", 0)) >= int(sets[i - 1].get("reps", 0)):
			run += 1
			if run >= 3:
				return true
		else:
			run = 1
	return false


## Five sets of five at one weight (over nothing).
static func five_fives(sets: Array) -> bool:
	var by = {}
	for one in sets:
		var w = float(one.get("weightKg", 0))
		if int(one.get("reps", 0)) == 5 and w > 0.0:
			var k = snappedf(w, 0.05)
			by[k] = int(by.get(k, 0)) + 1
	for k in by:
		if int(by[k]) >= 5:
			return true
	return false


## Today's supersets: a list of lift names per superset (two lifts or more).
static func supersets(ex: Array) -> Array:
	var by = {}
	for e in ex:
		if str(e.get("group", "")) == "":
			continue
		if not by.has(e.group):
			by[e.group] = []
		by[e.group].append(str(e.name))
	return by.values().filter(func(g): return g.size() >= 2)


## Lifts last done OLD_DAYS or more before today, done twice or more, not on today's plan: the most done first.
static func old_friends(ctx: Dictionary) -> Array:
	var cut = Dates.add_days(str(ctx.today), -OLD_DAYS)
	var planned = {}
	for r in ctx.rows:
		planned[Xp.normalize_exercise(Missions.move_of(str(r.name)))] = true
	var out = []
	for k in ctx.known:
		var row = ctx.known[k]
		if str(row.last) > cut or int(row.count) < 2 or Pt.is_pt(ctx.marks, str(row.name)) or Dosage.is_mobility({"name": str(row.name), "sets": [{"reps": 1, "weightKg": 1.0}]}, ctx.marks):
			continue
		if planned.has(Xp.normalize_exercise(Missions.move_of(str(row.name)))):
			continue
		out.append(row)
	out.sort_custom(func(a, b): return int(a.count) > int(b.count) or (int(a.count) == int(b.count) and str(a.name) < str(b.name)))
	return out


## A line naming a lift whose movement has other ways, for New Angle.
static func _ways_hint(had: Array) -> String:
	for r in had:
		var opts = r.lift.get("options", [])
		if opts is Array and opts.size() > 1:
			return "%s has other ways on its row." % Missions.short_name(str(r.name))
	return ""


## The boss's parts as today began: {part id: what it had before today's workouts}.
static func boss_start(rec: Dictionary, today: String) -> Dictionary:
	var out = {}
	for p in rec.parts:
		out[str(p.id)] = float(p.have)
	for h in rec.hits:
		if str(h.date) == today:
			for id in h.parts:
				out[str(id)] = float(out.get(str(id), 0.0)) - float(h.parts[id])
	return out


## The boss's parts hit by today's workouts (their ids).
static func boss_hit_today(rec: Dictionary, today: String) -> Array:
	var out = []
	for h in rec.hits:
		if str(h.date) == today:
			for id in h.parts:
				if not out.has(str(id)):
					out.append(str(id))
	return out
