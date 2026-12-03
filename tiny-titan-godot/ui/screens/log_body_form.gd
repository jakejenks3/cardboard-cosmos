class_name LogBodyForm
extends RefCounted
## Body check-in form (new or editing): weight stepper that starts from your
## last weigh-in, body fat, front / side / back photos and a relaxed one (not posed), note, date.
##
## Photos are copied into the game as soon as they are picked
## (App.import_photo); files nobody refers to are pruned by App on the next
## body update / delete.

## (four tiles to a row since the relaxed photo, 2026-12-02: short words)
const ANGLE_HINT = {"front": "Facing you", "side": "Turned 90°", "back": "Facing away", "relaxed": "Not posed"}

var screen = null  # LogScreen
var editing = null
var wu: String = "kg"
var date: String = ""
var weight: String = ""
var bf: String = ""
var note: String = ""
var photos: Dictionary = {}  # angle -> photo id
var last_weight = null  # in the display unit, or null

# Live controls of the current build.
var _weight_hint: Label = null
var _bf_hint: Label = null
var _xp_box: VBoxContainer = null
var _xp_card: Card = null
var _save_btn: Button = null
var _dialog = null


func _init(owner_screen, entry = null) -> void:
	screen = owner_screen
	editing = entry
	wu = App.weight_unit()
	var lw = App.state.body.latestWeightKg
	if lw != null:
		last_weight = TTUtil.jsround(Fmt.kg_to_unit(float(lw), wu) * 10.0) / 10.0
	date = str(entry.date) if entry != null else App.today
	if entry != null:
		var w = float(TTUtil.get_or(entry, "weightKg", 0))
		weight = LogWidgets.trim_num(Fmt.kg_to_unit(w, wu), 1) if w > 0.0 else ""
		var f = float(TTUtil.get_or(entry, "bodyFatPct", 0))
		bf = TTUtil.num_str(f) if f > 0.0 else ""
		note = str(TTUtil.get_or(entry, "note", ""))
		var ph = entry.get("photos")
		if ph is Dictionary:
			for a in TT.PHOTO_KINDS:
				if ph.get(a) != null and str(ph[a]) != "":
					photos[a] = str(ph[a])


# ---------------------------------------------------------------------------
# Draft
# ---------------------------------------------------------------------------

func weight_kg():
	var w = LogWidgets.num(weight)
	return TTUtil.jsround(Fmt.unit_to_kg(w, wu) * 100.0) / 100.0 if w > 0.0 else null


func body_fat():
	var f = LogWidgets.num(bf)
	return TTUtil.jsround(f * 10.0) / 10.0 if f > 0.0 else null


func weight_bad() -> bool:
	var w = weight_kg()
	return w != null and (w < 20.0 or w > 400.0)


func fat_bad() -> bool:
	var f = body_fat()
	return f != null and (f < 2.0 or f > 75.0)


func is_valid() -> bool:
	return not weight_bad() and not fat_bad() and (weight_kg() != null or body_fat() != null or not photos.is_empty())


func entry() -> Dictionary:
	var e = {
		"id": editing.id if editing != null else Rng.uid("b"),
		"date": date,
		"createdAt": editing.createdAt if editing != null else App.now_ms(),
	}
	if weight_kg() != null:
		e["weightKg"] = weight_kg()
	if body_fat() != null:
		e["bodyFatPct"] = body_fat()
	if not photos.is_empty():
		e["photos"] = photos.duplicate()
	if note.strip_edges() != "":
		e["note"] = note.strip_edges()
	return e


# ---------------------------------------------------------------------------
# Build
# ---------------------------------------------------------------------------

