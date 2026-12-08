extends RefCounted
## The day's challenge deck on the Hero tab (2026-12-03; year data, also with --fingers after it). A day prepped with
## three lifts done before: the TODAY card holds the lifts, each with its own MISSION strip and no chest or deck card;
## CHALLENGES right under it has TODAY'S DECK (DayDeck: four cards, four families, coloured, with flames), the other
## goals and the perfect-day chest. A tap on a card opens it in a sheet. The workout is logged a little heavier: cards
## tick by themselves, keep their size, the deck stays the same, a Claim key claims one in place. The Adventure tab
## lists the cards too, and the morning message names them. Prints CHECK lines.

var main: Node
var tree: SceneTree
var fails = 0


func check(cond: bool, what: String) -> void:
	if not cond:
		fails += 1
	print("CHECK %s  %s" % ["ok  " if cond else "FAIL", what])


func _all(meta: String, root = null) -> Array:
	var out = []
	for n in ShotHelper.walk(main if root == null else root):
		if n.has_meta(meta) and n is Control and n.is_visible_in_tree() and not n.is_queued_for_deletion():
			out.append(n)
	return out


func _section(id: String):
	for n in _all("section"):
		if str(n.get_meta("section")) == id:
			return n
	return null


func _sheet():
	var top = null
	for c in Kit.overlay_root.get_children():
		if c is Sheet and not c._closing:
			top = c
	return top


func _close_sheets() -> void:
	for c in Kit.overlay_root.get_children():
		if c is Sheet:
			c.close()
	await ShotHelper.wait(tree, 0.4)


func _dismiss_reels() -> void:
	for k in range(6):
		var b = null
		for i in range(40):
			await ShotHelper.wait(tree, 0.4)
			b = ShotHelper.find_button(main, "Continue")
			if b != null and not b.disabled:
				break
		if b == null:
			return
		ShotHelper.press(b)
		await ShotHelper.wait(tree, 0.5)


func _home() -> void:
	App.go("home")
	await ShotHelper.wait(tree, 0.8)


func _cards() -> Dictionary:
	var out = {}
	for n in _all("deck_card"):
		out[str(n.get_meta("deck_card"))] = n
	return out


