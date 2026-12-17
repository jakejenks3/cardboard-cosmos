class_name SwapView
extends RefCounted
## Swap a lift of today's plan (2026-11-29, the user: "For workouts I don't have equipment for, can we make a swap
## exercise option. That way on the today that it gets moved for something else instead of showing as not done at
## all. Sometimes I won't do something at all, but sometimes I do a similar thing given the equipment I have").
##
## The Today card's Swap key on a lift not done yet (meta `today_swap`) opens this sheet (meta `swap_lift_sheet` =
## the lift). Top to bottom:
##   - "Back to <the lift the day planned>" when the row was swapped already (meta `swap_back`);
##   - SAME LIFT, OTHER EQUIPMENT: the movement's other ways (LogLiftMenu.swap_ways: the player's variations,
##     other places and gear, the family's stand-ins, the library's variations);
##   - SAME MUSCLE: other movements for its body part (Prep.area_lifts: the player's own first, then staples);
##   - ANOTHER LIFT: a search of everything, or a name typed in (Prep.typed_lift, filed as the Log tab files it),
##     with a Use key (meta `swap_use`) and a line saying what it will be saved as (meta `swap_new`);
##   - NOT TODAY: "Skip it today" (meta `swap_skip`; not for the day's only lift): it leaves today's list, and a
##     line under the lifts puts it back (TodayView._skipped_row).
## A candidate is a row (meta `swap_to` = its name) with its last time or "new to you" and a Swap key; a tap on
## either swaps (App.swap_lift: the day's prep, the new lift in its place, remembering the one it stands in for).
## The row then IS that lift: its aim, its ways, its tick when it is logged; "Instead of <lift>" under its name.

static var _sheet = null
static var _lift: String = ""
static var _from: String = ""
static var _taken: Array = []
static var _query: String = ""
static var _results = null
static var _use_key = null
static var _note = null
static var _own: Array = []
static var _hist: Dictionary = {}
## What a pick does: empty = today's plan (App.swap_lift); else called with the lift picked (the prep sheet's
## Swap key, `open_pick`: the prep being edited changes, and is saved with Save prep).
static var _on_pick: Callable = Callable()
## The gym of the day being swapped for (Gyms), or null: its lists offer only what is there (GymKit, 2026-11-30).
static var _gym = null


## The Today card's Swap key: a lift of today's plan.
static func open(lift_name: String, from: String = "") -> void:
	_open(lift_name, from, App.plan().get("lifts", []).map(func(l): return str(l.name)), Callable(), App.today)


## The prep sheet's Swap key (2026-11-29, "Allow swap during prep area too, instead of having to go type it in"):
## the same lists for a lift of the prep being edited (`taken`: its lifts); a pick calls `on_pick` with the lift.
## No "Skip it today": the prep sheet takes a lift out with its own cross.
static func open_pick(lift_name: String, from: String, taken: Array, on_pick: Callable, date: String = "") -> void:
	_open(lift_name, from, taken, on_pick, date if date != "" else App.today)


## A lift as it is done at the day's gym, or "" when the gym does not have what it needs (no gym: the lift).
static func _here(n: String) -> String:
	return n if _gym == null else Gyms.here(n, _gym)


