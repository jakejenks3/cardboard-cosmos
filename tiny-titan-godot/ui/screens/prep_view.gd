class_name PrepView
extends RefCounted
## Prep a day's workout ahead (game/prep.gd; 2026-11-27, the user: "plan my workout based on variation and
## equipment for the next day so I can look ahead at weights, reps, and equipment... know what exactly I'm going
## to work on and superset based on what I have and look at what I want to beat for goals based on that").
##
##   open(date)   the sheet: the day's lifts (the prep, else the day's plan as it stands), each a card: the WAY
##                to do it (the variations and equipment the player has used, other places and gear, the family's
##                stand-ins), the sets to aim for (reps and weight steppers), what it was last time and its best,
##                the RECORDS TO BEAT that way (Challenges: a tap makes one the GOAL, see below), up / down / remove,
##                and "Superset with next". Under them: add a lift (the same muscles first, Prep.area_lifts, or a
##                search). Save prep makes it the day's plan (Missions.day_plan); "Use the game's plan" drops it.
## Opened from Coming up (AheadView: the card's "Prep tomorrow" / "Prep today" keys and each day's "Prep" key)
## and from the Today card's "Prep today" key.
##
## GOALS (2026-11-28, the user: "be able to pick and choose each a mission ahead of time that gets put into my
## prep and then into my workout... click on the heavier challenge. This will add that rep/weight scheme with a
## twinkle or highlighted overlay or something to my prep"): any day, TODAY included (the Today card's "Prep
## today" key). A record under RECORDS TO BEAT is now a key that makes it the lift's GOAL (Prep.clean_goal on
## the lift, Prep.apply_goal: the last set becomes the record, marked "goal"); the same key again takes it off (that set
## goes back to how it was when the goal was picked in this sheet and not edited since). The picked record is
## a gold key with a star and a twinkle (meta `prep_goal` = type), the card has a line under its name that
## says the goal (meta `prep_goal_line` = type; without one it says how to pick one, meta `prep_goal_none`),
## and the goal set's row has a gold wash, a star for its number and a "GOAL" tag where there is room (meta
## `prep_goal_set` = "i:j"). Removing the goal set or another way drops the goal; "+ Set" never copies the
## mark. Save stores it (`_to_store`). Nothing moves under the finger: the goal line is always there, and a
## record key keeps its words and its width whether picked or not (only its face and icon change). The WAY
## chips of a card keep their order when another way is picked (`_ways` kept on the entry).
##
## A NEW LIFT TYPED IN (2026-11-28, the user: "Can't add a lift from prep session. I can choose previous lifts but
## when I type in a new lift there's no way to actually add it"): the search box has an Add key beside it (meta
## `prep_add_typed`; Done / return on the keyboard does the same), and a line under the results says what Add
## will put in (meta `prep_new` = the name: "New lift: tap Add. It is saved as March, variation Band."), filed the
## way the Log tab files a typed name (Prep.typed_lift). A lift already in the prep is not added twice. An added
## lift goes in above the add card, and the sheet scrolls by as much (`_keep_add`), so the box and its Add key stay
## under the finger, the phone's keyboard up or not (the room it made stays: Sheet.kb_room); the line under
## the box then says "Added March (Band) above." (meta `prep_added`). Taps on the add card are ignored for QUIET_MS
## after one (the chip tapped is gone and another slid into its place).

const MAX_WAYS = 8
const QUIET_MS = 350

static var _date: String = ""
## [{name, sets: [{reps: int, w: float (the player's unit; 0 = none)[, band][, holdSec][, goal: true]}], ss: int,
## goal: {} or the goal (Prep.clean_goal)[, _ways: the WAY chips][, _pre: the last set before the goal was picked]}]
static var _lifts: Array = []
static var _kind: String = ""
static var _label: String = ""
static var _query: String = ""
static var _sheet = null
static var _results = null
static var _add_key = null
static var _new_note = null
static var _add_box = null
static var _own: Array = []
static var _quiet_until: int = 0
## The lift added last from the add card (said under it: it went in above, maybe out of sight).
static var _just_added: String = ""
static var _hist: Dictionary = {}
static var _dirty: bool = false
## The lifts the game suggested when the sheet opened on a day not prepped yet (2026-12-15): one taken out before
## Save counts against it (App.note_prep_drop), and one taken out often is no longer suggested.
static var _guessed: Array = []


## The day's plan: today's (App.plan) or one of the look-ahead (App.ahead); null when the day is not in them.
static func plan_on(date: String):
	if date == App.today:
		return App.plan()
	for a in App.ahead():
		if str(a.date) == date:
			return a.plan
	return null


static func open(date: String) -> void:
	Sfx.tap()
	_date = date
	_query = ""
	_just_added = ""
	_dirty = false
	var wu = App.weight_unit()
	var plan = plan_on(date)
	_kind = str(plan.get("kind", "")) if plan != null else ""
	_label = str(plan.get("label", "")) if plan != null else ""
	var src = Prep.lifts_of(Prep.of(App.settings(), date))
	_guessed = []
	if src.is_empty() and plan != null:
		src = Prep.from_plan(plan.get("lifts", []), Missions._step_kg(wu))
		# (what the game suggested: a lift taken out of it before Save is remembered, PrepGuess)
		_guessed = src.map(func(x): return str(x.name))
	_lifts = []
	for x in src:
		_lifts.append(_to_edit(x, wu))
	_hist = LiftLibrary.stats(App.sessions().filter(func(s): return str(s.get("date", "")) < date))
	_own = App.lift_names()
	_sheet = Kit.sheet("Prep · %s" % _day_words(date))
	_sheet.set_meta("prep_sheet", date)
	_fill()
	_sheet.open()


## "Saturday, Nov 28 (today)": the sheet's head says when it is today's (or tomorrow's) prep.
static func _day_words(date: String) -> String:
	var words = Dates.format_date(date, {"weekday": "long", "month": "short", "day": "numeric"})
	if date == App.today:
		return words + " (today)"
	if date == Dates.add_days(App.today, 1):
		return words + " (tomorrow)"
	return words


