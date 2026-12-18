class_name AheadView
extends RefCounted
## The days ahead (Missions.ahead via App.ahead()): a section under the Today
## section with the next few days in a word each ("Tue Push", "Thu Legs"), and a sheet
## with every day as it will go: its kind, the lifts with what to aim for and
## the other ways to do them, the lift a training focus adds, the movement to
## try, the PT, the likely climb or run. Every day is a lift day: no rest day
## is planned by the game. It is a look, to plan and look forward: nothing in
## it is logged or ticked, and it moves with what is really done.
## The one thing that can be set here is a REST DAY (Missions.call_of): every
## day has a Rest key (its lifts move to the day after and every day after
## that follows, a day later); a day called rest has a Lift key to undo it.

## After a key was tapped the sheet is rebuilt, and the opposite key now sits
## where the finger is: taps are ignored for this long.
const QUIET_MS = 450
static var _quiet_until = 0
## The width of a day's Rest / Lift key.
const KEY_W = 88

## Days on the Hero tab's card (the sheet has Missions.AHEAD_DAYS).
const STRIP_DAYS = 4
## The most a day tile's icon and word take (four tiles fit a section's row with room to spare).
const TILE_BODY = 80.0


## Is there anything to show: a day with a lift, a rest day or another activity?
static func _any(days: Array) -> bool:
	return days.any(func(a): return bool(a.lift) or bool(a.rest) or not a.others.is_empty())


## The Hero tab's COMING UP section (right under Today), or null when there is
## no pattern to look ahead from. A tap anywhere on it opens the sheet.
static func card():
	# (only the days the strip shows: the sheet works out the rest when it is opened)
	var days = App.ahead(STRIP_DAYS)
	if not _any(days):
		return null
	var c = Kit.section("ahead", "COMING UP", "calendar", Pal.BORDER, Icons.rect("chevron_right", 16), AheadView.open, 6, 10)
	c.tooltip_text = "The next days, if each goes as planned"
	c.set_meta("ahead_card", true)
	## (2026-11-27 review: four tiny tags under muted weekdays, every lift day the same orange) A framed tile a
	## day, as in the mock-up: the weekday on a strip in the day's colour (push coral, pull periwinkle, legs
	## lemon, a run blue, a day off quiet tan), then its icon and its word.
	var cells = Kit.hbox(6)
	cells.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for a in days.slice(0, STRIP_DAYS):
		cells.add_child(_day_tile(a))
	c.add(cells)
	## (2026-11-28, the user: "Now it's day of my workout and I can't prep one for TODAY") Prep today and prep
	## tomorrow (PrepView): the lifts the way you'll do them, with what you'll have. Side by side when they fit,
	## else one under the other.
	var keys = Kit.flow(6)
	# Today, on a lift day (not one called rest). (Slim, 2026-12-15: TODAY'S WORKOUT above has today's Prep key.)
	if Slim.TODAY_CARD and not bool(App.plan().get("off", false)):
		var t_prepped = Prep.of(App.settings(), App.today) != null
		var tk = Kit.button("Edit today's prep" if t_prepped else "Prep today", "secondary", PrepView.open.bind(App.today), "md", "check" if t_prepped else "edit")
		tk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tk.tooltip_text = "Pick each lift's way and equipment, its weights and reps, supersets and a record to go for today"
		tk.set_meta("ahead_prep_today", t_prepped)
		keys.add_child(tk)
	var tomorrow = Dates.add_days(App.today, 1)
	var t_ahead = days.filter(func(a): return str(a.date) == tomorrow)
	# (any day but one called rest: a day the game sees no lifts for can be prepped from nothing)
	if not t_ahead.is_empty() and (not bool(t_ahead[0].rest) or Prep.of(App.settings(), tomorrow) != null):
		var prepped = Prep.of(App.settings(), tomorrow) != null
		var pk = Kit.button("Tomorrow is prepped · Edit" if prepped else "Prep tomorrow's workout", "secondary" if prepped else "primary", PrepView.open.bind(tomorrow), "md", "check" if prepped else "edit")
		pk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pk.tooltip_text = "Pick each lift's way and equipment, its weights and reps, and supersets for tomorrow"
		pk.set_meta("prep_tomorrow", prepped)
		keys.add_child(pk)
	if keys.get_child_count() > 0:
		c.add(keys)
	return c