static func _open(lift_name: String, from: String, taken: Array, on_pick: Callable, date: String = "") -> void:
	Sfx.tap()
	_gym = App.day_gym(date if date != "" else App.today)
	_lift = lift_name
	_from = from
	_taken = taken.duplicate()
	_on_pick = on_pick
	_query = ""
	_own = App.lift_names()
	_hist = LiftLibrary.stats(App.sessions())
	_sheet = Kit.sheet("Swap " + Missions.short_name(lift_name))
	_sheet.set_meta("swap_lift_sheet", lift_name)
	var box = _sheet.box
	box.add_child(Kit.muted_para("No equipment for it today? Pick what you'll do instead: the row becomes it, and it ticks when you log it.", 13))
	if _gym != null:
		var gl = Kit.clip("At %s: only what %s has." % [str(_gym.name), str(_gym.name)], 12, Pal.LIFT, true)
		gl.set_meta("swap_gym", str(_gym.id))
		box.add_child(gl)
	if _from != "" and Xp.normalize_exercise(_from) != Xp.normalize_exercise(_lift):
		var back = Kit.button("Back to %s" % Missions.short_name(_from), "secondary", SwapView._swap.bind(_from), "md", "repeat")
		back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		back.set_meta("swap_back", _from)
		box.add_child(back)
	var shown = []
	# The usual picks first (App.note_swap): what this lift was swapped for before, the most first, if the gym has it.
	var usual = []
	for u in App.usual_swaps(_lift):
		var un = _here(str(u[0]))
		if un != "" and usual.size() < 3 and not usual.has(un) and not _taken.has(un) and Xp.normalize_exercise(un) != Xp.normalize_exercise(_lift):
			usual.append(un)
	if not usual.is_empty():
		var uh = Kit.sub_head("YOUR USUAL SWAPS", Pal.ACCENT)
		uh.set_meta("swap_usual", usual.size())
		box.add_child(uh)
		for un in usual:
			box.add_child(_row(str(un)))
			shown.append(str(un))
	var ways = []
	for w in LogLiftMenu.swap_ways(_lift, _taken + ([_from] if _from != "" else []), App.sessions()):
		var wn = _here(str(w.name))
		if wn != "" and not ways.has(wn) and not shown.has(wn) and Xp.normalize_exercise(wn) != Xp.normalize_exercise(_lift):
			ways.append(wn)
	if not ways.is_empty():
		box.add_child(Kit.sub_head("SAME LIFT, OTHER EQUIPMENT", Pal.LIFT))
		for w in ways:
			box.add_child(_row(str(w)))
			shown.append(str(w))
	# This kind of day's lifts (PrepGuess.usual, 2026-12-16): first for a lift that does not belong on the day (a squat
	# on a push day), else after the same muscle's.
	var day = date if date != "" else App.today
	var kind_usual = []
	for un in App.usual_lifts(day, _taken + shown + [_lift] + ([_from] if _from != "" else []), 6):
		var hn = _here(str(un))
		if hn != "" and not kind_usual.has(hn) and not shown.has(hn):
			kind_usual.append(hn)
	var plan_kind = str(App.plan_on(day).get("kind", "")) if App.plan_on(day) != null else ""
	var off_day = plan_kind != "" and PrepGuess.fit_of(_lift, plan_kind, {}) == "off"
	var put_usual = func():
		if kind_usual.is_empty():
			return
		var kh = Kit.sub_head(("YOUR %s LIFTS" % App.kind_name_on(day)).to_upper(), Pal.LIFT)
		kh.set_meta("swap_kind_usual", kind_usual.size())
		box.add_child(kh)
		for un in kind_usual:
			box.add_child(_row(str(un)))
			shown.append(str(un))
	if off_day:
		put_usual.call()
	var part = str(Missions.part_of(_lift))
	if part != "" and part != "mobility" and part != "full" and not off_day:
		var same = []
		for e in Prep.area_lifts([part], App.sessions(), _taken + shown + ([_from] if _from != "" else []), App.pt(), 10 if _gym != null else 6):
			var en = _here(str(e.name))
			if en != "" and not same.has(en) and not shown.has(en) and same.size() < 6:
				same.append(en)
		if not same.is_empty():
			box.add_child(Kit.sub_head("SAME MUSCLE · " + LiftLibrary.part_name(part).to_upper(), JourneyLifts.part_color(part)))
			for en in same:
				box.add_child(_row(str(en)))
	if not off_day:
		put_usual.call()
	box.add_child(Kit.sub_head("ANOTHER LIFT", Pal.SECOND))
	var line = Kit.hbox(6)
	var search = Kit.input("", "Search or type a lift")
	search.set_meta("type_top", true)
	search.set_meta("swap_search", true)
	search.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	search.custom_minimum_size = Vector2(48, LogWidgets.ROW_H)
	LogWidgets._slim_edit(search, 10)
	search.text_changed.connect(SwapView._on_query)
	search.text_submitted.connect(func(_t): SwapView._use_typed())
	line.add_child(search)
	# (the same words in every state: only switched off while nothing is typed)
	var use = Kit.button("Use", "good", SwapView._use_typed, "sm", "repeat")
	use.custom_minimum_size.y = LogWidgets.ROW_H
	use.disabled = true
	use.set_meta("swap_use", true)
	use.tooltip_text = "Swap for the lift typed in"
	_use_key = use
	line.add_child(use)
	box.add_child(line)
	_results = Kit.vbox(4)
	box.add_child(_results)
	_note = Kit.para("", 11, Pal.MUTED)
	_note.visible = false
	box.add_child(_note)
	if _taken.size() >= 2 and not _on_pick.is_valid():
		box.add_child(Kit.sub_head("NOT TODAY", Pal.MUTED))
		var skip = Kit.button("Skip it today", "ghost", SwapView._skip, "md", "close")
		skip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		skip.set_meta("swap_skip", _lift)
		box.add_child(skip)
		box.add_child(Kit.muted_para("It leaves today's list (and the day's boxes). A line under the lifts puts it back.", 11))
	_sheet.open()


