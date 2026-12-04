extends RefCounted
## The weekly boss rebuilt (WeeklyBoss, 2026-12-04; year data, also with --fingers after it). The Hero tab's WEEKLY
## BOSS section under CHALLENGES: the monster, a slip per part with what breaks it in pounds, how far it is, and a
## TODAY line naming the planned lifts that would hit it. A tap on the monster opens the sheet (how it works, the
## parts, the week's hits). A workout made to hit it (a heavier set than ever, a rep record, two new lifts, sets of
## 20): the reel has the boss card, parts move on, a broken part's Claim key claims it in place. The Adventure tab's
## first page is the boss, and no word of it says "bounty". Prints CHECK lines.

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


func _parts() -> Dictionary:
	var out = {}
	for n in _all("boss_part"):
		out[str(n.get_meta("boss_part"))] = n
	return out


func run(m: Node, t: SceneTree) -> void:
	main = m
	tree = t
	App.update_settings({"weightUnit": "lb"})
	await _home()
	var rec = App.boss()
	check(rec != null, "there is a boss this week")
	if rec == null:
		print("BOSS WALK FAILED")
		return
	print("BOSS ", rec.name, " parts: ", rec.parts.map(func(p): return "%s %s/%s" % [p.kind, p.have, p.need]))
	var sec = _section("weekly_boss")
	check(sec != null, "the WEEKLY BOSS section is on the Hero tab")
	if sec == null:
		return
	var order = _all("section").map(func(n): return str(n.get_meta("section")))
	check(order.find("weekly_boss") == order.find("missions") + 1, "it comes right under CHALLENGES (%s)" % str(order))
	var head = _all("boss_head", sec)
	check(head.size() == 1, "the monster's head row")
	var parts = _parts()
	check(parts.size() == rec.parts.size(), "a slip per part (%d)" % parts.size())
	var words_ok = true
	for p in rec.parts:
		var slip = parts.get(str(p.id))
		if slip == null:
			words_ok = false
			continue
		var w = _all("boss_words", slip)
		if w.is_empty() or str(w[0].text) != WeeklyBoss.words_for(p, "lb", str(App.settings().get("distanceUnit", "km"))):
			words_ok = false
		if str(p.kind) == "volume" and not str(w[0].text).contains("lb"):
			words_ok = false
	check(words_ok, "each part says what breaks it (weights in pounds)")
	var tips = _all("boss_tip", sec)
	for tl in tips:
		print("TIP ", tl.get_meta("boss_tip"), ": ", tl.text)
	var open_n = rec.parts.filter(func(p): return not bool(p.done)).size()
	check(tips.size() >= open_n, "every part still to break has a TODAY line (%d of %d)" % [tips.size(), open_n])
	check(not ShotHelper.all_text(sec).to_lower().contains("bounty") and not ShotHelper.all_text(sec).to_lower().contains("coin"), "no bounty, no coins")
	ShotHelper.reveal(head[0])
	await ShotHelper.frames(tree, 3)
	await ShotHelper.snap(tree, "boss_1_section")
	var last_slip = parts.get(str(rec.parts[rec.parts.size() - 1].id))
	if last_slip != null:
		ShotHelper.reveal(last_slip)
		await ShotHelper.frames(tree, 3)
		await ShotHelper.snap(tree, "boss_2_parts")

	# --- the sheet ----------------------------------------------------------------------------------------------
	ShotHelper.reveal(head[0])
	await ShotHelper.frames(tree, 3)
	await ShotHelper.click(tree, head[0])
	await ShotHelper.wait(tree, 0.7)
	var sh = _sheet()
	check(sh != null and sh.has_meta("boss_sheet"), "a tap on the monster opens its sheet")
	if sh != null:
		check(ShotHelper.all_text(sh).contains("How it works") or ShotHelper.all_text(sh).contains("XP and levels do not hurt it"), "the sheet says how it works")
		await ShotHelper.snap(tree, "boss_3_sheet")
	await _close_sheets()

	# --- a workout made to hit it --------------------------------------------------------------------------------
	var before = {}
	for p in rec.parts:
		before[str(p.id)] = float(p.have)
	var exs = []
	var plan = App.plan()
	var n = 0
	for l in plan.get("lifts", []):
		if n >= 3 or bool(l.get("pt", false)):
			continue
		var hist = App.lift_history(str(l.name))
		var top = 0.0
		var most = 0
		for h in hist:
			for one in h.sets:
				top = maxf(top, float(one.get("weightKg", 0.0)))
		if top <= 0.0:
			continue
		for h in hist:
			for one in h.sets:
				if float(one.get("weightKg", 0.0)) >= top - 0.02:
					most = maxi(most, int(one.reps))
		n += 1
		exs.append({"name": str(l.name), "sets": [{"reps": most + 1, "weightKg": top}, {"reps": 3, "weightKg": top + 5.0}, {"reps": 5, "weightKg": top}, {"reps": 5, "weightKg": top}]})
	exs.append({"name": "Zercher Squat - Barbell", "sets": [{"reps": 5, "weightKg": 60.0}, {"reps": 5, "weightKg": 60.0}, {"reps": 5, "weightKg": 60.0}]})
	exs.append({"name": "Landmine Press", "sets": [{"reps": 20, "weightKg": 20.0}, {"reps": 20, "weightKg": 20.0}, {"reps": 20, "weightKg": 20.0}]})
	exs.append({"name": "Crunch", "sets": [{"reps": 20, "weightKg": 0.0}, {"reps": 20, "weightKg": 0.0}, {"reps": 20, "weightKg": 0.0}, {"reps": 20, "weightKg": 0.0}]})
	App.commit_sessions([{"id": "boss_today", "discipline": "lift", "date": App.today, "createdAt": App.now_ms(), "source": "manual", "exercises": exs}], "Workout logged!")
	var card = null
	for i in range(60):
		await ShotHelper.wait(tree, 0.3)
		var found = _all("reel_wboss")
		if not found.is_empty():
			card = found[0]
			break
	check(card != null, "the reel has the weekly boss card")
	if card != null:
		await ShotHelper.wait(tree, 1.4)
		ShotHelper.reveal(card)
		await ShotHelper.frames(tree, 3)
		check(int(card.get_meta("reel_wboss")) >= 1 and not _all("reel_wboss_part", card).is_empty(), "it lists the parts the workout hit (%d)" % int(card.get_meta("reel_wboss")))
		await ShotHelper.snap(tree, "boss_4_reel")
	await _dismiss_reels()
	await _home()
	var rec2 = App.boss()
	var moved = 0
	for p in rec2.parts:
		if float(p.have) > float(before.get(str(p.id), 0.0)) + 0.0001:
			moved += 1
	print("AFTER ", rec2.parts.map(func(p): return "%s %s/%s%s" % [p.kind, p.have, p.need, " BROKEN" if p.done else ""]))
	check(moved >= 2, "the workout moved %d parts on" % moved)
	check(rec2.parts.map(func(p): return str(p.kind)) == rec.parts.map(func(p): return str(p.kind)), "the parts are the same after the workout")

	# --- a broken part's Claim key -------------------------------------------------------------------------------------
	var key = null
	for k in _all("deck_claim", _section("weekly_boss")):
		key = k
		break
	if key == null:
		print("NOTE no part broken by this workout: no claim to test")
	else:
		var slip = key.get_parent()
		while slip != null and not slip.has_meta("boss_part") and not slip.has_meta("section"):
			slip = slip.get_parent()
		ShotHelper.reveal(key)
		await ShotHelper.frames(tree, 3)
		await ShotHelper.snap(tree, "boss_5_broken")
		var y0 = key.get_global_rect().position.y
		var kh = key.size.y
		var mid = str(key.get_meta("deck_claim"))
		await ShotHelper.click(tree, key)
		await ShotHelper.wait(tree, 0.9)
		check(App.saved.claims.any(func(c): return str(c.questId) == mid), "the Claim key claims the part's reward")
		var done_tags = []
		for d in _all("quest_done", _section("weekly_boss")):
			if str(d.get_meta("quest_done")) == mid:
				done_tags.append(d)
		check(not done_tags.is_empty() and absf(done_tags[0].get_global_rect().get_center().y - (y0 + kh / 2.0)) < 4.0, "DONE takes the key's place, nothing moves")
		await ShotHelper.snap(tree, "boss_6_claimed")

	# --- the Adventure tab -----------------------------------------------------------------------------------------
	App.go("adventure", "campaign")
	await ShotHelper.wait(tree, 0.8)
	check(_section("weekly_boss") != null and _section("boss_record") != null, "the Adventure tab's first page is the boss and its record")
	var words = ShotHelper.all_text(main).to_lower()
	check(not words.contains("bounty"), "no word of it says bounty")
	check(ShotHelper.find_button(main, "Boss") != null or words.contains("boss"), "the first sub-tab is the Boss")
	ShotHelper.scroll_main(main, 0)
	await ShotHelper.frames(tree, 3)
	await ShotHelper.snap(tree, "boss_7_adventure")
	var rsec = _section("boss_record")
	if rsec != null:
		ShotHelper.reveal(rsec)
		await ShotHelper.frames(tree, 3)
		await ShotHelper.snap(tree, "boss_8_record")
	await _home()
	print("BOSS WALK DONE, %d failed" % fails)