func run(m: Node, t: SceneTree) -> void:
	main = m
	tree = t
	# A day of its own: nothing logged today, three lifts done twice before, today prepped with them.
	var clean = App.saved.duplicate(true)
	clean.sessions = clean.sessions.filter(func(s): return str(s.date) != App.today)
	App.replace_all(clean)
	await ShotHelper.wait(tree, 0.6)
	App.update_settings({"weightUnit": "lb"})
	var day = [{"name": "Bench Press - Barbell", "sets": [{"reps": 8, "weightKg": 60.0}, {"reps": 8, "weightKg": 60.0}, {"reps": 8, "weightKg": 60.0}]},
		{"name": "Bent Over Row - Barbell", "sets": [{"reps": 10, "weightKg": 50.0}, {"reps": 10, "weightKg": 50.0}, {"reps": 10, "weightKg": 50.0}]},
		{"name": "Lateral Raise - Dumbbell", "sets": [{"reps": 12, "weightKg": 8.0}, {"reps": 12, "weightKg": 8.0}, {"reps": 12, "weightKg": 8.0}]}]
	var before = []
	for back in [9, 5]:
		before.append({"id": "dk%d" % back, "discipline": "lift", "date": Dates.add_days(App.today, -back), "createdAt": App.now_ms() - back * 86400000, "source": "manual", "exercises": day.duplicate(true)})
	App.commit_sessions(before, "Workout logged!")
	await _dismiss_reels()
	var preps = {}
	preps[App.today] = {"lifts": day.map(func(x): return {"name": x.name, "sets": x.sets.duplicate(true), "ss": 0}), "at": App.now_ms()}
	App.update_settings({"preps": preps})
	await _home()

	# --- the Today card: the lifts and their missions only --------------------------------------------------------
	var plan = App.plan()
	var q = App.quests()
	var deck = q.daily.filter(func(x): return bool(x.get("deck", false)))
	print("DECK ", deck.map(func(x): return "%s (%s, heat %d)" % [x.title, x.family, x.heat]))
	check(bool(plan.get("prepped", false)) and plan.lifts.size() == 3, "today is the prep: three lifts")
	var today = _section("today")
	var ch = _section("missions")
	check(today != null and ch != null, "TODAY and CHALLENGES are on the Hero tab")
	if today == null or ch == null:
		print("DECK WALK FAILED")
		return
	var strips = _all("challenge", today)
	check(strips.size() == 3, "every lift of the day has its MISSION strip (%d)" % strips.size())
	check(_all("deck_card", today).is_empty() and _all("perfect_row", today).is_empty() and _all("mission_goal", today).is_empty(), "the Today card holds no deck card, no chest, no other mission")
	var order = _all("section").map(func(n): return str(n.get_meta("section")))
	check(order.find("missions") == order.find("today") + 1, "CHALLENGES comes right under TODAY (%s)" % str(order))

	# --- CHALLENGES: the deck -------------------------------------------------------------------------------------------
	var cards = _cards()
	var fams = {}
	for x in deck:
		fams[str(x.family)] = true
	check(deck.size() == DayDeck.DECK_SIZE and cards.size() == deck.size() and fams.size() == deck.size(), "four cards of four families, each on screen (%s)" % str(cards.keys()))
	check(deck.filter(func(x): return int(x.heat) >= 3).size() <= 1, "one hard card at most")
	check(not q.daily.any(func(x): return str(x.id).ends_with(":show") or str(x.id).ends_with(":records")), "no Show up, no Record hunter: the deck is the day's goals")
	var heads = _all("mission_group", ch).map(func(n): return str(n.get_meta("mission_group")))
	check(heads.has("deck") and (heads.find("today") < 0 or heads.find("deck") < heads.find("today")), "TODAY'S DECK first, the other goals after it (%s)" % str(heads))
	var all_ok = true
	for x in deck:
		var c = cards.get(str(x.card))
		if c == null or ShotHelper.find_text(c, str(x.ask)) == null or _all("deck_heat", c).is_empty() or int(_all("deck_heat", c)[0].get_meta("deck_heat")) != int(x.heat):
			all_ok = false
	check(all_ok, "each card says what it asks and shows its heat")
	var ton = deck.filter(func(x): return str(x.card) == "tonnage" or str(x.card) == "power_total")
	if not ton.is_empty():
		check(str(ton[0].ask).contains("lb"), "a weight in the player's pounds (%s)" % str(ton[0].ask))
	var first = cards.get(str(deck[0].card)) if not deck.is_empty() else null
	if first != null:
		ShotHelper.reveal(first)
		await ShotHelper.frames(tree, 3)
	await ShotHelper.snap(tree, "deck_1_cards")

	# A tap on a card opens it.
	if first != null:
		await ShotHelper.click(tree, first)
		await ShotHelper.wait(tree, 0.7)
		var sh = _sheet()
		check(sh != null and str(sh.get_meta("deck_sheet", "")) == str(deck[0].card) and ShotHelper.all_text(sh).contains(str(deck[0].desc).substr(0, 20)), "a tap on a card opens it with what counts")
		await ShotHelper.snap(tree, "deck_2_sheet")
		await _close_sheets()

	# --- the workout, a little heavier: cards tick by themselves -------------------------------------------------------
	var sizes = {}
	for k in cards:
		sizes[k] = cards[k].size.y
	var ids = q.daily.map(func(x): return str(x.id))
	var done_ex = []
	for x in day:
		done_ex.append({"name": x.name, "sets": [{"reps": int(x.sets[0].reps), "weightKg": float(x.sets[0].weightKg)}, {"reps": int(x.sets[0].reps), "weightKg": float(x.sets[0].weightKg) + 2.5},
			{"reps": int(x.sets[0].reps) + 1, "weightKg": float(x.sets[0].weightKg) + 5.0}, {"reps": int(x.sets[0].reps) + 4, "weightKg": float(x.sets[0].weightKg) * 0.8}]})
	App.commit_sessions([{"id": "dk_today", "discipline": "lift", "date": App.today, "createdAt": App.now_ms(), "source": "manual", "exercises": done_ex}], "Workout logged!")
	await _dismiss_reels()
	await _home()
	var q2 = App.quests()
	check(q2.daily.map(func(x): return str(x.id)) == ids, "the day's missions and deck are the same after the workout")
	var deck2 = q2.daily.filter(func(x): return bool(x.get("deck", false)))
	var done2 = deck2.filter(func(x): return bool(x.done))
	print("DONE ", done2.map(func(x): return x.title), " | OPEN ", deck2.filter(func(x): return not bool(x.done)).map(func(x): return "%s %s/%s" % [x.title, x.progress, x.target]))
	check(not done2.is_empty(), "a heavier workout with a pyramid and a back-off set does cards (%d of %d)" % [done2.size(), deck2.size()])
	var cards2 = _cards()
	var same_size = true
	for k in cards2:
		if sizes.has(k) and absf(cards2[k].size.y - float(sizes[k])) > 0.5:
			same_size = false
	check(same_size, "every card keeps its size when it is done")
	check(done2.all(func(x): return cards2.has(str(x.card)) and bool(cards2[str(x.card)].get_meta("deck_done"))), "the done cards say so")
	var key = null
	for n in _all("deck_claim", ch):
		key = n
		break
	check(key != null, "a done card has its Claim key")
	if key != null:
		var cid = str(key.get_meta("deck_claim"))
		var card = key.get_parent()
		while card != null and not card.has_meta("deck_card"):
			card = card.get_parent()
		ShotHelper.reveal(card)
		await ShotHelper.frames(tree, 3)
		await ShotHelper.snap(tree, "deck_3_done")
		var y0 = card.get_global_rect().position.y
		var h0 = card.size.y
		var slug = str(card.get_meta("deck_card"))
		await ShotHelper.click(tree, key)
		await ShotHelper.wait(tree, 0.9)
		check(App.saved.claims.any(func(c): return str(c.questId) == cid), "the Claim key claims it")
		var again = null
		for n in _all("deck_card"):
			if str(n.get_meta("deck_card")) == slug:
				again = n
		check(again != null and absf(again.get_global_rect().position.y - y0) < 2.0 and absf(again.size.y - h0) < 0.5 and not _all("quest_done", again).is_empty(), "the card stays where it was, the same size, now DONE (%s)" % (str([y0, h0, again.get_global_rect().position.y, again.size.y, _all("quest_done", again).size()]) if again != null else "gone"))
		await ShotHelper.snap(tree, "deck_4_claimed")

	# --- elsewhere -------------------------------------------------------------------------------------------------------
	var mt = Missions.morning_text(App.plan(), App.quests().daily, "lb")
	check(mt.contains("Today's challenges: ") and deck2.all(func(x): return mt.contains(str(x.title))), "the morning message names the deck")
	App.go("adventure", "quests")
	await ShotHelper.wait(tree, 0.8)
	check(deck2.all(func(x): return ShotHelper.find_text(main, str(x.title)) != null), "the Adventure tab lists the cards too")
	await ShotHelper.snap(tree, "deck_5_adventure")
	await _home()

	# --- the day the deck came (2026-12-03): today keeps what it had, tomorrow has the deck ----------------------------
	# (as if the game was updated today, with today's workout already in)
	DayDeck.from_day = Dates.add_days(App.today, 1)
	# (a training split, so tomorrow has lifts whatever the weekday: the demo player has none planned on some days)
	App.update_settings({"split": "push_pull_legs"})
	App._quests = null
	App.changed.emit()
	await _home()
	var q3 = App.quests()
	var beats3 = q3.daily.filter(func(x): return str(x.id).contains(":beat:"))
	check(q3.daily.any(func(x): return str(x.id).ends_with(":show")) and q3.daily.any(func(x): return str(x.id).ends_with(":records")) and not q3.daily.any(func(x): return bool(x.get("deck", false))), "the day of the update keeps its missions: Show up, Record hunter, no deck")
	check(beats3.size() <= Missions.OLD_BEATS and beats3.all(func(x): return int(x.xp) == Missions.OLD_BEAT_XP), "and its three lift challenges at 250 XP (%s)" % str(beats3.map(func(x): return x.xp)))
	check(App.sessions().any(func(s): return str(s.id) == "dk_today"), "today's workout is as it was logged")
	var ch3 = _section("missions")
	var heads3 = _all("mission_group", ch3).map(func(n): return str(n.get_meta("mission_group"))) if ch3 != null else []
	check(not heads3.has("deck") and heads3.has("next"), "CHALLENGES: no deck today, TOMORROW'S DECK instead (%s)" % str(heads3))
	var nk = null
	for n in _all("prep_next", _section("today")):
		nk = n
	check(nk != null and not bool(nk.get_meta("prep_next")) and _all("prep_today", _section("today")).is_empty(), "with today's workout in, the Today card's key preps TOMORROW")
	var tmr = Dates.add_days(App.today, 1)
	var nexts = _all("deck_next")
	check(nexts.size() == App.tomorrow_deck().size() and App.tomorrow_deck().size() == DayDeck.DECK_SIZE and App.tomorrow_deck().all(func(x): return str(x.id).begins_with("t:%s:deck:" % tmr)), "tomorrow's four cards are shown, dated tomorrow (%s)" % str(App.tomorrow_deck().map(func(x): return x.title)))
	if not nexts.is_empty():
		ShotHelper.reveal(nexts[0])
		await ShotHelper.frames(tree, 3)
	await ShotHelper.snap(tree, "deck_6_tomorrow")
	if nk != null:
		ShotHelper.reveal(nk)
		await ShotHelper.frames(tree, 3)
		await ShotHelper.snap(tree, "deck_7_prep_next")
		await ShotHelper.click(tree, nk)
		await ShotHelper.wait(tree, 0.8)
		var psh = _sheet()
		check(psh != null and str(psh.get_meta("prep_sheet", "")) == tmr, "Prep tomorrow opens tomorrow's prep")
		var sv = null
		for n in _all("prep_save", psh if psh != null else main):
			sv = n
		if sv != null:
			ShotHelper.reveal(sv)
			await ShotHelper.frames(tree, 3)
			await ShotHelper.click(tree, sv)
			await ShotHelper.wait(tree, 0.9)
		await _close_sheets()
		await _home()
		check(Prep.of(App.settings(), tmr) != null, "tomorrow is prepped")
		var nk2 = null
		for n in _all("prep_next", _section("today")):
			nk2 = n
		check(nk2 != null and bool(nk2.get_meta("prep_next")), "the key now says Edit tomorrow")
		var dpn = _all("deck_prep_next")
		check(not dpn.is_empty() and bool(dpn[0].get_meta("deck_prep_next")) and _all("deck_next").size() == App.tomorrow_deck().size() and not App.tomorrow_deck().is_empty(), "TOMORROW'S DECK is drawn from the prep (%s)" % str(App.tomorrow_deck().map(func(x): return x.title)))
		var nexts2 = _all("deck_next")
		if not nexts2.is_empty():
			ShotHelper.reveal(nexts2[0])
			await ShotHelper.frames(tree, 3)
			await ShotHelper.snap(tree, "deck_8_tomorrow_prepped")
			await ShotHelper.click(tree, nexts2[0])
			await ShotHelper.wait(tree, 0.7)
			var dsh = _sheet()
			check(dsh != null and bool(dsh.get_meta("deck_sheet_ahead", false)) and _all("deck_claim", dsh).is_empty(), "a tap on one of tomorrow's cards opens it, nothing to claim yet")
			await ShotHelper.snap(tree, "deck_9_tomorrow_card")
			await _close_sheets()
	DayDeck.from_day = ""
	print("DECK WALK %s" % ("ok" if fails == 0 else "%d FAILED" % fails))
