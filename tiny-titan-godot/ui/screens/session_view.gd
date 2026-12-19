class_name SessionView
extends RefCounted
## "What you did": a session shown piece by piece instead of as one line.
##
##   SessionView.lift_rows(data, opts)   one row per exercise: its name, its sets
##                                       and how they compare with the time before;
##                                       a click opens the lift's page (trends, history)
##   SessionView.open(session)           the detail sheet of a logged session
##                                       (Journey -> Log and the Hero tab's recent list)
##
## The phone note's review sheet uses `lift_rows` too, for a lift entry that is
## not in the log yet (`opts.pending`): the lift's page then shows those sets
## on top of the history they will join.

## A physical therapy lift's small badge.
static func pt_tag(size: int = 10) -> Control:
	return Kit.tag("PT", Pal.PT, true, size)


## The Workshop's quiet tags, as the approved mock-up has them (its "t-var" and "t-same"): a lift's
## variation on brown wood, "same" on a greyer brown, both with cream words and a dark shadow
## (Kit.tag_words). They were cream boxes with a black rim on cream paper, which read as debug labels
## (2026-11-27 review).
static func variation_color() -> Color:
	return Pal.BORDER.lightened(0.08)


static func same_color() -> Color:
	return Pal.MUTED.lightened(0.15)


## A "same" / "not done" / "level" tag in the quiet brown.
static func same_tag(text, size: int = 10) -> PanelContainer:
	return Kit.tag(text, same_color(), false, size)


