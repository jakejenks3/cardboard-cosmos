class_name JourneyBody
extends RefCounted
## Journey → Body (port of `BodyJourney` + `PhotoThumb` in screens/Body.tsx):
## the current weight as a big number, the then-and-now photo comparison,
## weight / body-fat trends and a compact list of check-ins with little photos.
## The photos' compare is PhotoCompare (its own state); `st` is kept for the screen's call.


## Fill `parent` (the screen's VBox). `rebuild` re-renders the screen after a local change.
static func build(parent: Control, st: Dictionary, rebuild: Callable) -> void:
	var wu = App.weight_unit()
	var entries = App.body().duplicate()
	TTUtil.stable_sort(entries, func(a, b): return a.date < b.date or (a.date == b.date and a.createdAt < b.createdAt))

	if entries.is_empty():
		parent.add_child(Kit.empty("camera", "See how far you've come",
			"Weigh in or snap a photo to start your then-and-now.",
			Kit.button("Start a check-in", "primary", func(): App.open_log("body"), "lg", "plus")))
		return

	var weights = []
	var fats = []
	for e in entries:
		if TTUtil.truthy(e.get("weightKg")):
			weights.append({"x": e.date, "y": Fmt.kg_to_unit(e.weightKg, wu)})
		if TTUtil.truthy(e.get("bodyFatPct")):
			fats.append({"x": e.date, "y": float(e.bodyFatPct)})

	# --- the weight as the big number, the change since the start as a chip ----------
	parent.add_child(_summary(App.state.body, wu))
	# The trend: a 7-day average, the change a week, the main lifts meanwhile (TrainingReport.body_trend).
	var trend_card = TrackingViews.body_card()
	if trend_card != null:
		parent.add_child(trend_card)

	# (2026-11-27, the Workshop look: each part below is a window with its title on the sign, the check-ins as
	# paper slips in one; they were bare blue headings over cards that sat loose on the planks.)
	# --- then & now photos ----------------------------------------------------------------
	# (the compare, its views, quick picks, line-up and saved picture: ui/screens/photo_compare.gd)
	var pc = PhotoCompare.section(entries, wu, rebuild)
	if pc != null:
		parent.add_child(pc)

	# --- trends -----------------------------------------------------------------------
	if weights.size() >= 2:
		var wc = Kit.section("weight", "WEIGHT", "scale", Pal.ACCENT, null, Callable(), 8, 10)
		var trend = Charts.moving_average(weights, 5) if weights.size() >= 5 else []
		wc.add(Charts.line(weights, Pal.ACCENT, func(v): return "%s %s" % [Fmt.to_fixed(v, 1), wu], trend))
		if not trend.is_empty():
			var lg = Charts.legend([{"name": "Weigh-ins", "color": Pal.ACCENT}, {"name": "Trend", "color": Pal.TEXT}])
			lg.tooltip_text = "Trend: 5-entry moving average"
			wc.add(lg)
		parent.add_child(wc)
	if fats.size() >= 2:
		var fc = Kit.section("body_fat", "BODY FAT", "body", Pal.RUN, null, Callable(), 8, 10)
		fc.add(Charts.line(fats, Pal.RUN, func(v): return Fmt.to_fixed(v, 1) + "%"))
		parent.add_child(fc)

	# --- every check-in, newest first: date, weight, little photos ---------------------------
	var n = entries.size()
	var cs = Kit.section("checkins", "CHECK-INS", "calendar", Pal.BORDER, Kit.label("%d check-in%s" % [n, "" if n == 1 else "s"], 12, Pal.TEXT, true), Callable(), 6, 10)
	var body_xp = App.state.bodyXp
	for i in range(entries.size() - 1, -1, -1):
		cs.add(_entry_row(entries[i], int(body_xp.get(entries[i].id, 0)), wu))
	parent.add_child(cs)


