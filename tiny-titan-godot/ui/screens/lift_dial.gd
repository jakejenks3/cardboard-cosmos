class_name LiftDial
extends RefCounted
## Pick how a movement is done on three dials (2026-12-15, the user: "Should be able to click a seated row then choose
## machine or cable then choose type of machine or cable... It's also a few rows of ugly boxes, make it a little dial
## that you can swipe up and down like a lotto machine roller. so it should have variation, machine/cable/dumbbell/BW,
## and then the type of machine if applicable like brand. Because some gyms have multiple types").
##
## `open(lift, on_pick, opts)`: a sheet (meta `lift_dial` = the movement) with the movement's name, YOURS (the ways the
## player has done it, newest first, a tap sets all three dials: meta `dial_yours` = the name), then three Rollers side
## by side (LiftSpec: VARIATION, EQUIPMENT, BRAND; the brand dial is dimmed for what has no brand; metas `roller` =
## style | equip | brand), what it will be (the variation box in the equipment's colour, its last time or "New to
## you": meta `dial_result` = the name) and the key (meta `dial_use`). opts: "gym" (the day's gym: its brands come
## first), "word" (the key's words, "Use this").

static var _sheet = null
static var _move: String = ""
static var _done: Array = []
static var _rolls: Dictionary = {}
static var _result = null
static var _use = null
static var _on_pick: Callable = Callable()
static var _gym = null
static var _hist: Dictionary = {}
static var _start: String = ""


## The equipment's colour: the box a variation is drawn in, everywhere a lift is listed.
static func family_color(fam: String) -> Color:
	match fam:
		"dumbbell":
			return Pal.SECOND
		"barbell":
			return Pal.DANGER
		"cable":
			return Pal.LIFT
		"machine":
			return Pal.BOUNTY
		"bodyweight":
			return Pal.GOOD
		"band":
			return Pal.ACCENT_DARK
		"kettlebell":
			return Pal.BORDER
	return SessionView.variation_color()


static func open(lift_name: String, on_pick: Callable, opts: Dictionary = {}) -> void:
	Sfx.tap()
	var spec = LiftSpec.of(lift_name)
	_move = str(spec.move)
	_start = lift_name
	_on_pick = on_pick
	_gym = opts.get("gym")
	_hist = LiftLibrary.stats(App.sessions())
	# (the ways the player has done this movement, newest first)
	_done = _done_ways(_move)
	var s = Kit.sheet(Missions.short_name(_move))
	_sheet = s
	s.set_meta("lift_dial", _move)
	if not _done.is_empty():
		s.box.add_child(Kit.sub_head("YOURS", Pal.LIFT))
		var flow = Kit.flow(6)
		for n in _done.slice(0, 6):
			var said = LiftSpec.said(str(n))
			var k = Kit.option_chip(said if said != "" else "Plain", null, _set_all.bind(str(n)))
			k.set_meta("dial_yours", str(n))
			k.tooltip_text = "%s: %s" % [_move, said]
			flow.add_child(k)
		s.box.add_child(flow)
	# The three dials, a caption over each.
	var heads = Kit.hbox(6)
	for cap in ["VARIATION", "EQUIPMENT", "BRAND"]:
		var l = Kit.label(cap, 11, Pal.MUTED, true)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		heads.add_child(l)
	s.box.add_child(heads)
	var row = Kit.hbox(6)
	var styles = LiftSpec.styles(_move, _done)
	if not LiftSpec._has_ci(styles, str(spec.style)):
		styles.append(str(spec.style))
	var equips = LiftSpec.equips(_move, _done)
	if not equips.has(str(spec.equip)):
		equips.insert(0, str(spec.equip))
	_rolls = {}
	_rolls["style"] = Roller.make("style", styles, _ci_find(styles, str(spec.style)), "Plain", Pal.ACCENT)
	_rolls["equip"] = Roller.make("equip", equips, equips.find(str(spec.equip)), "None", Pal.ACCENT)
	var brands = _brand_list(str(spec.equip))
	if not brands.has(str(spec.brand)):
		brands.insert(0, str(spec.brand))
	_rolls["brand"] = Roller.make("brand", brands, brands.find(str(spec.brand)), "No brand", Pal.ACCENT)
	_rolls["brand"].dim = not LiftSpec.BRANDED.has(LiftSpec.family(str(spec.equip)))
	for k in ["style", "equip", "brand"]:
		var r: Roller = _rolls[k]
		r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.picked.connect(_on_roll.bind(k))
		row.add_child(r)
	s.box.add_child(row)
	var hint = Kit.clip("Swipe a wheel up or down, or tap a word", 11, Pal.MUTED)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s.box.add_child(hint)
	# What it will be, and the key.
	_result = Kit.vbox(4)
	s.box.add_child(_result)
	_use = Kit.button(str(opts.get("word", "Use this")), "good", _pick, "md")
	_use.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_use.set_meta("dial_use", true)
	s.box.add_child(_use)
	var rn = opts.get("rename")
	if rn is Callable and rn.is_valid():
		var link = Kit.link("Type another name instead", func():
			s.close()
			rn.call(), 12, Pal.MUTED)
		link.set_meta("dial_rename", true)
		s.box.add_child(Kit.center(link))
	_refresh()
	s.open()


