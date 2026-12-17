class_name WorkoutCard
extends RefCounted
## The Hero tab's TODAY'S WORKOUT and BODY (2026-12-15, Slim): what the big TODAY card did for a workout, and nothing
## else. TODAY'S WORKOUT (section `workout`): the day's kind and Rest (TodayView._day_row), the gym (GymsView.picker),
## then the lifts: the day's prep when there is one, else the suggestion as a prep would start (Prep.from_plan of the
## day's plan: the player's last days of that kind, PrepGuess), a row each (meta `workout_lift` = the name, `workout_done`
## once done today, an idea under it: `workout_idea`), then Prep / Edit prep (or Prep tomorrow once today's lifting is
## in) and Start / Continue workout. BODY (section `body_card`): the latest weight and the 4-week trend
## (TrainingReport.body_trend), the last photos, Check in.

## Today's workout as the Hero tab shows it: the day's prep, else the suggestion as a prep starts (Prep.from_plan);
## [] on a day called rest. {list, prepped}.
static func today_list() -> Dictionary:
	var plan = App.plan()
	var prep = Prep.lifts_of(Prep.of(App.settings(), App.today))
	if not prep.is_empty():
		return {"list": prep, "prepped": true}
	if bool(plan.get("off", false)):
		return {"list": [], "prepped": false}
	return {"list": Prep.from_plan(plan.lifts, TodayView._step_kg(App.weight_unit())), "prepped": false}


static func card() -> Control:
	var plan = App.plan()
	var off = bool(plan.get("off", false))
	var wu = App.weight_unit()
	var band = null
	if off:
		band = Kit.tag("Rest day", Pal.SECOND, true, 13)
	elif str(plan.get("label", "")) != "":
		band = Kit.tag(str(plan.label), Pal.LIFT, true, 13)
	var c = Kit.section("workout", "TODAY'S WORKOUT", "lift", Pal.SECOND if off else Pal.LIFT, band, Callable(), 8, 10)
	if not plan.cycle.is_empty() or off or not plan.lifts.is_empty():
		c.add(TodayView._day_row(plan))
	var gp = GymsView.picker(App.today, Callable())
	if gp != null:
		gp.set_meta("today_gym", true)
		c.add(gp)
	if off:
		c.add(TodayView._rest_row(plan))
	var tl = today_list()
	var prepped = bool(tl.prepped)
	var list: Array = tl.list
	if App.sessions().is_empty():
		c.add(TodayView._first_day_row())
	elif list.is_empty() and not off:
		var nl = Kit.para("Nothing to suggest yet: prep today to pick your lifts, or start a workout.", 13, Pal.MUTED)
		nl.set_meta("today_no_lifts", true)
		c.add(nl)
	if not list.is_empty():
		var why = "YOUR PREP" if prepped else "SUGGESTED"
		var sub = ""
		if not prepped:
			var first = plan.lifts[0] if not plan.lifts.is_empty() else {}
			sub = str(first.get("why", "")) if bool(first.get("fromDays", false)) else "From your habits"
		var done_n = 0
		var done_of = {}
		for x in list:
			var d = _done_today(str(x.name))
			done_of[str(x.name)] = d
			if d != "":
				done_n += 1
		var hd = Kit.sub_head("%s · %d OF %d DONE" % [why, done_n, list.size()] if done_n > 0 else why, Pal.LIFT)
		hd.set_meta("workout_head", prepped)
		c.add(hd)
		if sub != "":
			var sl = Kit.clip(sub, 12, Pal.MUTED)
			sl.set_meta("workout_why", sub)
			c.add(sl)
		var fmt_w = func(kg): return Fmt.fmt_weight(float(kg), wu)
		for i in range(list.size()):
			c.add(_row(list[i], i + 1, str(done_of[str(list[i].name)]), fmt_w))
	var keys = _keys(plan, list)
	if keys != null:
		c.add(keys)
	return c


## The lift done today by this name, or by its movement ("" when not done).
static func _done_today(lift_name: String) -> String:
	var mk = Xp.normalize_exercise(Missions.move_of(lift_name))
	for s in Missions.training_of(App.sessions()):
		if str(s.get("date", "")) != App.today or str(s.get("discipline", "")) != "lift":
			continue
		for ex in s.get("exercises", []):
			if LiftTrend.real_sets(ex.get("sets", [])).is_empty():
				continue
			var n = str(ex.get("name", ""))
			if Xp.normalize_exercise(n) == Xp.normalize_exercise(lift_name) or Xp.normalize_exercise(Missions.move_of(n)) == mk:
				return n
	return ""


