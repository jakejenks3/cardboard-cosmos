class_name LiftPage
extends RefCounted
## A lift's page, one scroll (2026-11-30, the user: "Want it to be really easy to click on an exercise (either when doing
## it that day or looking at history or looking at our full exercise library) and look at all the days it's been done,
## the max weight, the max tonnage, and looking at all the reps at any given weight. It's getting better but still
## clunky to look at. That's the main thing I care about"). It replaced the three views (Compare / Progress / Logbook)
## that hid most of this behind keys. In this order, under the variations (JourneyLifts.open_detail):
##
##   RECORDS          four tiles: heaviest set, best tonnage (a day's weight moved), most reps in a set, days done;
##                    a tap opens that day (meta `lift_record` = heaviest | tonnage | reps | done | ...)
##   jump keys        Chart, Weights, Every day: the page scrolls there (meta `lift_jump`)
##   TODAY            this time against last time, set by set (LiftViews.compare, `lite`), only when the page is
##                    about a day: today's workout, a session it was opened from, or the phone note's sets
##   CHART            one bar a workout with its number on it (LiftBars), Heaviest / Tonnage (or what the lift is
##                    about), last 12 or all; a tap on a bar says that day under it (metas `chart_metric`,
##                    `chart_range`, `lift_chart`, `chart_day` = date)
##   REPS AT EACH WEIGHT   every weight ever used, heaviest first: the most reps done with it and the reps of every day
##                    at it; a tap opens a row into a line a day (metas `weight_row` = weight, `weight_open`)
##   EVERY DAY        newest first, each set's weight and reps written out, the weight moved, the change against the
##                    day before and a PR tag; a tap opens the day, Edit opens it in the Log tab (metas `day_row` = id,
##                    `log_edit`, `day_pr`)
##   MORE             folded: ghost duel, strength level, a plateau's fixes, the calendar (meta `lift_more`)
##
## `ctx` is open_detail's (sheet, lift, history newest first with the note's sets, cur, st, wu, goal, past, sides),
## plus `holder` (where this is drawn). Everything here is redrawn by `redraw(ctx)` (a switch on the page changes how
## the sets are read).

const DAYS_SHOWN = 10
const WEIGHTS_SHOWN = 8
const CHART_LAST = 12

## Remembered while the game runs: the chart's metric and range, and whether MORE is open.
static var chart_metric = ""
static var chart_range = "last"
static var more_open = false


static func build(box: Control, ctx: Dictionary) -> void:
	var holder = Kit.vbox(10)
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(holder)
	ctx["holder"] = holder
	redraw(ctx)


static func redraw(ctx: Dictionary) -> void:
	var holder = ctx.get("holder")
	if holder == null or not is_instance_valid(holder):
		return
	Kit.clear(holder)
	var history: Array = ctx.history
	var mode = LiftViews.mode_of(history)
	ctx["mode"] = mode
	ctx["days"] = LiftTrend.by_day(history)
	holder.add_child(_records(ctx))
	var jumps = Kit.hbox(6)
	jumps.set_meta("lift_jumps", true)
	holder.add_child(jumps)
	var cur = ctx.get("cur")
	if cur != null and _about_a_day(ctx):
		var today = Kit.vbox(8)
		today.set_meta("lift_section", "today")
		today.add_child(Kit.sub_head(_today_title(ctx), Pal.LIFT))
		var c2 = ctx.duplicate()
		c2["lite"] = true
		LiftViews.compare(today, c2)
		holder.add_child(today)
	elif cur != null:
		# Not done today: when it was done last and what to aim for next time (the TODAY section has both when it is
		# there).
		var lt = Kit.para("Last done %s: %s." % [_day_words(str(cur.date)), sets_words(cur.get("sets", []), mode, ctx)], 13, Pal.TEXT)
		lt.set_meta("lift_past", str(cur.date))
		holder.add_child(lt)
		if int(ctx.get("goal", 0)) == 0:
			var nxt = LiftViews._next_card(cur, mode, str(ctx.wu))
			if nxt != null:
				holder.add_child(nxt)
	var chart = Kit.vbox(8)
	chart.set_meta("lift_section", "chart")
	holder.add_child(chart)
	_chart(chart, ctx)
	var weights = null
	if mode == "kg" or mode == "band":
		weights = Kit.vbox(6)
		weights.set_meta("lift_section", "weights")
		holder.add_child(weights)
		_weights(weights, ctx)
	var days = Kit.vbox(6)
	days.set_meta("lift_section", "days")
	holder.add_child(days)
	_days(days, ctx)
	var more = Kit.vbox(8)
	more.set_meta("lift_section", "more")
	holder.add_child(more)
	_more(more, ctx)
	# The jump keys: to the chart, the weights and the days, wherever they are.
	for j in [["Chart", "chart", chart], ["Weights", "weights", weights], ["Every day", "days", days]]:
		if j[2] == null:
			continue
		var k = LogWidgets.mini_chip(str(j[0]), false, LiftPage._jump.bind(ctx, j[2]), Pal.LIFT, 10)
		k.tooltip_text = "Go to %s" % str(j[0]).to_lower()
		k.set_meta("lift_jump", str(j[1]))
		jumps.add_child(k)