func build(parent: Control) -> void:
	# (2026-11-27 review: the date sat on the bare planks) On the head's wooden board, the day in gold.
	parent.add_child(LogWidgets.topbar("camera", "Edit check-in" if editing != null else "Body check-in", close, remove if editing != null else Callable(), "", [LogWidgets.date_field(date, _set_date)]))

	var card = Kit.card(8, Callable(), 12)
	# Weight: the big number, with a stepper that starts from last time.
	var row = Kit.hbox(8)
	row.add_child(Kit.vcenter(Icons.rect("scale", 30)))
	var wl = Kit.vbox(0)
	wl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	wl.add_child(Kit.label("Weight", 15, null, true))
	_weight_hint = Kit.label("", 11, Pal.MUTED)
	wl.add_child(_weight_hint)
	row.add_child(wl)
	var w_opts = {"placeholder": TTUtil.num_str(last_weight) if last_weight != null else "0.0", "width": 92, "min": 0, "height": 48, "font": 26}
	if last_weight != null:
		w_opts["base"] = last_weight
	var ws = Kit.stepper(weight, 0.1 if wu == "kg" else 0.2, Callable(), w_opts)
	ws.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var w_edit = LogWidgets.slim_stepper(ws, "weight")
	w_edit.tooltip_text = "Body weight (%s)" % wu
	# A new check-in starts with the cursor in the weight box, so you can just type.
	# Not on a touch screen: nothing can be typed there before the box is tapped,
	# and a box left active brought the phone's keyboard up with every later tap.
	if editing == null and weight == "" and not TouchScroll.active and not Kit.fingers:
		var focus_weight = func():
			if is_instance_valid(w_edit) and w_edit.is_inside_tree() and w_edit.get_viewport().gui_get_focus_owner() == null:
				w_edit.grab_focus()
		focus_weight.call_deferred()
	ws.changed.connect(func(t):
		weight = t
		refresh())
	row.add_child(ws)
	row.add_child(LogWidgets.unit_chip(wu))
	card.add(row)
	card.add(Kit.divider())
	# Body fat: secondary, optional.
	var frow = Kit.hbox(8)
	frow.add_child(Kit.vcenter(Kit.label("Body fat", 13, Pal.MUTED, true)))
	_bf_hint = Kit.label("", 11, Pal.DANGER)
	_bf_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bf_hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	frow.add_child(_bf_hint)
	var be = LogWidgets.num_input(bf, "—", "bodyfat", 64)
	be.size_flags_horizontal = Control.SIZE_SHRINK_END
	be.tooltip_text = "Body fat (%), optional"
	be.text_changed.connect(func(t):
		bf = t
		refresh())
	frow.add_child(be)
	frow.add_child(LogWidgets.unit_chip("%"))
	card.add(frow)
	parent.add_child(card)

	# The photos and the note in one window under a sign (2026-11-27 review: the note was a dark box on the
	# dark planks, its edge lost; the photo tiles sat loose on the wood).
	var shown = Kit.label("%d/%d" % [photos.size(), TT.PHOTO_KINDS.size()], 12, Pal.TEXT, true)
	var pics = Kit.section("body_photos", "PROGRESS PHOTOS", "camera", Pal.SECOND, shown, Callable(), 8, 10)
	# (said in words: a phone shows no tooltips; 2026-11-29)
	var tips = Kit.para("Same spot, same light, same time of day, so the photos can be compared. They stay on this device.", 12, Pal.MUTED)
	tips.set_meta("photo_tips", true)
	pics.add(tips)
	var slots = Kit.hbox(6)
	for a in TT.PHOTO_KINDS:
		slots.add_child(_photo_slot(a))
	pics.add(slots)
	pics.add(LogWidgets.text_area(note, "Note: how are you feeling?", "note", func(t): note = t, 2))
	parent.add_child(pics)

	var fb = LogWidgets.finish_block("Save changes" if editing != null else "Check in", close, save, editing == null)
	_xp_card = fb.card if editing == null else null
	_xp_box = fb.xp
	_save_btn = fb.save
	parent.add_child(fb.card)
	parent.add_child(Kit.gap(4))
	refresh()