## A lift's row: its number, the movement and its variation (in the colour of its equipment), the sets to do, a tick
## once done today; a tap opens its page.
static func _row(x: Dictionary, num: int, done: String, fmt_w: Callable) -> Control:
	var n = done if done != "" else str(x.name)
	var sp = LiftNames.split(n)
	var r = Kit.row(func(): JourneyLifts.open_named(n, {}), null, Pal.GOOD if done != "" else null, 8, 2, 0.12 if done != "" else 0.0)
	r.set_meta("workout_lift", str(x.name))
	r.set_meta("workout_done", done != "")
	var h = Kit.hbox(8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var plate = Kit.tag(str(num), JourneyLifts.part_color(Missions.part_of(n)) if Missions.part_of(n) != "" else Pal.LIFT, true, 12)
	h.add_child(Kit.vcenter(plate))
	var v = Kit.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var top = Kit.squeeze(6)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(Kit.soft_name(Missions.short_name(str(sp.move)), 15, null, true, 200.0))
	if str(sp.variation) != "":
		top.add_child(SessionView.variation_tag(str(sp.variation), 11, true, str(sp.move)))
	v.add_child(top)
	var said = LiftHistory.describe_sets(x.get("sets", []), fmt_w) if done == "" else "Done today"
	if said == "":
		said = "New: pick the weight" if done == "" else "Done today"
	var sl = Kit.clip(said, 12, Pal.GOOD_DARK if done != "" else Pal.MUTED, done != "")
	sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(sl)
	var idea = x.get("idea")
	if done == "" and idea is Dictionary:
		var il = Kit.clip("Idea: try %s" % (LiftSpec.said(str(idea.name)) if LiftSpec.said(str(idea.name)) != "" else str(idea.name)), 11, Pal.SECOND)
		il.mouse_filter = Control.MOUSE_FILTER_IGNORE
		il.set_meta("workout_idea", str(idea.name))
		v.add_child(il)
	h.add_child(v)
	h.add_child(Kit.vcenter(TodayView._tick(done != "")))
	r.add(h)
	return r


## Prep / Edit prep (Prep tomorrow once today's lifting is in, or on a rest day) and Start / Continue workout.
static func _keys(plan: Dictionary, list: Array):
	var names = []
	for x in list:
		if _done_today(str(x.name)) == "":
			names.append(str(x.name))
	var draft = App.draft_load("lift") != null
	var going = App.lift_today()
	var start = null
	if not names.is_empty() or draft or going != null:
		start = Kit.button("Continue workout" if (draft or going != null) else "Start workout", "good", TodayView._start.bind(names), "lg", "lift")
		start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		start.set_meta("start_workout", true)
	var prep = null
	if going != null or bool(plan.get("off", false)):
		var tmr = Dates.add_days(App.today, 1)
		var next_prepped = Prep.of(App.settings(), tmr) != null
		prep = Kit.button("Edit tomorrow" if next_prepped else "Prep tomorrow", "secondary", PrepView.open.bind(tmr), "lg", "edit")
		prep.set_meta("prep_next", next_prepped)
	else:
		var prepped = Prep.of(App.settings(), App.today) != null
		prep = Kit.button("Edit prep" if prepped else "Prep today", "secondary", PrepView.open.bind(App.today), "lg", "edit")
		prep.set_meta("prep_today", prepped)
	prep.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if start == null:
		return prep
	var row = Kit.flow(8)
	row.add_child(prep)
	row.add_child(start)
	return row


## BODY: the latest weight and how it is going, the last photos, Check in.
static func body_card() -> Control:
	var body = App.body()
	var wu = App.weight_unit()
	var c = Kit.section("body_card", "BODY", "scale", Pal.SECOND, Kit.link("All →", App.go.bind("journey", "body"), 13, Pal.SECOND.lightened(0.5)), Callable(), 6, 10)
	var last_w = null
	var last_photo = ""
	for b in body:
		if float(b.get("weightKg", 0.0)) > 0.0 and (last_w == null or str(b.date) > str(last_w.date)):
			last_w = b
		if b.get("photos") is Dictionary and not (b.photos as Dictionary).is_empty() and str(b.date) > last_photo:
			last_photo = str(b.date)
	var h = Kit.hbox(10)
	var v = Kit.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if last_w == null:
		v.add_child(Kit.label("No weigh-in yet", 15, Pal.TEXT, true))
	else:
		var wl = Kit.label(Fmt.fmt_weight(float(last_w.weightKg), wu), 20, Pal.TEXT, true)
		wl.set_meta("body_weight", float(last_w.weightKg))
		v.add_child(wl)
		var tr = TrainingReport.body_trend(body, App.sessions(), App.pt(), App.today)
		var bits = ["weighed %s" % TodayView._when(str(last_w.date)).to_lower()]
		if int(tr.n) >= 2 and absf(float(tr.weekly)) > 0.0:
			bits.append("%s%s a week" % ["+" if float(tr.weekly) > 0.0 else "-", Fmt.fmt_weight(absf(float(tr.weekly)), wu)])
		var tl = Kit.clip(" · ".join(PackedStringArray(bits)), 12, Pal.MUTED)
		tl.set_meta("body_trend_line", true)
		v.add_child(tl)
	if last_photo != "":
		v.add_child(Kit.clip("Last photos %s" % TodayView._when(last_photo).to_lower(), 12, Pal.MUTED))
	h.add_child(v)
	var ci = Kit.button("Check in", "good", func(): App.open_log("body"), "md", "plus")
	ci.set_meta("body_check_in", true)
	h.add_child(Kit.vcenter(ci))
	c.add(h)
	return c
