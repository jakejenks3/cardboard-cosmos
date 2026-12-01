class_name WeekReview
extends RefCounted
## Last week at a glance (2026-11-30, the user picked "a weekly review card: each muscle's sets against its target,
## plus your new records for the week, in one glance on Mondays"). On the Hero tab under TODAY from Monday on, until
## "Got it" (settings.reviewSeen = the week's Sunday) or the week is over: the Monday-week before this one, its lifting
## days, weight moved and records; every muscle with a target, its sets against the target (Dose.window of that week,
## DoseView's colours); the records set, the newest first. Nothing is stored but the "Got it".
## Metas: section `week_review`; `review_part` = muscle (and `review_state`); `review_record`; `review_ok`.

const SEEN = "reviewSeen"
const RECORDS_SHOWN = 4


## The week's numbers (pure enough to test): {monday, sunday, days, movedKg, parts: [{part, total, min, max, state,
## mode}], records: [{date, lift, label, words}]}. Null when nothing was lifted that week.
static func data(sessions: Array, marks: Dictionary, settings: Dictionary, today: String, wu: String):
	var sunday = Dates.add_days(today, -(Dates.weekday_index(today) + 1))
	var monday = Dates.add_days(sunday, -6)
	var lifts = sessions.filter(func(s): return str(s.get("discipline", "")) == "lift" and str(s.date) >= monday and str(s.date) <= sunday)
	if lifts.is_empty():
		return null
	var days = {}
	var moved = 0.0
	var records = []
	for s in lifts:
		days[str(s.date)] = true
		for ex in s.get("exercises", []):
			var n = str(ex.get("name", ""))
			moved += float(LiftTrend.day(ex.get("sets", [])).volumeKg)
			if Pt.is_pt(marks, n):
				continue
			var before = Missions._history_before(sessions, n, str(s.date))
			if before.is_empty():
				continue
			for r in LiftTrend.records(ex.get("sets", []), before):
				records.append({"date": str(s.date), "lift": n, "label": str(r.get("label", "")), "words": LiftViews.record_value(r, wu)})
	records.sort_custom(func(a, b): return str(a.date) > str(b.date))
	var parts = []
	var plan = Dose.plan_of(settings)
	if plan != null:
		var w = Dose.window(sessions, marks, settings, sunday)
		for mode in ["build", "keep"]:
			for p in Dose.PARTS:
				var t = plan.targets.get(p)
				if t == null or str(t[2]) != mode or float(t[0]) <= 0.0:
					continue
				var tot = float(w.parts[p].total)
				parts.append({"part": p, "total": tot, "min": float(t[0]), "max": float(t[1]), "mode": mode,
					"state": DoseView.state_of(tot, float(t[0]), float(t[1]))})
	return {"monday": monday, "sunday": sunday, "days": days.size(), "movedKg": moved, "parts": parts, "records": records}


## The Hero tab's card, or null (not Monday-week yet looked at... already seen, or nothing lifted last week).
static func card() -> Control:
	var d = data(App.sessions(), App.pt(), App.settings(), App.today, App.weight_unit())
	if d == null or str(App.settings().get(SEEN, "")) == str(d.sunday):
		return null
	var wu = App.weight_unit()
	var span = "%s – %s" % [Dates.format_date(str(d.monday), {"month": "short", "day": "numeric"}), Dates.format_date(str(d.sunday), {"month": "short", "day": "numeric"})]
	var sec = Kit.section("week_review", "LAST WEEK", "calendar", Pal.ACCENT2, Kit.label(span, 12, Pal.TEXT, true), Callable(), 8, 10)
	var nrec = (d.records as Array).size()
	var line = Kit.para("%d day%s lifted · %s moved · %d record%s" % [int(d.days), "" if int(d.days) == 1 else "s", LiftPage.ton_words(float(d.movedKg), wu), nrec, "" if nrec == 1 else "s"], 14, Pal.TEXT, true)
	sec.add(line)
	if not (d.parts as Array).is_empty():
		sec.add(Kit.sub_head("SETS PER MUSCLE", Pal.LIFT))
		for r in d.parts:
			sec.add(_part_line(r))
		var short = (d.parts as Array).filter(func(r): return str(r.state) == "short" and str(r.mode) == "build")
		var said = "Every muscle you're building got its sets." if short.is_empty() else "Short: %s. This week's plan adds to them first." % ", ".join(PackedStringArray(short.map(func(r): return Dose.part_name(str(r.part)))))
		sec.add(Kit.muted_para(said, 12))
	if nrec > 0:
		sec.add(Kit.sub_head("RECORDS", Pal.ACCENT))
		for rec in (d.records as Array).slice(0, RECORDS_SHOWN):
			var r = Kit.row(JourneyLifts.open_named.bind(str(rec.lift), {}), null, Pal.ACCENT, 8, 1, 0.08)
			r.set_meta("review_record", str(rec.lift))
			var h = Kit.hbox(6)
			h.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var nl = Kit.clip(Missions.short_name(str(rec.lift)), 13, Pal.TEXT, true)
			nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			h.add_child(nl)
			var wl = Kit.label("%s: %s" % [str(rec.label), str(rec.words)], 12, Pal.TEXT, true)
			wl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			h.add_child(Kit.vcenter(wl))
			r.add(h)
			sec.add(r)
		if nrec > RECORDS_SHOWN:
			sec.add(Kit.muted_para("and %d more" % (nrec - RECORDS_SHOWN), 12))
	var ok = Kit.button("Got it", "secondary", WeekReview._seen.bind(str(d.sunday)), "md", "check")
	ok.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ok.set_meta("review_ok", true)
	sec.add(ok)
	return sec


## A muscle: its name, a bar of its sets against the most (a tick at the least), the numbers, the state's word.
static func _part_line(r: Dictionary) -> Control:
	var col = DoseView.state_color(str(r.state))
	var row = Kit.hbox(8)
	row.set_meta("review_part", str(r.part))
	row.set_meta("review_state", str(r.state))
	var n = Kit.clip(Dose.part_name(str(r.part)), 13, Pal.TEXT, true)
	n.custom_minimum_size = Vector2(86, 0)
	row.add_child(Kit.vcenter(n))
	var scale = maxf(1.0, maxf(float(r.max), float(r.total)))
	var b = Kit.bar(clampf(float(r.total) / scale, 0.0, 1.0), col, 10)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(Kit.vcenter(b))
	var num = Kit.label("%s / %s-%s" % [Dosage._n(float(r.total)), Dosage._n(float(r.min)), Dosage._n(float(r.max))], 12, Pal.TEXT, true)
	num.custom_minimum_size = Vector2(76, 0)
	num.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(Kit.vcenter(num))
	var tag = Kit.tag(DoseView.state_word(str(r.state)) if str(r.mode) == "build" else "KEPT", col, true, 9)
	tag.custom_minimum_size = Vector2(70, 0)
	row.add_child(Kit.vcenter(tag))
	return row


static func _seen(sunday: String) -> void:
	Sfx.tap()
	App.update_settings({SEEN: sunday})
