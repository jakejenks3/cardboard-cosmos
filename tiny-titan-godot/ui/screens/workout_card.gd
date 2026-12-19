class_name WorkoutCard
extends RefCounted
## The Hero tab's TODAY and BODY (2026-12-15, Slim): what the big TODAY card did for a workout, and nothing
## else. TODAY (section `workout`; it was "TODAY'S WORKOUT" until the day's run joined it, 2026-12-18: "still tell me
## what it is in the plan, but if I want to change what I'm doing that day, I want to be able to do that easily"): the
## day's kind and Rest (TodayView._day_row), the gym (GymsView.picker), the day's run from the race plan with its Log
## it and Move keys, or the week's next run with "Run it today" (MarathonView.today_block), then the lifts: the day's prep when there is one, else the suggestion as a prep would start (Prep.from_plan of the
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
	var run_block = MarathonView.today_block()
	var with_run = run_block != null and ["planned", "open"].has(str(run_block.get_meta("run_today", "")))
	var band = null
	var said = day_words(plan, with_run)
	if said != "":
		band = Kit.tag(said, Pal.SECOND if off else Pal.LIFT, true, 13)
		band.set_meta("today_band", said)
	var c = Kit.section("workout", "TODAY", "lift", Pal.SECOND if off else Pal.LIFT, band, Callable(), 8, 10)
	if not plan.cycle.is_empty() or off or not plan.lifts.is_empty():
		c.add(TodayView._day_row(plan))
	var gp = GymsView.picker(App.today, Callable())
	if gp != null:
		gp.set_meta("today_gym", true)
		c.add(gp)
	if off:
		c.add(TodayView._rest_row(plan))
	if run_block != null:
		c.add(run_block)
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
		if run_block != null:
			why = "LIFTS · " + why
		var hd = Kit.sub_head("%s · %d OF %d DONE" % [why, done_n, list.size()] if done_n > 0 else why, Pal.LIFT)
		hd.set_meta("workout_head", prepped)
		c.add(hd)
		if sub != "":
			var sl = Kit.clip(sub, 12, Pal.MUTED)
			sl.set_meta("workout_why", sub)
			c.add(sl)
		var fmt_w = func(kg): return Fmt.fmt_weight(float(kg), wu)
		if fold_done and list.size() >= 2 and done_n == list.size() and shown_on != App.today:
			# Every lift is in: one line, so the page begins with what comes next (2026-12-18).
			c.add(_all_done_row(list))
		else:
			for i in range(list.size()):
				c.add(_row(list[i], i + 1, str(done_of[str(list[i].name)]), fmt_w))
	var keys = _keys(plan, list)
	if keys != null:
		c.add(keys)
	return c


## Once every lift of the day is done its rows fold into one line (meta `workout_all_done` = how many; the
## key "Show", meta `workout_show_done`, brings the rows back for the day). Off in the walkthroughs that read
## the done rows (tests/shots.gd).
static var fold_done: bool = true
static var shown_on: String = ""