static func _to_edit(x: Dictionary, wu: String) -> Dictionary:
	var goal = Prep.goal_of(x).duplicate(true)
	var sets = []
	for one in x.get("sets", []):
		var s = _set_to_edit(one, wu)
		if goal.is_empty():
			# (a set mark with no goal on the lift, as a plan's aim can carry, is no goal)
			s.erase("goal")
		sets.append(s)
	var out = {"name": str(x.name), "sets": sets, "ss": int(x.get("ss", 0)), "goal": goal, "from": str(x.get("from", ""))}
	if x.get("idea") is Dictionary:
		out["idea"] = (x.idea as Dictionary).duplicate()
	return out


static func _set_to_edit(one: Dictionary, wu: String) -> Dictionary:
	var s = {"reps": int(one.get("reps", 0)), "w": snappedf(Fmt.kg_to_unit(float(one.get("weightKg", 0.0)), wu), 0.01)}
	if str(one.get("band", "")) != "":
		s["band"] = str(one.band)
	if int(one.get("holdSec", 0)) > 0:
		s["holdSec"] = int(one.holdSec)
	if bool(one.get("goal", false)):
		s["goal"] = true
	return s


static func _set_to_store(s: Dictionary, wu: String) -> Dictionary:
	var one = {"reps": int(s.reps), "weightKg": Fmt.unit_to_kg(float(s.w), wu) if float(s.w) > 0.0 else 0.0}
	if s.has("band"):
		one["band"] = s.band
	if s.has("holdSec"):
		one["holdSec"] = s.holdSec
	if bool(s.get("goal", false)):
		one["goal"] = true
	return one


static func _to_store(wu: String) -> Array:
	var out = []
	for x in _lifts:
		var sets = []
		for s in x.sets:
			sets.append(_set_to_store(s, wu))
		var entry = {"name": x.name, "sets": sets, "ss": int(x.ss)}
		# (a lift swapped in on the Today card keeps the one it stands in for, while it is still that lift)
		if str(x.get("from", "")) != "":
			entry["from"] = str(x.from)
		var g = x.get("goal", {})
		if g is Dictionary and not (g as Dictionary).is_empty():
			entry["goal"] = g
		out.append(entry)
	return out


## The goal of an edited lift ({} when none).
static func _goal(x: Dictionary) -> Dictionary:
	var g = x.get("goal", {})
	return g if g is Dictionary else {}


## The set that carries the goal (-1: none; a day's total marks no set).
static func _goal_index(x: Dictionary) -> int:
	for j in range(x.sets.size()):
		if bool(x.sets[j].get("goal", false)):
			return j
	return -1


## The lift loses its goal (its set marks too); the goal set keeps its numbers.
static func _drop_goal(x: Dictionary) -> void:
	x["goal"] = {}
	x.erase("_pre")
	for s in x.sets:
		s.erase("goal")


static func _fmt_w() -> Callable:
	var wu = App.weight_unit()
	return func(kg): return Fmt.fmt_weight(float(kg), wu)


# ---------------------------------------------------------------------------
# The sheet
# ---------------------------------------------------------------------------

static func _fill() -> void:
	var sh = _sheet
	if sh == null or not is_instance_valid(sh):
		return
	if sh.box.is_inside_tree():
		sh.box.custom_minimum_size.y = maxf(sh.box.custom_minimum_size.y, sh.box.size.y)
	for ch in sh.box.get_children():
		sh.box.remove_child(ch)
		ch.queue_free()
	var head = Kit.hbox(8)
	var intro = Kit.para(("Pick how you'll do each lift with what you'll have, its sets, and what to superset. Tap a record to beat to make it the lift's goal: the last set goes for it, the ones before work up to it. This becomes the day's plan; you can still change anything when you log it." if Slim.GOALS
		else "Pick each lift's way on its dial (variation, equipment, brand), its sets, and what to superset. This becomes the day's plan; you can still change anything when you log it. A lift you take out of the suggestion twice stops being suggested."), 12, Pal.MUTED)
	intro.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(intro)
	if _label != "":
		head.add_child(Kit.vcenter(Kit.tag(_label, Pal.LIFT, true, 12)))
	sh.box.add_child(head)
	# Where the day is trained (Gyms, 2026-11-30): its lifts and their ways are what that gym has.
	var gp = GymsView.picker(_date, PrepView._on_gym)
	if gp != null:
		sh.box.add_child(gp)
	var labels = _group_labels()
	for i in range(_lifts.size()):
		if i > 0 and _linked(i - 1):
			var ln = Kit.hbox(6)
			ln.add_child(Kit.vcenter(Icons.rect("repeat", 16, Pal.SECOND)))
			ln.add_child(Kit.vcenter(Kit.label("SUPERSET %s: done in turn" % str(labels[i]).substr(0, 1), 11, Pal.SECOND, true)))
			ln.set_meta("prep_superset_line", i - 1)
			sh.box.add_child(ln)
		sh.box.add_child(_lift_card(i, str(labels[i])))
	if _lifts.is_empty():
		sh.box.add_child(Kit.para("No lifts yet. Add the ones you'll do below.", 13, Pal.MUTED))
	sh.box.add_child(_add_card())
	var keys = Kit.hbox(8)
	var save = Kit.button("Save prep", "primary", _save, "lg", "check")
	save.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save.set_meta("prep_save", true)
	keys.add_child(save)
	if Prep.of(App.settings(), _date) != null:
		var clear = Kit.button("Use the game's plan", "ghost", _clear, "lg")
		clear.set_meta("prep_clear", true)
		keys.add_child(clear)
	sh.box.add_child(keys)


## "A1", "A2", "B1"... for lifts done in turn (next to each other with the same group), "" for the others.
static func _group_labels() -> Array:
	var out = []
	var letter = -1
	var n = 0
	for i in range(_lifts.size()):
		var linked_prev = i > 0 and _linked(i - 1)
		var linked_next = _linked(i)
		if linked_prev:
			n += 1
			out.append("%s%d" % [char(65 + letter), n])
		elif linked_next:
			letter += 1
			n = 1
			out.append("%s%d" % [char(65 + letter), n])
		else:
			out.append("")
	return out


