extends SceneTree
## Unit test for game/day_deck.gd: the day's challenge deck drawn from the lifts planned (a prep here), what each
## card counts from today's sets, the draw (by the date, a family once, one hard card at most, a claimed card kept),
## and how it sits in Missions.daily (in place of Show up; the free swap takes a card not drawn). Made-up data.
##   godot --headless --path . --script res://tests/day_deck_test.gd
## Prints DECK: X/Y passed and exits with 1 when anything fails.

const TODAY = "2026-12-01"

var passed = 0
var total = 0
var _n = 0


func ok(cond: bool, what: String, detail = "") -> void:
	total += 1
	if cond:
		passed += 1
	else:
		print("FAIL  %s  %s" % [what, str(detail)])


## A lift session: {name: [[reps, kg], ...]}.
func lift(date: String, exercises: Dictionary) -> Dictionary:
	_n += 1
	var exs = []
	for name in exercises:
		var sets = []
		for st in exercises[name]:
			sets.append({"reps": st[0], "weightKg": float(st[1])})
		exs.append({"name": name, "sets": sets})
	return {"id": "s%d" % _n, "discipline": "lift", "date": date, "createdAt": 1700000000000 + _n, "source": "manual", "exercises": exs}


func three(reps: int, kg: float) -> Array:
	return [[reps, kg], [reps, kg], [reps, kg]]


func sets_of(rows: Array) -> Array:
	return rows.map(func(r): return {"reps": r[0], "weightKg": float(r[1])})


func card_of(list: Array, slug: String):
	for m in list:
		if str(m.get("card", "")) == slug:
			return m
	return null


