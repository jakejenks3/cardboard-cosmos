class_name WeeklyBossView
extends RefCounted
## THE WEEKLY BOSS on screen (rules in game/weekly_boss.gd, 2026-12-04). The Hero tab's WEEKLY BOSS section (under
## CHALLENGES), the Adventure tab's Boss page and the boss's sheet.
##
## What the user asked for: a reason to look at it and know what to train. So every part says, in plain words, what
## breaks it and how far it is, and under that a line "TODAY:" naming the planned lifts that would hit it, with the
## weight or the reps to go for ("Bench Press 190 lb", "Row 140 lb × 9"), the sets a muscle still needs, the days
## left. Metas: section `weekly_boss`; `boss_head` (the monster, a tap opens the sheet), `boss_part` = the part's id on
## each part's slip (`boss_part_done`), `boss_tip` = the part's id on its TODAY line, `boss_claim` = a reward's mission
## id on its Claim key (the slot is DeckView's: one height whatever is in it), `boss_last` on last week's rewards,
## `boss_sheet` on the sheet, `boss_hit` on a workout's row of the sheet, `boss_past` on a past boss's tile.


## The colour of the boss (violet, the bounty's) and of a broken part.
static func color() -> Color:
	return Pal.BOUNTY


static func _left_text() -> String:
	var left = WeeklyBoss.days_left(App.today)
	if left <= 1:
		return "ends tonight"
	return "%d days left" % left


static func _units() -> Array:
	return [App.weight_unit(), str(App.settings().get("distanceUnit", "km"))]


## The section for the Hero tab (and the Adventure tab's page, `big`). null when there is no boss this week.
static func section(big: bool = false) -> Control:
	var rec = App.boss()
	var rewards = App.boss_rewards()
	if rec == null:
		return null
	var note = Kit.label(_left_text(), 12, Pal.TEXT, true)
	var sec = Kit.section("weekly_boss", "WEEKLY BOSS", "skull", color(), note, Callable(), 6, 10)
	sec.add(_head(rec, big))
	for i in range(rec.parts.size()):
		var p = rec.parts[i]
		var m = _reward_of(rewards.now, str(p.id))
		sec.add(_part_row(p, m))
	sec.add(_finish_row(rec, rewards.now))
	if not rewards.last.is_empty():
		sec.add(_last_row(rewards.last))
	return sec


## The monster: its picture, name and epithet, its HP bar and the parts broken. A tap opens the sheet.
static func _head(rec: Dictionary, big: bool) -> Control:
	var c = Kit.row(open, color(), null, 8, 4, 0.12)
	c.set_meta("boss_head", str(rec.monster))
	c.set_meta("anchor_id", "boss_head")
	var h = Kit.hbox(10)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bv = BossView.new()
	bv.setup(str(rec.monster), 84.0 if big else 64.0, not bool(rec.defeated))
	bv.set_dim(bool(rec.defeated))
	bv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(Kit.vcenter(bv))
	var v = Kit.vbox(3)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var top = Kit.hbox(6)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var nm = Kit.clip(str(rec.name), 16, Pal.TEXT, true)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(nm)
	if bool(rec.crushed):
		top.add_child(Kit.vcenter(Kit.tag("CRUSHED", Pal.ACCENT, true, 10)))
	elif bool(rec.defeated):
		top.add_child(Kit.vcenter(Kit.tag("FELLED", Pal.GOOD, true, 10)))
	v.add_child(top)
	var ep = Kit.clip(str(rec.epithet), 11, Pal.MUTED)
	v.add_child(ep)
	var left = maxf(0.0, float(rec.hp) - float(rec.damage))
	v.add_child(Kit.bar(left / maxf(1.0, float(rec.hp)), Pal.HP, 12))
	var broken = 0
	for p in rec.parts:
		if bool(p.done):
			broken += 1
	var said = Kit.clip("%d of %d parts broken · %s / %s HP" % [broken, rec.parts.size(), Xp.fmt_int(int(left)), Xp.fmt_int(int(rec.hp))], 11, Pal.TEXT, true)
	said.set_meta("boss_broken", broken)
	v.add_child(said)
	h.add_child(v)
	c.add(h)
	var how = Kit.para("No XP hurts it. Each part breaks only to the training it names. Break all %d by Sunday night." % rec.parts.size(), 11, Pal.MUTED)
	how.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add(how)
	return c