static func _linked(i: int) -> bool:
	return i >= 0 and i + 1 < _lifts.size() and int(_lifts[i].ss) > 0 and int(_lifts[i].ss) == int(_lifts[i + 1].ss)


static func _lift_card(i: int, glabel: String) -> Control:
	var x = _lifts[i]
	var wu = App.weight_unit()
	var fmt_w = _fmt_w()
	var sp = LiftNames.split(str(x.name))
	var part = Missions.part_of(str(x.name))
	var c = Kit.card(6, Callable(), 10)
	c.accent(JourneyLifts.part_color(part) if part != "" else Pal.LIFT)
	c.set_meta("prep_lift", str(x.name))
	# The movement, its way as a tag, the superset label; up, down, remove.
	var head = Kit.hbox(6)
	if glabel != "":
		head.add_child(Kit.vcenter(Kit.tag(glabel, Pal.SECOND, true, 11)))
	var nm = Kit.squeeze(6)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.add_child(Kit.soft_name(str(sp.move), 17, null, true, 220.0))
	if str(sp.variation) != "":
		nm.add_child(SessionView.variation_tag(str(sp.variation), 11, true, str(sp.move)))
	head.add_child(nm)
	var up = Kit.icon_button("arrow_up", PrepView._move.bind(i, -1), "Move %s up" % str(x.name), 30)
	up.disabled = i == 0
	up.set_meta("prep_move", "%s:-1" % str(x.name))
	head.add_child(Kit.vcenter(up))
	var down = Kit.icon_button("arrow_down", PrepView._move.bind(i, 1), "Move %s down" % str(x.name), 30)
	down.disabled = i == _lifts.size() - 1
	down.set_meta("prep_move", "%s:1" % str(x.name))
	head.add_child(Kit.vcenter(down))
	head.add_child(Kit.vcenter(LogWidgets.quiet_icon("close", PrepView._remove.bind(i), "Take %s out" % str(x.name), 28)))
	c.add(head)
	# Last time and the best, that way; the records to beat that way (Challenges: the day's, as the Hero tab's
	# CHALLENGES have them for today), the goal first when it is no longer among them (as Missions.daily does).
	var st = _hist.get(Xp.normalize_exercise(str(x.name)))
	var done_before = st != null and not (st.history as Array).is_empty()
	var recs = []
	# (Slim, 2026-12-15: no records to beat and no goals in the prep)
	if done_before and Slim.GOALS:
		recs = App.challenge_options(str(x.name)) if _date == App.today else Challenges.options(str(x.name), st.history, _date, App.lift_step_kg(str(x.name)), fmt_w)
	var goal = _goal(x) if Slim.GOALS else {}
	if not goal.is_empty() and not recs.any(func(o): return Challenges.same_option(o, goal)):
		var g = goal.duplicate()
		if not g.has("chip"):
			g["chip"] = str(g.get("words", ""))
		recs = ([g] + recs).slice(0, Challenges.MAX_OPTIONS)
	# ## The goal, right under the name: always there (a line of one height), so picking a record moves nothing.
	# (Slim, 2026-12-15: no goals, so only a lift new to the player gets a line here)
	if Slim.GOALS or not done_before:
		c.add(_goal_line(x, not recs.is_empty(), done_before))
	# The way to do it: variation and equipment. (The chips keep their order when another is picked.)
	var ways = x.get("_ways", [])
	if not (ways is Array and (ways as Array).any(func(w): return Xp.normalize_exercise(str(w)) == Xp.normalize_exercise(str(x.name)))):
		ways = _ways(str(x.name))
		x["_ways"] = ways
	# (2026-11-29) and the Swap key: anything else in its place (SwapView), at the end of the ways' line.
	var swap = Kit.button("Swap", "secondary", PrepView._open_swap.bind(i), "sm", "repeat")
	swap.tooltip_text = "Swap %s for another lift: other equipment, the same muscle, or any lift" % str(x.name)
	swap.set_meta("prep_swap", str(x.name))
	# (2026-12-15) How it is done: one key that says it ("Bayesian · LF cable") and opens the three dials
	# (LiftDial: variation, equipment, brand), then Swap. It was a row of chips, a key for every way.
	var wr = Kit.hbox(6)
	var said = LiftSpec.said(str(x.name))
	var wk = Kit.button("%s ▾" % (said if said != "" else "Pick the way"), "secondary", PrepView._open_dial.bind(i), "sm")
	wk.tooltip_text = "%s: pick the variation, equipment and brand" % str(sp.move)
	wk.set_meta("prep_dial", str(x.name))
	wk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wk.clip_text = true
	wr.add_child(wk)
	wr.add_child(swap)
	c.add(wr)
	# (another way to try, when it has been the same way every time lately: PrepGuess; a tap makes it the way)
	var idea = x.get("idea")
	if idea is Dictionary and Xp.normalize_exercise(str(idea.get("name", ""))) != Xp.normalize_exercise(str(x.name)):
		var il = Kit.link("Idea: try %s ▸" % LiftSpec.said(str(idea.name)) if LiftSpec.said(str(idea.name)) != "" else "Idea: try %s ▸" % str(idea.name), PrepView._take_idea.bind(i), 12, Pal.SECOND)
		il.tooltip_text = "%s. Tap to do %s this time" % [str(idea.get("why", "")), str(idea.name)]
		il.set_meta("prep_idea", str(idea.name))
		il.alignment = HORIZONTAL_ALIGNMENT_LEFT
		c.add(il)
	# Last time and the best, that way. (Never done: the goal line says "new to you".)
	if done_before:
		var info = "LAST %s: %s" % [Dates.format_date(str(st.history[0].date), {"month": "short", "day": "numeric"}).to_upper(), LiftHistory.describe_sets(st.history[0].sets, fmt_w)]
		var best = 0.0
		for h in st.history:
			for one in LiftTrend.real_sets(h.get("sets", [])):
				best = maxf(best, float(one.get("weightKg", 0)))
		if best > 0.0:
			info += " · BEST %s" % Fmt.fmt_weight(best, wu)
		var il = Kit.clip(info, 11, Pal.MUTED, true)
		il.set_meta("prep_last", info)
		c.add(il)
	# ## The records to beat that way: a tap makes one the lift's GOAL (the last set becomes it), a tap on the goal
	# takes it off. A key has the same words and width either way; the goal's is gold, with a star and a twinkle.
	if not recs.is_empty():
		var rr = Kit.flow(5)
		var rcap = Kit.label("RECORDS TO BEAT", 9, Pal.ACCENT, true)
		rcap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		rr.add_child(rcap)
		for o in recs:
			var picked = not goal.is_empty() and Challenges.same_option(goal, o)
			var lk = ChallengeView.look(str(o.type))
			var rk = LogWidgets.mini_chip(ChallengeView.chip_text(o), picked, Callable(), Pal.ACCENT if picked else lk[1], 7)
			rk.icon = Icons.tex("star", Pal.CREAM) if picked else Icons.tex(str(lk[0]), lk[1])
			rk.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			if picked:
				rk.tooltip_text = "%s: your goal, %s (%s). Tap again to take it off." % [str(x.name), str(o.get("words", "")), str(o.get("title", ""))]
				rk.set_meta("prep_goal", str(o.type))
				Fx.twinkle(rk, Pal.CREAM, 3)
			else:
				rk.tooltip_text = "%s: %s, %s (%s). Tap to make it the goal: the last set goes for it." % [str(x.name), str(o.get("title", "")), str(o.get("words", "")), str(o.get("sub", ""))]
			rk.set_meta("prep_record", str(o.type))
			rk.pressed.connect(PrepView._tap_record.bind(rk, i, o))
			rr.add_child(rk)
		c.add(rr)
	# The sets to aim for.
	for j in range(x.sets.size()):
		c.add(_set_row(i, j))
	var foot = Kit.hbox(6)
	var add = LogWidgets.mini_chip("+ Set", true, PrepView._add_set.bind(i), Pal.LIFT)
	add.tooltip_text = "%s: one more set (a copy of the last)" % str(x.name)
	add.set_meta("prep_add_set", str(x.name))
	foot.add_child(add)
	if i < _lifts.size() - 1:
		var linked = _linked(i)
		var ss = LogWidgets.mini_chip("Superset with next", linked, PrepView._toggle_superset.bind(i), Pal.SECOND)
		ss.tooltip_text = "%s and the lift under it done in turn" % str(x.name)
		ss.set_meta("prep_ss", linked)
		foot.add_child(ss)
	c.add(foot)
	return c


