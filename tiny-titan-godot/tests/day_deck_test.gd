extends SceneTree
## Unit test for game/day_deck.gd: the day's challenge deck drawn from the lifts planned (a prep here), what each
## card counts from today's sets (the cards remade 2026-12-04: poker hands of rep counts, exact numbers, rules,
## exploring, supersets, set shapes, endurance, the weekly boss), the draw (by the date, a family once, one hard card at most, a claimed card kept),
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
	ok(DayDeck.CARDS.size() >= 28 and DayDeck.FAMILIES.size() == 8 and DayDeck.CARDS.keys().all(func(k): return DayDeck.FAMILIES.has(str(DayDeck.CARDS[k][0])) and Icons.has_icon(str(DayDeck.CARDS[k][2]))), "30 cards in 8 families, each with an icon", DayDeck.CARDS.size())
	# (2026-12-04, the user: the cards were all "be better") No card is about beating last time, a record or an estimate.
	var words = ""
	for k in DayDeck.CARDS:
		words += " " + str(DayDeck.CARDS[k][1]) + " " + str(DayDeck.CARDS[k][4])
	for slug in cards:
		words += " " + str(cards[slug].desc) + " " + str(cards[slug].ask)
	ok(not words.to_lower().contains("beat last time") and not words.to_lower().contains("record") and not words.contains("1RM"), "no card asks to beat last time, for a record or an estimate")
	for slug in ["full_house", "straight", "four_kind", "blackjack", "flush", "hundred", "half_century", "sevens", "copycat", "free_weights", "one_side", "iron_twins", "odd_squad", "by_the_book", "explorer", "new_angle", "wild_card", "push_pull", "giant_set", "combo_chain", "pyramid", "back_off", "drop_set", "five_by_five", "century", "deep_water", "full_coverage"]:
		ok(cards.has(slug), "the day allows %s" % slug)
	ok(not cards.has("old_friend") and not cards.has("boss_hunt") and not cards.has("boss_break"), "no lift a month old, no boss given: none of those", cards.keys())
	ok(cards.values().all(func(m): return not bool(m.done) and float(m.progress) == 0.0 and str(m.ask) != "" and str(m.vibe) != "" and str(m.id) == "t:%s:deck:%s" % [TODAY, m.card] and bool(m.deck) and int(m.xp) == int(DayDeck.XP[int(m.heat)])), "nothing done yet; every card says what it asks, has a vibe, its id and the XP of its heat")
	ok(int(cards.hundred.target) == 100 and str(cards.hundred.unit) == "reps" and int(cards.blackjack.target) == 21 and int(cards.straight.target) == 5 and int(cards.odd_squad.target) == 9, "exact and counted targets")
	ok(int(cards.full_coverage.target) == 3 and str(cards.full_coverage.desc).contains("chest") and str(cards.full_coverage.desc).contains("back"), "Full Coverage: chest, back, side delts", cards.full_coverage.desc)
	ok(int(cards.by_the_book.target) == 4, "every prepped lift")

	# --- the workout -------------------------------------------------------------------------------------------------
	_n += 1
	var today_s = {"id": "s%d" % _n, "discipline": "lift", "date": TODAY, "createdAt": 1700000000000 + _n, "source": "manual", "exercises": [
		{"name": "Bench Press - Barbell", "superset": "A", "sets": sets_of([[8, 60], [8, 62.5], [6, 65], [10, 50]])},
		{"name": "Bent Over Row - Barbell", "superset": "A", "sets": sets_of(three(10, 50))},
		{"name": "Lateral Raise - Dumbbell", "sets": sets_of(three(7, 8))},
		{"name": "Pull-up", "sets": sets_of([[9, 0], [8, 0], [8, 0], [8, 0], [9, 0]])},
		{"name": "Bulgarian Split Squat - Dumbbell", "sets": sets_of([[7, 50], [7, 50], [7, 50], [7, 50]])}]}
	var done = log + [today_s]
	var ctx2 = DayDeck.context(TODAY, plan, done, {}, settings, [])
	var after = {}
	for slug in cards:
		after[slug] = DayDeck.card(str(slug), ctx2, [])
	ok(after.keys().all(func(k): return after[k] != null), "the same cards are allowed after the workout (it depends on the plan and the days before)")
	var did = after.keys().filter(func(k): return bool(after[k].done))
	did.sort()
	print("DONE: ", did)
	for slug in ["full_house", "straight", "four_kind", "blackjack", "copycat", "one_side", "iron_twins", "odd_squad", "by_the_book", "explorer", "wild_card", "push_pull", "pyramid", "back_off", "full_coverage"]:
		ok(bool(after[slug].done), "%s done by the workout" % slug, after[slug].progress)
	for slug in ["giant_set", "drop_set", "five_by_five", "deep_water", "new_angle", "hundred"]:
		ok(not bool(after[slug].done), "%s not done" % slug, after[slug].progress)
	# By the Book is the prep AS WRITTEN (2026-12-05, after a swap: "And I got the mission for doing my lifts as prepped"):
	# a lift swapped in for the prepped one, or a lift done another way, does not count.
	var sw_lifts = prep_lifts.duplicate(true)
	sw_lifts[2]["from"] = "Overhead Press - Barbell"
	var sw_settings = settings.duplicate(true)
	sw_settings.preps[TODAY].lifts = sw_lifts
	var sw_plan = Missions.day_plan(log, TODAY, {}, sw_settings)
	var sw_book = DayDeck.card("by_the_book", DayDeck.context(TODAY, sw_plan, done, {}, sw_settings, []), [])
	ok(sw_book != null and int(sw_book.progress) == 3 and not bool(sw_book.done) and str(sw_book.desc).contains("Swapped today: Lateral Raise (dumbbell) for Overhead Press (barbell)"), "a lift swapped in: not by the book (3 of 4)", [sw_book.progress, sw_book.desc] if sw_book != null else null)
	_n += 1
	var other_way = today_s.duplicate(true)
	other_way["id"] = "s%d" % _n
	other_way.exercises[0]["name"] = "Bench Press - Dumbbell"
	var ow_book = DayDeck.card("by_the_book", DayDeck.context(TODAY, plan, log + [other_way], {}, settings, []), [])
	ok(ow_book != null and int(ow_book.progress) == 3 and not bool(ow_book.done), "the bench done with dumbbells, not the barbell prepped: not by the book", ow_book.progress if ow_book != null else null)
	ok(int(after.hundred.progress) == 0, "153 reps: the Hundred Club is a bust (0)", after.hundred.progress)
	ok(int(after.half_century.progress) == 42 and not after.half_century.done, "Half Century: the pull-ups' 42 is the closest under 50", after.half_century.progress)
	ok(int(after.flush.progress) == 2 and int(after.combo_chain.progress) == 1 and int(after.century.progress) == 42, "a flush of 7s on two lifts; one superset; 42 pull-ups", [after.flush.progress, after.combo_chain.progress, after.century.progress])
	ok(int(after.free_weights.progress) == 4 and after.free_weights.done, "four free-weight lifts (no cable or machine)", after.free_weights.progress)
	ok(int(after.sevens.progress) == 2 and not after.sevens.done, "sets of 7 on two lifts of the three asked", after.sevens.progress)

	# --- the hands and shapes, one by one --------------------------------------------------------------------------
	ok(DayDeck.climbs(sets_of([[5, 40], [5, 50], [5, 60]])) and not DayDeck.climbs(sets_of([[5, 40], [5, 50], [5, 50]])) and DayDeck.backs_off(sets_of([[5, 100], [10, 80]])) and not DayDeck.backs_off(sets_of([[5, 100], [5, 80]])), "climbing, a back-off set")
	ok(DayDeck.full_house(sets_of([[8, 50], [8, 50], [8, 50], [6, 60], [6, 60]])) and not DayDeck.full_house(sets_of([[8, 50], [8, 50], [8, 50], [6, 60]])) and not DayDeck.full_house(sets_of(three(8, 50) + [[8, 50], [8, 50]])), "a full house: three of one, two of another")
	ok(DayDeck.run_of_reps([{"sets": sets_of([[6, 1], [7, 1]])}, {"sets": sets_of([[8, 1], [10, 1], [9, 1]])}]) == 5 and DayDeck.run_of_reps([{"sets": sets_of([[6, 1], [8, 1]])}]) == 1, "a straight across lifts")
	ok(DayDeck.of_a_kind(sets_of([[8, 50], [8, 50], [8, 50], [8, 50]])) == 4 and DayDeck.of_a_kind(sets_of([[8, 50], [8, 52.5], [8, 50], [8, 50]])) == 3, "four of a kind: one weight, one rep count")
	ok(DayDeck.drops(sets_of([[8, 60], [8, 50], [10, 40]])) and not DayDeck.drops(sets_of([[8, 60], [6, 50], [10, 40]])), "a drop set: lighter each time, the reps holding")
	ok(DayDeck.five_fives(sets_of([[5, 80], [5, 80], [5, 80], [5, 80], [5, 80]])) and not DayDeck.five_fives(sets_of([[5, 80], [5, 80], [5, 80], [5, 80], [4, 80]])), "five by five")
	ok(DayDeck.same_sets(sets_of(three(10, 50)), sets_of(three(10, 50))) and not DayDeck.same_sets(sets_of(three(10, 50)), sets_of([[10, 50], [10, 50], [11, 50]])), "copycat: the same sets")
	ok(DayDeck.is_free("Bench Press - Barbell") and DayDeck.is_free("Pull-up") and not DayDeck.is_free("Tricep Pushdown - Cable") and not DayDeck.is_free("Leg Press"), "free weights: not a cable or a machine")
	ok(DayDeck.one_sided("Dumbbell Row - Single arm", {}) and DayDeck.one_sided("Walking Lunge - Dumbbell", {}) and not DayDeck.one_sided("Bench Press - Barbell", {}), "one side at a time by the words")

	# --- the boss's parts ---------------------------------------------------------------------------------------------
	var rec = {"name": "Test Ogre", "parts": [{"id": "heavy", "name": "Horns", "need": 2.0, "have": 1.0, "done": false},
		{"id": "new", "name": "Wings", "need": 1.0, "have": 1.0, "done": true}, {"id": "days", "name": "Tail", "need": 3.0, "have": 1.0, "done": false}],
		"hits": [{"date": "2026-11-30", "parts": {"heavy": 1.0}}, {"date": TODAY, "parts": {"new": 1.0, "days": 1.0}}]}
	var ctxb = DayDeck.context(TODAY, plan, done, {}, settings, [], rec)
	var hunt = DayDeck.card("boss_hunt", ctxb, [])
	var brk = DayDeck.card("boss_break", ctxb, [])
	ok(hunt != null and int(hunt.target) == 2 and bool(hunt.done) and str(hunt.desc).contains("Test Ogre"), "Boss Hunt: two parts hit today", hunt)
	ok(brk != null and bool(brk.done), "Part Breaker: Wings broke today", brk)
	var start = DayDeck.boss_start(rec, TODAY)
	ok(is_equal_approx(float(start.new), 0.0) and is_equal_approx(float(start.heavy), 1.0), "the parts as the day began", start)
	rec.parts[0].have = 2.0
	rec.parts[0].done = true
	rec.parts[2].have = 3.0
	rec.parts[2].done = true
	rec.hits = [{"date": "2026-11-30", "parts": {"heavy": 2.0, "new": 1.0, "days": 3.0}}]
	ok(DayDeck.card("boss_hunt", DayDeck.context(TODAY, plan, done, {}, settings, [], rec), []) == null, "a boss broken before today: no hunt card")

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
	ok(mt.contains("Today's challenges: ") == Slim.GOALS, "the morning message names the deck only while challenges are on the screens (Slim)", mt)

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
