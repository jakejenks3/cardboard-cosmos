class_name GymsView
extends RefCounted
## The player's gyms on screen (Gyms, 2026-11-30): the GYM row of a day (the prep sheet, the Log tab's lift form) and
## the sheet where gyms are named, given their cable and machine brand, and what they have.

## The form at the foot of the sheet: the gym being edited (its id) or "" for a new one, and what is typed / picked.
static var _edit_id: String = ""
static var _name: String = ""
static var _station: String = ""
static var _gear: Array = ["cable", "machine"]
## (2026-12-15) Brands by kind, several a gym: a gym's machines can be Hammer Strength and its cables LF.
static var _brands: Dictionary = {"cable": [], "machine": []}
static var _sheet = null
static var _after: Callable = Callable()


## "GYM  [Home][North Club][South Gym]  Edit" and a line of what the picked one has. Null with no gyms. A tap picks the gym of
## `date` (the lit one again: no gym) and calls `on_pick(id)`. Metas: `gym_picker` = the date, keys `gym_key` = the id
## and `gym_on`, `gym_edit`, the line `gym_words` = the day's gym id. A key's words never change with its state.
static func picker(date: String, on_pick: Callable) -> Control:
	var gyms = App.gyms()
	if gyms.is_empty():
		return null
	var cur = App.day_gym(date)
	var cur_id = str(cur.id) if cur != null else ""
	var box = Kit.vbox(4)
	box.set_meta("gym_picker", date)
	var row = Kit.hbox(6)
	var cap = Kit.label("GYM", 12, Pal.MUTED, true)
	cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(cap)
	var keys = []
	for g in gyms:
		var on = str(g.id) == cur_id
		var k = Kit.choice(str(g.name), on, _pick.bind(date, str(g.id), on, on_pick), Pal.LIFT, 13)
		k.tooltip_text = "Training at %s" % str(g.name)
		k.set_meta("gym_key", str(g.id))
		k.set_meta("gym_on", on)
		keys.append(k)
	row.add_child(Kit.choice_track(keys))
	# (2026-11-30: the gym's room, its equipment piece by piece: GymRoomView)
	var ed = LogWidgets.mini_chip("Edit", false, GymRoomView.open.bind(cur_id), Pal.LIFT, 8)
	ed.tooltip_text = "Your gyms and what each has"
	ed.set_meta("gym_edit", true)
	row.add_child(Kit.vcenter(ed))
	box.add_child(row)
	var words = "%s: %s." % [str(cur.name), Gyms.gear_words(cur)] if cur != null else "Pick where you train: only what is there is offered."
	var wl = Kit.clip(words, 11, Pal.LIFT if cur != null else Pal.MUTED, cur != null)
	wl.set_meta("gym_words", cur_id)
	box.add_child(wl)
	return box


static func _pick(date: String, id: String, was_on: bool, on_pick: Callable) -> void:
	Sfx.tick()
	var to = "" if was_on else id
	App.set_day_gym(date, to)
	if on_pick.is_valid():
		on_pick.call(to)


## The sheet: every gym (a tap edits it), then the form: its name, the brand its cables and machines are written with,
## whether it has cables and machines. Dumbbells, barbells and the rest are at every gym. Metas: sheet `gyms_sheet`,
## rows `gym_row` = id, `gym_name_box`, brand keys `gym_brand` = the station, `gym_gear` = cable | machine,
## `gym_save`, `gym_remove`.
static func open(after: Callable = Callable()) -> void:
	Sfx.tap()
	_after = after
	_edit_id = ""
	_name = ""
	_station = ""
	_gear = ["cable", "machine"]
	_brands = {"cable": [], "machine": []}
	var s = Kit.sheet("Your gyms")
	s.set_meta("gyms_sheet", true)
	_sheet = s
	_fill()
	s.open()