## A lift to swap to: its movement and variation, its last time (or "new to you"), and a Swap key.
static func _row(n: String) -> Control:
	var r = Kit.row(SwapView._swap.bind(n), Pal.LIFT, null, 8, 2)
	r.set_meta("swap_to", n)
	var h = Kit.hbox(8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var v = Kit.vbox(1)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sp = LiftNames.split(n)
	var top = Kit.squeeze(6)
	top.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(Kit.soft_name(str(sp.move), 14, null, true, 180.0))
	if str(sp.variation) != "":
		top.add_child(SessionView.variation_tag(str(sp.variation), 10, true, str(sp.move)))
	v.add_child(top)
	var st = _hist.get(Xp.normalize_exercise(n))
	var said = "New to you"
	if st != null and not (st.history as Array).is_empty():
		var wu = App.weight_unit()
		said = "Last %s · %s" % [LiftHistory.describe_sets(st.history[0].sets, func(kg): return Fmt.fmt_weight(float(kg), wu)), Dates.format_date(str(st.history[0].date), {"month": "short", "day": "numeric"})]
	v.add_child(Kit.clip(said, 11, Pal.MUTED if said != "New to you" else Pal.SECOND.darkened(0.3), said == "New to you"))
	h.add_child(v)
	var key = Kit.button("Swap", "good", SwapView._swap.bind(n), "sm", "repeat")
	key.set_meta("swap_key", n)
	h.add_child(Kit.vcenter(key))
	r.add(h)
	return r


static func _on_query(t: String) -> void:
	_query = t
	_fill_results()


static func _fill_results() -> void:
	if _results == null or not is_instance_valid(_results):
		return
	Kit.clear(_results)
	var typed = Xp.normalize_exercise(_query) != ""
	if is_instance_valid(_use_key):
		_use_key.disabled = not typed
	if not typed:
		_note.visible = false
		return
	var mine = _hist.values().map(func(st): return str(st.name))
	var names = []
	for nm in LiftLibrary.search(_query, mine, 6):
		var k = Xp.normalize_exercise(nm)
		if k == Xp.normalize_exercise(_lift) or _taken.any(func(t): return Xp.normalize_exercise(str(t)) == k):
			continue
		names.append(nm)
		_results.add_child(_row(nm))
	var r = Prep.typed_lift(_query, _own)
	var nm2 = str(r.name)
	var said = ""
	if nm2 != "" and not names.any(func(n): return Xp.normalize_exercise(n) == Xp.normalize_exercise(nm2)):
		if _taken.any(func(t): return Xp.normalize_exercise(str(t)) == Xp.normalize_exercise(nm2)):
			said = "%s is on today's list already." % Missions.short_name(nm2)
		elif bool(r.known):
			said = "Use swaps in your %s." % nm2
		else:
			said = "Not one of these? Use swaps in a new lift, saved as %s." % LogLiftEditor.filed_words(r)
	_note.text = said
	_note.visible = said != ""
	_note.set_meta("swap_new", nm2 if said != "" else "")


static func _use_typed() -> void:
	var r = Prep.typed_lift(_query, _own)
	var nm = str(r.name)
	if nm == "" or _taken.any(func(t): return Xp.normalize_exercise(str(t)) == Xp.normalize_exercise(nm)):
		return
	_swap(nm)


static func _swap(to: String) -> void:
	var was = _lift
	# (counted: the next time this lift is swapped, the usual pick is first; App.note_swap)
	App.note_swap(was, to)
	if is_instance_valid(_sheet):
		_sheet.close()
	if _on_pick.is_valid():
		Sfx.pop()
		_on_pick.call(to)
		return
	App.swap_lift(was, to)
	Sfx.pop()
	App.toast("Swapped: %s for %s" % [Missions.short_name(was), Missions.short_name(to)], "good", "repeat")


static func _skip() -> void:
	var was = _lift
	if is_instance_valid(_sheet):
		_sheet.close()
	if App.skip_lift(was):
		Sfx.unpop()
		App.toast("Skipped today: %s" % Missions.short_name(was), "info", "close")
