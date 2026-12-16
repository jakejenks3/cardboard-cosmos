class_name JourneyLifts
extends RefCounted
## Journey → Lifts: the lift library (game/lift_library.gd). Search box, body
## part and equipment chips, a sort row, then one compact row per MOVEMENT with
## the variations you have done under its name and your best on the right (or
## NEW). Tapping a row opens the movement's page on one variation: chips at the
## top switch between its variations, and under them that variation's newest
## session, trend, history and records.
## State lives in the screen: `st` = {q, part, equip, show, sort}.

## The dumbbell card of the lift page open now (Pairs): the L+R switch can change it (`_set_sides`).
static var _pairs_holder = null


## One colour per body part, all mixed from the palette so they follow the theme:
## push muscles warm, pull muscles cool, legs red to pink, core and the rest pale.
static func part_color(id: String) -> Color:
	match id:
		"chest":
			return Pal.LIFT
		"shoulders", "front_delts", "side_delts", "rear_delts":
			return Pal.ACCENT2
		"triceps":
			return Pal.ACCENT
		"back", "traps":
			return Pal.SECOND
		"biceps":
			return Pal.CLIMB
		"forearms":
			return Pal.GOOD
		"quads":
			return Pal.DANGER
		"hamstrings":
			return Pal.DANGER.lerp(Pal.SECOND, 0.5)
		"glutes":
			return Pal.DANGER.lerp(Pal.TEXT, 0.45)
		"calves":
			return Pal.CLIMB.lerp(Pal.SECOND, 0.5)
		"core":
			return Pal.MUTED
		"full":
			return Pal.TEXT
	return Pal.LINE.lightened(0.25)


static func _ig(c: Control) -> Control:
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## Fill `parent` (the screen's VBox). `rebuild` re-renders the screen after a filter change.
static func build(parent: Control, st: Dictionary, rebuild: Callable) -> void:
	var rows = LiftLibrary.rows(App.sessions())
	var n_done = rows.filter(func(e): return e.st != null).size()

	# (2026-11-27, the Workshop look: the search and the filters in one window, FIND A LIFT, with the count of
	# lifts found on its sign's note; the lifts under it in a window per body part. All of it sat loose on the
	# planks, the small "Sort" and "101 lifts" faint on the wood.)
	var count = Kit.label("", 12, Pal.TEXT, true)
	var finder = Kit.section("lift_filters", "FIND A LIFT", "search", Pal.LIFT, count, Callable(), 8, 10)

	var search = Kit.input(st.q, "Search lifts, muscles, equipment")
	search.clear_button_enabled = true
	search.select_all_on_focus = false
	search.tooltip_text = "Try \"cable\", \"curl\", \"glutes\" or part of a name"
	finder.add(search)

	finder.add(Kit.segmented([
		{"value": "all", "label": "All %d" % rows.size()},
		{"value": "mine", "label": "Done %d" % n_done},
		{"value": "new", "label": "New to me"},
	], st.show, JourneyLifts._set_st.bind(st, "show", rebuild), Pal.LIFT))

	var parts = Kit.flow(5)
	for p in LiftLibrary.PARTS:
		if p.id == "other" and not rows.any(func(e): return e.part == "other"):
			continue
		parts.add_child(LogWidgets.mini_chip(p.name, st.part == p.id, JourneyLifts._pick.bind(st, "part", p.id, rebuild), part_color(p.id)))
	finder.add(parts)

	# (2026-11-30) What can be done at one of your gyms (GymKit): a key a gym, the lit one tapped again for all.
	var gyms = App.gyms()
	if not gyms.is_empty():
		var gr = Kit.flow(5)
		gr.add_child(Kit.vcenter(Kit.label("AT", 12, Pal.MUTED, true)))
		for g in gyms:
			var gk = LogWidgets.mini_chip(str(g.name), str(st.get("gym", "")) == str(g.id), JourneyLifts._pick.bind(st, "gym", str(g.id), rebuild), Pal.LIFT)
			gk.tooltip_text = "Only what %s has" % str(g.name)
			gk.set_meta("library_gym", str(g.id))
			gr.add_child(gk)
		finder.add(gr)

	var equips = Kit.flow(5)
	for q in LiftLibrary.EQUIPMENT:
		equips.add_child(LogWidgets.mini_chip(q.name, st.equip == q.id, JourneyLifts._pick.bind(st, "equip", q.id, rebuild), Pal.TEXT))
	finder.add(equips)

	# (a flow, so the keys wrap rather than widen the window; the picked one orange, as every pick-one)
	var sorts = Kit.flow(5)
	sorts.add_child(Kit.vcenter(Kit.label("Sort", 12, Pal.MUTED, true)))
	for o in LiftLibrary.SORTS:
		sorts.add_child(LogWidgets.mini_chip(o.label, st.sort == o.value, JourneyLifts._set_st.bind(o.value, st, "sort", rebuild), Pal.ACCENT2, 7))
	finder.add(sorts)
	parent.add_child(finder)

	# (as far apart as the page's own windows: a section's sign stands up above its frame)
	var list = Kit.vbox(12)
	list.set_meta("lift_count", count)
	parent.add_child(list)
	search.text_changed.connect(JourneyLifts._on_search.bind(st, list, rows))
	_fill(list, rows, st)


static func _set_st(v, st: Dictionary, key: String, rebuild: Callable) -> void:
	Sfx.tick()
	st[key] = v
	rebuild.call()


## Chips toggle: tapping the active one clears the filter.
static func _pick(st: Dictionary, key: String, id: String, rebuild: Callable) -> void:
	Sfx.tick()
	st[key] = "" if str(st.get(key, "")) == id else id
	rebuild.call()


## Typing only refills the list, so the search box keeps the keyboard.
static func _on_search(text: String, st: Dictionary, list: Control, rows: Array) -> void:
	st.q = text
	if is_instance_valid(list):
		_fill(list, rows, st)