## Is the page about one day (today's workout, a session it was opened from, the note's sets): then it opens with
## that day against the time before. Not when it is only the latest of an old history (`past`).
static func _about_a_day(ctx: Dictionary) -> bool:
	return not bool(ctx.get("past", false)) or bool(ctx.get("cur", {}).get("note", false))


static func _today_title(ctx: Dictionary) -> String:
	var cur = ctx.cur
	if bool(cur.get("note", false)):
		return "%s VS LAST TIME" % LiftViews.note_word.to_upper()
	if str(cur.date) == App.today:
		return "TODAY VS LAST TIME"
	return "%s VS THE TIME BEFORE" % Dates.format_date(str(cur.date), {"month": "short", "day": "numeric"}).to_upper()


static func _jump(ctx: Dictionary, section: Control) -> void:
	if section == null or not is_instance_valid(section):
		return
	Sfx.tap()
	var sh = ctx.get("sheet")
	if sh == null or not is_instance_valid(sh) or sh.get("_scroll") == null:
		return
	var sc: ScrollContainer = sh._scroll
	sc.scroll_vertical += int(round(section.global_position.y - sc.global_position.y - 6.0))


# ---------------------------------------------------------------------------
# Words and numbers
# ---------------------------------------------------------------------------

## A weight as the page writes it ("185 lb", "52.5 lb each" for a dumbbell lift counted per dumbbell).
static func weight_words(kg: float, ctx: Dictionary) -> String:
	var w = Fmt.fmt_weight(kg, str(ctx.wu))
	return w + " each" if Pairs.n(App.settings(), str(ctx.lift)) > 1 else w


## A weight moved, in whole units: "2,728 lb".
static func ton_words(kg: float, wu: String) -> String:
	return "%s %s" % [Xp.fmt_int(int(round(Fmt.kg_to_unit(kg, wu)))), wu]


## A number short enough for the top of a bar: "187", "52.5", "4.5k".
static func short_num(v: float) -> String:
	if v >= 10000.0:
		return "%dk" % int(round(v / 1000.0))
	if v >= 1000.0:
		return TTUtil.num_str(snappedf(v / 1000.0, 0.1)) + "k"
	if v >= 100.0:
		return str(int(round(v)))
	return TTUtil.num_str(snappedf(v, 0.1))


## A day's sets written out, each weight once with its reps after it, in the order done: "135 lb × 15 · 185 lb × 6, 6";
## "12, 10, 9 reps"; "15, 15 · green band"; holds as the log says them.
static func sets_words(sets: Array, mode: String, ctx: Dictionary) -> String:
	var real = LiftTrend.real_sets(sets)
	if real.is_empty():
		return "-"
	if mode == "sec":
		return LiftHistory.describe_sets(real, LiftViews._fmt_w(str(ctx.wu)))
	var groups = []
	for one in real:
		var key = ""
		if Bands.is_band(one):
			key = Bands.words(one.band)
		elif float(one.get("weightKg", 0)) > 0.0:
			key = Fmt.fmt_weight(float(one.weightKg), str(ctx.wu))
		if groups.is_empty() or str(groups[groups.size() - 1].key) != key:
			groups.append({"key": key, "reps": []})
		groups[groups.size() - 1].reps.append(str(int(one.reps)))
	var parts = []
	for g in groups:
		var reps = ", ".join(PackedStringArray(g.reps))
		if str(g.key) == "":
			parts.append("%s rep%s" % [reps, "" if reps == "1" else "s"])
		elif mode == "band" or str(g.key).ends_with("band"):
			parts.append("%s · %s" % [reps, str(g.key)])
		else:
			parts.append("%s × %s" % [str(g.key), reps])
	return " · ".join(PackedStringArray(parts))


static func _day_words(date: String) -> String:
	return Dates.format_date(date, {"weekday": "short", "month": "short", "day": "numeric"})


static func _short_day(date: String) -> String:
	return Dates.format_date(date, {"month": "short", "day": "numeric"})