## Current weight in big pixel digits, with chips for the change, body fat and the
## check-in streak, and the Check in button.
static func _summary(b: Dictionary, wu: String) -> Card:
	var card = Kit.card(10, Callable(), 12)
	card.accent(Pal.ACCENT)
	var row = Kit.hbox(10)
	row.add_child(Kit.vcenter(Icons.rect("scale", 34)))
	var wv = Kit.vbox(4)
	wv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var w_text = Fmt.fmt_weight(b.latestWeightKg, wu) if b.latestWeightKg != null else "-"
	wv.add_child(PixelFont.rect(w_text, JourneyScreen.fit_scale([w_text], 200, 4), Pal.TEXT))
	if b.latestWeightDate != null:
		wv.add_child(Kit.muted(Dates.format_date(b.latestWeightDate), 11))
	row.add_child(wv)
	var ci = Kit.button("Check in", "primary", func(): App.open_log("body"), "md", "plus")
	# Room for the icon and the label (the label is not measured until it is on screen).
	ci.custom_minimum_size.x = Kit.font_bold().get_string_size("Check in", HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x + 16 + 8 + 34
	row.add_child(Kit.vcenter(ci))
	card.add(row)

	var chips = Kit.flow(6)
	if b.latestWeightKg != null and b.firstWeightKg != null and b.firstWeightDate != b.latestWeightDate:
		var delta = float(b.latestWeightKg) - float(b.firstWeightKg)
		var sgn = "+" if delta > 0.0 else ("−" if delta < 0.0 else "±")
		# A change in weight is neither good nor bad by itself: down is green, up is blue.
		var col = Pal.GOOD if delta < 0.0 else Pal.SECOND
		var t = Kit.tag("%s%s since %s" % [sgn, Fmt.fmt_weight(absf(delta), wu), Dates.format_date(b.firstWeightDate)], col, delta < 0.0, 12)
		chips.add_child(t)
	if b.latestBodyFat != null:
		var tip = ""
		if b.latestWeightKg != null:
			tip = "Lean mass %s" % Fmt.fmt_weight(float(b.latestWeightKg) * (1.0 - float(b.latestBodyFat) / 100.0), wu)
		var bf = Kit.tag("%s%% body fat" % TTUtil.num_str(b.latestBodyFat), Pal.RUN, true, 12)
		bf.tooltip_text = tip
		bf.mouse_filter = Control.MOUSE_FILTER_STOP
		chips.add_child(bf)
	var sk = Kit.icon_chip("flame" if int(b.streak) > 0 else "ember", "%d wk streak" % int(b.streak), Pal.ACCENT2 if int(b.streak) > 0 else Pal.PANEL2)
	sk.tooltip_text = "Weekly check-in streak · best %d" % int(b.bestStreak)
	sk.mouse_filter = Control.MOUSE_FILTER_STOP
	chips.add_child(sk)
	card.add(chips)
	return card


static func _photo(e: Dictionary, a: String):
	var ph = e.get("photos")
	if not (ph is Dictionary):
		return null
	var id = ph.get(a)
	return id if TTUtil.truthy(id) else null


static func _photo_count(e: Dictionary) -> int:
	var n = 0
	for a in TT.PHOTO_ANGLES:
		if _photo(e, a) != null:
			n += 1
	return n


## One check-in on one line, a paper slip in the CHECK-INS window: date, weight, little photos, XP. Tap to edit it.
static func _entry_row(e: Dictionary, xp: int, wu: String) -> Control:
	var card = Kit.row(App.open_log.bind("body", e.id), Pal.BORDER, null, 8, 4)
	card.set_meta("checkin", e.id)
	var row = Kit.hbox(10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var main = Kit.vbox(1)
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	main.add_child(Kit.clip(Dates.format_date(e.date, {"weekday": "short", "month": "short", "day": "numeric", "year": "numeric"}), 14, null, true))
	var bits = []
	if TTUtil.truthy(e.get("weightKg")):
		bits.append(Fmt.fmt_weight(e.weightKg, wu))
	if TTUtil.truthy(e.get("bodyFatPct")):
		bits.append(TTUtil.num_str(e.bodyFatPct) + "%")
	if not bits.is_empty():
		main.add_child(Kit.clip(" · ".join(PackedStringArray(bits)), 12, Pal.MUTED, true))
	if TTUtil.truthy(e.get("note")):
		card.tooltip_text = Icons.strip_emoji(e.note)
	row.add_child(main)
	for a in TT.PHOTO_ANGLES:
		var pid = _photo(e, a)
		if pid == null:
			continue
		# (a small picture, made when the row comes on screen; a tap's lift opens it: PhotoFrame)
		var th = PhotoFrame.make(pid, PhotoCompare.open_viewer.bind(pid), PhotoStore.ROW_SIDE)
		th.keep_ratio = false
		th.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		th.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		th.custom_minimum_size = Vector2(30, 40)
		row.add_child(th)
	if xp > 0:
		row.add_child(Kit.vcenter(Parts.xp_chip(xp, 12)))
	card.add(row)
	return card