func _init() -> void:
	# (the deck as it is from DayDeck.FROM on, whatever date the test pretends)
	DayDeck.from_day = ""
	var day = {"Bench Press - Barbell": three(8, 60), "Bent Over Row - Barbell": three(10, 50), "Lateral Raise - Dumbbell": three(12, 8), "Pull-up": three(8, 0)}
	var log = [lift("2026-11-24", day), lift("2026-11-27", day)]
	var prep_lifts = [
		{"name": "Bench Press - Barbell", "sets": sets_of(three(8, 60)), "ss": 1},
		{"name": "Bent Over Row - Barbell", "sets": sets_of(three(10, 50)), "ss": 1},
		{"name": "Lateral Raise - Dumbbell", "sets": sets_of(three(12, 8)), "ss": 0},
		{"name": "Pull-up", "sets": sets_of(three(8, 0)), "ss": 0},
	]
	var settings = {"weightUnit": "kg", "distanceUnit": "km", "preps": {TODAY: {"lifts": prep_lifts, "at": 1}}}
	var plan = Missions.day_plan(log, TODAY, {}, settings)
	ok(bool(plan.get("prepped", false)) and plan.lifts.size() == 4, "the day is the prep", plan.lifts.map(func(l): return l.name))

	# --- every card, before the workout ---------------------------------------------------------------------------
	var ctx = DayDeck.context(TODAY, plan, log, {}, settings, [])
	ok(ctx.rows.size() == 4 and ctx.ex.is_empty(), "four rows, nothing done today", ctx.rows.size())
	var cards = {}
	for slug in DayDeck.CARDS:
		var m = DayDeck.card(str(slug), ctx, [])
		if m != null:
			cards[slug] = m
	ok(DayDeck.CARDS.size() >= 25 and DayDeck.FAMILIES.size() == 8 and DayDeck.CARDS.keys().all(func(k): return DayDeck.FAMILIES.has(str(DayDeck.CARDS[k][0])) and Icons.has_icon(str(DayDeck.CARDS[k][2]))), "26 cards in 8 families, each with an icon", DayDeck.CARDS.size())
	for slug in ["tonnage", "surge", "double_surge", "power_total", "rep_river", "set_stacker", "bw_blitz", "fast_start", "strong_finish", "tag_team", "hold_line", "record_hunter", "record_double", "record_spree", "pyramid", "back_off", "straight_sets", "by_the_book", "beat_em_all", "full_coverage"]:
		ok(cards.has(slug), "the day allows %s" % slug)
	ok(not cards.has("called_shot") and not cards.has("bigger_day") and not cards.has("mixed_bag"), "no goal picked, no split, no lift missions given: none of those", cards.keys())
	ok(cards.values().all(func(m): return not bool(m.done) and float(m.progress) == 0.0 and str(m.ask) != "" and str(m.vibe) != "" and str(m.id) == "t:%s:deck:%s" % [TODAY, m.card] and bool(m.deck) and int(m.xp) == int(DayDeck.XP[int(m.heat)])), "nothing done yet; every card says what it asks, has a vibe, its id and the XP of its heat")
	var ton = cards.tonnage
	ok(str(ton.unit) == "kg" and is_equal_approx(float(ton.target), 3400.0) and str(ton.ask) == "Lift 3,400 kg in all", "Tonnage Target: last times added up (3,228 kg) + 5%, up to the next 100", [ton.target, ton.ask])
	ok(int(cards.set_stacker.target) == 14 and int(cards.rep_river.target) == 130 and int(cards.bw_blitz.target) == 29, "two sets more than 12; 114 reps + 10% up to 5; 24 pull-ups + 5", [cards.set_stacker.target, cards.rep_river.target, cards.bw_blitz.target])
	ok(str(cards.fast_start.desc).contains("Bench Press") and str(cards.strong_finish.desc).contains("Pull-up") and str(cards.tag_team.desc).contains("Bench Press") and str(cards.tag_team.desc).contains("Bent Over Row"), "the first lift, the last, the superset by name")
	ok(str(cards.surge.desc).contains("estimate") and str(cards.power_total.desc).contains("Estimate") and str(cards.power_total.ask).begins_with("Est. 1RMs"), "estimated one-rep maxes are said to be estimates")
	ok(int(cards.full_coverage.target) == 3 and str(cards.full_coverage.desc).contains("chest") and str(cards.full_coverage.desc).contains("back"), "Full Coverage: chest, back, side delts", cards.full_coverage.desc)
	ok(int(cards.by_the_book.target) == 4 and int(cards.hold_line.target) == 4 and int(cards.beat_em_all.target) == 4, "every prepped lift")
	var lb = settings.duplicate(true)
	lb.weightUnit = "lb"
	var ton_lb = DayDeck.card("tonnage", DayDeck.context(TODAY, plan, log, {}, lb, []), [])
	var lb_v = Fmt.kg_to_unit(float(ton_lb.target), "lb")
	ok(str(ton_lb.ask).ends_with("lb in all") and absf(lb_v - roundf(lb_v / 500.0) * 500.0) < 0.01, "in pounds for a pounds player, a round number of them", [ton_lb.ask, lb_v])

	# --- the workout -------------------------------------------------------------------------------------------------
	var done = log + [lift(TODAY, {"Bench Press - Barbell": [[8, 60], [8, 62.5], [6, 65]], "Bent Over Row - Barbell": three(10, 50),
		"Lateral Raise - Dumbbell": [[12, 8], [12, 8], [15, 6]], "Pull-up": [[9, 0], [8, 0], [8, 0]]})]
	var ctx2 = DayDeck.context(TODAY, plan, done, {}, settings, [])
	var after = {}
	for slug in cards:
		after[slug] = DayDeck.card(str(slug), ctx2, [])
	ok(after.keys().all(func(k): return after[k] != null), "the same cards are allowed after the workout (it depends on the plan and the days before)")
	ok(is_equal_approx(float(after.tonnage.progress), 3152.0) and not after.tonnage.done, "Tonnage: 3,152 kg lifted, short of 3,400", after.tonnage.progress)
	ok(after.pyramid.done and after.back_off.done and not after.straight_sets.done and int(after.straight_sets.progress) == 1, "a bench pyramid, a back-off raise, one lift as straight sets (the row)")
	ok(after.surge.done and not after.double_surge.done, "a new best est. 1RM on the bench only")
	ok(after.fast_start.done and after.strong_finish.done and int(after.tag_team.progress) == 1 and after.hold_line.done and not after.beat_em_all.done and int(after.beat_em_all.progress) == 3, "the bench and the pull-ups beat last time, the row held: 3 of 4 beat, none worse")
	ok(after.record_hunter.done and int(after.set_stacker.progress) == 12 and int(after.rep_river.progress) == 116 and int(after.bw_blitz.progress) == 25, "a record; 12 sets, 116 reps, 25 bodyweight reps", [after.set_stacker.progress, after.rep_river.progress, after.bw_blitz.progress])
	ok(after.full_coverage.done and after.by_the_book.done, "3 sets for every muscle; every prepped lift with its sets")
	ok(DayDeck.climbs(sets_of([[5, 40], [5, 50], [5, 60]])) and not DayDeck.climbs(sets_of([[5, 40], [5, 50], [5, 50]])) and DayDeck.backs_off(sets_of([[5, 100], [10, 80]])) and not DayDeck.backs_off(sets_of([[5, 100], [5, 80]])) and DayDeck.straight(sets_of(three(5, 50))) and not DayDeck.straight(sets_of([[5, 50], [5, 50]])), "climbing, a back-off set, straight sets")

	# --- the draw -----------------------------------------------------------------------------------------------------
	var lms = Missions.daily(TODAY, {"sessions": log, "pt": {}, "settings": settings, "reading": []}, {"levels": {"hero": {"level": 5}}, "sessionXp": {}}, []).filter(func(m): return bool(m.get("challenge", false)))
	ok(lms.size() == 4, "every lift has its challenge (2026-12-03)", lms.map(func(m): return m.title))
	var d1 = DayDeck.deal(TODAY, plan, log, {}, settings, lms, [])
	var d1b = DayDeck.deal(TODAY, plan, log, {}, settings, lms, [])
	var fam = {}
	for m in d1.deck:
		fam[str(m.family)] = true
	ok(d1.deck.size() == DayDeck.DECK_SIZE and fam.size() == DayDeck.DECK_SIZE and d1.deck.filter(func(m): return int(m.heat) >= 3).size() <= DayDeck.HOT_MAX, "four cards, four families, one hard card at most", d1.deck.map(func(m): return m.card))
	ok(d1.deck.map(func(m): return m.id) == d1b.deck.map(func(m): return m.id) and not d1.spare.is_empty(), "the same deck every time it is asked; the rest are spares")
	var decks = {}
	var seen_cards = {}
	for i in range(14):
		var dd = Dates.add_days(TODAY, i)
		var dk = DayDeck.deal(dd, plan, log, {}, settings, lms, []).deck.map(func(m): return str(m.card))
		decks[",".join(PackedStringArray(dk))] = true
		for c in dk:
			seen_cards[c] = true
	ok(decks.size() >= 8 and seen_cards.size() >= 14, "two weeks of the same workout: different decks (%d), %d different cards" % [decks.size(), seen_cards.size()])
	var spare_id = str(d1.spare[0].id)
	var kept = DayDeck.deal(TODAY, plan, log, {}, settings, lms, [{"questId": spare_id, "xp": 150}])
	ok(kept.deck.any(func(m): return str(m.id) == spare_id and bool(m.claimed)), "a card claimed today stays in the deck", kept.deck.map(func(m): return m.id))
	var with_mix = DayDeck.context(TODAY, plan, log, {}, settings, lms)
	ok(DayDeck.card("mixed_bag", with_mix, []) != null and DayDeck.card("hat_trick", with_mix, []) != null and DayDeck.card("clean_sweep", with_mix, []) != null, "with four lift missions: Mixed Bag, Hat Trick, Clean Sweep")
	var sp = DayDeck.card("specialist", with_mix, [])
	ok(sp == null or (str(sp.title).begins_with("Double ") and int(sp.target) == 2), "Double <kind>: a kind offered on two lifts", sp)

	# A goal picked in the prep: Called Shot.
	var pl_goal = prep_lifts.duplicate(true)
	var st_goal = settings.duplicate(true)
	st_goal.preps[TODAY].lifts = pl_goal
	var heavier = {}
	for o in lms[0].options:
		if str(o.type) == "heavier":
			heavier = o
	if not heavier.is_empty():
		st_goal = st_goal.duplicate(true)
		st_goal.preps = Prep.with_goal(st_goal, TODAY, "Bench Press - Barbell", heavier, TODAY, plan.lifts, 2.5)
		var gplan = Missions.day_plan(log, TODAY, {}, st_goal)
		var glms = Missions.daily(TODAY, {"sessions": log, "pt": {}, "settings": st_goal, "reading": []}, {"levels": {"hero": {"level": 5}}, "sessionXp": {}}, []).filter(func(m): return bool(m.get("challenge", false)))
		var cs = DayDeck.card("called_shot", DayDeck.context(TODAY, gplan, log, {}, st_goal, glms), [])
		ok(cs != null and int(cs.target) == 1 and str(cs.desc).contains("Bench Press"), "a goal in the prep: Called Shot", cs)

	# No lifts, or a rest day: no deck.
	ok(DayDeck.deal(TODAY, {"lifts": []}, log, {}, settings, [], []).deck.is_empty(), "no lifts planned: no deck")
	var rest = settings.duplicate(true)
	rest["dayCalls"] = {TODAY: "rest"}
	var rplan = Missions.day_plan(log, TODAY, {}, rest)
	ok(bool(rplan.off) and DayDeck.deal(TODAY, rplan, log, {}, rest, [], []).deck.is_empty(), "a rest day: no deck")

	# --- in the day's missions -----------------------------------------------------------------------------------------
	var data = {"sessions": log, "pt": {}, "settings": settings, "reading": [{"id": "r1", "date": "2026-11-30", "pages": 10}]}
	var state = {"levels": {"hero": {"level": 5}}, "sessionXp": {}}
	var dm = Missions.daily(TODAY, data, state, [])
	ok(not dm.any(func(m): return str(m.id).ends_with(":show") or str(m.id).ends_with(":records")) and dm.filter(func(m): return bool(m.get("deck", false))).size() == DayDeck.DECK_SIZE and dm.any(func(m): return str(m.id).ends_with(":read")), "the deck in place of Show up and Record hunter; reading kept", dm.map(func(m): return m.id))
	data.sessions = done
	var dm2 = Missions.daily(TODAY, data, state, [])
	ok(dm2.map(func(m): return m.id) == dm.map(func(m): return m.id), "logging the workout does not change the day's missions")
	var first_card = dm.filter(func(m): return bool(m.get("deck", false)))[0]
	var sw = Missions.rerolled(dm, str(first_card.id), TODAY, {"sessions": log, "pt": {}, "settings": settings, "reading": []}, state, [])
	var swapped = sw.filter(func(m): return bool(m.get("rerolled", false)))
	ok(swapped.size() == 1 and bool(swapped[0].get("deck", false)) and not dm.any(func(m): return str(m.id) == str(swapped[0].id)), "the free swap brings a card the day did not draw", swapped.map(func(m): return m.id))
	var mt = Missions.morning_text(plan, dm, "kg")
	ok(mt.contains("Today's challenges: "), "the morning message names the deck", mt)

	# --- a day before the deck began (2026-12-03: the update came mid-day; that day keeps what it had) ----------------
	DayDeck.from_day = Dates.add_days(TODAY, 1)
	ok(not DayDeck.dealt_on(TODAY) and DayDeck.dealt_on(Dates.add_days(TODAY, 1)) and DayDeck.FROM == "2026-12-04", "the deck starts the day after the update")
	var old = Missions.daily(TODAY, {"sessions": log, "pt": {}, "settings": settings, "reading": []}, state, [])
	var old_beats = old.filter(func(m): return str(m.id).contains(":beat:"))
	ok(old.any(func(m): return str(m.id).ends_with(":show")) and old.any(func(m): return str(m.id).ends_with(":records")) and not old.any(func(m): return bool(m.get("deck", false))), "the day before: Show up and Record hunter, no deck", old.map(func(m): return m.id))
	ok(old_beats.size() == mini(Missions.OLD_BEATS, plan.lifts.size()) and old_beats.all(func(m): return int(m.xp) == Missions.OLD_BEAT_XP), "three lift challenges at 250 XP, as that day had", old_beats.map(func(m): return [m.id, m.xp]))
	var nxt = Missions.daily(Dates.add_days(TODAY, 1), {"sessions": log, "pt": {}, "settings": settings, "reading": []}, state, [])
	ok(nxt.filter(func(m): return bool(m.get("deck", false))).size() == DayDeck.DECK_SIZE and not nxt.any(func(m): return str(m.id).ends_with(":show")), "the next day has its deck", nxt.map(func(m): return m.id))
	DayDeck.from_day = ""

	print("DECK: %d/%d passed" % [passed, total])
	quit(0 if passed == total else 1)