## One photo angle: a tile (the photo, or a camera to tap) and its name.
func _photo_slot(angle: String) -> Control:
	var v = Kit.vbox(4)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var id = photos.get(angle)
	# (a small picture: a tile never holds the full photo; app/photo_store.gd)
	var tex = PhotoStore.thumb(id, PhotoStore.TILE_SIDE) if id != null else null
	var c = Kit.card(4, pick_photo.bind(angle), 0)
	c.custom_minimum_size = Vector2(0, 112)
	c.tooltip_text = "%s photo (%s)" % [TT.PHOTO_ANGLE_NAMES[angle], ANGLE_HINT[angle].to_lower()]
	if tex != null:
		c.tint(Pal.WELL, Pal.ACCENT)
		var img = TextureRect.new()
		img.texture = tex
		img.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		img.custom_minimum_size = Vector2(0, 110)
		img.size_flags_vertical = Control.SIZE_EXPAND_FILL
		img.mouse_filter = Control.MOUSE_FILTER_IGNORE
		img.clip_contents = true
		c.add(img)
		c.clip_contents = true
	else:
		c.tint(Pal.WELL, Pal.LINE)
		var inner = CenterContainer.new()
		inner.size_flags_vertical = Control.SIZE_EXPAND_FILL
		inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var stack = Kit.vbox(4)
		stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var cam = Icons.rect("camera", 34)
		cam.modulate.a = 0.85
		stack.add_child(cam)
		# (on the tile's dark well: light words)
		var plus = Kit.label("+ Add", 12, Pal.CREAM.darkened(0.12), true)
		plus.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		stack.add_child(plus)
		inner.add_child(stack)
		c.add(inner)
		c.box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(c)
	var foot = Kit.hbox(2)
	foot.custom_minimum_size.y = 24
	var nm = Kit.label(TT.PHOTO_ANGLE_NAMES[angle], 13, null, true)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if tex == null else HORIZONTAL_ALIGNMENT_LEFT
	foot.add_child(nm)
	if tex != null:
		foot.add_child(LogWidgets.quiet_icon("trash", clear_photo.bind(angle), "Remove photo", 24))
	v.add_child(foot)
	# How to stand, in words; and for an empty tile the last photo of this angle, small, to match it.
	var hint = Kit.clip(ANGLE_HINT[angle], 11, Pal.MUTED)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(hint)
	if tex == null:
		# (2026-11-30) The reference day's photo: the one every new photo is to look like. Else the last one.
		var last = {}
		var rf = PhotoStore.ref_entry(angle)
		if not rf.is_empty() and (editing == null or str(rf.id) != str(editing.id)):
			last = {"id": PhotoPick.photo_of(rf, angle), "date": str(rf.date), "entry": str(rf.id), "ref": true}
		else:
			last = PhotoPick.last_of(App.body(), angle, date, editing.id if editing != null else null)
		if not last.is_empty():
			var ref = Kit.hbox(4)
			ref.set_meta("photo_ref", str(last.id))
			var mini = PhotoFrame.make(str(last.id), Callable(), PhotoStore.ROW_SIDE)
			mini.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			mini.custom_minimum_size = Vector2(27, 36)
			mini.keep_ratio = false
			ref.add_child(mini)
			# (two short lines: with four tiles to a row "match: Nov 15" on one line was cut off, 2026-12-02)
			var lw = Kit.vbox(0)
			lw.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lw.add_child(Kit.clip("match" if bool(last.get("ref", false)) else "last", 10, Pal.MUTED))
			lw.add_child(Kit.clip(Dates.format_date(str(last.date), {"month": "short", "day": "numeric"}), 11, Pal.MUTED, true))
			ref.add_child(Kit.vcenter(lw))
			v.add_child(ref)
	return v