static func _set_row(i: int, j: int) -> Control:
	var x = _lifts[i]
	var s = x.sets[j]
	var wu = App.weight_unit()
	var is_goal = bool(s.get("goal", false))
	var row = Kit.hbox(4)
	if is_goal:
		# ## The goal set: a star where its number was (the same width, so nothing in the row moves).
		var star = Icons.rect("star", 16)
		star.custom_minimum_size = Vector2(16, 16)
		row.add_child(star)
	else:
		var n = Kit.label("%d" % (j + 1), 13, Pal.MUTED, true)
		n.custom_minimum_size = Vector2(16, 0)
		n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(n)
	var rs = Kit.stepper(str(int(s.reps)), 1.0, PrepView._on_reps.bind(i, j), {"min": 0, "width": 34, "compact": true, "placeholder": "–"})
	rs.tooltip_text = "%s: reps of set %d" % [str(x.name), j + 1]
	rs.set_meta("prep_reps", "%d:%d" % [i, j])
	row.add_child(rs)
	if s.has("holdSec"):
		row.add_child(Kit.vcenter(Kit.label("× %d s" % int(s.holdSec), 12, Pal.MUTED, true)))
	elif s.has("band"):
		row.add_child(Kit.vcenter(Kit.label("× %s" % Bands.words(str(s.band)), 12, Pal.MUTED, true)))
	else:
		row.add_child(Kit.vcenter(Kit.label("×", 13, Pal.MUTED)))
		var ws = Kit.stepper(LogWidgets.trim_num(float(s.w)) if float(s.w) > 0.0 else "", float(App.lift_step(str(x.name)).step), PrepView._on_weight.bind(i, j), {"min": 0, "width": 54, "compact": true, "snap": true, "placeholder": wu})
		ws.tooltip_text = "%s: weight of set %d" % [str(x.name), j + 1]
		ws.set_meta("prep_weight", "%d:%d" % [i, j])
		row.add_child(ws)
		row.add_child(Kit.vcenter(Kit.label(wu, 11, Pal.MUTED)))
	var gap = Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(gap)
	if is_goal:
		# The "GOAL" tag lives in the room the row has left (it asks for none, and hides when there is too
		# little, at finger sizes): the row never gets wider than the card.
		var tag = Kit.tag("GOAL", Pal.ACCENT, true, 10)
		tag.visible = false
		tag.set_meta("prep_goal_tag", true)
		gap.clip_contents = true
		gap.add_child(tag)
		gap.resized.connect(PrepView._place_tag.bind(gap, tag))
	row.add_child(LogWidgets.quiet_icon("close", PrepView._remove_set.bind(i, j), "%s: take set %d out" % [str(x.name), j + 1], 26))
	# Every row sits on a wash with no margins (clear unless it is the goal set's), so the goal set's row is
	# exactly as big as the others: gold, twinkling.
	var bg = PanelContainer.new()
	bg.mouse_filter = Control.MOUSE_FILTER_PASS
	var sb = StyleBoxFlat.new()
	sb.bg_color = Pal.with_alpha(Pal.ACCENT, 0.3) if is_goal else Color(0, 0, 0, 0)
	sb.anti_aliasing = false
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		sb.set_content_margin(side, 0)
	if is_goal:
		# (drawn a little past the row, which takes no room)
		sb.expand_margin_left = 4
		sb.expand_margin_right = 4
		sb.expand_margin_top = 2
		sb.expand_margin_bottom = 2
	bg.add_theme_stylebox_override("panel", sb)
	bg.add_child(row)
	if is_goal:
		bg.set_meta("prep_goal_set", "%d:%d" % [i, j])
		bg.tooltip_text = "%s: set %d goes for the goal" % [str(x.name), j + 1]
		Fx.twinkle(bg, Pal.ACCENT, 3)
	return bg