## The colour and icon of a day of the look-ahead: [colour, icon]. A lift day by its kind (a split's push,
## pull, legs; else the body area it is named after), a rest day the player called, a run or a climb, a day
## with nothing planned (quiet tan).
static func _day_look(a: Dictionary) -> Array:
	var w = Missions.ahead_word(a)
	match str(w.what):
		"rest":
			return [Pal.SECOND, "moon"]
		"":
			return [Color(Pal.BLOCKS["tan"][3]), "couch"]
		"lift":
			var plan = a.plan
			var kind = str(plan.get("kind", ""))
			if kind == "":
				# (no split: the body area the day is named after)
				var by_group = {"chest": "push", "shoulders": "push", "back": "pull", "legs": "legs"}
				kind = str(by_group.get(str(plan.get("group", "")), ""))
			match kind:
				"push":
					return [Pal.PUSH, "st_chest"]
				"pull":
					return [Pal.PULL, "st_back"]
				"legs", "lower":
					return [Pal.LEGS, "st_legs"]
				"upper":
					return [Pal.PUSH, "st_shoulders"]
			var group = str(plan.get("group", ""))
			return [Pal.LIFT, "st_arms" if group == "arms" else ("st_core" if group == "core" else "lift")]
	var d = str(w.what)
	return [Pal.disc(d), d if d != "misc" else "vest"]


## One day of the Hero tab's strip: a small framed tile, the weekday ("SAT", a Label: tests read it) on a
## strip in the day's colour, then the day's icon and its word ("Push", "Run", "Off").
static func _day_tile(a: Dictionary) -> Control:
	var w = Missions.ahead_word(a)
	var lk = _day_look(a)
	var col: Color = lk[0]
	var t = PanelContainer.new()
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.set_meta("ahead_tile", str(a.date))
	t.add_theme_stylebox_override("panel", PixBox.nine([Pal.OUTLINE, PixBox.bev(Pal.PANEL2.lightened(0.5), Pal.PANEL2.darkened(0.18))], Pal.PANEL2, {"cut": 1, "pad_h": 4, "pad_v": 4}))
	var v = Kit.vbox(3)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var strip = PanelContainer.new()
	strip.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.add_theme_stylebox_override("panel", PixBox.nine([PixBox.bev(col.lightened(0.3), col.darkened(0.3))], col, {"cut": 0, "pad_h": 3, "pad_v": 2}))
	var wd = Kit.tag_words(Dates.format_date(str(a.date), {"weekday": "short"}).to_upper(), 12, col)
	wd.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	strip.add_child(wd)
	v.add_child(strip)
	var body = Kit.hbox(4)
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var text = str(w.text)
	# Four tiles share the row, so the icon and the word take at most TILE_BODY px: a short word beside the big
	# icon, a long one ("Shoulder", "Full body") beside the small one, cut off with "…" past that.
	var ww = ceilf(Kit.font_bold().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x) + 1.0
	var big_icon = ww <= TILE_BODY - 36.0
	body.add_child(Kit.vcenter(Icons.rect(str(lk[1]), 32 if big_icon else 16)))
	var word = Kit.clip(text, 14, Pal.TEXT, true)
	word.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	word.custom_minimum_size = Vector2(minf(ww, TILE_BODY - (36.0 if big_icon else 20.0)), 0)
	word.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	body.add_child(word)
	v.add_child(body)
	# (2026-11-29 polish) How big the day is, in words ("4 lifts + run"), and PREPPED on a green tag once the day
	# is prepped. Metas `ahead_size` (the words) and `ahead_prepped` (the tag).
	var size = Kit.clip(size_words(a), 11, Pal.MUTED, true)
	size.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	size.set_meta("ahead_size", size.text)
	v.add_child(size)
	# The plan's run of that day, with how far (2026-12-18: "run" at the end of the line above was cut off).
	var rr = race_run(a)
	if rr != null:
		var rl = Kit.clip("Run %s" % RacePlan.dist(float(rr.get("avg", 0.0)), App.distance_unit()), 11, Pal.RUN.darkened(0.25), true)
		rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		rl.set_meta("ahead_run", float(rr.get("avg", 0.0)))
		v.add_child(rl)
	if Prep.of(App.settings(), str(a.date)) != null:
		var pt = Kit.tag("PREPPED", Pal.GOOD, true, 10)
		pt.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		pt.set_meta("ahead_prepped", str(a.date))
		v.add_child(pt)
	t.add_child(v)
	return t