static func _fill(list: Control, rows: Array, st: Dictionary) -> void:
	for c in list.get_children():
		list.remove_child(c)
		c.queue_free()
	var found = LiftLibrary.query(rows, st)
	# (only what the gym picked has: some way of the movement it has everything for)
	var gym = Gyms.by_id(App.settings(), str(st.get("gym", ""))) if str(st.get("gym", "")) != "" else null
	if gym != null:
		found = found.filter(func(e): return can_do(e, gym))
	# How many were found: on the FIND A LIFT sign's note (it follows the search as it is typed).
	var count = list.get_meta("lift_count") if list.has_meta("lift_count") else null
	if count is Label and is_instance_valid(count):
		count.text = "%d lift%s" % [found.size(), "" if found.size() == 1 else "s"]
	if found.is_empty():
		list.add_child(Kit.empty("info", "No lifts match", "Try fewer filters or a shorter search."))
		return
	if str(st.sort) == "part":
		# A window a body part: its muscle on the sign, ringed in its colour, the count on the note.
		var part = ""
		var sec = null
		for e in found:
			if sec == null or e.part != part:
				part = e.part
				var n = found.filter(func(x): return x.part == part).size()
				sec = Kit.section("lifts_" + str(part), LiftLibrary.part_name(part).to_upper(), TodayView.part_icon(str(part)), part_color(part), Kit.label(str(n), 12, Pal.TEXT, true), Callable(), 6, 10)
				list.add_child(sec)
			sec.add(_row(e, rows))
		return
	# Sorted another way: one window, named by the sort.
	var title = "LIFTS"
	for o in LiftLibrary.SORTS:
		if str(o.value) == str(st.sort):
			title = str(o.label).to_upper()
	var whole = Kit.section("lifts_list", title, "lift", Pal.LIFT, Kit.label(str(found.size()), 12, Pal.TEXT, true), Callable(), 6, 10)
	for e in found:
		whole.add(_row(e, rows))
	list.add_child(whole)


## Can a movement (a library row) be done at the gym: any of its ways (the ones done, the library's) is there.
static func can_do(e: Dictionary, gym: Dictionary) -> bool:
	var vars = [""] + Array(e.get("vars", [])) + Array(e.get("done", []))
	if str(e.get("usual", "")) != "":
		vars.append(str(e.usual))
	for v in vars:
		var vs = str(v.get("variation", "")) if v is Dictionary else str(v)
		if Gyms.here(LiftNames.join(str(e.name), vs), gym) != "":
			return true
	return false


## One lift: an icon slot in its body-part colour, name and equipment, your best on the right.
## (2026-11-27: a paper slip in its body part's window; the slot shows that muscle's icon, as the Today rows do.)
static func _row(e: Dictionary, rows: Array) -> Card:
	var wu = App.weight_unit()
	var c = Kit.row(JourneyLifts.open_detail.bind(e, rows), part_color(e.part), null, 8, 0)
	var h = _ig(Kit.hbox(10))
	# The lift in a framed slot ringed in its body part's colour (it was a bar down the left edge).
	h.add_child(_ig(Kit.badge(TodayView.part_icon(str(e.part)), part_color(e.part), 20)))
	var v = _ig(Kit.vbox(0))
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# (a squeeze row: in the window a long name is cut off with "…" rather than make the row too wide)
	var name_row = Kit.squeeze(6)
	name_row.add_child(Kit.soft_name(e.name, 14, null, true, 230.0, 60.0))
	if is_pt(e):
		name_row.add_child(Kit.vcenter(SessionView.pt_tag()))
	v.add_child(name_row)
	# Under the name: the variations you have done, or what it is done with.
	var sub = ""
	var done = e.get("done", [])
	if not done.is_empty():
		var said = []
		for d in done:
			said.append(str(d.variation) if str(d.variation) != "" else "Standard")
		sub = " · ".join(PackedStringArray(said))
	elif e.own:
		sub = "Your own"
	else:
		sub = "%d variation%s" % [e.vars.size(), "" if e.vars.size() == 1 else "s"] if e.vars.size() > 0 else LiftLibrary.equip_name(e.equip)
		if str(e.also) != "":
			sub += " · " + str(e.also)
	v.add_child(Kit.clip(sub, 11, Pal.MUTED))
	h.add_child(v)
	var st = e.st
	if st == null:
		h.add_child(Kit.vcenter(Kit.tag("NEW", Pal.SECOND, false, 10)))
	else:
		# The last few times of the variation done most recently, as small bars.
		var latest = e.get("done", [])
		if not latest.is_empty() and latest[0].st != null and latest[0].st.history.size() >= 2:
			# (by LiftProgress: one more rep at the same weight is a taller bar; 2026-11-27)
			var prows = LiftProgress.days(latest[0].st.history)
			var vals = LiftProgress.ranks(prows.slice(maxi(0, prows.size() - 8)))
			var sb = SparkBars.new()
			sb.setup(vals, Pal.LIFT)
			sb.tooltip_text = "The last %d times" % vals.size()
			h.add_child(Kit.vcenter(sb))
		var r = _ig(Kit.vbox(0))
		r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		# (a deep gold: bright gold words on the cream slip read pale)
		var best = Kit.label(best_text(st, wu), 13, JourneyScreen.on_paper(Pal.ACCENT), true)
		best.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		r.add_child(best)
		var when = Kit.label("%d× · %s" % [int(st.count), Dates.relative_day(st.last, App.today)], 11, Pal.MUTED)
		when.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		r.add_child(when)
		h.add_child(r)
	c.add(h)
	return c


## "100 kg × 5", "Blue band × 12" for a lift done with a band, or "15 reps" for
## a lift only done with bodyweight.
static func best_text(st: Dictionary, wu: String) -> String:
	if float(st.bestKg) > 0.0:
		return "%s × %d" % [Fmt.fmt_weight(float(st.bestKg), wu), int(st.bestReps)]
	if LiftTrend.held(st.history):
		return "%d s hold" % longest_hold(st.history)
	var hb = heaviest_band(st.history)
	if not hb.is_empty():
		return "%s band × %d" % [Bands.name_of(hb.band), int(hb.reps)]
	return "%d reps" % int(st.bwReps)


## The heaviest band in a lift's history, with the most reps done with it:
## {"band", "reps", "level"}, {} when it was never done with a band.
static func heaviest_band(history: Array) -> Dictionary:
	var out = {}
	for h in history:
		var d = LiftTrend.day(h.get("sets", []))
		var lv = int(d.get("band", 0))
		if lv <= 0:
			continue
		if out.is_empty() or lv > int(out.level) or (lv == int(out.level) and int(d.bandReps) > int(out.reps)):
			out = {"band": str(d.bandId), "reps": int(d.bandReps), "level": lv}
	return out


## The longest hold in a lift's history, in seconds (0 when it has none).
static func longest_hold(history: Array) -> int:
	var out = 0
	for h in history:
		out = maxi(out, int(LiftTrend.day(h.get("sets", [])).holdSec))
	return out