## The "GOAL" tag of the goal set, just after the weight, shown only when the row has room for it.
static func _place_tag(gap: Control, tag: Control) -> void:
	if not is_instance_valid(gap) or not is_instance_valid(tag):
		return
	var m = tag.get_combined_minimum_size()
	tag.size = m
	tag.position = Vector2(4, floorf((gap.size.y - m.y) / 2.0))
	tag.visible = gap.size.x >= m.x + 6.0


## The line under a lift's name: its goal (a gold tag and the record), else how to pick one (or that the
## lift is new to the player). Always one line of the same height.
static func _goal_line(x: Dictionary, has_recs: bool, done_before: bool) -> Control:
	var line = Kit.hbox(6)
	line.custom_minimum_size = Vector2(0, 24)
	var g = _goal(x)
	if not g.is_empty():
		line.add_child(Kit.icon_chip("star", "GOAL", Pal.ACCENT))
		var words = str(g.get("words", ""))
		if str(g.get("title", "")) != "":
			words = "%s · %s" % [str(g.title), words]
		var w = Kit.clip(words, 12, Pal.ACCENT, true)
		w.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		line.add_child(w)
		line.set_meta("prep_goal_line", str(g.get("type", "")))
		line.tooltip_text = "%s: the goal. The last set goes for it; you can still change it when you log it." % str(x.name)
		line.mouse_filter = Control.MOUSE_FILTER_PASS
		return line
	var text = "No goal yet: tap a record to beat below"
	if not done_before:
		text = "NEW TO YOU: find a weight for good, hard reps"
	elif not has_recs:
		text = "No record to beat this way yet"
	var l = Kit.clip(text, 11, Pal.MUTED, not done_before)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if not done_before:
		l.set_meta("prep_last", text)
	line.add_child(l)
	line.set_meta("prep_goal_none", true)
	return line


## Add a lift: the same muscles as the day (Prep.area_lifts) or, typed, a search of everything.
static func _add_card() -> Control:
	var c = Kit.card(6, Callable(), 10)
	c.set_meta("prep_add", true)
	_add_box = c
	var head = Kit.hbox(6)
	head.add_child(Kit.vcenter(Icons.rect("plus", 16)))
	head.add_child(Kit.vcenter(Kit.label("Add a lift", 14, Pal.TEXT, true)))
	c.add(head)
	var row = Kit.hbox(6)
	var search = Kit.input(_query, "Search or type a new lift")
	search.set_meta(LogWidgets.FKEY, "prep_search")
	search.set_meta("type_top", true)
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search.custom_minimum_size = Vector2(48, LogWidgets.ROW_H)
	LogWidgets._slim_edit(search, 10)
	search.text_changed.connect(PrepView._on_query)
	search.text_submitted.connect(PrepView._on_submit)
	row.add_child(search)
	# (the same words in every state: only switched off while nothing is typed)
	var add = Kit.button("Add", "good", PrepView._add_typed, "sm", "plus")
	add.custom_minimum_size.y = LogWidgets.ROW_H
	add.tooltip_text = "Add the lift typed in"
	add.set_meta("prep_add_typed", true)
	add.disabled = Xp.normalize_exercise(_query) == ""
	_add_key = add
	row.add_child(add)
	c.add(row)
	_results = Kit.flow(5)
	c.add(_results)
	_new_note = Kit.para("", 11, Pal.MUTED)
	_new_note.visible = false
	c.add(_new_note)
	_fill_results()
	return c


static func _fill_results() -> void:
	if _results == null or not is_instance_valid(_results):
		return
	Kit.clear(_results)
	var taken = _lifts.map(func(x): return str(x.name))
	var names = []
	var cap = ""
	if is_instance_valid(_add_key):
		_add_key.disabled = Xp.normalize_exercise(_query) == ""
	if Xp.normalize_exercise(_query) != "":
		var mine = _hist.values().map(func(st): return str(st.name))
		for nm in LiftLibrary.search(_query, mine, 10):
			if not taken.any(func(t): return Xp.normalize_exercise(str(t)) == Xp.normalize_exercise(nm)):
				names.append({"name": nm, "own": _hist.has(Xp.normalize_exercise(nm))})
	else:
		# The lifts of this kind of day the player does, most done first (PrepGuess.usual, 2026-12-16), then the same
		# muscles.
		var usual = App.usual_lifts(_date, taken, 8)
		if not usual.is_empty():
			var ul = Kit.label(("YOUR %s LIFTS" % App.kind_name_on(_date)).to_upper(), 9, Pal.MUTED, true)
			ul.set_meta("prep_usual", usual.size())
			_results.add_child(ul)
			for un in usual:
				var sp0 = LiftNames.split(str(un))
				var k0 = LogWidgets.mini_chip(str(sp0.move) + ("  " + str(sp0.variation) if str(sp0.variation) != "" else ""), false, PrepView._add_lift.bind(str(un)), Pal.LIFT, 8)
				k0.tooltip_text = "Add %s" % str(un)
				k0.set_meta("prep_suggest", str(un))
				k0.set_meta("prep_usual_lift", str(un))
				_results.add_child(k0)
		var parts = Prep.area_parts(taken, _kind)
		names = Prep.area_lifts(parts, App.sessions(), taken + usual, App.pt(), 8 if usual.is_empty() else 6)
		if not parts.is_empty():
			cap = "SAME MUSCLES: " + ", ".join(PackedStringArray(parts.map(func(p): return LiftLibrary.part_name(str(p)).to_lower())))
	if cap != "":
		var cl = Kit.label(cap, 9, Pal.MUTED, true)
		cl.set_meta("prep_area", cap)
		_results.add_child(cl)
	for e in names:
		var sp = LiftNames.split(str(e.name))
		var text = str(sp.move) + ("  " + str(sp.variation) if str(sp.variation) != "" else "")
		var k = LogWidgets.mini_chip(text, false, PrepView._add_lift.bind(str(e.name)), Pal.LIFT if bool(e.get("own", false)) else Pal.SECOND, 8)
		k.tooltip_text = "Add %s" % str(e.name)
		k.set_meta("prep_suggest", str(e.name))
		_results.add_child(k)
	_fill_new_note(names, taken)