## The day's run from the race plan (RacePlan), when it has one: the "others" entry flagged `race` (its `avg` is the
## distance planned), else null. A run moved to another day of its week is on that day here too.
static func race_run(a: Dictionary):
	for o in a.get("others", []):
		if str(o.discipline) == "run" and bool(o.get("race", false)):
			return o
	return null


## How big a day of the look-ahead is, in a few words: "4 lifts + run", "1 lift", "run only" (a rest day with
## its run), "no lifting", "a free day".
static func size_words(a: Dictionary) -> String:
	var parts = []
	if bool(a.lift):
		var n = a.plan.get("lifts", []).filter(func(l): return not bool(l.get("pt", false)) and not Missions.is_optional(l)).size()
		if n > 0:
			parts.append("%d lift%s" % [n, "" if n == 1 else "s"])
	var others = []
	for o in a.get("others", []):
		# (a run of the race plan has a line of its own on the tile, with its distance: `race_run`)
		if str(o.discipline) == "run" and bool(o.get("race", false)):
			continue
		others.append(str({"run": "run", "climb": "climb", "ride": "ride", "misc": "walk"}.get(str(o.discipline), str(o.discipline))))
	if not parts.is_empty():
		return " + ".join(PackedStringArray(parts + others))
	if others.is_empty() and race_run(a) != null:
		return "no lifting" if bool(a.rest) else "no lifts planned"
	if others.size() == 1:
		return "%s only" % others[0] if bool(a.rest) else "no lifting"
	if others.size() > 1:
		return " + ".join(PackedStringArray(others))
	return "no lifting" if bool(a.rest) else "a free day"


## What to aim for on a planned lift, in a few words.
static func _aim(l: Dictionary, wu: String) -> String:
	var fmt_w = func(kg): return Fmt.fmt_weight(float(kg), wu)
	if l.has("aimSets"):
		# (a prepped day: the sets prepped)
		return Prep.describe(l.aimSets, str(l.name), fmt_w)
	var opts = l.get("options", [])
	var first = opts[0] if not opts.is_empty() else {"new": false, "last": l.last.sets}
	var step = 2.5 if wu == "kg" else Fmt.unit_to_kg(5.0, wu)
	if int(first.get("planned", 0)) > 0 and not l.has("dose"):
		# Only planned so far (an extra lift of an earlier day in this look-ahead).
		return "%d sets" % int(first.planned)
	if l.has("dose"):
		if bool(first.new):
			return "add %d sets" % int(l.dose.sets)
		return "%d sets · %s" % [int(l.dose.sets), LiftHistory.describe_sets(LiftTrend.next_target(first.last, step).sets, fmt_w)]
	if bool(first.new):
		return "first time"
	return LiftHistory.describe_sets(LiftTrend.next_target(first.last, step).sets, fmt_w)