## Is this lift one of the player's physical therapy exercises (under any of its names)?
static func is_pt(e: Dictionary) -> bool:
	var marks = App.pt()
	if marks.is_empty():
		return false
	for d in e.get("done", []):
		if Pt.is_pt(marks, str(d.name)):
			return true
	return false


## The page of a lift, by its name: from a list of exercises (a session's
## detail, the phone note's review) rather than from the library. `opts` as
## for `open_detail`.
static func open_named(lift_name: String, opts: Dictionary = {}) -> void:
	var rows = LiftLibrary.rows(App.sessions())
	var sp = LiftNames.split(lift_name)
	var k = Xp.normalize_exercise(str(sp.move))
	var found = null
	for r in rows:
		if r.keys.has(k):
			found = r
			break
	if found == null:
		# Not in the library and not in the log yet (a new lift in the phone note).
		found = {"name": str(sp.move), "part": LiftLibrary.guess_part(k), "usual": "", "only": [], "equip": "other", "equips": ["other"],
			"family": str(sp.move), "also": "", "tip": "One of your own: not in the library, so it has no notes.",
			"vars": [], "names": [], "keys": [k], "own": true, "done": [], "st": null}
	var o = opts.duplicate()
	o["variation"] = str(sp.variation)
	open_detail(found, rows, o)


## The physical therapy card of a lift: a switch, and when it is on, this
## week's sets (a day counts up to Pt.SETS_A_DAY of them) and how many days a
## week to aim for. Rebuilt in place.
static func _pt_block(holder: Control, lift: String) -> void:
	if not is_instance_valid(holder):
		return
	for old in holder.get_children():
		holder.remove_child(old)
		old.queue_free()
	var marks = App.pt()
	var on = Pt.is_pt(marks, lift)
	var c = Kit.card(6, Callable(), 10)
	if on:
		c.accent(Pal.PT)
	var row = Kit.hbox(8)
	row.add_child(Kit.vcenter(Icons.rect("pt", 16)))
	var label = Kit.clip("Physical therapy", 14, null, true)
	row.add_child(Kit.vcenter(label))
	row.add_child(Kit.switch(on, JourneyLifts._set_pt.bind(holder, lift), "Keep track of how often you do it"))
	c.add(row)
	if on:
		var mine = Pt.row_of(App.sessions(), marks, lift, App.today)
		if mine != null:
			var week = Kit.hbox(8)
			var dots = WeekBars.Dots.new()
			dots.setup(mine.weekShare, Dates.weekday_index(App.today), Pal.PT, 12)
			week.add_child(dots)
			week.add_child(Kit.vcenter(Kit.clip("%d of %d sets this week" % [int(mine.sets), int(mine.setsGoal)], 13, null, true)))
			week.add_child(Kit.vcenter(PtView.state_tag(mine)))
			c.add(week)
			var goal = Kit.hbox(6)
			goal.add_child(Kit.vcenter(Kit.clip("Aim for", 13, Pal.MUTED)))
			goal.add_child(Kit.vcenter(Kit.icon_button("minus", JourneyLifts._set_goal.bind(holder, lift, int(mine.perWeek) - 1), "One day fewer", 28)))
			# (a deep green, no shadow: light green pixel digits on the cream card read pale)
			goal.add_child(Kit.vcenter(PixelFont.rect(str(int(mine.perWeek)), 2, JourneyScreen.on_paper(Pal.PT), false)))
			goal.add_child(Kit.vcenter(Kit.icon_button("plus", JourneyLifts._set_goal.bind(holder, lift, int(mine.perWeek) + 1), "One day more", 28)))
			goal.add_child(Kit.vcenter(Kit.clip(PtView.aim_words(int(mine.perWeek)), 13, Pal.MUTED)))
			c.add(goal)
	holder.add_child(c)


static func _set_pt(on, holder: Control, lift: String) -> void:
	Sfx.tick()
	App.set_pt(lift, bool(on))
	_pt_block(holder, lift)


static func _set_goal(holder: Control, lift: String, per_week: int) -> void:
	if per_week < 1 or per_week > Pt.MAX_PER_WEEK:
		Sfx.error()
		return
	Sfx.tick()
	App.set_pt_goal(lift, per_week)
	_pt_block(holder, lift)


## The both-sides card of a lift: a switch for a single arm or single leg lift
## whose reps are typed as left and right added up (Sides). Rebuilt in place;
## the views above it are drawn again (`ctx`: LiftViews' own, or null for a
## lift never done), since the aim, the estimate and the ladder go by it.
## `tag_slot`: where the page's "L+R" tag goes.
static func _sides_block(holder: Control, lift: String, ctx, tag_slot) -> void:
	if not is_instance_valid(holder):
		return
	Kit.clear(holder)
	var on = Sides.both(App.settings(), lift)
	var c = Kit.card(6, Callable(), 10)
	c.set_meta("sides_card", on)
	if on:
		c.accent(Pal.LIFT)
	var row = Kit.hbox(8)
	row.add_child(Kit.vcenter(Icons.rect("repeat", 16)))
	row.add_child(Kit.vcenter(Kit.clip("Reps are both sides added up", 14, null, true)))
	var sw = Kit.switch(on, JourneyLifts._set_sides.bind(holder, lift, ctx, tag_slot), "A single arm or single leg lift logged as left + right in one number")
	sw.set_meta("sides_switch", on)
	row.add_child(sw)
	c.add(row)
	if on:
		c.add(Kit.para("You log left + right as one number: 25 is a 12 and a 13. The aim, the estimate and the rep ladder go by one side.", 12, Pal.MUTED))
	else:
		c.add(Kit.para("For a single arm or single leg lift you log as left + right in one number, so 25 is not read as 25 reps.", 12, Pal.MUTED))
	holder.add_child(c)
	if is_instance_valid(tag_slot):
		Kit.clear(tag_slot)
		if on:
			var t = Kit.tag(Sides.SHORT, Pal.LIFT, true, 12)
			t.tooltip_text = "Reps are both sides added up"
			t.set_meta("sides_tag", true)
			tag_slot.add_child(t)


## A lift's history with its sets carrying the lift's own weight jump and the body weight a rep carries
## (App.step_tagged's tags): new rows; the same rows when there is nothing to say.
static func _step_tagged(history: Array, lift: String) -> Array:
	var out = []
	for h in history:
		var sets = h.get("sets", [])
		var tagged = App.step_tagged(lift, sets)
		if is_same(tagged, sets):
			out.append(h)
		else:
			var row = h.duplicate()
			row["sets"] = tagged
			out.append(row)
	return out