## The line under the results: what Add will put in for the words typed, when it is not one of the keys above it.
static func _fill_new_note(names: Array, taken: Array) -> void:
	if _new_note == null or not is_instance_valid(_new_note):
		return
	var said = ""
	var r = Prep.typed_lift(_query, _own)
	var nm = str(r.name)
	if nm == "" and _just_added != "":
		var sp = LiftNames.split(_just_added)
		said = "Added %s above.%s" % [str(sp.move) + (" (%s)" % str(sp.variation) if str(sp.variation) != "" else ""), " Type another, or Save prep."]
		_new_note.text = said
		_new_note.visible = true
		_new_note.set_meta("prep_new", "")
		_new_note.set_meta("prep_added", _just_added)
		return
	_new_note.set_meta("prep_added", "")
	if nm != "":
		var k = Xp.normalize_exercise(nm)
		if taken.any(func(t): return Xp.normalize_exercise(str(t)) == k):
			said = "%s is in this prep already." % nm
		elif not names.any(func(e): return Xp.normalize_exercise(str(e.name)) == k):
			var words = LogLiftEditor.filed_words(r)
			if bool(r.known):
				said = "Add puts in your %s." % nm
			elif names.is_empty():
				var tip = LogLiftEditor.filed_tip(r)
				said = "New lift: tap Add. It is saved as %s.%s" % [words, (" %s." % tip) if tip != "" else ""]
			else:
				said = "Not one of these? Add puts it in as a new lift: %s." % words
	_new_note.text = said
	_new_note.visible = said != ""
	_new_note.set_meta("prep_new", nm if said != "" else "")


## The ways to do a lift: itself, the player's other variations of it, other places and gear, the family's
## stand-ins (Missions.options_for), then the library's other variations of the movement.
## A gym picked for the day (GymsView.picker): every lift that is not there as it is becomes its way at that gym (a
## cable or machine written as that gym's; one the gym does not have, the first of its ways that is there and done
## before, else the first there).
static func _on_gym(id: String) -> void:
	var gym = App.day_gym(_date) if id != "" else null
	# (the ways each card offers are worked out again for the gym)
	for x in _lifts:
		x.erase("_ways")
	if gym != null:
		var moved = 0
		for i in range(_lifts.size()):
			var nm = str(_lifts[i].name)
			var to = Gyms.here(nm, gym)
			if to == "":
				to = Gyms.plain_here(nm, gym)
			if to == "":
				var ways = _ways(nm).slice(1)
				for w in ways:
					if _hist.has(Xp.normalize_exercise(str(w))):
						to = str(w)
						break
				if to == "" and not ways.is_empty():
					to = str(ways[0])
			if to != "" and Xp.normalize_exercise(to) != Xp.normalize_exercise(nm):
				_set_way(i, to)
				_lifts[i].erase("_ways")
				moved += 1
		if moved > 0:
			App.toast("At %s: %d lift%s changed to what is there" % [str(gym.name), moved, "" if moved == 1 else "s"], "good", "check")
	_changed()


static func _ways(lift_name: String) -> Array:
	var out = [lift_name]
	var seen = {Xp.normalize_exercise(lift_name): true}
	for o in Missions.options_for({"name": lift_name}, _hist, [], App.pt()):
		var k = Xp.normalize_exercise(str(o.name))
		if not seen.has(k) and out.size() < MAX_WAYS:
			seen[k] = true
			out.append(str(o.name))
	var e = LiftNames.movement(Missions.move_of(lift_name))
	if e != null:
		var vars = ([""] if str(e.get("usual", "")) == "" else [str(e.usual)]) + Array(e.get("vars", []))
		for v in vars:
			var nm = LiftNames.join(str(e.name), str(v))
			var k2 = Xp.normalize_exercise(nm)
			if not seen.has(k2) and out.size() < MAX_WAYS:
				seen[k2] = true
				out.append(nm)
	# With a gym for the day (Gyms): the ways there, each written as done at that gym (the lift itself stays first).
	var gym = App.day_gym(_date)
	if gym != null:
		var fit = [lift_name]
		var keys = [Xp.normalize_exercise(lift_name)]
		var pool = out.slice(1)
		if Gyms.here(lift_name, gym) == "":
			pool.push_front(Gyms.plain_here(lift_name, gym))
		for w in pool:
			if str(w) == "":
				continue
			var w2 = Gyms.here(str(w), gym)
			if w2 != "" and not keys.has(Xp.normalize_exercise(w2)):
				keys.append(Xp.normalize_exercise(w2))
				fit.append(w2)
		out = fit
	return out


## A way said short beside its movement: its variation ("Dumbbell"), "Plain", or another movement's name.
static func _way_word(way: String, main_move: String) -> String:
	var sp = LiftNames.split(way)
	if str(sp.move) == main_move or Missions.move_of(way) == Missions.move_of(main_move):
		return str(sp.variation) if str(sp.variation) != "" else "Plain"
	return Missions.short_name(way)


# ---------------------------------------------------------------------------
# Changes
# ---------------------------------------------------------------------------

static func _changed(rebuild: bool = true) -> void:
	_dirty = true
	if rebuild:
		_fill()


## (The goal set keeps its mark when its numbers are changed: the player may aim a little off the record.
## Once changed, taking the goal off leaves that set as it is.)
static func _on_reps(text: String, i: int, j: int) -> void:
	if i < _lifts.size() and j < _lifts[i].sets.size():
		_lifts[i].sets[j].reps = int(LogWidgets.num(text))
		if bool(_lifts[i].sets[j].get("goal", false)):
			_lifts[i].erase("_pre")
		_dirty = true


static func _on_weight(text: String, i: int, j: int) -> void:
	if i < _lifts.size() and j < _lifts[i].sets.size():
		_lifts[i].sets[j].w = LogWidgets.num(text)
		if bool(_lifts[i].sets[j].get("goal", false)):
			_lifts[i].erase("_pre")
		_dirty = true