## A planned lift: its name and variation, what to aim for, the other ways
## under it. A tap opens the lift's page.
static func _lift_row(l: Dictionary, wu: String) -> Control:
	var opts = l.get("options", [])
	var first_name = str(opts[0].name) if not opts.is_empty() else str(l.name)
	var c = Kit.card(0, JourneyLifts.open_named.bind(first_name, {"view": "compare"}), 6)
	c.tooltip_text = "Its page: last time and its history"
	var row = Kit.hbox(8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var left = Kit.vbox(1)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The MOVEMENT first, then the ways to do it as tags: the one done last lit,
	# the others after an "or" (one never done yet in the "new" colour).
	var top = Kit.squeeze(6)
	var sp = LiftNames.split(first_name)
	top.add_child(Kit.soft_name(str(sp.move), 14, null, true, 200.0))
	if l.has("dose"):
		top.add_child(Kit.vcenter(Kit.tag("FOR " + Dose.part_name(str(l.dose.part)).to_upper(), JourneyLifts.part_color(str(l.dose.part)), true, 10)))
	elif Missions.is_optional(l):
		# (its muscle will have had its week by then: not counted on, Dose.mark_optional)
		var ot = Kit.tag("OPTIONAL", Pal.LINE.darkened(0.2), true, 10)
		ot.tooltip_text = Missions.optional_why(l)
		ot.set_meta("ahead_optional", str(l.optional.get("part", "")))
		top.add_child(Kit.vcenter(ot))
	left.add_child(top)
	# (2026-11-28) a record picked as that day's goal in its prep (Prep.with_goal): a gold tag under the name.
	var goal = l.get("goal") if l.get("goal") is Dictionary else {}
	if not goal.is_empty():
		var gt = TodayView._gold_tag("GOAL · " + TodayView.goal_words(goal, wu), 10, 200.0)
		gt.set_meta("ahead_goal", str(goal.get("type", "")))
		left.add_child(gt)
	# The way done last in a word: its variation, or the equipment of a plain
	# one ("cable", "bodyweight"); nothing for a lift with neither.
	var main_word = str(sp.variation)
	if main_word == "" and not opts.is_empty():
		main_word = Missions.way_word(opts[0], str(sp.move))
		if main_word == "plain":
			main_word = ""
		else:
			main_word = main_word.capitalize()
	if main_word != "" or opts.size() > 1:
		var ways = Kit.flow(4)
		ways.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ways.set_meta("lift_ways", first_name)
		if main_word != "":
			ways.add_child(Kit.tag(main_word, Pal.LIFT, true, 10))
		if opts.size() > 1:
			# (2026-11-27 review: a plain lift has no word of its own, and an "or" with nothing before it read as
			# broken: then the other ways stand alone)
			if main_word != "":
				var orl = Kit.label("or", 10, Pal.MUTED, true)
				orl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				ways.add_child(orl)
			for o in opts.slice(1):
				var text = str(o.variation) if (str(o.move) == str(sp.move) and str(o.variation) != "") else Missions.way_word(o, str(sp.move))
				ways.add_child(Kit.tag(text, Pal.SECOND if bool(o.new) else Pal.PANEL2, bool(o.new), 10))
		left.add_child(ways)
	row.add_child(left)
	## (2026-11-27 review: gold words on cream, faint and against the colour rule) The aim on a small key like
	## the Today rows' blocks: orange, blue for a first time.
	var first_time = not opts.is_empty() and bool(opts[0].new)
	var aim = PanelContainer.new()
	aim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	aim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# (a day with a goal on this lift: its aim, the prep's sets with the goal as set 1, on gold)
	var face = "gold" if not goal.is_empty() else ("blue" if first_time else "orange")
	aim.add_theme_stylebox_override("panel", PixBox.block_set(face, 6, 2, 1)["normal"])
	var al = Kit.outlined(_aim(l, wu), 12) if face != "gold" else Kit.label(_aim(l, wu), 12, Pal.INK, true)
	al.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	aim.add_child(al)
	aim.set_meta("ahead_aim", al.text)
	row.add_child(Kit.vcenter(aim))
	c.add(row)
	return c


static func _line(icon: String, text: String, color = null) -> Control:
	var h = Kit.hbox(6)
	h.add_child(Kit.vcenter(Icons.rect(icon, 16)))
	var l = Kit.clip(text, 12, Pal.TEXT if color == null else color, true)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	return h


## One day of the look-ahead.
static func _day_card(a: Dictionary, wu: String, du: String, sh = null) -> Control:
	var plan = a.plan
	var w = Missions.ahead_word(a)
	# (the same colour as the day's tile on the Hero tab: a push day coral, a pull day periwinkle...)
	var col: Color = _day_look(a)[0]
	var c = Kit.card(6, Callable(), 10)
	c.accent(col)
	c.set_meta("ahead_day", str(a.date))
	var head = Kit.hbox(8)
	var names = Kit.vbox(0)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var wd = PixelFont.rect(Dates.format_date(str(a.date), {"weekday": "long"}).to_upper(), 2, Pal.TEXT)
	wd.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	names.add_child(wd)
	names.add_child(Kit.clip(Dates.format_date(str(a.date), {"month": "short", "day": "numeric"}), 11, Pal.MUTED, true))
	head.add_child(names)
	var label = "Rest day" if bool(a.rest) else (str(plan.label) if (bool(a.lift) and str(plan.label) != "") else ("Lift" if bool(a.lift) else str(w.text)))
	head.add_child(Kit.vcenter(Kit.tag(label, col, true, 12)))
	# The player's call for the day: Rest on a lift day, Lift on any other.
	if sh != null and (bool(a.lift) or bool(a.get("can_lift", false))):
		var want = "rest" if bool(a.lift) else "lift"
		var key = Kit.button("Rest" if want == "rest" else "Lift", "secondary", _call.bind(sh, a, want), "sm", "moon" if want == "rest" else "lift")
		key.tooltip_text = "No lifting that day: its lifts move to the next lift day, and the days after follow" if want == "rest" else "Lift that day"
		key.set_meta("ahead_call", "%s:%s" % [str(a.date), want])
		# Both keys in a slot of one width (a button with an icon sets its own):
		# after a tap the other key is exactly where this one was.
		var slot = MarginContainer.new()
		slot.custom_minimum_size = Vector2(KEY_W, 0)
		slot.add_child(key)
		head.add_child(Kit.vcenter(slot))
	c.add(head)
	# What the day's plan gives each of its muscles, and where the week then
	# stands against its target (a training focus).
	# (targets: shown only with the goals, Slim.GOALS, since 2026-12-16)
	var dose = plan.get("doseToday", []) if Slim.GOALS else []
	if bool(a.lift) and not dose.is_empty():
		var tags = Kit.flow(4)
		tags.set_meta("ahead_dose", str(a.date))
		for d in dose:
			var after = float(a.get("week", {}).get(str(d.part), float(d.after)))
			# (the week against its whole range: "30.5/8-16" is over the top, where
			# "30.5/8" read like thirty of eight)
			var text = "%s +%s → %s/%s-%s" % [Dose.part_name(str(d.part)), Dosage._n(float(d.today)), Dosage._n(after), Dosage._n(float(d.min)), Dosage._n(float(d.max))]
			if str(d.mode) == "build":
				tags.add_child(Kit.tag(text, DoseView.state_color(DoseView.state_of(after, float(d.min), float(d.max))), true, 10))
			else:
				tags.add_child(Kit.tag(text, Pal.PANEL2, false, 10))
		# Where those sets come from, lift by lift: the Weekly sets sheet.
		var why = Kit.chip("What counts?", false, DoseView.open, null, 10)
		why.set_meta("ahead_why", str(a.date))
		tags.add_child(why)
		c.add(tags)
	if bool(a.rest):
		c.add(_line("moon", "Your call: a rest from lifting", Pal.SECOND))
		c.add(Kit.clip("%s. A run, PT and a walk are fine." % Missions.off_moves(plan, "the day after"), 11, Pal.MUTED))
	elif bool(a.lift):
		if bool(plan.get("prepped", false)):
			c.add(_line("check", "Prepped: your lifts, ways and sets", Pal.GOOD))
		for l in plan.lifts:
			if not bool(l.pt):
				c.add(_lift_row(l, wu))
		if plan.new != null:
			c.add(_line("sparkle", "Try: %s" % Missions.new_words(plan.new)))
	elif a.others.is_empty():
		c.add(Kit.clip("Nothing to plan for this day yet", 12, Pal.MUTED))
	else:
		c.add(Kit.clip("No lifts to plan yet", 11, Pal.MUTED))
	if sh != null and not bool(a.rest):
		# Prep the day (PrepView): the way of each lift with what you'll have, its sets, supersets; any day not
		# called rest, a day with no lifts planned too (from nothing).
		var prepped = Prep.of(App.settings(), str(a.date)) != null
		var pk = Kit.button("Edit prep" if prepped else "Prep this day", "secondary", func():
			sh.close()
			PrepView.open(str(a.date)), "md", "edit")
		pk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pk.set_meta("ahead_prep", str(a.date))
		c.add(pk)
	if not plan.pt.is_empty():
		c.add(_line("pt", "PT: %s" % ", ".join(PackedStringArray(plan.pt.map(func(r): return str(r.name)))), Pal.PT))
	for o in a.others:
		var d = str(o.discipline)
		var said = ""
		if d == "climb":
			said = "usually %d sends" % TTUtil.jsround(float(o.avg))
		elif d == "run" and plan.get("run") != null:
			said = "aim %s" % Fmt.fmt_distance(float(plan.run.targetM), du)
		else:
			said = "usually %s" % Fmt.fmt_distance(float(o.avg), du)
		c.add(_line(d if d != "misc" else "vest", "%s · %s" % [str(TT.DISCIPLINE_META[d].name), said], Pal.disc(d)))
	return c


## Where the plan leads: the sets a week each muscle being built gets when the
## days go as planned (the average of the seven-day totals of the days shown:
## one day's total alone dips whenever a rest day falls in it), against its
## weekly target. null without a training focus.
static func _week_card(days: Array):
	var st = App.settings()
	var plan = Dose.plan_of(st)
	if plan == null or days.is_empty() or days[days.size() - 1].get("week", {}).is_empty():
		return null
	var last = days[days.size() - 1]
	var c = Kit.card(4, DoseView.open, 10)
	c.accent(Pal.LIFT)
	c.set_meta("ahead_week", true)
	c.tooltip_text = "Your weekly sets per muscle, and what counts"
	c.add(Kit.sub_head("IF IT GOES AS PLANNED · SETS A WEEK", Pal.LIFT))
	## (2026-11-27 review: six across, the names were cut to "Side de…") three to a line, two lines.
	var cells = Kit.grid(3, 8)
	cells.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for p in Dose.build_parts(st):
		var t = plan.targets[p]
		var sum = 0.0
		for a in days:
			sum += float(a.week.get(p, 0.0))
		var total = snappedf(sum / float(days.size()), 0.5)
		cells.add_child(DoseView.cell(str(p), total, total, float(t[0]), float(t[1])))
	c.add(cells)
	# Planned as if every day is lifted, so some may read over their range.
	c.add(Kit.clip("Counts a lift every day. A rest day you call brings these down.", 11, Pal.MUTED))
	return c


## The sheet: every day of the look-ahead.
static func open() -> void:
	Sfx.tick()
	var sh = Kit.sheet("Coming up")
	_fill(sh)
	sh.open()


## (Re)build the sheet. It never gets shorter while it is open, so a key
## tapped near its end stays under the finger when a day loses its lifts.
static func _fill(sh) -> void:
	if sh.box.is_inside_tree():
		sh.box.custom_minimum_size.y = maxf(sh.box.custom_minimum_size.y, sh.box.size.y)
	for ch in sh.box.get_children():
		sh.box.remove_child(ch)
		ch.queue_free()
	var days = App.ahead()
	if not _any(days):
		sh.box.add_child(Kit.para("Not enough workouts yet to look ahead. After a few weeks this shows what the next days will probably be.", 13, Pal.MUTED))
	else:
		sh.box.add_child(Kit.para("Every day is planned as a lift day. Tap Rest on a day to take it off lifting: its lifts move to the day after and everything after that follows, a day later. Nothing here is logged.", 12, Pal.MUTED))
		var week = _week_card(days) if Slim.GOALS else null
		if week != null:
			sh.box.add_child(week)
		for a in days:
			sh.box.add_child(_day_card(a, App.weight_unit(), App.distance_unit(), sh))
	var ok = Kit.button("Got it", "primary", sh.close, "lg")
	ok.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sh.box.add_child(ok)


## Call a day of the look-ahead a rest day or a lift day, and show what that
## does to the days after it.
static func _call(sh, a: Dictionary, want: String) -> void:
	if Time.get_ticks_msec() < _quiet_until:
		return
	_quiet_until = Time.get_ticks_msec() + QUIET_MS
	Sfx.tick()
	App.update_settings({"dayCalls": Missions.with_call(App.settings(), str(a.date), want == "rest", App.today)})
	_fill(sh)