## Re-draw what depends on the typed values without rebuilding (keeps focus).
func refresh() -> void:
	if is_instance_valid(_weight_hint):
		var t = ""
		if weight_bad():
			t = "Check this number"
		elif last_weight != null:
			t = "Last %s %s" % [TTUtil.num_str(last_weight), wu]
		_weight_hint.text = t
		_weight_hint.add_theme_color_override("font_color", Pal.DANGER if weight_bad() else Pal.MUTED)
		_weight_hint.visible = t != ""
	if is_instance_valid(_bf_hint):
		_bf_hint.text = "2–75 %" if fat_bad() else ""
	if is_instance_valid(_save_btn):
		_save_btn.disabled = not is_valid()
	if is_instance_valid(_xp_box):
		var flags = int(TTUtil.get_or(App.state.body.weekFlags, Dates.week_key(date), 0))
		var ph = {}
		for a in photos:
			ph[a] = "x"
		var probe = {"photos": ph}
		if weight_kg() != null:
			probe["weightKg"] = weight_kg()
		if body_fat() != null:
			probe["bodyFatPct"] = body_fat()
		var xp = int(Derive.body_entry_reward(flags, probe).xp)
		var tip = "Weekly check-in bonus: weight 60 · body fat 20 · 15 per front, side and back photo, each paid once per week."
		if weight_kg() == null and body_fat() == null and photos.is_empty():
			# Nothing entered yet: show what this week's check-in can still pay.
			var full = {"weightKg": 80.0, "bodyFatPct": 20.0, "photos": {"front": "x", "side": "x", "back": "x"}}
			var avail = int(Derive.body_entry_reward(flags, full).xp)
			LogWidgets.fill_xp_preview(_xp_box, avail, Pal.ACCENT, tip, "Up for grabs this week" if avail > 0 else "Bonus earned this week")
			return
		LogWidgets.fill_xp_preview(_xp_box, xp, Pal.ACCENT, tip, "Weekly bonus" if xp > 0 else "Bonus earned this week")


func _set_date(key: String) -> void:
	date = key
	refresh()


# ---------------------------------------------------------------------------
# Photos
# ---------------------------------------------------------------------------

func pick_photo(angle: String) -> void:
	if WebFiles.available():
		App.forget_photo_textures()
		# (2026-11-30) The phone app: the ghost camera, the reference day's photo faint over the live picture with its
		# two body points as rings; its Library key, or a browser with no camera, is the chooser.
		if WebFiles.camera(camera_opts(angle), _photo_arrived.bind(angle, PHOTO_SIDE)):
			return
		WebFiles.pick("image/*", "%s photo: take or choose" % TT.PHOTO_ANGLE_NAMES[angle], _photo_arrived.bind(angle, PHOTO_SIDE), PHOTO_SIDE)
		return

	# (the PC: a file dialog)
	if _dialog != null and is_instance_valid(_dialog):
		return
	var fd = FileDialog.new()
	fd.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	fd.access = FileDialog.ACCESS_FILESYSTEM
	fd.use_native_dialog = true
	fd.title = "%s photo" % TT.PHOTO_ANGLE_NAMES[angle]
	fd.filters = PackedStringArray(["*.jpg, *.jpeg, *.png, *.webp ; Images"])
	fd.file_selected.connect(_dialog_picked.bind(angle))
	fd.canceled.connect(_dialog_done)
	_dialog = fd
	screen.get_tree().root.add_child(fd)
	fd.popup_centered_ratio(0.8)


## What the ghost camera shows for an angle: the reference day's photo (not when this check-in IS the reference) with
## its line-up, the two points where its body is, their names and a line of what to do.
func camera_opts(angle: String) -> Dictionary:
	var o = {"title": "%s photo" % TT.PHOTO_ANGLE_NAMES[angle], "maxSide": PHOTO_SIDE, "accept": "image/*", "label": "%s photo: choose" % TT.PHOTO_ANGLE_NAMES[angle], "ghost": "", "points": [], "words": []}
	var rf = PhotoStore.ref_entry(angle)
	if rf.is_empty() or (editing != null and str(rf.id) == str(editing.id)):
		o.hint = "No photo to match yet: stand in good light, the whole body from head to knees."
		return o
	var pid = PhotoPick.photo_of(rf, angle)
	if pid != null and FileAccess.file_exists(App.photo_path(str(pid))):
		o.ghost = FileAccess.get_file_as_bytes(App.photo_path(str(pid)))
		o.align = PhotoStore.align_of(pid)
	var pts = PhotoStore.reference_points(angle)
	var pw = PhotoPick.POINT_WORDS.get(angle, PhotoPick.POINT_WORDS.front)
	if pts.size() == 2:
		o.points = pts
		o.words = [str(pw[0][1]), str(pw[1][1])]
		o.hint = "Stand so your %s and %s sit in the green rings, as on %s." % [str(pw[0][1]), str(pw[1][1]), Dates.format_date(str(rf.date), {"month": "short", "day": "numeric"})]
	else:
		o.hint = "Stand so your body sits on the faint photo from %s." % Dates.format_date(str(rf.date), {"month": "short", "day": "numeric"})
	return o