static func _add_set(i: int) -> void:
	Sfx.pop()
	var sets = _lifts[i].sets
	var copy = sets[sets.size() - 1].duplicate() if not sets.is_empty() else {"reps": Prep.START_REPS, "w": 0.0}
	# (a copy of the goal set is a plain set: one set goes for the goal)
	copy.erase("goal")
	sets.append(copy)
	# (the "+ Set" key stays under the finger: tapped again, it adds another)
	_change_holding("prep_add_set", str(_lifts[i].name))


## Taking the goal set out takes the goal off with it.
static func _remove_set(i: int, j: int) -> void:
	if _busy():
		return
	Sfx.unpop()
	var x = _lifts[i]
	var was_goal = bool(x.sets[j].get("goal", false))
	x.sets.remove_at(j)
	if was_goal:
		_drop_goal(x)
		App.toast("%s: the goal went with its set" % Missions.short_name(str(x.name)), "info", "close")
	# (the rows under it move up: a second tap at once would take the next set out)
	_quiet_until = Time.get_ticks_msec() + QUIET_MS
	_change_holding("prep_add_set", str(x.name))


static func _move(i: int, d: int) -> void:
	var k = i + d
	if k < 0 or k >= _lifts.size():
		return
	Sfx.tick()
	var a = _lifts[i]
	_lifts[i] = _lifts[k]
	_lifts[k] = a
	# (the card goes with the finger: its key is under it again, and a second tap moves it on)
	_change_holding("prep_move", "%s:%d" % [str(a.name), d])


static func _remove(i: int) -> void:
	if _busy():
		return
	Sfx.unpop()
	_lifts.remove_at(i)
	# (the next card comes up into its place: a second tap at once would take that one out too)
	_quiet_until = Time.get_ticks_msec() + QUIET_MS
	_changed()


static func _busy() -> bool:
	return Time.get_ticks_msec() < _quiet_until


## The sheet drawn again with the key that has `meta` = `value` kept where it was on the screen (2026-11-28: "+ Set"
## tapped twice in a full prep sheet put the second tap on the new set's minus key): the sheet scrolls by as much as
## the key moved. A sheet that is not full grows upward, so what is under an added row stays put by itself.
static func _change_holding(meta: String, value: String) -> void:
	var before = null
	var key = _find(meta, value)
	if key != null:
		before = key.global_position.y
	_changed()
	if before != null and _sheet != null and is_instance_valid(_sheet):
		_keep_key(_sheet, meta, value, float(before))


static func _find(meta: String, value: String):
	if _sheet == null or not is_instance_valid(_sheet):
		return null
	for n in _sheet.box.find_children("*", "Control", true, false):
		if n.has_meta(meta) and str(n.get_meta(meta)) == value and not n.is_queued_for_deletion() and n.is_inside_tree():
			return n
	return null


static func _keep_key(sh, meta: String, value: String, before: float) -> void:
	await sh.get_tree().process_frame
	await sh.get_tree().process_frame
	if not is_instance_valid(sh) or sh._closing:
		return
	var key = _find(meta, value)
	if key == null:
		return
	var moved = key.global_position.y - before
	if absf(moved) >= 1.0:
		sh._scroll.scroll_vertical += int(round(moved))


## Another way: the sets become that way's aim (its last time + a step), or a plain start when never done.
## A goal belongs to one way: it is dropped (the new way's records are there to pick from). The WAY chips stay
## in their order.
static func _set_way(i: int, way: String) -> void:
	if Xp.normalize_exercise(way) == Xp.normalize_exercise(str(_lifts[i].name)):
		return
	Sfx.tick()
	var had_goal = not _goal(_lifts[i]).is_empty()
	var st = _hist.get(Xp.normalize_exercise(way))
	var last = st.history[0].sets if (st != null and not (st.history as Array).is_empty()) else []
	var x = _to_edit({"name": way, "sets": Prep.aim_of(App.step_tagged(way, last, _date), App.lift_step_kg(way))}, App.weight_unit())
	x["ss"] = int(_lifts[i].ss)
	var was = str(_lifts[i].get("from", ""))
	if was != "" and Xp.normalize_exercise(was) != Xp.normalize_exercise(way):
		x["from"] = was
	if _lifts[i].get("_ways") is Array:
		x["_ways"] = _lifts[i]._ways
	_lifts[i] = x
	if had_goal:
		App.toast("The goal was for the other way: pick a record for %s" % Missions.short_name(way), "info", "star")
	_changed()


## The three dials for a lift of the prep (LiftDial): what is picked becomes its way.
static func _open_dial(i: int) -> void:
	if i < 0 or i >= _lifts.size():
		return
	LiftDial.open(str(_lifts[i].name), func(n): _set_way(i, n), {"gym": App.day_gym(_date), "word": "Use this"})


## The idea under a lift taken: its way for this prep.
static func _take_idea(i: int) -> void:
	if i < 0 or i >= _lifts.size() or not (_lifts[i].get("idea") is Dictionary):
		return
	var n = str(_lifts[i].idea.name)
	_set_way(i, n)
	_lifts[i].erase("idea")
	_changed()


## The Swap key of lift `i`: SwapView's lists for it; the lift picked takes its place in this prep.
static func _open_swap(i: int) -> void:
	if i < 0 or i >= _lifts.size():
		return
	var x = _lifts[i]
	SwapView.open_pick(str(x.name), str(x.get("from", "")), _lifts.map(func(l): return str(l.name)), PrepView._swap_to.bind(i), _date)


## Lift `i` swapped for `to` (another movement, or another way of it): its place and superset kept, its sets the
## aim after its last time, and the lift it stands in for remembered (`from`, as the Today card's swap keeps it).
static func _swap_to(to: String, i: int) -> void:
	if i < 0 or i >= _lifts.size() or Xp.normalize_exercise(to) == Xp.normalize_exercise(str(_lifts[i].name)):
		return
	var was = str(_lifts[i].get("from", ""))
	if was == "":
		was = str(_lifts[i].name)
	var had_goal = not _goal(_lifts[i]).is_empty()
	var st = _hist.get(Xp.normalize_exercise(to))
	var last = st.history[0].sets if (st != null and not (st.history as Array).is_empty()) else []
	var x = _to_edit({"name": to, "sets": Prep.aim_of(App.step_tagged(to, last, _date), App.lift_step_kg(to))}, App.weight_unit())
	x["ss"] = int(_lifts[i].ss)
	if Xp.normalize_exercise(was) != Xp.normalize_exercise(to):
		x["from"] = was
	_lifts[i] = x
	App.toast("Swapped for %s" % Missions.short_name(to), "good", "repeat")
	if had_goal:
		App.toast("The goal was for the lift before: pick a record for %s" % Missions.short_name(to), "info", "star")
	_changed()