static func _open_day(ctx: Dictionary, session_id) -> void:
	if session_id == null or str(session_id) == "" or App.session_by_id(session_id) == null:
		return
	JourneyLifts._open_session(ctx.sheet, session_id)


static func _session_on(ctx: Dictionary, date: String):
	for h in ctx.history:
		if str(h.date) == date and not bool(h.get("note", false)) and h.get("id") != null:
			return h.id
	return null


# ---------------------------------------------------------------------------
# RECORDS
# ---------------------------------------------------------------------------

## The four tiles, two by two. What they are depends on what the lift is about (a weight, reps, a band, a hold).
static func _records(ctx: Dictionary) -> Control:
	var mode = str(ctx.mode)
	var wu = str(ctx.wu)
	var history: Array = ctx.history
	var days: Array = ctx.days
	var heavy = null
	var most = null
	var band = null
	var hold = null
	for h in history:
		if bool(h.get("note", false)):
			continue
		for one in LiftTrend.real_sets(h.get("sets", [])):
			var w = float(one.get("weightKg", 0))
			var r = int(one.reps)
			if w > 0.0 and (heavy == null or w > float(heavy.w) + 1e-6 or (absf(w - float(heavy.w)) <= 1e-6 and r > int(heavy.r))):
				heavy = {"w": w, "r": r, "date": str(h.date), "id": h.get("id")}
			if most == null or r > int(most.r) or (r == int(most.r) and w > float(most.w) + 1e-6):
				most = {"w": w, "r": r, "date": str(h.date), "id": h.get("id"), "band": str(one.get("band", ""))}
			if Bands.is_band(one):
				var lv = Bands.level(one.band)
				if band == null or lv > int(band.lv) or (lv == int(band.lv) and r > int(band.r)):
					band = {"lv": lv, "id_band": str(one.band), "r": r, "date": str(h.date), "id": h.get("id")}
			if LiftTrend.is_hold(one) and (hold == null or int(one.holdSec) > int(hold.s)):
				hold = {"s": int(one.holdSec), "date": str(h.date), "id": h.get("id")}
	var real_days = days.filter(func(d): return not _note_only(ctx, str(d.date)))
	var ton = null
	var day_reps = null
	var day_hold = null
	for d in real_days:
		if float(d.volumeKg) > 0.0 and (ton == null or float(d.volumeKg) > float(ton.v)):
			ton = {"v": float(d.volumeKg), "date": str(d.date), "sets": int(d.sets)}
		if day_reps == null or int(d.reps) > int(day_reps.r):
			day_reps = {"r": int(d.reps), "date": str(d.date)}
		if int(d.holdTotal) > 0 and (day_hold == null or int(d.holdTotal) > int(day_hold.s)):
			day_hold = {"s": int(d.holdTotal), "date": str(d.date)}
	var tiles = []
	var each = " each" if Pairs.n(App.settings(), str(ctx.lift)) > 1 else ""
	if mode == "kg" and heavy != null:
		var hp = JourneyScreen.split_unit(Fmt.fmt_weight(float(heavy.w), wu))
		tiles.append({"id": "heaviest", "value": str(hp[0]), "cap": "HEAVIEST · %s%s" % [str(hp[1]), each], "sub": "× %d · %s" % [int(heavy.r), _short_day(str(heavy.date))], "date": str(heavy.date), "sid": heavy.id})
	if mode == "band" and band != null:
		tiles.append({"id": "band", "value": Bands.name_of(str(band.id_band)), "cap": "HEAVIEST BAND", "sub": "× %d · %s" % [int(band.r), _short_day(str(band.date))], "date": str(band.date), "sid": band.id})
	if mode == "sec" and hold != null:
		tiles.append({"id": "hold", "value": str(int(hold.s)), "cap": "LONGEST HOLD · S", "sub": _short_day(str(hold.date)), "date": str(hold.date), "sid": hold.id})
	if ton != null:
		var tp = JourneyScreen.split_unit(Fmt.fmt_weight(float(ton.v), wu))
		var tv = Fmt.kg_to_unit(float(ton.v), wu)
		tiles.append({"id": "tonnage", "value": Xp.fmt_int(int(round(tv))) if tv < 100000.0 else short_num(tv), "cap": "BEST TONNAGE · %s" % str(tp[1]), "sub": "%s · %d set%s" % [_short_day(str(ton.date)), int(ton.sets), "" if int(ton.sets) == 1 else "s"], "date": str(ton.date), "sid": _session_on(ctx, str(ton.date))})
	if mode == "sec" and day_hold != null:
		tiles.append({"id": "hold_day", "value": str(int(day_hold.s)), "cap": "MOST IN A DAY · S", "sub": _short_day(str(day_hold.date)), "date": str(day_hold.date), "sid": _session_on(ctx, str(day_hold.date))})
	if most != null:
		var at = ""
		if float(most.w) > 0.0:
			at = "@ %s · " % Fmt.fmt_weight(float(most.w), wu)
		elif str(most.band) != "":
			at = "%s · " % Bands.words(str(most.band))
		var side = " a side" if int(ctx.get("sides", 1)) > 1 else ""
		tiles.append({"id": "reps", "value": str(int(most.r)), "cap": "MOST REPS IN A SET" if side == "" else "MOST REPS (L+R)", "sub": at + _short_day(str(most.date)), "date": str(most.date), "sid": most.id})
	if mode == "reps" and ton == null and day_reps != null:
		tiles.append({"id": "reps_day", "value": str(int(day_reps.r)), "cap": "MOST REPS IN A DAY", "sub": _short_day(str(day_reps.date)), "date": str(day_reps.date), "sid": _session_on(ctx, str(day_reps.date))})
	var n = real_days.size()
	if n > 0:
		var first = str(real_days[0].date)
		var last = str(real_days[n - 1].date)
		var last_words = Dates.relative_day(last, App.today)
		if Dates.days_between(last, App.today) <= 1:
			last_words = last_words.to_lower()
		tiles.append({"id": "done", "value": str(n), "cap": "DAY%s DONE" % ("" if n == 1 else "S"), "sub": "since %s · last %s" % [_short_day(first), last_words], "date": last, "sid": _session_on(ctx, last)})
	var grid = Kit.grid(2, 6)
	grid.set_meta("lift_records", true)
	for t in tiles.slice(0, 4):
		grid.add_child(_tile(t, ctx))
	return grid