## The ways the player has done a movement, newest first (stored names).
static func _done_ways(move: String) -> Array:
	var out = []
	var mk = Xp.normalize_exercise(move)
	var ss = App.sessions().duplicate()
	ss.sort_custom(func(a, b): return str(a.date) > str(b.date))
	for s in ss:
		if str(s.get("discipline", "")) != "lift":
			continue
		for ex in s.get("exercises", []):
			var n = str(ex.get("name", "")).strip_edges()
			if n == "" or Xp.normalize_exercise(str(LiftSpec.of(n).move)) != mk:
				continue
			if not out.has(n):
				out.append(n)
	return out


## Brands for a kind of equipment: the day's gym's first, then those of the player's other gyms and their log, then the rest.
static func _brand_list(equip: String) -> Array:
	var fam = LiftSpec.family(equip)
	if not LiftSpec.BRANDED.has(fam):
		return [""]
	var first = Gyms.brands_of(_gym, fam) if _gym != null else []
	var mine = []
	for g in App.gyms():
		for b in Gyms.brands_of(g, fam):
			mine.append(b)
	for st in App.stations():
		mine.append(str(st))
	return LiftSpec.brands(first, mine)


static func _ci_find(list: Array, s: String) -> int:
	for i in range(list.size()):
		if str(list[i]).to_lower() == s.to_lower():
			return i
	return 0


## The name the dials say.
static func current() -> String:
	if _rolls.is_empty():
		return _start
	var eq = str(_rolls.equip.value())
	var br = str(_rolls.brand.value()) if LiftSpec.BRANDED.has(LiftSpec.family(eq)) else ""
	return LiftSpec.make(_move, str(_rolls.style.value()), eq, br)


static func _on_roll(_i: int, which: String) -> void:
	if which == "equip":
		var eq = str(_rolls.equip.value())
		var fam = LiftSpec.family(eq)
		var keep = str(_rolls.brand.value())
		var list = _brand_list(eq)
		# ("no brand" is never carried over to a cable or a machine: it gets one)
		var at = list.find(keep) if keep != "" or not LiftSpec.BRANDED.has(fam) else -1
		if at < 0:
			# (the gym's brand for it, else the one this movement was done on last, else the first: a cable or a machine is
			# always labelled, the user: "no plain cable")
			at = 0 if LiftSpec.BRANDED.has(fam) else list.size() - 1
			for n in _done:
				var sp = LiftSpec.of(str(n))
				if str(sp.equip) == eq and str(sp.brand) != "" and list.has(str(sp.brand)) and (_gym == null or Gyms.brands_of(_gym, fam).is_empty()):
					at = list.find(str(sp.brand))
					break
		_rolls.brand.set_items(list, at)
		_rolls.brand.dim = not LiftSpec.BRANDED.has(fam)
		_rolls.brand.queue_redraw()
	_refresh()


## All three dials at once: one of the player's own ways.
static func _set_all(n: String) -> void:
	var sp = LiftSpec.of(n)
	var st: Roller = _rolls.style
	var at = _ci_find(st.items, str(sp.style))
	if str(st.items[at]).to_lower() != str(sp.style).to_lower():
		st.items.append(str(sp.style))
		at = st.items.size() - 1
	st.set_index(at)
	var eq: Roller = _rolls.equip
	var e_at = eq.items.find(str(sp.equip))
	if e_at < 0:
		eq.items.append(str(sp.equip))
		e_at = eq.items.size() - 1
	eq.set_index(e_at)
	var list = _brand_list(str(sp.equip))
	if not list.has(str(sp.brand)):
		list.insert(0, str(sp.brand))
	_rolls.brand.set_items(list, list.find(str(sp.brand)))
	_rolls.brand.dim = not LiftSpec.BRANDED.has(LiftSpec.family(str(sp.equip)))
	Sfx.pop()
	_refresh()


static func _refresh() -> void:
	if _result == null or not is_instance_valid(_result):
		return
	for c in _result.get_children():
		c.queue_free()
	var n = current()
	_result.set_meta("dial_result", n)
	var box = Kit.row(Callable(), null, null, 8, 4)
	var top = Kit.hbox(6)
	top.add_child(Kit.vcenter(Kit.label(Missions.short_name(_move), 15, Pal.TEXT, true)))
	var sp = LiftSpec.of(n)
	var v = str(LiftNames.split(n).variation)
	if v != "":
		top.add_child(Kit.vcenter(SessionView.variation_tag(v, 12, false, _move)))
	box.add(top)
	var st = _hist.get(Xp.normalize_exercise(n))
	var said = ""
	if st != null and not st.history.is_empty():
		var wu = str(App.settings().get("weightUnit", "kg"))
		said = "Done %d time%s · last %s: %s" % [st.history.size(), "" if st.history.size() == 1 else "s",
			Dates.format_date(str(st.history[0].date), {"month": "short", "day": "numeric"}),
			LiftHistory.describe_sets(st.history[0].sets, func(kg): return Fmt.fmt_weight(float(kg), wu))]
	else:
		said = "New to you: its own records start here"
	var l = Kit.clip(said, 12, Pal.MUTED if st != null else Pal.SECOND)
	l.set_meta("dial_last", st != null)
	box.add(l)
	if str(sp.brand) != "":
		box.add(Kit.clip("%s · %s" % [str(sp.equip), Stations.full_name(str(sp.brand))], 11, Pal.MUTED))
	_result.add_child(box)


static func _pick() -> void:
	var n = current()
	if _sheet != null and is_instance_valid(_sheet):
		_sheet.close()
	_sheet = null
	if _on_pick.is_valid():
		_on_pick.call(n)