static func _reward_of(list: Array, part_id: String):
	for m in list:
		if str(m.get("part", "")) == part_id:
			return m
	return null


## A part: its icon on a plate, its name, what breaks it, how far, the reward slot, and what to do today.
static func _part_row(p: Dictionary, m) -> Control:
	var done = bool(p.done)
	var col = Pal.GOOD if done else color()
	var c = Kit.row(Callable(), col, Pal.GOOD if done else null, 8, 4, 0.18)
	c.set_meta("boss_part", str(p.id))
	c.set_meta("boss_part_done", done)
	c.set_meta("anchor_id", "boss_part:" + str(p.id))
	var units = _units()
	var top = Kit.hbox(8)
	top.add_child(Kit.vcenter(Kit.badge("check" if done else str(p.icon), col, 32)))
	var v = Kit.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var name_row = Kit.hbox(6)
	var nm = Kit.clip(str(p.name).to_upper(), 13, Pal.TEXT, true)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_row.add_child(nm)
	if done:
		name_row.add_child(Kit.vcenter(Kit.tag("BROKEN", Pal.GOOD, true, 10)))
	v.add_child(name_row)
	var words = Kit.para(WeeklyBoss.words_for(p, units[0], units[1]), 12, Pal.TEXT)
	words.set_meta("boss_words", str(p.id))
	v.add_child(words)
	top.add_child(v)
	if m != null:
		top.add_child(Kit.vcenter(DeckView._slot(m)))
	c.add(top)
	var foot = Kit.hbox(6)
	var ratio = clampf(float(p.have) / maxf(0.0001, float(p.need)), 0.0, 1.0)
	var b = Kit.bar(ratio, col, 8)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	foot.add_child(b)
	var pw = Kit.label(WeeklyBoss.progress_words(p, units[0], units[1]), 11, Pal.TEXT, true)
	pw.set_meta("boss_progress", str(p.id))
	foot.add_child(pw)
	c.add(foot)
	var tip = tip_for(p)
	if tip != "":
		var t = Kit.hbox(4)
		t.add_child(Kit.vcenter(Icons.rect("arrow_right", 16)))
		var tl = Kit.rich("[b]%s[/b] %s" % ["TODAY:" if not done else "TO CRUSH:", Kit.esc(tip)], 12, Pal.TEXT)
		tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tl.set_meta("boss_tip", str(p.id))
		t.add_child(tl)
		c.add(t)
	return c


## The monster felled and crushed: their rewards in one row.
static func _finish_row(rec: Dictionary, list: Array) -> Control:
	var c = Kit.row(Callable(), Pal.ACCENT, null, 8, 4, 0.12)
	for id in ["down", "crush"]:
		var m = _reward_of(list, id)
		if m == null:
			continue
		var h = Kit.hbox(8)
		h.add_child(Kit.vcenter(Kit.badge("skull" if id == "down" else "flame", Pal.ACCENT if id == "crush" else color(), 24)))
		var v = Kit.vbox(0)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		v.add_child(Kit.clip("FELL IT" if id == "down" else "CRUSH IT", 12, Pal.TEXT, true))
		v.add_child(Kit.clip("Break every part" if id == "down" else "Every part to %s× its number" % TTUtil.num_str(WeeklyBoss.CRUSH), 11, Pal.MUTED))
		h.add_child(v)
		h.add_child(Kit.vcenter(DeckView._slot(m)))
		c.add(h)
	return c