static func _all_done_row(list: Array) -> Control:
	var r = Kit.row(Callable(), null, Pal.GOOD, 8, 4)
	r.set_meta("workout_all_done", list.size())
	var h = Kit.hbox(8)
	h.add_child(Kit.vcenter(Kit.tick_box(true, 26)))
	var v = Kit.vbox(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(Kit.clip("All %d lifts done" % list.size(), 15, Pal.TEXT, true))
	var names = PackedStringArray()
	for x in list:
		names.append(str(x.name).split(LiftNames.SEP)[0])
	v.add_child(Kit.clip(" · ".join(names), 12, Pal.MUTED))
	h.add_child(v)
	var show = Kit.button("Show", "ghost", func():
		WorkoutCard.shown_on = App.today
		App.changed.emit(), "sm")
	show.set_meta("workout_show_done", true)
	show.tooltip_text = "Show today's lifts"
	h.add_child(Kit.vcenter(show))
	r.add(h)
	return r


## What today is in the plan, in a few words: "Pull day", "Pull day + run", "Rest day + run", "Run".
static func day_words(plan: Dictionary, with_run: bool) -> String:
	var said = "Rest day" if bool(plan.get("off", false)) else str(plan.get("label", ""))
	if with_run:
		said = (said + " + run") if said != "" else "Run"
	return said


## The day's lifting in one line, for the Log tab's first page: what the plan says ("Pull day", "Suggested · 6 lifts
## · 2 done"; a rest day and what waits) and the key that starts the workout or goes on with it (meta `log_start`).
## Row meta `log_lift_line` = off | prep | plan.
static func lift_line() -> Control:
	var plan = App.plan()
	var off = bool(plan.get("off", false))
	var tl = today_list()
	var list: Array = tl.list
	var names = []
	var done_n = 0
	for x in list:
		if _done_today(str(x.name)) == "":
			names.append(str(x.name))
		else:
			done_n += 1
	var row = Kit.row(Callable(), null, Pal.SECOND if off else null, 8, 4)
	row.set_meta("log_lift_line", "off" if off else ("prep" if bool(tl.prepped) else "plan"))
	var h = Kit.hbox(8)
	h.add_child(Kit.vcenter(Icons.rect("moon" if off else "lift", 16)))
	var v = Kit.vbox(0)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var title = "Rest from lifting" if off else (str(plan.get("label", "")) if str(plan.get("label", "")) != "" else "Lifting")
	v.add_child(Kit.clip(title, 15, Pal.TEXT, true))
	var sub = "Nothing suggested yet"
	if off:
		sub = Missions.off_moves(plan)
	elif not list.is_empty():
		sub = "%s · %d lift%s" % ["Your prep" if bool(tl.prepped) else "Suggested", list.size(), "" if list.size() == 1 else "s"]
		if done_n > 0:
			sub += " · %d done" % done_n
	v.add_child(Kit.clip(sub, 12, Pal.MUTED))
	h.add_child(v)
	var draft = App.draft_load("lift") != null
	var going = App.lift_today()
	if not off or draft or going != null:
		var k = Kit.button("Continue" if (draft or going != null) else "Start", "good", TodayView._start.bind(names), "md", "lift")
		k.set_meta("log_start", true)
		k.tooltip_text = "Continue today's workout" if (draft or going != null) else "Start today's workout"
		h.add_child(Kit.vcenter(k))
	row.add(h)
	return row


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
	# How the lift is going (2026-12-17): beside the sets, how its latest time did against the one before ("▲ +1 rep
	# last time"; today's own once it is done), and at the row's end small bars of its last few times (LiftProgress:
	# a rep more is a step up, a heavier weight too).
	var tr = trend(n)
	var line = Kit.squeeze(6)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sl = Kit.soft_name(said, 12, Pal.GOOD_DARK if done != "" else Pal.MUTED, done != "", 260.0, 70.0)
	sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(sl)
	if str(tr.words) != "":
		var words = str(tr.words) + ("" if done != "" else " last time")
		if str(tr.kind) == "same":
			words = "= same as last time" if done != "" else "= same as the time before"
		var tw = Kit.soft_name(words, 12, tr.color, true, 200.0, 24.0)
		tw.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tw.set_meta("workout_trend", str(tr.kind))
		line.add_child(tw)
	v.add_child(line)
	var idea = x.get("idea")
	if done == "" and idea is Dictionary:
		var il = Kit.clip("Idea: try %s" % (LiftSpec.said(str(idea.name)) if LiftSpec.said(str(idea.name)) != "" else str(idea.name)), 11, Pal.SECOND)
		il.mouse_filter = Control.MOUSE_FILTER_IGNORE
		il.set_meta("workout_idea", str(idea.name))
		v.add_child(il)
	h.add_child(v)
	if (tr.bars as Array).size() >= 2:
		var bars = SparkBars.new()
		bars.setup(tr.bars, tr.color)
		bars.set_meta("workout_bars", (tr.bars as Array).size())
		h.add_child(Kit.vcenter(bars))
	h.add_child(Kit.vcenter(TodayView._tick(done != "")))
	r.add(h)
	return r


## How a lift is going, for its row: {"kind": "" | "first" | "up" | "same" | "down", "words" ("▲ +1 rep at 50 lb",
## "= same", "▼ 2 reps short"; "" with fewer than two days), "color", "bars" (its last TREND_DAYS days as steps,
## oldest first: LiftProgress.ranks)}. The lift by its full name (movement and variation): its own history.
const TREND_DAYS = 6


static func trend(lift_name: String) -> Dictionary:
	var out = {"kind": "", "words": "", "color": Pal.LIFT, "bars": []}
	var hist = App.lift_history(lift_name)
	if hist.is_empty():
		return out
	var rows = LiftProgress.days(hist)
	var ranks = LiftProgress.ranks(rows)
	out.bars = ranks.slice(maxi(0, ranks.size() - TREND_DAYS))
	if hist.size() < 2:
		out.kind = "first"
		return out
	var mode = str(LiftProgress.key(hist[0].get("sets", [])).get("mode", "kg"))
	var ch = LiftProgress.change(hist[0].get("sets", []), hist.slice(1), LiftViews.rung_fmt(mode, App.weight_unit()))
	out.kind = str(ch.kind)
	match str(ch.kind):
		"up":
			out.words = "▲ " + str(ch.words).replace("New rung: ", "new top, ").replace("Up to ", "up to ")
			out.color = Pal.ACCENT if bool(ch.record) else Pal.GOOD_DARK
		"same":
			out.words = "= same"
			out.color = Pal.MUTED
		"down":
			out.words = "▼ " + str(ch.words).replace(" of last time", "").replace("Lighter: ", "lighter, ")
			out.color = Pal.ACCENT2
	return out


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
		# (only a change that shows at one decimal: it read "-0 lb a week")
		if int(tr.n) >= 2 and absf(Fmt.kg_to_unit(float(tr.weekly), wu)) >= 0.05:
			bits.append("%s%s a week" % ["+" if float(tr.weekly) > 0.0 else "-", Fmt.fmt_weight(absf(float(tr.weekly)), wu)])
		var tl = Kit.clip(" · ".join(PackedStringArray(bits)), 12, Pal.MUTED)
		tl.set_meta("body_trend_line", true)
		v.add_child(tl)
	if last_photo != "":
		v.add_child(Kit.clip("Last photos %s" % TodayView._when(last_photo).to_lower(), 12, Pal.MUTED))
	h.add_child(v)
	var ci = Kit.button("Check in", "secondary", func(): App.open_log("body"), "md", "plus")
	ci.tooltip_text = "The full check-in: weight, body fat, photos, a note"
	ci.set_meta("body_check_in", true)
	h.add_child(Kit.vcenter(ci))
	c.add(h)
	# The latest weigh-ins as a small line (WeightSpark), with the lowest and highest of them beside it.
	var pts = weigh_ins(body, App.today)
	if pts.size() >= 3:
		var lo = INF
		var hi = -INF
		for p in pts:
			lo = minf(lo, float(p.kg))
			hi = maxf(hi, float(p.kg))
		var sr = Kit.hbox(8)
		sr.set_meta("body_line", pts.size())
		var sp = WeightSpark.new()
		sp.setup(pts, func(kg): return Fmt.fmt_weight(float(kg), wu))
		sr.add_child(sp)
		var rng = Kit.vbox(0)
		rng.alignment = BoxContainer.ALIGNMENT_CENTER
		rng.add_child(Kit.label(Fmt.fmt_weight(hi, wu), 11, Pal.MUTED, true))
		rng.add_child(Kit.label(Fmt.fmt_weight(lo, wu), 11, Pal.MUTED, true))
		sr.add_child(rng)
		c.add(sr)
		c.add(Kit.clip("%d weigh-ins · last %d days" % [pts.size(), SPARK_DAYS], 11, Pal.MUTED))
	c.add(_weigh_row(body, wu, last_w))
	return c


## The weigh-ins of the last SPARK_DAYS days, oldest first, one a day (the day's latest): [{date, kg}].
const SPARK_DAYS = 60


static func weigh_ins(body: Array, today: String) -> Array:
	var from = Dates.add_days(today, -SPARK_DAYS)
	var by_day = {}
	var at = {}
	for b in body:
		var d = str(b.get("date", ""))
		var kg = float(b.get("weightKg", 0.0))
		if kg <= 0.0 or d < from or d > today:
			continue
		if not by_day.has(d) or float(b.get("createdAt", 0)) >= float(at[d]):
			by_day[d] = kg
			at[d] = float(b.get("createdAt", 0))
	var days = by_day.keys()
	days.sort()
	var out = []
	for d in days:
		out.append({"date": d, "kg": float(by_day[d])})
	return out


## Today's weight, typed right here (App.quick_weigh): a box that starts on the latest weight (a tap replaces it), and
## Save. Weighed today already: the box holds today's weight and the key says Update. The row is always there and of
## one height, so nothing moves when it is used. What is typed is kept (`typed`) while the card is rebuilt under it.
static var typed: String = ""


static func _weigh_row(body: Array, wu: String, last_w) -> Control:
	var today_w = 0.0
	var today_at = -1.0
	for b in body:
		if str(b.get("date", "")) == App.today and float(b.get("weightKg", 0.0)) > 0.0 and float(b.get("createdAt", 0)) >= today_at:
			today_w = float(b.weightKg)
			today_at = float(b.get("createdAt", 0))
	var row = Kit.hbox(8)
	row.set_meta("quick_weigh", today_w > 0.0)
	var l = Kit.label("TODAY'S WEIGHT" if today_w <= 0.0 else "WEIGHED TODAY", 12, Pal.GOOD_DARK if today_w > 0.0 else Pal.MUTED, true)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.clip_text = true
	row.add_child(l)
	var shown = today_w if today_w > 0.0 else (float(last_w.weightKg) if last_w != null else 0.0)
	var start = LogWidgets.trim_num(Fmt.kg_to_unit(shown, wu), 1) if shown > 0.0 else ""
	var box = Kit.input(typed if typed != "" else start, "0", true)
	box.custom_minimum_size = Vector2(92, 40)
	box.size_flags_horizontal = Control.SIZE_SHRINK_END
	box.max_length = 6
	box.tooltip_text = "Today's weight"
	box.set_meta("quick_weight_box", true)
	box.text_changed.connect(func(t): WorkoutCard.typed = str(t))
	row.add_child(box)
	var u = Kit.label(wu, 12, Pal.MUTED, true)
	u.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(u)
	var save = Kit.button("Update" if today_w > 0.0 else "Save", "good", Callable(), "md")
	save.custom_minimum_size.x = 84
	save.set_meta("quick_weight_save", true)
	save.pressed.connect(func(): WorkoutCard.save_weight(box.text, save))
	box.text_submitted.connect(func(t): WorkoutCard.save_weight(t, save))
	row.add_child(Kit.vcenter(save))
	return row


## Store the weight typed on the BODY card; a toast says it and how it stands against the weigh-in before.
static func save_weight(text: String, from: Control = null) -> void:
	var wu = App.weight_unit()
	var n = LogWidgets.num(text)
	if n <= 0.0:
		Sfx.error()
		App.toast("Type today's weight first", "bad", "scale")
		return
	var prev = null
	for b in App.body():
		if float(b.get("weightKg", 0.0)) > 0.0 and str(b.get("date", "")) < App.today and (prev == null or str(b.date) > str(prev.date)):
			prev = b
	var res = App.quick_weigh(Fmt.unit_to_kg(n, wu))
	if not bool(res.ok):
		Sfx.error()
		App.toast(str(res.why), "bad", "scale")
		return
	typed = ""
	if bool(res.get("same", false)):
		App.toast("Already saved: %s today" % Fmt.fmt_weight(float(res.kg), wu), "good", "scale")
		return
	Sfx.claim()
	if from != null and is_instance_valid(from):
		Kit.burst(from, Pal.GOOD, 10)
	var said = "Weighed in: %s" % Fmt.fmt_weight(float(res.kg), wu)
	if prev != null:
		var d = float(res.kg) - float(prev.weightKg)
		if absf(Fmt.kg_to_unit(d, wu)) >= 0.05:
			said += " · %s%s since %s" % ["+" if d > 0.0 else "-", Fmt.fmt_weight(absf(d), wu), TodayView._when(str(prev.date)).to_lower()]
		else:
			said += " · same as %s" % TodayView._when(str(prev.date)).to_lower()
	App.toast(said, "good", "scale")