## A lift's variation beside its movement: "Barbell", "Single arm". `soft`: for a
## Kit.squeeze row, where a long one ("Single leg balance pad") is cut off with
## "…" when the row has no room for it.
## (2026-12-15) The box is in the colour of the lift's equipment (LiftDial.family_color: dumbbells blue, a barbell red,
## a cable orange, a machine purple, bodyweight green), so the kind of a lift reads at a glance. `move`: the
## movement, for an equipment the variation leaves unsaid (a lat pulldown's cable).
static func variation_tag(variation: String, size: int = 10, soft: bool = false, move: String = "") -> Control:
	var fam = str(LiftSpec.of(LiftNames.join(move if move != "" else "?", variation)).family)
	var t = Kit.tag(variation, LiftDial.family_color(fam), false, size)
	t.set_meta("equip_family", fam)
	t.tooltip_text = variation
	if soft:
		var l = t.get_child(0) as Label
		var want = ceilf(Kit.font_bold().get_string_size(variation, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x) + 1.0 + 16.0
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		SqueezeRow.soften(t, want, 40.0)
		t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return t


## The sessions a session is compared with: everything logged before it.
## `skip_id`: a session it replaces (an edited day of the phone note).
static func _before(data: Dictionary, skip_id = null) -> Array:
	var date = str(data.get("date", ""))
	var made = data.get("createdAt")
	var own_id = data.get("id")
	var out = []
	for s in App.sessions():
		if (skip_id != null and s.id == skip_id) or (own_id != null and s.id == own_id):
			continue
		if str(s.date) < date or (str(s.date) == date and (made == null or int(s.createdAt) < int(made))):
			out.append(s)
	return out


## "+2.5 lb", "-4 reps", "+1 band": a change with its sign.
static func delta_text(cmp: Dictionary, wu: String) -> String:
	if absf(float(cmp.get("kg", 0.0))) > 1e-6:
		return "%s%s" % ["+" if float(cmp.kg) > 0.0 else "-", Fmt.fmt_weight(absf(float(cmp.kg)), wu)]
	if int(cmp.get("sec", 0)) != 0:
		return "%s%d s" % ["+" if int(cmp.sec) > 0 else "-", absi(int(cmp.sec))]
	if int(cmp.get("band", 0)) != 0:
		return band_change(int(cmp.band))
	var r = int(cmp.get("reps", 0))
	if r != 0:
		return "%s%d rep%s" % ["+" if r > 0 else "-", absi(r), "" if absi(r) == 1 else "s"]
	return ""


## A change of resistance band in steps of the ladder: "+1 band", "-2 bands".
static func band_change(d: int) -> String:
	return "%s%d band%s" % ["+" if d > 0 else "-", absi(d), "" if absi(d) == 1 else "s"]


## How a session's sets compare with the time before (LiftTrend.compare), as a
## small coloured tag: NEW, PR, +2.5 lb, -4 reps, same. Null when there is
## nothing to say. `size`: the font size (the top of a lift's page uses 12).
static func compare_tag(cmp: Dictionary, wu: String, size: int = 10):
	var change = delta_text(cmp, wu)
	match str(cmp.get("kind", "none")):
		"first":
			return Kit.tag("NEW", Pal.SECOND, false, size)
		"up":
			if bool(cmp.get("pr", false)):
				return Kit.tag(("PR " + change).strip_edges(), Pal.ACCENT, true, size)
			return Kit.tag(change, Pal.GOOD, true, size)
		"down":
			if bool(cmp.get("pr", false)):
				return Kit.tag("PR", Pal.ACCENT, true, size)
			return Kit.tag(change, Pal.ACCENT2, true, size)
		"same":
			return same_tag("same as last time" if size > 10 else "same", size)
	return null


## The real sets of an exercise as {reps, weightKg}.
static func done_sets(ex: Dictionary) -> Array:
	var out = []
	for one in ex.get("sets", []):
		if int(one.get("reps", 0)) > 0:
			var kept = {"reps": int(one.reps), "weightKg": float(one.get("weightKg", 0))}
			if int(one.get("holdSec", 0)) > 0:
				kept["holdSec"] = int(one.holdSec)
			if Bands.is_band(one):
				kept["band"] = str(one.band).strip_edges().to_lower()
			out.append(kept)
	return out


## One row per exercise of a lift session. opts: "pending" (true: the session
## is not in the log yet), "skip_id" (a session it replaces).
static func lift_rows(data: Dictionary, opts: Dictionary = {}) -> Control:
	var wu = App.weight_unit()
	# Each lift is compared with the same movement AND variation done before.
	var history_of = {}
	var all = LiftLibrary.stats(_before(data, opts.get("skip_id")))
	for k in all:
		history_of[str(k)] = all[k].history
	var marks = App.pt()
	var box = Kit.vbox(4)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for ex in data.get("exercises", []):
		var sets = done_sets(ex)
		if sets.is_empty():
			continue
		var lift = str(ex.get("name", ""))
		var hist = history_of.get(Xp.normalize_exercise(lift), [])
		var cmp = LiftTrend.compare(sets, hist)
		var page = {"skip_id": opts.get("skip_id"), "view": "compare"}
		if bool(opts.get("pending", false)):
			page["pending"] = {"date": str(data.get("date", "")), "sets": sets, "pt": bool(ex.get("pt", false))}
		elif data.get("id") != null:
			page["session_id"] = data.id
		# The last few times it was done, and this time, as small bars.
		# (by LiftProgress: one more rep at the same weight is a taller bar; 2026-11-27)
		var spark = []
		if not hist.is_empty():
			var recent = hist.slice(0, 7)
			recent.append({"date": "9999-12-31", "sets": sets})
			spark = LiftProgress.ranks(LiftProgress.days(recent))
		box.add_child(_lift_row(lift, sets, cmp, bool(ex.get("pt", false)) or Pt.is_pt(marks, lift), wu, page, spark, str(ex.get("effort", "")), str(ex.get("superset", ""))))
	return box


static func _lift_row(lift: String, sets: Array, cmp: Dictionary, pt: bool, wu: String, page: Dictionary, spark: Array = [], effort: String = "", superset: String = "") -> Card:
	var c = Kit.card(0, JourneyLifts.open_named.bind(lift, page), 7)
	c.tooltip_text = "Trends and history of %s" % lift
	var row = Kit.hbox(8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var words = Kit.vbox(0)
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var top = Kit.squeeze(6)
	var sp = LiftNames.split(lift)
	top.add_child(Kit.soft_name(str(sp.move), 13, null, true, 210.0))
	if str(sp.variation) != "":
		top.add_child(variation_tag(str(sp.variation), 10, true, str(sp.move)))
	if pt:
		top.add_child(Kit.vcenter(pt_tag()))
	# How hard it was and its superset, as marked in the Log tab (LogLiftMenu): shown only.
	if superset != "":
		var sst = Kit.tag("SS " + superset, Pal.SECOND, true, 10)
		sst.tooltip_text = "Done as a superset"
		sst.set_meta("session_superset", superset)
		top.add_child(Kit.vcenter(sst))
	if effort != "":
		var eft = Kit.tag(LogLiftMenu.effort_word(effort).to_upper(), LogLiftMenu.effort_color(effort), true, 10)
		eft.set_meta("session_effort", effort)
		top.add_child(Kit.vcenter(eft))
	words.add_child(top)
	var fmt_w = func(kg): return Fmt.fmt_weight(float(kg), wu)
	var said = Kit.clip(LiftHistory.describe_sets(sets, fmt_w), 12, Pal.MUTED)
	if Bands.top(sets) != "":
		# Done with a band: a square of its colour before the sets.
		var line = Kit.hbox(5)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_child(BandPicker.swatch(Bands.top(sets), 10))
		line.add_child(said)
		line.set_meta("band_sets", Bands.top(sets))
		words.add_child(line)
	else:
		words.add_child(said)
	row.add_child(words)
	if spark.size() >= 2:
		var bars = SparkBars.new()
		var lit = Pal.ACCENT if bool(cmp.get("pr", false)) else (Pal.GOOD if page.has("pending") else Pal.LIFT)
		bars.setup(spark, lit)
		row.add_child(Kit.vcenter(bars))
	var tag = compare_tag(cmp, wu)
	if tag != null:
		row.add_child(Kit.vcenter(tag))
	var go = Icons.rect("chevron_right", 16)
	go.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(Kit.vcenter(go))
	c.add(row)
	return c


## The detail sheet of a logged session: everything in it, the XP it earned,
## and an Edit key. A lift session lists its exercises (`lift_rows`).
## A lift session's numbers as tiles: sets, reps, the weight moved, the time (only what it has).
static func lift_tiles(session: Dictionary) -> Control:
	var st = Xp.session_stats(session)
	var wu = App.weight_unit()
	var items = []
	items.append([TTUtil.num_str(st.sets), "Sets"])
	items.append([TTUtil.num_str(int(st.reps) + int(st.bwReps)), "Reps"])
	if float(Xp.moved_kg(st)) > 0.0:
		var moved = JourneyScreen.split_unit(Fmt.fmt_big_kg(float(Xp.moved_kg(st)), wu))
		items.append([str(moved[0]), "%s moved" % str(moved[1]) if str(moved[1]) != "" else "Moved"])
	# (no minutes tile: NO TIME IN THE APP, 2026-11-30)
	var g = Kit.grid(items.size(), 6)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.set_meta("session_tiles", items.size())
	for it in items:
		g.add_child(JourneyScreen.well_tile(str(it[0]), str(it[1]), Pal.LIFT.lightened(0.2), 2))
	return g


static func open(session: Dictionary) -> void:
	Sfx.tap()
	var d = str(session.discipline)
	var wu = App.weight_unit()
	var du = App.distance_unit()
	var title = session.get("title")
	if title == null or str(title) == "":
		title = Misc.title(session) if Misc.is_misc(session) else TT.DISCIPLINE_META[d].name
	# (2026-11-27, "clean and crisp": the date is the sheet's title, the session's name, kind and records on
	# one line under it, a lift's numbers as tiles; it used to say "Lifting" twice)
	var sheet = Kit.sheet(Dates.format_date(session.date, {"weekday": "long", "month": "short", "day": "numeric"}))
	sheet.set_meta("session_sheet", str(session.get("id", "")))
	var box = sheet.box

	var head = Kit.hbox(10)
	head.add_child(Parts.session_badge(session, 38))
	var when = Kit.vbox(1)
	when.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	when.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var tl = Kit.hbox(6)
	tl.add_child(Kit.clip(Icons.strip_emoji(title), 16, null, true))
	var kind = Parts.day_kind_word(session)
	if kind != "":
		tl.add_child(Kit.vcenter(Kit.tag(kind, Pal.disc(d), true, 10)))
	if StravaRuns.id_text(session.get("stravaId")) != "":
		var from_strava = Kit.tag("STRAVA", Pal.ACCENT2, true, 10)
		from_strava.set_meta("session_strava", true)
		tl.add_child(Kit.vcenter(from_strava))
	var prs = Parts.pr_count(session)
	if prs > 0:
		tl.add_child(Kit.vcenter(Kit.tag("%d PR" % prs if prs > 1 else "PR", Pal.ACCENT, true, 10)))
	when.add_child(tl)
	var sub = Dates.relative_day(session.date, App.today)
	if d != "lift":
		var said = Summary.summarize_session(session, App.settings())
		if said != "":
			sub = said
	when.add_child(Kit.clip(sub, 12, Pal.MUTED))
	head.add_child(when)
	head.add_child(Kit.vcenter(Parts.xp_chip(int(App.state.sessionXp.get(session.id, 0)), 13)))
	box.add_child(head)
	if d == "lift":
		box.add_child(lift_tiles(session))
		var bc = Parts.beat_of(session)
		if int(bc.of) > 0:
			var all_beat = int(bc.beat) == int(bc.of)
			var bl = LiftViews.banner("arrow_up" if int(bc.beat) > 0 else "target",
				("Beat last time on every lift" if all_beat else "Beat last time on %d of %d lifts" % [int(bc.beat), int(bc.of)]) if int(bc.beat) > 0 else "Matched or short of last time on every lift",
				Pal.GOOD if int(bc.beat) > 0 else same_color(), int(bc.beat) > 0)
			bl.set_meta("session_beat_line", int(bc.beat))
			box.add_child(bl)

	if d == "lift":
		box.add_child(lift_rows(session))
	else:
		# Every piece of the session as its own chip: "V4 flash x2", "5.2 km", "27:30".
		var bits = Kit.flow(6)
		for piece in QuickLog.summary("session", session, wu, du).split(" · ", false):
			# (brown wood chips with cream words, as the variation tags)
			bits.add_child(Kit.icon_chip("", str(piece), variation_color()))
		if bits.get_child_count() > 0:
			box.add_child(bits)
		else:
			bits.queue_free()
		# A run, a ride or a walk logged without its time: say so, with the
		# key that opens it for editing (the user, 2026-11-26: "that I can
		# edit my previous runs to add that time").
		if d != "climb" and int(TTUtil.get_or(session, "durationSec", 0)) <= 0:
			var nt = Kit.row(Callable(), Pal.disc(d))
			nt.set_meta("add_time", true)
			var nr = Kit.hbox(8)
			nr.add_child(Kit.vcenter(Icons.rect("stopwatch", 16)))
			var nl = Kit.clip("No total time yet", 13, Pal.MUTED)
			nl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			nr.add_child(Kit.vcenter(nl))
			var nb = Kit.button("Add total time", "secondary", SessionView._edit.bind(sheet, session), "sm")
			nb.set_meta("add_time_key", true)
			nr.add_child(Kit.vcenter(nb))
			nt.add(nr)
			box.add_child(nt)
		# A run's best splits (game/run_splits.gd).
		var split_list = RunSplits.rows(session)
		if not split_list.is_empty():
			box.add_child(split_rows(split_list, session, du))

	var notes = str(session.get("notes", "")).strip_edges() if session.get("notes") != null else ""
	if notes != "":
		var nc = PanelContainer.new()
		nc.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		nc.add_theme_stylebox_override("panel", PixBox.well(10, 8))
		nc.add_child(Kit.para(Icons.strip_emoji(notes), 13, Pal.TEXT))
		box.add_child(nc)

	# Where the XP came from: a quiet list, label and amount (it was a flow of brown chips).
	var earned = Xp.base_session_xp(session)
	var xp_parts = earned.get("parts", [])
	if not xp_parts.is_empty():
		var xw = PanelContainer.new()
		xw.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		xw.add_theme_stylebox_override("panel", PixBox.well(10, 6))
		xw.set_meta("xp_parts", xp_parts.size())
		var xv = Kit.vbox(2)
		xv.add_child(Kit.label("WHERE THE XP CAME FROM", 9, Pal.MUTED, true))
		for p in xp_parts:
			# The rules count in kg and km; the player may think in pounds and miles.
			var label = Parts.xp_label_no_time(Units.xp_label(session, Icons.strip_emoji(str(p.label)), App.settings()))
			var xr = Kit.hbox(8)
			xr.add_child(Kit.clip(label, 12, Pal.TEXT))
			xr.add_child(Kit.label("+" + Xp.fmt_int(p.xp), 12, Pal.ACCENT, true))
			xv.add_child(xr)
		xw.add_child(xv)
		box.add_child(xw)

	var keys = Kit.hbox(8)
	var edit = Kit.button("Edit", "primary", SessionView._edit.bind(sheet, session), "lg", "edit")
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	keys.add_child(edit)
	keys.add_child(Kit.button("Close", "ghost", sheet.close, "lg"))
	box.add_child(keys)
	sheet.open()


## A run's best splits: a line each (the distance, its time, its pace), the
## run itself among them when it is one of the distances, and a gold tag on
## the ones that are the player's best over that distance.
static func split_rows(list: Array, session: Dictionary, du: String) -> Control:
	var bests = RunSplits.bests(App.sessions())
	var p = PanelContainer.new()
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p.add_theme_stylebox_override("panel", PixBox.well(10, 8))
	p.set_meta("split_rows", true)
	var v = Kit.vbox(4)
	v.add_child(Kit.label("BEST SPLITS IN THIS RUN", 10, Pal.RUN, true))
	for r in list:
		var h = Kit.hbox(8)
		var nm = Kit.clip(str(r.name) + (" (the run)" if bool(r.whole) else ""), 13, Pal.TEXT, true)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(nm)
		var best = bests.get(str(r.id))
		if best != null and str(best.sessionId) == str(session.get("id", "")):
			h.add_child(Kit.vcenter(Kit.tag("BEST", Pal.ACCENT, true, 10)))
		h.add_child(Kit.vcenter(Kit.label(RunSplits.fmt_time(int(r.sec)), 14, Pal.RUN, true)))
		var pc = Kit.label(Fmt.fmt_pace(float(r.pace), du), 11, Pal.MUTED)
		pc.custom_minimum_size = Vector2(74, 0)
		pc.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.add_child(Kit.vcenter(pc))
		v.add_child(h)
	p.add_child(v)
	return p


static func _edit(sheet: Sheet, session: Dictionary) -> void:
	Sfx.tap()
	sheet.close()
	App.open_log(session.discipline, session.id)