## Last week's rewards still to claim (they stay until claimed, so a boss felled on a Sunday night is paid on Monday).
static func _last_row(list: Array) -> Control:
	var c = Kit.row(Callable(), Pal.GOOD, Pal.GOOD, 8, 4, 0.18)
	c.set_meta("boss_last", list.size())
	var xp = 0
	for m in list:
		xp += int(m.xp)
	var h = Kit.hbox(8)
	var v = Kit.vbox(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(Kit.clip("LAST WEEK'S BOSS", 12, Pal.TEXT, true))
	v.add_child(Kit.clip("%d reward%s to claim" % [list.size(), "" if list.size() == 1 else "s"], 11, Pal.MUTED))
	h.add_child(v)
	var key = Kit.button("Claim +%s" % Xp.fmt_int(xp), "good", Callable(), "sm")
	key.set_meta("boss_claim", "last")
	key.set_meta("anchor_id", "boss_claim:last")
	key.pressed.connect(func(): App.claim_quests(list))
	Fx.shine(key, 2.6, 0.5, 0.45)
	h.add_child(Kit.vcenter(key))
	c.add(h)
	return c


# ---------------------------------------------------------------------------
# What to do today (the point of looking at it)
# ---------------------------------------------------------------------------

## The lifts the day's plan has (strength work: no PT, no optional lift), as named there.
static func _plan_lifts() -> Array:
	var plan = App.plan()
	var out = []
	if bool(plan.get("off", false)):
		return out
	for l in plan.get("lifts", []):
		if bool(l.get("pt", false)) or l.get("optional") is Dictionary:
			continue
		out.append(str(l.name))
	return out


## A lift's sets of every day (the whole log), as {date, sets}.
static func _history(lift: String) -> Array:
	return App.lift_history(lift)


## The heaviest weight ever on a lift (kg; 0 when it has no weighted set).
static func _heaviest(hist: Array) -> float:
	var best = 0.0
	for h in hist:
		for one in h.sets:
			if not LiftTrend.is_hold(one) and not Bands.is_band(one):
				best = maxf(best, float(one.get("weightKg", 0.0)))
	return best


## The last day's heaviest weight and the most reps ever in a set at that weight or heavier: [kg, reps].
static func _rep_mark(hist: Array) -> Array:
	var last = ""
	for h in hist:
		if str(h.date) > last:
			last = str(h.date)
	var top = 0.0
	for h in hist:
		if str(h.date) == last:
			for one in h.sets:
				if not LiftTrend.is_hold(one) and not Bands.is_band(one):
					top = maxf(top, float(one.get("weightKg", 0.0)))
	if top <= 0.0:
		return [0.0, 0]
	var most = 0
	for h in hist:
		for one in h.sets:
			if float(one.get("weightKg", 0.0)) >= top - WeeklyBoss.SAME_KG and not LiftTrend.is_hold(one):
				most = maxi(most, int(one.get("reps", 0)))
	return [top, most]


## The first weight on the lift's own jumps that is heavier than `best` (kg), in round numbers of the player's unit:
## 75 kg best with 5 lb jumps is 170 lb, not 165.3 + 5.
static func _next_up(best: float, lift: String, wu: String) -> float:
	var st = App.lift_step(lift)
	var step = float(st.get("step", 0.0))
	if step <= 0.0:
		return best + App.lift_step_kg(lift)
	var b = Fmt.kg_to_unit(best, wu)
	var up = floor(b / step + 0.0001) * step + step
	return Fmt.unit_to_kg(up, wu)


static func _short(lift: String) -> String:
	var sp = LiftNames.split(lift)
	if str(sp.variation) == "":
		return str(sp.move)
	return "%s (%s)" % [str(sp.move), str(sp.variation).to_lower()]


static func _join(bits: Array) -> String:
	if bits.size() <= 1:
		return "".join(PackedStringArray(bits))
	return ", ".join(PackedStringArray(bits.slice(0, bits.size() - 1))) + " or " + str(bits[bits.size() - 1])


## What would hit a part today, in a line: "Bench Press 190 lb or Row 140 lb (a heavier set than ever)". "" when
## there is nothing to say. A broken part says what crushes it.
static func tip_for(p: Dictionary) -> String:
	var wu = App.weight_unit()
	var units = _units()
	var done = bool(p.done)
	var goal = float(p.crush) if done else float(p.need)
	var left = goal - float(p.have)
	if left <= 0.0001:
		return ""
	var lifts = _plan_lifts()
	var n = int(ceil(left))
	match str(p.kind):
		"heavy":
			var bits = []
			for l in lifts:
				var best = _heaviest(_history(l))
				if best <= 0.0:
					continue
				bits.append("%s %s" % [_short(l), Fmt.fmt_weight(_next_up(best, l, wu), wu)])
				if bits.size() >= 2:
					break
			if bits.is_empty():
				return "A heavier set than ever on any lift you have done before (%d to go)." % n
			return "%s, one set heavier than ever (%d to go)." % [_join(bits), n]
		"reps":
			var bits2 = []
			for l in lifts:
				var mark = _rep_mark(_history(l))
				if float(mark[0]) <= 0.0:
					continue
				bits2.append("%s %s × %d" % [_short(l), Fmt.fmt_weight(float(mark[0]), wu), int(mark[1]) + 1])
				if bits2.size() >= 2:
					break
			if bits2.is_empty():
				return "One rep more in a set than ever at a weight you have done (%d to go)." % n
			return "%s, a rep more than ever there (%d to go)." % [_join(bits2), n]
		"beat":
			if lifts.is_empty():
				return "Beat last time on any lift: a rep more or a step heavier (%d to go)." % n
			return "Hit the aim on any of today's %d lifts: each one counts (%d to go)." % [lifts.size(), n]
		"new":
			var plan = App.plan()
			var nw = plan.get("new")
			if nw is Dictionary and str(nw.get("name", "")) != "":
				return "%s, today's \"try something new\", or any variation you have never logged (%d to go)." % [_short(str(nw.name)), n]
			return "Any lift or variation you have never logged (%d to go)." % n
		"volume":
			var days = WeeklyBoss.days_left(App.today)
			var per = left / float(maxi(1, days))
			return "%s to go: about %s a day, or a few more sets on your big lifts." % [Fmt.fmt_big_kg(left, units[0]), Fmt.fmt_big_kg(per, units[0])]
		"days":
			return "%d more lifting day%s, %d day%s left in the week." % [n, "" if n == 1 else "s", WeeklyBoss.days_left(App.today), "" if WeeklyBoss.days_left(App.today) == 1 else "s"]
		"low":
			var heavy = lifts.slice(0, 2).map(func(x): return _short(str(x)))
			return "%d set%s of 6 reps or fewer, near your top weight%s." % [n, "" if n == 1 else "s", (": " + _join(heavy)) if not heavy.is_empty() else ""]
		"pump":
			var light = lifts.slice(maxi(0, lifts.size() - 2)).map(func(x): return _short(str(x)))
			return "%d set%s of 15 reps or more%s." % [n, "" if n == 1 else "s", (", a lighter finisher: " + _join(light)) if not light.is_empty() else ""]
		"muscle":
			var part = str(p.part)
			var mine = lifts.filter(func(x): return Dose.main_part(str(x)) == part).map(func(x): return _short(str(x)))
			# (a lift that also works the muscle counts half a set: "0.5 more set" read oddly, so the sets go up to whole ones)
			var sets = "%d more set%s" % [n, "" if n == 1 else "s"]
			if not mine.is_empty():
				return "%s: today's plan has %s." % [sets, _join(mine.slice(0, 3))]
			var add = Prep.area_lifts([part], App.sessions(), lifts, App.pt(), 3).map(func(x): return _short(str(x.name)))
			if not add.is_empty():
				return "%s: add %s." % [sets, _join(add)]
			return "%s of %s." % [sets, Dose.part_name(part).to_lower()]
		"climb":
			return "%d more send%s of V%d or harder." % [n, "" if n == 1 else "s", int(App.boss().get("climbAt", 0))]
		"run":
			return "One run of %s or more." % Fmt.fmt_distance(goal, units[1])
	return ""


# ---------------------------------------------------------------------------
# The sheet
# ---------------------------------------------------------------------------

## The boss in full: how it works, every part, which workout did what, the bosses before.
static func open() -> void:
	var rec = App.boss()
	if rec == null:
		return
	Sfx.tap()
	var sh = Kit.sheet("Weekly boss")
	sh.set_meta("boss_sheet", str(rec.week))
	var bv = BossView.new()
	bv.setup(str(rec.monster), 120.0, not bool(rec.defeated))
	bv.set_dim(bool(rec.defeated))
	bv.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	sh.box.add_child(bv)
	var nm = Kit.para(str(rec.name), 20, null, true)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sh.box.add_child(nm)
	var ep = Kit.muted_para(str(rec.epithet), 13)
	ep.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sh.box.add_child(ep)
	sh.box.add_child(Kit.section_title("How it works"))
	sh.box.add_child(Kit.para("A new monster every Monday with %d parts. XP and levels do not hurt it: each part breaks only to the training it names, and every number is sized from your own last four weeks, a little past what you usually do. Break all of them by Sunday night to fell it; take every part to %s times its number to crush it." % [rec.parts.size(), TTUtil.num_str(WeeklyBoss.CRUSH)], 13, Pal.TEXT))
	sh.box.add_child(Kit.para("Parts pay +%d XP each, felling it +%d, crushing it +%d more. Claim them here or on the Hero tab." % [WeeklyBoss.PART_XP, WeeklyBoss.DOWN_XP, WeeklyBoss.CRUSH_XP], 12, Pal.MUTED))
	sh.box.add_child(Kit.section_title("Its parts"))
	var units = _units()
	for p in rec.parts:
		var r = Kit.row(Callable(), Pal.GOOD if bool(p.done) else color(), null, 8, 2, 0.12)
		var h = Kit.hbox(8)
		h.add_child(Kit.vcenter(Kit.badge("check" if bool(p.done) else str(p.icon), Pal.GOOD if bool(p.done) else color(), 24)))
		var v = Kit.vbox(1)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(Kit.clip("%s · %s" % [str(p.name), WeeklyBoss.progress_words(p, units[0], units[1])], 13, Pal.TEXT, true))
		v.add_child(Kit.para(WeeklyBoss.words_for(p, units[0], units[1]), 12, Pal.MUTED))
		v.add_child(Kit.para("Crushed at %s." % _crush_words(p, units), 11, Pal.MUTED))
		h.add_child(v)
		r.add(h)
		sh.box.add_child(r)
	# --- which workout did what -------------------------------------------------
	var shown = 0
	var names = {}
	for p in rec.parts:
		names[str(p.id)] = p
	for i in range(rec.hits.size() - 1, -1, -1):
		var hit = rec.hits[i]
		if hit.parts.is_empty():
			continue
		if shown == 0:
			sh.box.add_child(Kit.section_title("This week's hits"))
		shown += 1
		var r = Kit.row(Callable(), color(), null, 8, 2, 0.1)
		r.set_meta("boss_hit", str(hit.sessionId))
		r.add(Kit.clip(Dates.format_date(str(hit.date)), 12, Pal.TEXT, true))
		var bits = []
		for id in hit.parts:
			var p = names.get(id)
			if p == null:
				continue
			bits.append("%s +%s" % [str(p.name), _amount_words(p, float(hit.parts[id]), units)])
		r.add(Kit.para(", ".join(PackedStringArray(bits)), 12, Pal.MUTED))
		sh.box.add_child(r)
	if shown == 0:
		sh.box.add_child(Kit.para("No hits yet this week: a workout that counts toward a part shows up here.", 12, Pal.MUTED))
	sh.box.add_child(_past_grid(rec))
	sh.open()


static func _crush_words(p: Dictionary, units: Array) -> String:
	var q = p.duplicate()
	q.need = float(p.crush)
	q.have = float(p.crush)
	var w = WeeklyBoss.progress_words(q, units[0], units[1])
	var cut = w.find(" / ")
	return w.substr(cut + 3) if cut >= 0 else w


static func _amount_words(p: Dictionary, amount: float, units: Array) -> String:
	match str(p.kind):
		"volume":
			return Fmt.fmt_big_kg(amount, units[0])
		"run":
			return Fmt.fmt_distance(amount, units[1])
		"muscle":
			return "%s set%s" % [TTUtil.num_str(snappedf(amount, 0.5)), "" if amount <= 1.0 else "s"]
	return "%d %s" % [int(round(amount)), str(p.unit) if int(round(amount)) != 1 else str(p.unit).trim_suffix("s")]


## The bosses of the weeks before (newest first), as small tiles; an empty control when there are none.
static func _past_grid(rec: Dictionary) -> Control:
	var b = WeeklyBoss.of(App.state)
	var past = []
	if b is Dictionary:
		for r in b.history:
			if str(r.week) != str(rec.week):
				past.append(r)
	var box = Kit.vbox(6)
	if past.is_empty():
		return box
	box.add_child(Kit.section_title("Bosses before"))
	var g = Kit.grid(4, 6)
	for i in range(past.size() - 1, maxi(-1, past.size() - 13), -1):
		g.add_child(past_tile(past[i]))
	box.add_child(g)
	return box


## A past week's boss: the monster (dim when it got away), the week, how it ended.
static func past_tile(r: Dictionary) -> Control:
	var t = Kit.card(2, Callable(), 6)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.set_meta("boss_past", str(r.week))
	if bool(r.crushed):
		t.accent(Pal.ACCENT, true)
	elif bool(r.defeated):
		t.accent(Pal.GOOD)
	var bv = BossView.new()
	bv.setup(str(r.monster), 54.0, false)
	bv.set_dim(not bool(r.defeated))
	bv.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	t.add(bv)
	var cap = Kit.clip(Dates.format_date(str(r.week)), 10, Pal.TEXT if bool(r.defeated) else Pal.MUTED, true)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add(cap)
	var broken = 0
	for p in r.parts:
		if bool(p.done):
			broken += 1
	var res = "CRUSHED" if bool(r.crushed) else ("FELLED" if bool(r.defeated) else "%d/%d PARTS" % [broken, r.parts.size()])
	var rl = Kit.clip(res, 10, Pal.ACCENT if bool(r.crushed) else (Pal.GOOD if bool(r.defeated) else Pal.MUTED), true)
	rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add(rl)
	t.mouse_filter = Control.MOUSE_FILTER_STOP
	t.tooltip_text = "%s, week of %s: %d of %d parts broken" % [str(r.name), Dates.format_date(str(r.week)), broken, r.parts.size()]
	return t


# ---------------------------------------------------------------------------
# The Adventure tab's page
# ---------------------------------------------------------------------------

## The Boss page: this week's boss (the section), your record and the bosses before.
static func page(into: Control) -> void:
	var s = section(true)
	if s == null:
		into.add_child(Kit.empty("skull", "No boss this week", "A new monster shows up every Monday."))
		return
	into.add_child(s)
	var rec = Kit.section("boss_record", "YOUR RECORD", "trophy", color(), null, Callable(), 8, 10)
	var tiles = Kit.grid(3, 8)
	tiles.set_meta("boss_record", true)
	tiles.add_child(_stat(str(WeeklyBoss.wins(App.state)), "FELLED", Pal.TEXT, "skull"))
	tiles.add_child(_stat(str(WeeklyBoss.crushes(App.state)), "CRUSHED", AdventureScreen.on_paper(Pal.ACCENT), "flame"))
	tiles.add_child(_stat(str(WeeklyBoss.best_streak(App.state)), "BEST RUN", AdventureScreen.on_paper(Pal.ACCENT2), "calendar"))
	rec.add(tiles)
	var b = WeeklyBoss.of(App.state)
	var past = []
	if b is Dictionary:
		for r in b.history:
			if b.current == null or str(r.week) != str(b.current.week):
				past.append(r)
	if not past.is_empty():
		rec.add(Kit.sub_head("Bosses before", color()))
		var g = Kit.grid(4, 6)
		for i in range(past.size() - 1, maxi(-1, past.size() - 13), -1):
			g.add_child(past_tile(past[i]))
		rec.add(g)
	into.add_child(rec)


static func _stat(value: String, caption: String, col: Color, icon: String) -> Control:
	var t = Kit.card(2, Callable(), 8)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var top = Kit.hbox(4)
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_child(Kit.vcenter(Icons.rect(icon, 14)))
	top.add_child(Kit.vcenter(Kit.label(caption, 11, Pal.MUTED, true)))
	t.add(top)
	t.add(Kit.big_number(value, col, 96, 3))
	return t
