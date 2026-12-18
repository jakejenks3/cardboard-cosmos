class_name WatchView
extends RefCounted
## The watch's numbers on screen (game/watch_stats.gd; 2026-12-18, the user: "add in area to put in predicted v02
## max and anything else my garmin might tell to keep track of"): the Run tab's Watch page.
##
##   fill(screen)             the latest of each number as tiles (section "watch_now"; a tile: meta `watch_tile` =
##                            the field, `watch_value`; a tap opens the day's form), each number typed twice or more
##                            as a small line (section "watch_trends", rows `watch_trend`), and the days typed
##                            (section "watch_days", rows `watch_day` = the date; a tap opens that day).
##   open_form(date, screen)  a day's numbers (sheet meta `watch_form` = the date): a box a number (meta `watch_box`
##                            = the field), earlier / later day keys (`watch_form_day` = -1 | 1), Save (`watch_save`)
##                            and, for a day that has numbers, "Remove this day" (`watch_remove`).
##
## Times are typed with dots or as one number (4.25.00, 42500, or 425 for a marathon's 4 hours 25), a pace as
## minutes and seconds for the player's mile or kilometre. An empty box takes that number off the day.

static func _col() -> Color:
	return Pal.RUN


static func _day(date: String) -> String:
	return Dates.format_date(date, {"weekday": "short", "month": "short", "day": "numeric"})


## A field's short name in a sentence: "VO2 max", "Resting HR", "Threshold pace" (the tiles write it in capitals).
const KEEP = ["VO2", "HR", "HRV", "10K", "5K"]

static func word(short: String) -> String:
	var out = []
	for w in short.split(" "):
		out.append(w if KEEP.has(w) else w.to_lower())
	var t = " ".join(PackedStringArray(out))
	return t.left(1).to_upper() + t.substr(1)


static func hint(f: Dictionary, du: String) -> String:
	match str(f.kind):
		"time":
			return "h.mm.ss" if float(f.get("m", 0.0)) > 15000.0 else "mm.ss"
		"pace":
			return "m.ss /%s" % du
	return str(f.unit)


static func fill(screen) -> void:
	var entries = App.watch()
	var du = App.distance_unit()
	var add = Kit.button("Add", "good", func(): open_form(App.today, screen), "sm", "plus")
	add.set_meta("watch_add", true)
	var c = Kit.section("watch_now", "FROM YOUR WATCH", "heart", _col(), add, Callable(), 8, 10)
	c.add(Kit.para("Type what your watch shows whenever it changes, and see it move over the plan. On a Garmin: VO2 max and the race predictions are under Performance Stats, resting heart rate and HRV under Health Stats.", 12, Pal.MUTED))
	var grid = Kit.grid(2, 8)
	var shown = 0
	for f in WatchStats.FIELDS:
		var ch = WatchStats.change(entries, str(f.id))
		if ch == null and not bool(f.main):
			continue
		grid.add_child(_tile(f, ch, du, screen))
		shown += 1
	grid.set_meta("watch_tiles", shown)
	c.add(grid)
	screen.add_child(c)
	# Each number typed on two days or more, as a line.
	var tc = Kit.section("watch_trends", "OVER TIME", "journey", _col(), null, Callable(), 8, 10)
	var lines = 0
	for f in WatchStats.FIELDS:
		var s = WatchStats.series(entries, str(f.id))
		if s.size() < 2:
			continue
		tc.add(_trend(f, s, du))
		lines += 1
	if lines > 0:
		screen.add_child(tc)
	else:
		tc.free()
	if not entries.is_empty():
		var dc = Kit.section("watch_days", "DAYS TYPED", "calendar", _col(), null, Callable(), 6, 10)
		var days = entries.duplicate()
		days.sort_custom(func(a, b): return str(a.date) > str(b.date))
		for e in days.slice(0, 12):
			dc.add(_day_row(e, du, screen))
		if days.size() > 12:
			dc.add(Kit.clip("and %d earlier days" % (days.size() - 12), 11, Pal.MUTED))
		screen.add_child(dc)


static func _tile(f: Dictionary, ch, du: String, screen) -> Control:
	var id = str(f.id)
	var t = Kit.row(func(): open_form(str(ch.date) if ch != null else App.today, screen), null, null, 8, 1)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.set_meta("watch_tile", id)
	t.tooltip_text = str(f.name)
	t.add(Kit.clip(str(f.short), 10, Pal.MUTED, true))
	if ch == null:
		t.set_meta("watch_value", 0.0)
		t.add(Kit.clip("Not typed yet", 15, Pal.MUTED, true))
		t.add(Kit.clip("tap to add", 11, Pal.MUTED))
		return t
	t.set_meta("watch_value", float(ch.now))
	t.add(Kit.clip(WatchStats.said(id, float(ch.now), du), 18, Pal.TEXT, true))
	var words = WatchStats.change_words(id, ch, du)
	if words == "":
		words = _day(str(ch.date))
	var col = Pal.MUTED
	if ch.good != null:
		col = Pal.GOOD_DARK if bool(ch.good) else Pal.ACCENT2
	var wl = Kit.clip(words, 11, col, ch.good != null)
	wl.set_meta("watch_change", true)
	t.add(wl)
	return t