## How long a phone photo is on its longer side when it comes in, and the smaller size it is tried at once when
## the first would not go in (2026-11-28: on the iPhone the first photo went in and the next two did not: "couldn't
## load image"; the page now lets go of every decoded photo at once, and this is the second chance). The size the
## game keeps photos at: the page's JPEG is then stored as it is (App.import_photo_bytes), nothing opened again.
const PHOTO_SIDE = 1280  # (= App.PHOTO_MAX_SIDE)
const PHOTO_SIDE_SMALL = 900


## A picture from the phone's chooser: stored as the `angle` photo, or tried again smaller once, or a toast that
## says what went wrong in the page's own words (what it tried: WebFiles.last_pick).
func _photo_arrived(file_name: String, bytes: PackedByteArray, angle: String, side: int) -> void:
	var why = ""
	if file_name == "" or bytes.is_empty():
		if WebFiles.last_error == "":
			# (the chooser was closed with nothing picked)
			return
		why = WebFiles.last_error
	else:
		var id = App.import_photo_bytes(bytes, file_name)
		if id != "":
			photos[angle] = id
			Sfx.shutter()
			if is_instance_valid(screen):
				screen.rebuild()
			return
		var kind = WebFiles.kind_of(bytes)
		why = "%s (%s, %s KB)" % [App.photo_error if App.photo_error != "" else "the game could not open it", kind if kind != "" else "not a picture", Xp.fmt_int(int(bytes.size() / 1024.0))]
	if side > PHOTO_SIDE_SMALL:
		# Once more, smaller (less for a phone short of memory to hold).
		App.forget_photo_textures()
		if WebFiles.again(PHOTO_SIDE_SMALL, _photo_arrived.bind(angle, PHOTO_SIDE_SMALL)):
			return
	Sfx.error()
	App.toast("Could not use that picture: %s. [%s]" % [why, WebFiles.last_pick()], "bad", "warning")


func _dialog_picked(path: String, angle: String) -> void:
	_dialog_done()
	photo_from_file(angle, path)


func _dialog_done() -> void:
	if _dialog != null and is_instance_valid(_dialog):
		_dialog.queue_free()
	_dialog = null


## Store the picture at `path` as this check-in's `angle` photo.
func photo_from_file(angle: String, path: String) -> bool:
	var id = App.import_photo(path)
	if id == "":
		Sfx.error()
		App.toast("Could not read that image", "bad", "warning")
		return false
	photos[angle] = id
	Sfx.shutter()
	if is_instance_valid(screen):
		screen.rebuild()
	return true


func clear_photo(angle: String) -> void:
	photos.erase(angle)
	screen.rebuild()


# ---------------------------------------------------------------------------
# Save / delete / leave
# ---------------------------------------------------------------------------

func close() -> void:
	App.open_log(null)
	App.go("journey", "body")


func save() -> void:
	if not is_valid():
		Sfx.error()
		return
	var e = entry()
	LogWidgets.celebrate(_save_btn, _xp_box)
	if editing != null:
		App.update_body(e)
		App.toast("Check-in updated", "good", "edit")
	else:
		App.commit_body(e)
	close()


func remove() -> void:
	if editing == null:
		return
	var id = editing.id
	Kit.confirm("Delete this check-in?", "Its photos are deleted too.", "Delete", func():
		App.delete_body(id)
		App.toast("Check-in deleted", "info", "trash")
		close())