## ## A record to beat, tapped: it becomes the lift's goal (the last set becomes the record, marked), or, when it
## is the goal already, the goal comes off (that set back to how it was before, unless it was changed since).
static func _tap_record(key: Control, i: int, o: Dictionary) -> void:
	if i < 0 or i >= _lifts.size():
		return
	var x = _lifts[i]
	var wu = App.weight_unit()
	var nm = Missions.short_name(str(x.name))
	var had = _goal(x)
	if not had.is_empty() and Challenges.same_option(had, o):
		Sfx.unpop()
		var gi = _goal_index(x)
		if gi >= 0 and x.get("_pre") is Dictionary:
			x.sets[gi] = (x._pre as Dictionary).duplicate()
		_drop_goal(x)
		App.toast("Goal taken off %s" % nm, "info", "close")
		_changed()
		return
	if had.is_empty():
		# (the last set as it is, to put back if this goal is taken off again)
		if not x.sets.is_empty():
			x["_pre"] = (x.sets[x.sets.size() - 1] as Dictionary).duplicate()
		else:
			x.erase("_pre")
	var stored = []
	for s in x.sets:
		stored.append(_set_to_store(s, wu))
	var sets = []
	for one in Prep.apply_goal(stored, o, App.lift_step_kg(str(x.name))):
		sets.append(_set_to_edit(one, wu))
	x["sets"] = sets
	x["goal"] = Prep.clean_goal(o)
	Sfx.pop()
	if key != null and is_instance_valid(key):
		Kit.burst(key, Pal.ACCENT, 14)
		Kit.floater(key, "GOAL", Pal.ACCENT)
	App.toast("Goal set: %s, %s. Save prep to keep it." % [nm, str(o.get("words", ""))], "good", "star")
	_changed()


static func _toggle_superset(i: int) -> void:
	Sfx.tick()
	if _linked(i):
		var g = int(_lifts[i].ss)
		_lifts[i + 1].ss = 0
		# (a lift left alone in its group is in none)
		if not (i > 0 and int(_lifts[i - 1].ss) == g):
			_lifts[i].ss = 0
	else:
		var g2 = int(_lifts[i].ss)
		if g2 <= 0:
			for x in _lifts:
				g2 = maxi(g2, int(x.ss))
			g2 += 1
		_lifts[i].ss = g2
		_lifts[i + 1].ss = g2
	_changed()


static func _on_query(text: String) -> void:
	_query = text
	_fill_results()


static func _on_submit(text: String) -> void:
	_query = text
	_add_typed()


## The Add key (or Done on the keyboard): the lift typed in, filed as the Log tab would file it.
static func _add_typed() -> void:
	var r = Prep.typed_lift(_query, _own)
	var nm = str(r.name)
	if nm == "":
		return
	var k = Xp.normalize_exercise(nm)
	if _lifts.any(func(x): return Xp.normalize_exercise(str(x.name)) == k):
		Sfx.error()
		App.toast("%s is in this prep already" % nm, "info", "info")
		return
	_add_lift(nm)


static func _add_lift(lift_name: String) -> void:
	if Time.get_ticks_msec() < _quiet_until:
		return
	Sfx.pop()
	var st = _hist.get(Xp.normalize_exercise(lift_name))
	var last = st.history[0].sets if (st != null and not (st.history as Array).is_empty()) else []
	_lifts.append(_to_edit({"name": lift_name, "sets": Prep.aim_of(App.step_tagged(lift_name, last, _date), App.lift_step_kg(lift_name))}, App.weight_unit()))
	_query = ""
	var before = _add_box.global_position.y if (_add_box != null and is_instance_valid(_add_box) and _add_box.is_inside_tree()) else null
	_just_added = lift_name
	_quiet_until = Time.get_ticks_msec() + QUIET_MS
	_changed()
	if before != null and _sheet != null and is_instance_valid(_sheet):
		_keep_add(_sheet, float(before))


## The lift goes in above the add card: once the sheet scrolls, scroll by as much, so the search box and its Add
## key stay where the finger is (the sheet grows upward until it is full, and then the card would move down).
static func _keep_add(sh, before: float) -> void:
	await sh.get_tree().process_frame
	await sh.get_tree().process_frame
	if not is_instance_valid(sh) or sh._closing or _add_box == null or not is_instance_valid(_add_box):
		return
	var moved = _add_box.global_position.y - before
	if absf(moved) >= 1.0:
		sh._scroll.scroll_vertical += int(round(moved))


static func _save() -> void:
	Sfx.claim()
	var kept = _lifts.map(func(x): return Xp.normalize_exercise(Missions.move_of(str(x.name))))
	for n in _guessed:
		if not kept.has(Xp.normalize_exercise(Missions.move_of(str(n)))):
			App.note_prep_drop(str(n), _date)
	_guessed = []
	App.set_prep(_date, _to_store(App.weight_unit()))
	_dirty = false
	var goals = _lifts.filter(func(x): return not (x.get("goal", {}) as Dictionary).is_empty()).size()
	var day = "Today" if _date == App.today else Dates.format_date(_date, {"weekday": "long"})
	App.toast("%s is prepped: %d lift%s%s" % [day, _lifts.size(), "" if _lifts.size() == 1 else "s", (", %d goal%s" % [goals, "" if goals == 1 else "s"]) if goals > 0 else ""], "good", "check")
	if _sheet != null and is_instance_valid(_sheet):
		_sheet.close()


static func _clear() -> void:
	Sfx.unpop()
	App.set_prep(_date, [])
	App.toast("Back to the game's plan for %s" % Dates.format_date(_date, {"weekday": "long"}), "info", "repeat")
	if _sheet != null and is_instance_valid(_sheet):
		_sheet.close()