## A number over time: its name, the line, its first and latest values.
static func _trend(f: Dictionary, s: Array, du: String) -> Control:
	var id = str(f.id)
	var row = Kit.row(Callable(), null, null, 8, 2)
	row.set_meta("watch_trend", id)
	row.add(Kit.clip(str(f.name), 12, Pal.TEXT, true))
	var h = Kit.hbox(8)
	var sp = WeightSpark.new()
	sp.setup(s.map(func(p): return {"date": str(p.date), "kg": float(p.v)}), func(v): return WatchStats.said(id, float(v), du))
	h.add_child(sp)
	var ends = Kit.vbox(0)
	ends.alignment = BoxContainer.ALIGNMENT_CENTER
	ends.add_child(Kit.label("now " + WatchStats.said(id, float(s[s.size() - 1].v), du), 11, Pal.TEXT, true))
	ends.add_child(Kit.label("was " + WatchStats.said(id, float(s[0].v), du), 11, Pal.MUTED, true))
	h.add_child(ends)
	row.add(h)
	row.add(Kit.clip("%d days typed · first %s" % [s.size(), Dates.format_date(str(s[0].date), {"month": "short", "day": "numeric"})], 11, Pal.MUTED))
	return row


static func _day_row(e: Dictionary, du: String, screen) -> Control:
	var date = str(e.date)
	var row = Kit.row(func(): open_form(date, screen), null, null, 8, 4)
	row.set_meta("watch_day", date)
	var h = Kit.hbox(8)
	var d = Kit.label(_day(date), 13, Pal.TEXT, true)
	d.custom_minimum_size = Vector2(96, 0)
	d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(d)
	var bits = []
	for f in WatchStats.FIELDS:
		if e.has(str(f.id)):
			bits.append("%s %s" % [word(str(f.short)), WatchStats.said(str(f.id), float(e[str(f.id)]), du)])
	var words = Kit.clip(" · ".join(PackedStringArray(bits)), 12, Pal.MUTED)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(words)
	row.add(h)
	return row


# ---------------------------------------------------------------------------
# A day's numbers
# ---------------------------------------------------------------------------

static func open_form(date: String, screen = null) -> void:
	Sfx.tap()
	var sh = Kit.sheet("Watch numbers")
	_fill_form(sh, date if date <= App.today else App.today, screen)
	sh.open()


static func _fill_form(sh, date: String, screen) -> void:
	Kit.clear(sh.box)
	sh.set_meta("watch_form", date)
	var du = App.distance_unit()
	var entries = App.watch()
	var mine = WatchStats.on_day(entries, date)
	# The day, with earlier and later keys in slots that never move.
	var nav = Kit.hbox(8)
	var prev = Kit.button("<", "secondary", func(): _fill_form(sh, Dates.add_days(date, -1), screen), "sm")
	prev.set_meta("watch_form_day", -1)
	prev.tooltip_text = "The day before"
	nav.add_child(prev)
	var dl = Kit.label("%s%s" % [_day(date), " (today)" if date == App.today else ""], 15, Pal.TEXT, true)
	dl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nav.add_child(dl)
	var next = Kit.button(">", "secondary", func(): _fill_form(sh, Dates.add_days(date, 1), screen), "sm")
	next.set_meta("watch_form_day", 1)
	next.tooltip_text = "The day after"
	next.disabled = date >= App.today
	nav.add_child(next)
	sh.box.add_child(nav)
	sh.box.add_child(Kit.para("Fill in only what you have. Times with dots or as one number (4.25.00 or 42500); an empty box takes a number off this day.", 11, Pal.MUTED))
	var boxes = {}
	var more_said = false
	for f in WatchStats.FIELDS:
		var id = str(f.id)
		if not bool(f.main) and not more_said:
			more_said = true
			sh.box.add_child(Kit.sub_head("MORE FROM YOUR WATCH", _col()))
		var row = Kit.hbox(8)
		var nm = Kit.vbox(0)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		nm.add_child(Kit.clip(str(f.name), 13, Pal.TEXT, true))
		var last = WatchStats.change(entries, id)
		var sub = hint(f, du)
		if last != null and (mine == null or not mine.has(id)):
			sub = "last %s" % WatchStats.said(id, float(last.now), du)
		if sub != "":
			nm.add_child(Kit.clip(sub, 11, Pal.MUTED))
		row.add_child(nm)
		var box = Kit.input(WatchStats.typed(id, float(mine[id]), du) if mine != null and mine.has(id) else "", hint(f, du) if str(f.kind) != "num" else "0", true)
		box.size_flags_horizontal = Control.SIZE_SHRINK_END
		box.custom_minimum_size = Vector2(112, 42)
		box.set_meta("watch_box", id)
		box.tooltip_text = str(f.name)
		row.add_child(box)
		boxes[id] = box
		sh.box.add_child(row)
	var save = func():
		var values = {}
		var n = 0
		for id in boxes:
			var t = str(boxes[id].text).strip_edges()
			if t == "":
				values[id] = null
				continue
			var v = WatchStats.read(str(id), t, du)
			if v == null:
				Sfx.error()
				App.toast("%s: \"%s\" does not read" % [str(WatchStats.field(str(id)).name), t], "bad", "warning")
				return
			values[id] = v
			n += 1
		if n == 0 and mine == null:
			Sfx.error()
			App.toast("Type at least one number first", "bad", "heart")
			return
		App.set_watch(date, values)
		Sfx.claim()
		App.toast(("Saved %d number%s for %s" % [n, "" if n == 1 else "s", _day(date)]) if n > 0 else "That day's numbers are off", "good", "heart")
		sh.close()
		if screen != null and is_instance_valid(screen):
			screen.rebuild()
	var keys = Kit.hbox(8)
	var sk = Kit.button("Save", "good", save)
	sk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sk.set_meta("watch_save", true)
	keys.add_child(sk)
	if mine != null:
		var rk = Kit.button("Remove this day", "ghost", func():
			App.remove_watch(str(mine.id))
			App.toast("Removed %s" % _day(date), "info", "heart")
			sh.close()
			if screen != null and is_instance_valid(screen):
				screen.rebuild(), "md")
		rk.set_meta("watch_remove", true)
		keys.add_child(rk)
	sh.box.add_child(keys)