## The keys that set a lift's weight jump (Steps): "Auto" (what its weights show, else the usual one) and the
## jumps equipment comes in. `after`: called once a key has stored its choice. The words on a key never change.
static func step_chips(lift: String, after: Callable) -> Control:
	var st = App.lift_step(lift)
	var auto = App.lift_step_auto(lift)
	var wu = str(st.unit)
	var flow = Kit.flow(5)
	var own = str(st.how) == "set"
	var ak = Kit.chip("Auto · %s" % Steps.words(float(auto.step), wu), not own, func():
		Sfx.tick()
		App.set_lift_step(lift, 0.0)
		after.call(), Pal.LIFT, 12)
	ak.tooltip_text = "%s: the jump its weights show, else the usual one" % lift
	ak.set_meta("step_chip", "auto")
	ak.set_meta("step_on", not own)
	flow.add_child(ak)
	for v in Steps.CHOICES.get(wu, []):
		var on = own and absf(float(st.step) - float(v)) <= 1e-6
		var k = Kit.chip(Steps.words(float(v), wu), on, func():
			Sfx.tick()
			App.set_lift_step(lift, float(v))
			after.call(), Pal.LIFT, 12)
		k.tooltip_text = "%s: weights go up %s at a time" % [lift, Steps.words(float(v), wu)]
		k.set_meta("step_chip", TTUtil.num_str(float(v)))
		k.set_meta("step_on", on)
		flow.add_child(k)
	return flow


## What a lift's weight jump is, in a sentence.
static func step_words(lift: String) -> String:
	var st = App.lift_step(lift)
	var said = Steps.words(float(st.step), str(st.unit))
	match str(st.how):
		"set":
			return "Yours: aims, records to go for and the Log tab's + and − go up %s at a time on this lift." % said
		"log":
			return "%s at a time, worked out from the weights you have used. Pick another if that is not how it goes up." % said
	return "The usual %s. Pick another if your dumbbells or the stack go up differently." % said