## Does the day hold sets not in the log yet (the phone note's, or the workout being entered)?
static func _has_note(ctx: Dictionary, date: String) -> bool:
	for h in ctx.history:
		if str(h.date) == date and bool(h.get("note", false)):
			return true
	return false


static func _note_only(ctx: Dictionary, date: String) -> bool:
	for h in ctx.history:
		if str(h.date) == date and not bool(h.get("note", false)):
			return false
	return true


## A record tile: the number big on a dark well, what it is, and when. A tap opens that day.
static func _tile(t: Dictionary, ctx: Dictionary) -> Control:
	var p = PanelContainer.new()
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p.add_theme_stylebox_override("panel", PixBox.well(8, 7))
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.set_meta("lift_record", str(t.id))
	p.set_meta("record_value", str(t.value))
	p.set_meta("ink_bg", Pal.WELL)
	p.tooltip_text = "Open %s" % _day_words(str(t.date))
	p.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	var sid = t.get("sid")
	p.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed:
			p.accept_event()
			_open_day(ctx, sid))
	var v = Kit.vbox(2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cap = Kit.clip(str(t.cap), 11, Pal.CREAM, true)
	cap.set_meta("ink_keep", true)
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(cap)
	var big = JourneyScreen.big_num(str(t.value), 3, Pal.GOLD_TEXT if str(t.id) in ["heaviest", "tonnage", "band", "hold"] else Pal.CREAM)
	big.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(big)
	var sub = Kit.clip(str(t.sub), 11, Pal.CREAM)
	sub.set_meta("ink_keep", true)
	sub.modulate.a = 0.8
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(sub)
	p.add_child(v)
	return p


# ---------------------------------------------------------------------------
# CHART
# ---------------------------------------------------------------------------

## The metrics the chart offers for a lift about `mode`: [[id, label]].
static func metrics(mode: String, ctx: Dictionary) -> Array:
	match mode:
		"kg":
			return [["weight", "Heaviest"], ["volume", "Tonnage"], ["reps", "Total reps"]]
		"band":
			return [["band", "Band"], ["best", "Best set"], ["reps", "Total reps"]]
		"sec":
			return [["hold", "Longest hold"], ["holdTotal", "Time in all"]]
	var out = [["best", "Best set"], ["reps", "Total reps"]]
	for d in ctx.days:
		if float(d.volumeKg) > 0.0:
			out.append(["volume", "Tonnage"])
			break
	return out


static func _value(d: Dictionary, metric: String) -> float:
	match metric:
		"weight":
			return float(d.topKg)
		"volume":
			return float(d.volumeKg)
		"reps":
			return float(d.reps)
		"best":
			return float(d.bestReps)
		"band":
			return float(d.get("band", 0))
		"hold":
			return float(d.holdSec)
		"holdTotal":
			return float(d.holdTotal)
	return 0.0


static func _label(d: Dictionary, metric: String, ctx: Dictionary) -> String:
	var wu = str(ctx.wu)
	match metric:
		"weight":
			return short_num(Fmt.kg_to_unit(float(d.topKg), wu))
		"volume":
			return short_num(Fmt.kg_to_unit(float(d.volumeKg), wu))
		"band":
			return Bands.name_of(str(d.get("bandId", ""))).substr(0, 3) if int(d.get("band", 0)) > 0 else "-"
	return str(int(round(_value(d, metric))))


static func _chart(box: Control, ctx: Dictionary) -> void:
	Kit.clear(box)
	var mode = str(ctx.mode)
	var opts = metrics(mode, ctx)
	var metric = chart_metric
	if not opts.any(func(o): return str(o[0]) == metric):
		metric = str(opts[0][0])
	var days: Array = ctx.days.filter(func(d): return _value(d, metric) > 0.0)
	var head = Kit.sub_head("CHART", Pal.LIFT)
	box.add_child(head)
	var keys = []
	for o in opts:
		var k = Kit.choice(str(o[1]), str(o[0]) == metric, LiftPage._set_metric.bind(ctx, box, str(o[0])), Pal.LIFT, 12)
		k.tooltip_text = "Chart: %s" % str(o[1]).to_lower()
		k.set_meta("chart_metric", str(o[0]))
		keys.append(k)
	box.add_child(Kit.choice_track(keys))
	if days.is_empty():
		box.add_child(Kit.muted_para("Nothing to chart yet.", 12))
		return
	var rng = chart_range if days.size() > CHART_LAST else "all"
	if days.size() > CHART_LAST:
		var rr = Kit.hbox(6)
		for r in [["last", "Last %d" % CHART_LAST], ["all", "All %d" % days.size()]]:
			var rk = LogWidgets.mini_chip(str(r[1]), str(r[0]) == rng, LiftPage._set_range.bind(ctx, box, str(r[0])), Pal.LIFT, 9)
			rk.set_meta("chart_range", str(r[0]))
			rr.add_child(rk)
		box.add_child(rr)
	var shown = days.slice(maxi(0, days.size() - CHART_LAST)) if rng == "last" else days
	# Each day's record: higher than every day before it (all of the history, not only what is shown).
	var best_before = -1.0
	var rec = {}
	for d in days:
		var v = _value(d, metric)
		if best_before >= 0.0 and v > best_before + 1e-6:
			rec[str(d.date)] = true
		best_before = maxf(best_before, v)
	var pts = []
	for d in shown:
		pts.append({"date": str(d.date), "value": _value(d, metric), "label": _label(d, metric, ctx), "record": rec.has(str(d.date)),
			"note": _has_note(ctx, str(d.date))})
	var day_line = Kit.vbox(2)
	day_line.set_meta("chart_day", "")
	var bars = LiftBars.new()
	bars.set_meta("lift_chart", metric)
	bars.setup(pts, {"color": Pal.LIFT, "picked": pts.size() - 1, "on_pick": LiftPage._picked.bind(ctx, pts, day_line, metric)})
	box.add_child(bars)
	box.add_child(day_line)
	_picked(pts.size() - 1, ctx, pts, day_line, metric)
	var key = Kit.hbox(8)
	key.add_child(Kit.vcenter(LiftViews._swatch(Pal.ACCENT)))
	key.add_child(Kit.vcenter(Kit.label("New best", 11, Pal.MUTED, true)))
	key.add_child(Kit.vcenter(LiftViews._swatch(Pal.LIFT)))
	key.add_child(Kit.vcenter(Kit.label("A day", 11, Pal.MUTED, true)))
	key.add_child(Kit.spacer())
	key.add_child(Kit.vcenter(Kit.label("Tap a bar for that day", 11, Pal.MUTED)))
	box.add_child(key)


## The day under the chart: the bar tapped (the last at first), its sets written out, and a key to open it.
static func _picked(i: int, ctx: Dictionary, pts: Array, day_line: Control, metric: String) -> void:
	if not is_instance_valid(day_line) or i < 0 or i >= pts.size():
		return
	Kit.clear(day_line)
	var date = str(pts[i].date)
	day_line.set_meta("chart_day", date)
	var sets = []
	var sid = null
	for h in ctx.history:
		if str(h.date) == date:
			sets.append_array(h.get("sets", []))
			if sid == null and not bool(h.get("note", false)):
				sid = h.get("id")
	var d = LiftTrend.day(sets)
	var r = Kit.row(LiftPage._open_day.bind(ctx, sid) if sid != null else Callable(), null, Pal.LIFT, 8, 2, 0.08)
	var top = Kit.hbox(6)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dl = Kit.clip(_day_words(date), 13, Pal.TEXT, true)
	dl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(dl)
	if bool(pts[i].get("record", false)):
		top.add_child(Kit.vcenter(Kit.tag("NEW BEST", Pal.ACCENT, true, 11)))
	if float(d.volumeKg) > 0.0:
		top.add_child(Kit.vcenter(Kit.label("%s moved" % ton_words(float(d.volumeKg), str(ctx.wu)), 11, Pal.MUTED, true)))
	r.add(top)
	var sl = Kit.para(sets_words(sets, str(ctx.mode), ctx), 13, Pal.TEXT)
	sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add(sl)
	day_line.add_child(r)


static func _set_metric(ctx: Dictionary, box: Control, metric: String) -> void:
	if chart_metric == metric:
		return
	Sfx.tick()
	chart_metric = metric
	_chart(box, ctx)


static func _set_range(ctx: Dictionary, box: Control, rng: String) -> void:
	if chart_range == rng:
		return
	Sfx.tick()
	chart_range = rng
	_chart(box, ctx)


# ---------------------------------------------------------------------------
# REPS AT EACH WEIGHT
# ---------------------------------------------------------------------------

## Every weight (or band) the lift was done with, heaviest first: {key, kg (or band level), best, days: [{date, reps,
## note}], last}.
static func weight_rows(history: Array, wu: String, mode: String) -> Array:
	var by = {}
	for h in history:
		for one in LiftTrend.real_sets(h.get("sets", [])):
			var key = ""
			var rank = 0.0
			if mode == "band":
				if not Bands.is_band(one):
					continue
				key = Bands.words(one.band)
				rank = float(Bands.level(one.band))
			else:
				var w = float(one.get("weightKg", 0))
				if w <= 0.0:
					continue
				key = Fmt.fmt_weight(w, wu)
				rank = w
			if not by.has(key):
				by[key] = {"key": key, "rank": rank, "best": 0, "days": [], "_day": {}}
			var row = by[key]
			row.best = maxi(int(row.best), int(one.reps))
			var dk = str(h.date) + ("n" if bool(h.get("note", false)) else "")
			if not row._day.has(dk):
				row._day[dk] = {"date": str(h.date), "reps": [], "note": bool(h.get("note", false))}
				row.days.append(row._day[dk])
			row._day[dk].reps.append(int(one.reps))
	var out = by.values()
	for row in out:
		row.erase("_day")
		row.days.sort_custom(func(a, b): return str(a.date) > str(b.date))
		row["last"] = str(row.days[0].date) if not row.days.is_empty() else ""
	out.sort_custom(func(a, b): return float(a.rank) > float(b.rank))
	return out


static func _weights(box: Control, ctx: Dictionary) -> void:
	Kit.clear(box)
	var mode = str(ctx.mode)
	var rows = weight_rows(ctx.history, str(ctx.wu), mode)
	var title = "REPS WITH EACH BAND" if mode == "band" else "REPS AT EACH WEIGHT"
	box.add_child(Kit.sub_head(title, Pal.LIFT, Kit.label("%d" % rows.size(), 11, Pal.MUTED, true)))
	var note = "Heaviest first. Each row: the most reps you did with it, then every day's sets. Tap one to see it day by day."
	if int(ctx.get("sides", 1)) > 1:
		note += " Reps are both sides added up."
	if Pairs.n(App.settings(), str(ctx.lift)) > 1:
		note += " Weights are per dumbbell."
	box.add_child(Kit.muted_para(note, 11))
	var opened: Dictionary = ctx.get("open_w", {})
	ctx["open_w"] = opened
	var all = bool(ctx.get("all_w", false))
	var shown = rows if all else rows.slice(0, WEIGHTS_SHOWN)
	var latest = str(ctx.history[0].date) if not ctx.history.is_empty() else ""
	for row in shown:
		var is_open = opened.has(str(row.key))
		var r = Kit.row(LiftPage._toggle_weight.bind(ctx, box, str(row.key)), null, Pal.LIFT if is_open else null, 8, 3, 0.1 if is_open else 0.0)
		r.set_meta("weight_row", str(row.key))
		r.set_meta("weight_open", is_open)
		r.tooltip_text = "Every day at %s" % str(row.key)
		var top = Kit.hbox(8)
		top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var wl = Kit.label(str(row.key) + (" each" if mode == "kg" and Pairs.n(App.settings(), str(ctx.lift)) > 1 else ""), 15, Pal.TEXT, true)
		wl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top.add_child(Kit.vcenter(wl))
		var best_new = not row.days.is_empty() and str(row.days[0].date) == latest and int(row.days[0].reps.max()) >= int(row.best) and row.days.size() > 1 \
			and row.days.slice(1).all(func(dd): return int(dd.reps.max()) < int(row.best))
		var bt = Kit.tag("BEST %d" % int(row.best), Pal.ACCENT if best_new else Pal.LIFT, true, 11)
		bt.set_meta("weight_best", int(row.best))
		top.add_child(Kit.vcenter(bt))
		if best_new:
			top.add_child(Kit.vcenter(Kit.tag("NEW", Pal.GOOD, true, 11)))
		top.add_child(Kit.spacer())
		var n = row.days.size()
		var cnt = Kit.label("%d day%s · last %s" % [n, "" if n == 1 else "s", _short_day(str(row.last))], 11, Pal.MUTED, true)
		cnt.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top.add_child(Kit.vcenter(cnt))
		r.add(top)
		if is_open:
			for dd in row.days:
				var dl = Kit.hbox(8)
				dl.mouse_filter = Control.MOUSE_FILTER_IGNORE
				var dname = Kit.label(_day_words(str(dd.date)) + (" (note)" if bool(dd.note) else ""), 12, Pal.MUTED, true)
				dname.custom_minimum_size.x = 120
				dname.mouse_filter = Control.MOUSE_FILTER_IGNORE
				dl.add_child(dname)
				var rl = Kit.label(", ".join(PackedStringArray(dd.reps.map(func(x): return str(x)))) + " reps", 13, Pal.TEXT, true)
				rl.mouse_filter = Control.MOUSE_FILTER_IGNORE
				dl.add_child(rl)
				r.add(dl)
		else:
			var bits = []
			for dd in row.days:
				bits.append("%s: %s" % [_short_day(str(dd.date)), ", ".join(PackedStringArray(dd.reps.map(func(x): return str(x))))])
			var hl = Kit.clip(" · ".join(PackedStringArray(bits)), 12, Pal.TEXT)
			hl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			r.add(hl)
		box.add_child(r)
	if rows.size() > shown.size():
		var more = Kit.button("Show all %d weights" % rows.size(), "ghost", LiftPage._all_weights.bind(ctx, box), "md", "chevron_down")
		more.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		more.set_meta("weights_all", true)
		box.add_child(more)


static func _toggle_weight(ctx: Dictionary, box: Control, key: String) -> void:
	Sfx.tick()
	var opened: Dictionary = ctx.get("open_w", {})
	if opened.has(key):
		opened.erase(key)
	else:
		opened[key] = true
	ctx["open_w"] = opened
	_weights(box, ctx)


static func _all_weights(ctx: Dictionary, box: Control) -> void:
	Sfx.tap()
	ctx["all_w"] = true
	_weights(box, ctx)


# ---------------------------------------------------------------------------
# EVERY DAY
# ---------------------------------------------------------------------------

static func _days(box: Control, ctx: Dictionary) -> void:
	Kit.clear(box)
	var history: Array = ctx.history
	var mode = str(ctx.mode)
	var n_real = history.filter(func(h): return not bool(h.get("note", false))).size()
	# (and the weight moved in all of them: every set of the lift ever, as the rules count it)
	var total = 0.0
	for h in history:
		if not bool(h.get("note", false)):
			total += float(LiftTrend.day(h.get("sets", [])).volumeKg)
	var right = Kit.label("%d · %s in all" % [n_real, ton_words(total, str(ctx.wu))] if total > 0.0 else "%d" % n_real, 11, Pal.MUTED, true)
	right.set_meta("days_total", total)
	box.add_child(Kit.sub_head("EVERY DAY", Pal.LIFT, right))
	var all = bool(ctx.get("all_days", false))
	var shown = history.size() if all else mini(DAYS_SHOWN, history.size())
	var month = ""
	for i in range(shown):
		var h = history[i]
		var m = str(h.date).substr(0, 7)
		if m != month:
			month = m
			var ml = Kit.label(Dates.format_date(str(h.date), {"month": "long", "year": "numeric"}).to_upper(), 11, Pal.MUTED, true)
			ml.set_meta("days_month", m)
			box.add_child(Kit.pad(ml, 2, 4, 0, 0))
		box.add_child(_day_row(h, history.slice(i + 1), mode, ctx))
	if history.size() > shown:
		var more = Kit.button("Show all %d days" % history.size(), "ghost", LiftPage._all_days.bind(ctx, box), "md", "chevron_down")
		more.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		more.set_meta("days_all", true)
		box.add_child(more)


static func _all_days(ctx: Dictionary, box: Control) -> void:
	Sfx.tap()
	ctx["all_days"] = true
	_days(box, ctx)


## One day: its date, each weight with its reps, the weight moved, and how it went against the day before.
static func _day_row(h: Dictionary, older: Array, mode: String, ctx: Dictionary) -> Control:
	var note = bool(h.get("note", false))
	var sid = h.get("id")
	var r = Kit.row(Callable() if note or sid == null else LiftPage._open_day.bind(ctx, sid), null, Pal.GOOD if note else null, 8, 3, 0.12 if note else 0.0)
	r.set_meta("day_row", str(sid) if sid != null else "note")
	r.tooltip_text = "Everything you did that day"
	var row = Kit.hbox(10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var date = Kit.vbox(0)
	date.custom_minimum_size.x = 38
	date.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dn = PixelFont.rect(str(int(str(h.date).substr(8, 2))), 2, Pal.GOOD if note else Pal.TEXT)
	dn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	date.add_child(dn)
	var wd = Kit.label(Dates.format_date(str(h.date), {"weekday": "short"}).to_upper(), 10, Pal.MUTED, true)
	wd.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	date.add_child(wd)
	row.add_child(Kit.vcenter(date))
	var mid = Kit.vbox(2)
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sl = Kit.para(sets_words(h.get("sets", []), mode, ctx), 13, Pal.TEXT, true)
	sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sl.set_meta("day_sets", true)
	mid.add_child(sl)
	var d = LiftTrend.day(h.get("sets", []))
	var bits = []
	if float(d.volumeKg) > 0.0:
		bits.append("%s moved" % ton_words(float(d.volumeKg), str(ctx.wu)))
	bits.append("%d reps" % int(d.reps))
	if note:
		bits.append(LiftViews.note_word.to_lower())
	var info = Kit.clip(" · ".join(PackedStringArray(bits)), 11, Pal.MUTED)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid.add_child(info)
	row.add_child(mid)
	var right = Kit.vbox(4)
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# How it went against the day before: "PR +5 lb" (gold), "+1 rep", "same", "-1 rep" (SessionView.compare_tag).
	var recs = LiftTrend.records(h.get("sets", []), older) if not older.is_empty() else []
	var tag = SessionView.compare_tag(LiftTrend.compare(h.get("sets", []), older), str(ctx.wu)) if not older.is_empty() else null
	if tag != null:
		tag.size_flags_horizontal = Control.SIZE_SHRINK_END
		if not recs.is_empty():
			tag.set_meta("day_pr", recs.size())
			tag.tooltip_text = ", ".join(PackedStringArray(recs.map(func(x): return str(x.get("label", "")))))
		right.add_child(tag)
	if right.get_child_count() > 0:
		row.add_child(right)
	if not note and sid != null:
		var ek = Kit.button("Edit", "secondary", LiftViews.edit_day.bind(sid), "sm", "edit")
		ek.tooltip_text = "Open this day's workout to change its sets"
		ek.set_meta("log_edit", str(sid))
		row.add_child(Kit.vcenter(ek))
	r.add(row)
	return r


# ---------------------------------------------------------------------------
# MORE (folded)
# ---------------------------------------------------------------------------

static func _more(box: Control, ctx: Dictionary) -> void:
	Kit.clear(box)
	var mode = str(ctx.mode)
	var history: Array = ctx.history
	var cur = ctx.get("cur")
	var key = Kit.button(("Less" if more_open else "More") + ": ghost, strength level, calendar", "ghost", LiftPage._toggle_more.bind(ctx, box), "md", "chevron_up" if more_open else "chevron_down")
	key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	key.set_meta("lift_more", more_open)
	box.add_child(key)
	if not more_open:
		return
	var wu = str(ctx.wu)
	var stuck = LiftTrend.plateau(history)
	if stuck != null and int(ctx.get("goal", 0)) == 0:
		box.add_child(LiftViews._stuck_card(stuck, history, str(ctx.lift), wu))
	if cur != null:
		var g = LiftTrend.ghost(history, cur)
		if g != null:
			box.add_child(LiftViews._ghost_card(g, mode, wu))
	var std = LiftViews._standard_card(history, str(ctx.lift), wu) if mode != "band" else null
	if std != null:
		box.add_child(std)
	var cal = Kit.vbox(8)
	box.add_child(cal)
	LiftViews.calendar(cal, ctx)


static func _toggle_more(ctx: Dictionary, box: Control) -> void:
	Sfx.tap()
	more_open = not more_open
	_more(box, ctx)



## A station said as the player's gym that has it ("LF" -> that gym's name), else as it is.
static func station_word(station: String) -> String:
	for g in App.gyms():
		if str(g.station) == station:
			return str(g.name)
	return station