static func _fill() -> void:
	var s = _sheet
	if s == null or not is_instance_valid(s):
		return
	Kit.clear(s.box)
	s.box.add_child(Kit.muted_para("Pick a gym for a day in its prep or in the Log tab, and the plan offers only what is there: that gym's cables and machines, and dumbbells and barbells everywhere.", 12))
	for g in App.gyms():
		var here = str(g.id) == _edit_id
		var r = Kit.row(_edit.bind(str(g.id)), null, Pal.LIFT if here else null, 10, 2, 0.12 if here else 0.0)
		r.set_meta("gym_row", str(g.id))
		var nl = Kit.label(str(g.name), 15, Pal.TEXT, true)
		nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.add(nl)
		var gl = Kit.clip(Gyms.gear_words(g), 12, Pal.MUTED)
		gl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		r.add(gl)
		s.box.add_child(r)
	s.box.add_child(Kit.sub_head("EDIT " + _name.to_upper() if _edit_id != "" else "ADD A GYM", Pal.ACCENT2))
	var nb = Kit.input(_name, "Its name: Home, Downtown...")
	nb.set_meta("gym_name_box", true)
	nb.text_changed.connect(func(t): _name = str(t))
	s.box.add_child(nb)
	# Its cables' brands and its machines' brands, as many of each as it has (2026-12-15, "some gyms have multiple
	# types"). None picked in a row: it has none of those.
	for kind in ["cable", "machine"]:
		s.box.add_child(Kit.label("ITS CABLES (BRANDS)" if kind == "cable" else "ITS MACHINES (BRANDS)", 11, Pal.MUTED, true))
		var brands = Kit.flow(6)
		for c in Stations.COMMON:
			var st = str(c[0])
			var on = Array(_brands.get(kind, [])).has(st)
			var k = LogWidgets.mini_chip(st, on, _toggle_brand.bind(kind, st), Pal.LIFT, 8)
			k.tooltip_text = "%s: %s" % ["Cables" if kind == "cable" else "Machines", str(c[1])]
			k.set_meta("gym_brand", st)
			k.set_meta("gym_brand_kind", kind)
			brands.add_child(k)
		s.box.add_child(brands)
	s.box.add_child(Kit.clip("Dumbbells, barbells and the rest are at every gym", 11, Pal.MUTED))
	var keys = Kit.hbox(8)
	var save = Kit.button("Save gym" if _edit_id != "" else "Add gym", "primary", _save, "sm", "check")
	save.set_meta("gym_save", true)
	save.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	keys.add_child(save)
	if _edit_id != "":
		var rm = Kit.button("Remove", "danger", _remove, "sm", "close")
		rm.set_meta("gym_remove", true)
		keys.add_child(rm)
		var nw = Kit.button("New", "secondary", _edit.bind(""), "sm")
		keys.add_child(nw)
	s.box.add_child(keys)


static func _edit(id: String) -> void:
	Sfx.tick()
	_edit_id = id
	var g = Gyms.by_id(App.settings(), id) if id != "" else null
	_name = str(g.name) if g != null else ""
	_station = str(g.station) if g != null else ""
	_gear = Array(g.gear).duplicate() if g != null else ["cable", "machine"]
	_brands = {"cable": Gyms.brands_of(g, "cable"), "machine": Gyms.brands_of(g, "machine")} if g != null else {"cable": [], "machine": []}
	_fill()


static func _toggle_brand(kind: String, st: String) -> void:
	Sfx.tick()
	var l = Array(_brands.get(kind, [])).duplicate()
	if l.has(st):
		l.erase(st)
	else:
		l.append(st)
	_brands[kind] = l
	_fill()


static func _set_station(st: String) -> void:
	Sfx.tick()
	_station = "" if _station == st else st
	_fill()


static func _toggle_gear(kind: String) -> void:
	Sfx.tick()
	if _gear.has(kind):
		_gear.erase(kind)
	else:
		_gear.append(kind)
	_fill()


static func _save() -> void:
	var nm = _name.strip_edges()
	if nm == "":
		App.toast("Give the gym a name", "warn")
		Sfx.error()
		return
	var id = _edit_id if _edit_id != "" else Gyms.new_id(App.settings(), nm)
	# (what the gym already holds, its kit and its heaviest dumbbells, stays)
	var old = Gyms.by_id(App.settings(), id)
	var g = old.duplicate(true) if old != null else {"id": id}
	g["name"] = nm
	g["gear"] = []
	g["station"] = ""
	g.erase("brands")
	g = Gyms.with_brands(g, "cable", Array(_brands.get("cable", [])))
	g = Gyms.with_brands(g, "machine", Array(_brands.get("machine", [])))
	var gear = []
	for kind in ["cable", "machine"]:
		if not Array(_brands.get(kind, [])).is_empty():
			gear.append(kind)
	g["gear"] = gear
	App.save_gym(g)
	Sfx.pop()
	App.toast("%s saved" % nm, "good", "check")
	_edit_id = ""
	_name = ""
	_station = ""
	_gear = ["cable", "machine"]
	_brands = {"cable": [], "machine": []}
	_fill()
	if _after.is_valid():
		_after.call()


static func _remove() -> void:
	var id = _edit_id
	if id == "":
		return
	App.remove_gym(id)
	Sfx.unpop()
	_edit_id = ""
	_name = ""
	_station = ""
	_fill()
	if _after.is_valid():
		_after.call()