## The weight-jump card of a lift (Steps). Rebuilt in place; the views above are drawn again, since the aim goes by it.
static func _steps_block(holder: Control, lift: String, ctx) -> void:
	if not is_instance_valid(holder):
		return
	Kit.clear(holder)
	var st = App.lift_step(lift)
	var c = Kit.card(6, Callable(), 10)
	c.set_meta("steps_card", str(st.how))
	c.set_meta("steps_value", TTUtil.num_str(float(st.step)))
	if str(st.how) != "default":
		c.accent(Pal.LIFT)
	var row = Kit.hbox(8)
	row.add_child(Kit.vcenter(Icons.rect("plus", 16)))
	var title = Kit.clip("Weight jumps", 14, null, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(Kit.vcenter(title))
	row.add_child(Kit.vcenter(Kit.tag(Steps.words(float(st.step), str(st.unit)), Pal.LIFT, true, 12)))
	c.add(row)
	c.add(step_chips(lift, JourneyLifts._steps_changed.bind(holder, lift, ctx)))
	c.add(Kit.para(step_words(lift), 12, Pal.MUTED))
	holder.add_child(c)


static func _steps_changed(holder: Control, lift: String, ctx) -> void:
	if not is_instance_valid(holder):
		return
	var before = holder.global_position.y
	_steps_block(holder, lift, ctx)
	# The views above go by it: tag the history anew and draw the view again.
	if ctx is Dictionary and is_instance_valid(ctx.get("holder")):
		var at = ctx.history.find(ctx.cur)
		var bare = []
		for h in ctx.history:
			var row = h.duplicate()
			row["sets"] = Steps.tag_sets(h.get("sets", []), 0.0, 0.0)
			bare.append(row)
		ctx["history"] = _step_tagged(bare, lift)
		if not ctx.history.is_empty():
			ctx["cur"] = ctx.history[maxi(0, at)]
		LiftPage.redraw(ctx)
		_keep_in_place(ctx.get("sheet"), holder, before)


## The card of a bodyweight lift that counts the body weight in its weight moved (BodyLoad): what a rep moves, the
## weigh-in it goes by, or how to get one.
static func _body_card(lift: String) -> Control:
	var c = Kit.card(6, Callable(), 10)
	var kg = BodyLoad.kg_on(App.today)
	c.set_meta("body_card", kg > 0.0)
	var row = Kit.hbox(8)
	row.add_child(Kit.vcenter(Icons.rect("scale", 16)))
	row.add_child(Kit.vcenter(Kit.clip("Counts your body weight", 14, null, true)))
	c.add(row)
	if kg > 0.0:
		c.accent(Pal.LIFT)
		c.add(Kit.para("A rep moves %s: %s by your last weigh-in. Weight you add counts on top. The weight moved of a workout, your week and your lifetime total count it; the XP of a bodyweight rep is as it was." % [BodyLoad.share_words(lift), Fmt.fmt_weight(BodyLoad.per_rep(lift, App.today), App.weight_unit(), 0)], 12, Pal.MUTED))
	else:
		c.add(Kit.para("A rep moves %s. Log your weight once (Log, then Body check-in) and this lift's weight moved will count it." % BodyLoad.share_words(lift), 12, Pal.MUTED))
	return c


## The dumbbell card of a lift: a switch for weight typed per dumbbell, two of them (Pairs). Rebuilt in place; the
## views above are drawn again, since the weight moved goes by it.
static func _pairs_block(holder: Control, lift: String, ctx) -> void:
	if not is_instance_valid(holder):
		return
	Kit.clear(holder)
	var on = Pairs.on(App.settings(), lift)
	var c = Kit.card(6, Callable(), 10)
	c.set_meta("pairs_card", on)
	if on:
		c.accent(Pal.LIFT)
	var row = Kit.hbox(8)
	row.add_child(Kit.vcenter(Icons.rect("bolt", 16)))
	row.add_child(Kit.vcenter(Kit.clip("Weight is per dumbbell", 14, null, true)))
	var sw = Kit.switch(on, JourneyLifts._set_pairs.bind(holder, lift, ctx), "Two dumbbells, the weight of one typed")
	sw.set_meta("pairs_switch", on)
	row.add_child(sw)
	c.add(row)
	if on:
		c.add(Kit.para("You type the weight of one dumbbell: 50 means a 50 in each hand. The weight moved, the XP for it and the lifetime total count both; your heaviest set and the aims stay per dumbbell.", 12, Pal.MUTED))
	else:
		c.add(Kit.para("Off: the weight you type is all of it (one dumbbell, or both already added up), and it counts once.", 12, Pal.MUTED))
	holder.add_child(c)


static func _set_pairs(on, holder: Control, lift: String, ctx) -> void:
	Sfx.tick()
	var before = holder.global_position.y
	var was = Pairs.n(App.settings(), lift)
	App.set_pairs(lift, bool(on))
	_pairs_block(holder, lift, ctx)
	# The views above go by it: tag the history anew and draw the view again.
	if ctx is Dictionary and is_instance_valid(ctx.get("holder")):
		_retag_pairs(ctx, lift, was)
		LiftPage.redraw(ctx)
		_keep_in_place(ctx.get("sheet"), holder, before)


## The lift page's history tagged anew for how its weight counts (Pairs), and "lifted in all" (ctx.st, made when
## the page opened) counted the new way too. `was`: how it counted before.
static func _retag_pairs(ctx: Dictionary, lift: String, was: int) -> void:
	var n = Pairs.n(App.settings(), lift)
	var at = ctx.history.find(ctx.cur)
	ctx["history"] = Pairs.tagged(ctx.history, n)
	if not ctx.history.is_empty():
		ctx["cur"] = ctx.history[maxi(0, at)]
	if ctx.get("st") is Dictionary and was != n and was > 0:
		var st = (ctx.st as Dictionary).duplicate()
		st["volumeKg"] = float(st.get("volumeKg", 0.0)) * n / float(was)
		ctx["st"] = st


static func _set_sides(on, holder: Control, lift: String, ctx, tag_slot) -> void:
	Sfx.tick()
	var before = holder.global_position.y
	var pairs_was = Pairs.n(App.settings(), lift)
	App.set_both_sides(lift, bool(on))
	_sides_block(holder, lift, ctx, tag_slot)
	# (a dumbbell lift logged as both sides counts one dumbbell: Pairs.usual; its card and its weight moved follow)
	if Pairs.n(App.settings(), lift) != pairs_was:
		if _pairs_holder != null and is_instance_valid(_pairs_holder):
			_pairs_block(_pairs_holder, lift, ctx)
		if ctx is Dictionary:
			_retag_pairs(ctx, lift, pairs_was)
	# The views above go by it: tag the history anew and draw the view again.
	if ctx is Dictionary and is_instance_valid(ctx.get("holder")):
		var n = Sides.n(App.settings(), lift)
		var at = ctx.history.find(ctx.cur)
		ctx["history"] = Sides.tagged(ctx.history, n)
		if not ctx.history.is_empty():
			ctx["cur"] = ctx.history[maxi(0, at)]
		ctx["sides"] = n
		LiftPage.redraw(ctx)
		_keep_in_place(ctx.get("sheet"), holder, before)


## The views above a card were drawn again and are a little taller or
## shorter: scroll the sheet by as much, so the card (and the switch that
## was just tapped) stays where it was.
static func _keep_in_place(sh, c: Control, before: float) -> void:
	if not is_instance_valid(sh):
		return
	await sh.get_tree().process_frame
	await sh.get_tree().process_frame
	if not is_instance_valid(sh) or sh._closing or not is_instance_valid(c):
		return
	var moved = c.global_position.y - before
	if absf(moved) >= 1.0:
		sh._scroll.scroll_vertical += int(round(moved))


## The lift's bests, from the log: three tiles and one line of totals.
## `side_e1rm` (0 or more): the lift's reps are both sides added up (Sides),
## and this is its estimate going by one side.
static func _records(box: Control, st: Dictionary, wu: String, side_e1rm: float = -1.0) -> void:
	box.add_child(Kit.section_title("Records"))
	var vals
	var caps
	if float(st.bestKg) > 0.0:
		var both = side_e1rm >= 0.0
		var bw = JourneyScreen.split_unit(Fmt.fmt_weight(float(st.bestKg), wu))
		var e1 = JourneyScreen.split_unit(Fmt.fmt_weight(side_e1rm if both else float(st.e1rm), wu, 0))
		vals = [bw[0], e1[0], str(int(st.count))]
		caps = ["%s × %d %sbest" % [bw[1], int(st.bestReps), (Sides.SHORT + " ") if both else ""], "%s est. 1RM%s" % [e1[1], " a side" if both else ""], "Sessions"]
		# (a dumbbell lift typed per dumbbell: the heaviest is one dumbbell's weight)
		if Pairs.n(App.settings(), str(st.get("name", ""))) > 1:
			caps[0] = "%s each × %d" % [bw[1], int(st.bestReps)]
	elif LiftTrend.held(st.history):
		# A stretch or other hold: seconds are what counts.
		vals = [str(longest_hold(st.history)), Xp.fmt_int(st.reps), str(int(st.count))]
		caps = ["s longest hold", "Holds in all", "Sessions"]
	elif not heaviest_band(st.history).is_empty():
		# Done with a resistance band: the heaviest band, the most reps with it.
		var hb = heaviest_band(st.history)
		vals = [Bands.name_of(hb.band), str(int(hb.reps)), str(int(st.count))]
		caps = ["Heaviest band", "Reps with it", "Sessions"]
	else:
		vals = [str(int(st.bwReps)), Xp.fmt_int(st.reps), str(int(st.count))]
		caps = ["Best set", "Reps in all", "Sessions"]
	var sc = JourneyScreen.fit_scale(vals, 96, 3)
	var g = Kit.grid(3, 8)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var cols = [Pal.ACCENT, Pal.LIFT, Pal.TEXT]
	for i in range(3):
		var t = JourneyScreen.well_tile(vals[i], caps[i], cols[i], sc)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if i == 0 and caps[0] == "Heaviest band":
			t.set_meta("band_record", heaviest_band(st.history).band)
		g.add_child(t)
	box.add_child(g)
	# (The heaviest set for each number of reps is the ladder under it: LiftViews.progress.)
	var facts = "Last done %s" % Dates.relative_day(st.last, App.today)
	if float(st.volumeKg) > 0.0:
		facts += " · %s lifted in all" % Fmt.fmt_big_kg(float(st.volumeKg), wu)
	box.add_child(Kit.muted(facts, 12))


## The page of one lift, top to bottom: its variations, three keys for three
## views of it (LiftViews: Compare, Progress, Logbook), the physical therapy
## switch and the notes. opts:
##   "pending": {"date", "sets"}  sets from the phone note that are not in the
##                                log yet: they are the newest session, and a
##                                point on the chart
##   "skip_id": a session to leave out of the history (the one such a note replaces)
##   "session_id": the logged session the page is about (else the newest)
##   "view": "compare" | "progress" | "logbook" (else the last one picked)
static func open_detail(e: Dictionary, rows: Array, opts: Dictionary = {}) -> void:
	Sfx.tap()
	var wu = App.weight_unit()
	var sheet = Kit.sheet(e.name)
	var box = sheet.box
	# Which variation the page is on: the one asked for, else the one done last,
	# else the usual one.
	var choices = LiftLibrary.variation_list(e)
	var pick = null
	if opts.has("variation"):
		for d in choices:
			if Xp.normalize_exercise(str(d.variation)) == Xp.normalize_exercise(str(opts.variation)):
				pick = d
		if pick == null:
			pick = {"variation": str(opts.variation), "name": LiftNames.join(str(e.name), str(opts.variation)), "st": null}
			choices.push_front(pick)
	elif not choices.is_empty():
		pick = choices[0]
	else:
		pick = {"variation": "", "name": str(e.name), "st": null}
		choices.append(pick)
	var st = pick.st
	if st != null and opts.get("skip_id") != null:
		# The session being replaced is not part of what it is compared with.
		var kept = st.history.filter(func(hh): return hh.id != opts.skip_id)
		if kept.size() != st.history.size():
			st = st.duplicate()
			st["history"] = kept
			if kept.is_empty():
				st = null
	var lift = str(pick.name)
	# Every session of the lift, newest first, the note's sets among them.
	var history = []
	if st != null:
		history = st.history.duplicate()
	var pending = opts.get("pending")
	LiftViews.note_word = str(pending.get("word", "In your note")) if pending is Dictionary else "In your note"
	if pending is Dictionary:
		history.append({"date": str(pending.date), "id": "", "sets": pending.sets, "note": true})
		TTUtil.stable_sort(history, func(a, b):
			if str(a.date) != str(b.date):
				return str(a.date) > str(b.date)
			return bool(a.get("note", false)) and not bool(b.get("note", false)))
	# A lift whose reps are both sides added up: its sets say so (Sides), and the
	# aim, the estimate and the rep ladder below go by one side.
	var sides = Sides.n(App.settings(), lift)
	if sides > 1:
		history = Sides.tagged(history, sides)
	# A dumbbell lift typed per dumbbell: its sets say so (Pairs), and the weight moved below counts both.
	var pairs = Pairs.n(App.settings(), lift)
	if pairs > 1:
		history = Pairs.tagged(history, pairs)
	# A pull-up, a dip, a push-up: a rep moves the body too (BodyLoad). Its sets say how much, by each day's weigh-in.
	if BodyLoad.share(lift) > 0.0:
		history = BodyLoad.tagged(history, lift)
	# The lift's own weight jump (Steps), where it is not the usual one: "Next time" steps by it.
	history = _step_tagged(history, lift)
	var cur = null
	if pending is Dictionary:
		for hh in history:
			if bool(hh.get("note", false)):
				cur = hh
	elif opts.get("session_id") != null:
		# Opened from a logged session: the page is about that day.
		for hh in history:
			if hh.id == opts.session_id:
				cur = hh
	if cur == null and not history.is_empty():
		cur = history[0]

	var tags = Kit.flow(6)
	# (the body part with its muscle's icon: a plain "Back" tag at the top left read like a Back key, 2026-11-27)
	tags.add_child(Kit.icon_chip(TodayView.part_icon(str(e.part)), LiftLibrary.part_name(e.part), part_color(e.part), "The muscle it works most"))
	if e.own:
		tags.add_child(Kit.tag("Your own", Pal.PANEL2, false, 12))
	if Pt.is_pt(App.pt(), lift) or (pending is Dictionary and bool(pending.get("pt", false))):
		tags.add_child(SessionView.pt_tag(12))
	# (filled by the both-sides card below, which can change it)
	var sides_tag = Kit.hbox(0)
	tags.add_child(sides_tag)
	box.add_child(tags)

	# The variations: done ones lit, the rest to try. One tap switches the page.
	if choices.size() > 1 or str(pick.variation) != "":
		var vf = Kit.vbox(4)
		box.add_child(vf)
		_variation_chips(vf, sheet, e, rows, choices, pick, false)

	var ctx = null
	if cur == null:
		var nc = Kit.card(4, Callable(), 10)
		nc.accent(Pal.SECOND)
		var nr = Kit.hbox(8)
		nr.add_child(Kit.vcenter(Icons.rect("bolt", 22)))
		nr.add_child(Kit.para("New to you. Add it to a workout and it starts a history here.", 13, null, true))
		nc.add(nr)
		box.add_child(nc)
	else:
		# One scroll (LiftPage, 2026-11-30): records, the day against last time, the chart, the reps at each weight,
		# every day, then the extras folded. `opts.view` (from the old three views) is no longer read.
		ctx = {"sheet": sheet, "lift": lift, "history": history, "cur": cur, "st": st, "wu": wu,
			"goal": Pt.per_week(App.pt(), lift) if Pt.is_pt(App.pt(), lift) else 0, "view": "page", "sides": sides,
			# Not done today and not opened from a session or the note: the page is about the LATEST time, and
			# says so (it used to say "THIS TIME... better than last time" of a day a week ago).
			"past": not (pending is Dictionary) and opts.get("session_id") == null and str(cur.date) != App.today}
		LiftPage.build(box, ctx)

	# (2026-11-30) The lift's switches, under a heading of their own, after everything about how it went.
	box.add_child(Kit.sub_head("SETTINGS FOR THIS LIFT", Pal.SECOND))
	var pt_holder = Kit.vbox(0)
	pt_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(pt_holder)
	_pt_block(pt_holder, lift)
	var sides_holder = Kit.vbox(0)
	sides_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(sides_holder)
	_sides_block(sides_holder, lift, ctx, sides_tag)
	# A bodyweight lift whose weight moved counts the body (BodyLoad): said in words.
	if BodyLoad.share(lift) > 0.0:
		box.add_child(_body_card(lift))
	# The weight jumps of a lift that carries weight (Steps).
	if st != null and LiftTrend.weighted(st.history):
		var steps_holder = Kit.vbox(0)
		steps_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_child(steps_holder)
		_steps_block(steps_holder, lift, ctx)
	# A dumbbell lift: is the weight per dumbbell, two of them (Pairs)?
	_pairs_holder = null
	if Pairs.is_dumbbell(lift) or Pairs.on(App.settings(), lift):
		var pairs_holder = Kit.vbox(0)
		pairs_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_child(pairs_holder)
		_pairs_holder = pairs_holder
		_pairs_block(pairs_holder, lift, ctx)

	# A goal with a date for this lift (LiftGoals): redrawn in place when one is set or taken off.
	var goal_holder = Kit.vbox(0)
	goal_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(goal_holder)
	var fill_goal = func(me):
		Kit.clear(goal_holder)
		goal_holder.add_child(TrackingViews.goal_block(lift, func(): me.call(me)))
	if Slim.GOALS:
		fill_goal.call(fill_goal)

	if not e.own:
		box.add_child(Kit.section_title("How to do it"))
		box.add_child(Kit.para(e.tip, 14))
		if str(e.also) != "":
			box.add_child(Kit.muted_para("Also works: " + str(e.also), 12))

	var add = Kit.button("Add to today's workout", "primary", JourneyLifts._add.bind(sheet, lift), "lg", "plus")
	add.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(add)
	if App.lift_sessions(lift) > 0:
		# Filed under the wrong name? Rename it, or move it under another movement.
		var ren = Kit.button("Rename or move this lift", "ghost", JourneyLifts.open_rename.bind(sheet, lift), "sm", "edit")
		ren.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		ren.set_meta("rename_lift", true)
		box.add_child(ren)
	sheet.open()


## Rename a lift, or move it under another movement: the movement and the
## variation as two boxes, the nearest movements as keys, and what will happen
## said before it does (how many workouts; joined with a lift that is there
## already). App.rename_lift does it everywhere and keeps a copy of the save.
static func open_rename(from_sheet, lift: String) -> void:
	Sfx.tap()
	var sp = LiftNames.split(lift)
	var n = App.lift_sessions(lift)
	var sheet = Kit.sheet("Rename lift")
	var box = sheet.box
	box.add_child(Kit.muted_para("%s is in %d workout%s. A new name goes into all of them; its sets, dates and records come along." % [lift, n, "" if n == 1 else "s"], 13))
	box.add_child(Kit.label("MOVEMENT", 10, Pal.MUTED, true))
	var move = Kit.input(str(sp.move), "Bench Press")
	move.select_all_on_focus = false
	move.set_meta("rename_move", true)
	box.add_child(move)
	var near = Kit.flow(6)
	box.add_child(near)
	box.add_child(Kit.label("VARIATION (position or equipment)", 10, Pal.MUTED, true))
	var vari = Kit.input(str(sp.variation), "none")
	vari.select_all_on_focus = false
	vari.set_meta("rename_variation", true)
	box.add_child(vari)
	var said = Kit.para("", 14, null, true)
	said.set_meta("rename_said", true)
	box.add_child(said)
	var go = Kit.button("Rename", "primary", Callable(), "lg")
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(go)
	var moves = []
	for r in LiftLibrary.rows(App.sessions()):
		moves.append(str(r.name))
	var refresh = func():
		var name_now = LiftNames.join(move.text.strip_edges(), vari.text.strip_edges())
		var same = name_now == lift
		var there = 0 if Xp.normalize_exercise(name_now) == Xp.normalize_exercise(lift) else App.lift_sessions(name_now)
		if move.text.strip_edges() == "":
			said.text = "Give it a movement name."
		elif same:
			said.text = "Change the movement or the variation."
		elif there > 0:
			said.text = "You already have %s (%d workout%s): the two become one lift." % [name_now, there, "" if there == 1 else "s"]
		else:
			said.text = "It will be: %s" % name_now
		said.add_theme_color_override("font_color", Pal.SECOND if there > 0 else (Pal.MUTED if same else Pal.TEXT))
		go.disabled = same or move.text.strip_edges() == ""
		go.text = "Join the two" if there > 0 else "Rename"
	var fill_near = func():
		Kit.clear(near)
		var typed = move.text.strip_edges()
		if typed == "" or typed == str(sp.move):
			return
		for hit in LiftMatch.find(typed, moves, 4):
			if str(hit.name) == typed:
				continue
			var chip = LogWidgets.mini_chip(str(hit.name), false, Callable(), Pal.LIFT)
			chip.pressed.connect(func():
				Sfx.tick()
				move.text = str(hit.name)
				Kit.clear(near)
				refresh.call())
			near.add_child(chip)
	move.text_changed.connect(func(_t):
		fill_near.call()
		refresh.call())
	vari.text_changed.connect(func(_t): refresh.call())
	go.pressed.connect(func():
		var res = App.rename_lift(lift, LiftNames.join(move.text.strip_edges(), vari.text.strip_edges()))
		if not bool(res.ok):
			App.toast("Nothing to rename", "info", "info")
			return
		Sfx.claim()
		App.toast(("Joined with %s: %d workout%s moved" if bool(res.joined) else "Now %s, in %d workout%s") % [str(res.name), int(res.sessions), "" if int(res.sessions) == 1 else "s"], "good", "check")
		sheet.close()
		if from_sheet != null and is_instance_valid(from_sheet):
			from_sheet.close()
		JourneyLifts.open_named(str(res.name)))
	refresh.call()
	sheet.open()


## The variation chips at the top of a lift's page. With many variations only
## the ones done (and the one shown) are there, and "+N more" shows the rest.
static func _variation_chips(vf: Control, sheet: Sheet, e: Dictionary, rows: Array, choices: Array, pick: Dictionary, all: bool) -> void:
	if not is_instance_valid(vf):
		return
	Kit.clear(vf)
	var wu = App.weight_unit()
	var fmt_w = func(kg): return Fmt.fmt_weight(float(kg), wu)
	# The variations done, each a row: its name, how often, when last and what was done last (2026-11-27:
	# the chips alone did not say which variation a history was about). The page's own one is lit.
	var done = choices.filter(func(d): return d.st != null)
	if not done.is_empty():
		vf.add_child(Kit.label("YOUR VARIATIONS" if done.size() > 1 else "YOUR VARIATION", 10, Pal.MUTED, true))
	# Done at two gyms or more (Stations, 2026-11-30): the variations by gym, under a caption each (meta
	# `variation_gym`), in the AT keys' order, the ones that say no gym last.
	var gym_of = {}
	for d in done:
		# (a lift that needs no cable or machine is done at any gym: "*any", listed last)
		gym_of[str(d.name)] = Stations.of_name(str(d.name)) if Stations.applies(str(d.name)) else "*any"
	var gyms = []
	for d in done:
		if not gyms.has(gym_of[str(d.name)]):
			gyms.append(gym_of[str(d.name)])
	if gyms.size() > 1:
		var order = Stations.listed({}, App.sessions())
		gyms.sort_custom(func(a, b):
			var ia = order.find(a) if a != "" and a != "*any" else (998 if a == "" else 999)
			var ib = order.find(b) if b != "" and b != "*any" else (998 if b == "" else 999)
			return (ia if ia >= 0 else 500) < (ib if ib >= 0 else 500))
		var sorted = []
		for g in gyms:
			for d in done:
				if gym_of[str(d.name)] == g:
					sorted.append(d)
		done = sorted
	var gym_shown = null
	for d in done:
		if gyms.size() > 1 and gym_of[str(d.name)] != gym_shown:
			gym_shown = gym_of[str(d.name)]
			var gw = gym_words(str(gym_shown))
			var gl = Kit.label(gw, 11, Pal.LIFT if gym_shown != "" and gym_shown != "*any" else Pal.MUTED, true)
			gl.set_meta("variation_gym", str(gym_shown))
			vf.add_child(Kit.pad(gl, 2, 4, 0, 0))
		var here = d.name == pick.name
		var r = Kit.row(Callable() if here else JourneyLifts._switch.bind(sheet, e, rows, str(d.variation)), Pal.LIFT if here else Pal.LINE, Pal.LIFT if here else null, 6, 1, 0.14 if here else 0.0)
		r.set_meta("variation_row", str(d.variation))
		r.set_meta("variation_here", here)
		r.tooltip_text = "This page" if here else "Open this variation"
		var h = Kit.hbox(6)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var said = str(d.variation) if str(d.variation) != "" else "No variation"
		var nl = Kit.clip(said, 14, null, true)
		nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(Kit.vcenter(nl))
		var n = int(d.st.count)
		h.add_child(Kit.vcenter(Kit.label("%d time%s · %s" % [n, "" if n == 1 else "s", Missions.when_text(str(d.st.last), App.today)], 11, Pal.MUTED, true)))
		r.add(h)
		if not d.st.history.is_empty():
			r.add(Kit.clip("Last: " + LiftHistory.describe_sets(d.st.history[0].sets, fmt_w), 12, Pal.TEXT if here else Pal.MUTED))
		vf.add_child(r)
	# The ones not done yet, to try: chips (a few, then "+N more"). With variations done, one key that opens them
	# (2026-11-30: a row of chips there pushed the records down the page).
	var fresh = choices.filter(func(d): return d.st == null)
	if fresh.is_empty():
		return
	if not all and not done.is_empty() and not fresh.any(func(d): return d.name == pick.name):
		var tk = LogWidgets.mini_chip("Other ways to try · %d" % fresh.size(), false, JourneyLifts._more_variations.bind(vf, sheet, e, rows, choices, pick), Pal.MUTED)
		tk.tooltip_text = "Show the variations not done yet"
		tk.set_meta("variation_more", fresh.size())
		vf.add_child(tk)
		return
	var flow = Kit.flow(5)
	flow.add_child(Kit.vcenter(Kit.label("NOT TRIED" if not done.is_empty() else "VARIATIONS", 10, Pal.MUTED, true)))
	var hidden = 0
	for d in fresh:
		if not all and fresh.size() > 6 and d.name != pick.name and flow.get_child_count() > 5:
			hidden += 1
			continue
		var said2 = str(d.variation) if str(d.variation) != "" else "No variation"
		# (the page's own one an orange key, as every pick-one of the game: it was pale blue, the old look)
		var chip = LogWidgets.mini_chip(said2, d.name == pick.name, JourneyLifts._switch.bind(sheet, e, rows, str(d.variation)), Pal.ACCENT2 if d.name == pick.name else Pal.MUTED)
		chip.tooltip_text = "Not done yet"
		if d.name != pick.name:
			chip.modulate.a = 0.75
		flow.add_child(chip)
	if hidden > 0:
		var more = LogWidgets.mini_chip("+%d more" % hidden, false, JourneyLifts._more_variations.bind(vf, sheet, e, rows, choices, pick), Pal.MUTED)
		more.tooltip_text = "Show every variation"
		flow.add_child(more)
	vf.add_child(flow)


## A gym's caption over its variations: "AT SOUTH GYM · LF" (the player's gym with that station), "AT HOME", "ANY GYM" for
## free weights, "NO GYM SAID" for a cable or machine whose name says none.
static func gym_words(station: String) -> String:
	if station == "*any":
		return "ANY GYM"
	if station == "":
		return "NO GYM SAID"
	for g in App.gyms():
		if str(g.station) == station:
			var nm = str(g.name).to_upper()
			return "AT " + nm + ("" if nm == station.to_upper() else " · " + station)
	if station == "Home" or station == "Gym" or Stations.full_name(station) == station:
		return "AT " + station.to_upper()
	return "AT %s · %s" % [station.to_upper(), Stations.full_name(station)]


static func _more_variations(vf: Control, sheet: Sheet, e: Dictionary, rows: Array, choices: Array, pick: Dictionary) -> void:
	Sfx.tick()
	_variation_chips(vf, sheet, e, rows, choices, pick, true)


## Another variation of the same movement: the page again, on that one.
static func _switch(sheet: Sheet, e: Dictionary, rows: Array, variation: String) -> void:
	if is_instance_valid(sheet):
		sheet.close()
	open_detail(e, rows, {"variation": variation})


static func _edit(sheet: Sheet, session_id) -> void:
	Sfx.tap()
	sheet.close()
	App.open_log("lift", session_id)


## From a day in the lift's history to everything done in that session.
static func _open_session(sheet: Sheet, session_id) -> void:
	var s = App.session_by_id(session_id)
	if s == null:
		return
	sheet.close()
	SessionView.open(s)


## Open the lifting form with this exercise on it (see LogLiftEditor.build).
static func _add(sheet: Sheet, lift_name: String) -> void:
	Sfx.tap()
	sheet.close()
	App.pending_exercise = lift_name
	App.open_log("lift")
	App.toast("%s added to your workout" % lift_name, "good", "check")
