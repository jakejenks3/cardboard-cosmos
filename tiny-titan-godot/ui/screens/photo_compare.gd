class_name PhotoCompare
extends RefCounted
## Journey -> Body's THEN & NOW (2026-11-29, the user picked all of these from a list: "overlays and stuff to help
## see difference"). One window:
##   - the angle (Front / Side / Back);
##   - QUICK PICKS: First vs latest, 4 weeks, 12 weeks, Same weight (game/photo_pick.gd), meta `photo_quick`;
##   - three VIEWS (meta `photo_view`): SIDE BY SIDE; OVERLAY, the two photos in one frame, the newer one faded in
##     by tap keys THEN / 25 / 50 / 75 / NOW (meta `photo_fade`) and a HOLD TO FLIP key (meta `photo_flip_hold`,
##     button_down / button_up: no drag, a phone's scroll swallows drags); FLIP-BOOK, the angle through every date
##     (Play / Pause, previous, next; meta `photo_flip`);
##   - each date with previous / next keys (meta `photo_step` = "then:-1"...) and a tap on the date for the list;
##   - the caption: days apart, both weights and the change, body fat when both have it (meta `photo_caption`);
##   - LINE UP (meta `photo_lineup`): a sheet that moves and zooms one photo over a ghost of the other with nudge
##     keys (ui/widgets/repeat_key.gd; meta `photo_nudge` = dir), saved in settings.photoAlign (PhotoStore), so
##     every view and the saved picture draw both photos lined up (ui/widgets/photo_frame.gd);
##   - SAVE PICTURE (meta `photo_save`): the pair with dates and weights, rendered off screen to a PNG (as a recap
##     poster: RecapSheet), shared on the phone.
## The angle, the dates and the view are kept while the game runs (static), so leaving the tab keeps them.
##
## (2026-11-30, the user: "use the first day of pictures as reference for future ones... The other ones can be... archived
## somewhere so it's not as cluttered") THEN starts on the REFERENCE day (settings.photoRef, game/photo_pick.gd); an
## archived day (settings.photoArchive) is left out unless "Archived" is on (meta `photo_show_archived`); "Days" (meta
## `photo_manage`) opens the list of photo days with a Reference and an Archive key each. The line-up sheet can line a
## photo up by TWO TAPS (meta `photo_mode` = keys | tap): two points of the body on each photo (PhotoPick.POINT_WORDS,
## stored in settings.photoPoints), the move, zoom and turn worked out from them (PhotoPick.from_points).

const VIEWS = [["side", "Side by side"], ["overlay", "Overlay"], ["flip", "Flip-book"]]
const FADES = [[0.0, "THEN"], [0.25, "25"], [0.5, "50"], [0.75, "75"], [1.0, "NOW"]]
## Seconds a photo of the flip-book is shown.
const FLIP_SEC = 0.7

static var angle: String = "front"
static var then_id = null
static var now_id = null
static var view: String = "side"
static var fade: float = 0.5
static var flip_at: int = -1
static var playing: bool = false
static var show_archived: bool = false


## The window, or null when no check-in has a photo.
static func section(entries: Array, wu: String, rebuild: Callable) -> Control:
	var any = entries.any(func(e): return PhotoPick.count(e) > 0)
	if not any:
		return null
	PhotoStore.prune_once()
	var card = Kit.section("photos", "THEN & NOW", "camera", Pal.GOOD, null, Callable(), 10, 10)
	var angles = Kit.hbox(6)
	for a in TT.PHOTO_KINDS:
		var ch = Kit.chip(TT.PHOTO_ANGLE_NAMES[a], a == angle, _set_angle.bind(a, rebuild), Pal.ACCENT2)
		ch.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		angles.add_child(ch)
	card.add(angles)
	var sts = App.settings()
	var list = PhotoPick.shown(entries, angle, sts, show_archived)
	card.add(_ref_row(entries, sts, rebuild))
	if list.is_empty():
		card.add(JourneyScreen.caption("No %s photos yet" % TT.PHOTO_ANGLE_NAMES[angle].to_lower(), 13))
		return card
	# THEN starts on the reference day.
	var ref = PhotoPick.ref_entry(entries, angle, sts)
	if then_id == null and not ref.is_empty() and PhotoPick.index_of(list, ref.id) >= 0:
		then_id = str(ref.id)
	var pair = PhotoPick.resolve(list, then_id, now_id)
	var then_e = pair.then
	var now_e = pair.now
	then_id = str(then_e.id)
	now_id = str(now_e.id)
	# Quick picks (only those that apply).
	var opts = PhotoPick.quick_options(list)
	if not opts.is_empty():
		var qf = Kit.flow(6)
		var on_id = PhotoPick.quick_id(list, then_id, now_id)
		for o in opts:
			var q = LogWidgets.mini_chip(str(o.label), str(o.id) == on_id, _quick.bind(str(o.then), str(o.now), rebuild), Pal.GOOD, 8)
			q.set_meta("photo_quick", str(o.id))
			qf.add_child(q)
		card.add(qf)
	# The views.
	var keys = []
	for v in VIEWS:
		var k = Kit.choice(str(v[1]), view == str(v[0]), _set_view.bind(str(v[0]), rebuild), Pal.GOOD, 12)
		k.set_meta("photo_view", str(v[0]))
		keys.append(k)
	card.add(Kit.choice_track(keys))
	if list.size() < 2 and view != "side":
		view = "side"
	match view:
		"overlay":
			card.add(_overlay(then_e, now_e))
			card.add(_dates(list, then_e, now_e, wu, rebuild))
		"flip":
			card.add(_flip(list, wu))
		_:
			card.add(_side(list, then_e, now_e, wu, rebuild))
	if view != "flip":
		if then_id != now_id:
			card.add(_caption(then_e, now_e, wu))
		else:
			card.add(JourneyScreen.caption("Add another photo check-in to compare", 12))
	# Line up and save.
	if then_id != now_id and view != "flip":
		var row = Kit.hbox(8)
		var lu = Kit.button("Line up", "secondary", open_lineup.bind(then_e, now_e, wu, rebuild), "sm", "target")
		lu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lu.set_meta("photo_lineup", true)
		row.add_child(lu)
		var sv = Kit.button("Save picture", "good", _on_save.bind(then_e, now_e, wu), "sm", "camera")
		sv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sv.set_meta("photo_save", true)
		row.add_child(sv)
		card.add(row)
		var lw = PhotoPick.align_words(PhotoStore.align_of(PhotoPick.photo_of(now_e, angle)))
		if lw != "As it comes" or not PhotoPick.is_plain(PhotoStore.align_of(PhotoPick.photo_of(then_e, angle))):
			card.add(Kit.clip("Framed: drawn cropped. Tap a photo to see all of it or to frame it", 11, Pal.MUTED))
	return card


## Is this check-in the reference of the angle on screen?
static func _is_ref(e: Dictionary) -> bool:
	var r = PhotoPick.ref_entry(App.body(), angle, App.settings())
	return not r.is_empty() and str(r.id) == str(e.id)


## The line under the angles: the reference day, the archived days (a chip that shows them), and "Days".
static func _ref_row(entries: Array, sts: Dictionary, rebuild: Callable) -> Control:
	var row = Kit.hbox(6)
	row.set_meta("photo_ref_row", true)
	var ref = PhotoPick.ref_entry(entries, angle, sts)
	var words = "Compared with your first photos" if ref.is_empty() else "Reference: %s" % Dates.format_date(str(ref.date), {"month": "short", "day": "numeric"})
	var w = Kit.clip(words, 12, Pal.MUTED, true)
	w.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(Kit.vcenter(w))
	var gone = PhotoPick.archived(sts)
	var n = PhotoPick.with_angle(entries, angle).filter(func(e): return gone.has(str(e.id))).size()
	if n > 0:
		var ch = LogWidgets.mini_chip("Archived · %d" % n, show_archived, func():
			show_archived = not show_archived
			then_id = null
			now_id = null
			rebuild.call(), Pal.ACCENT2, 7)
		ch.set_meta("photo_show_archived", show_archived)
		row.add_child(Kit.vcenter(ch))
	var days = LogWidgets.mini_chip("Days", false, open_manage.bind(rebuild), null, 8)
	days.set_meta("photo_manage", true)
	row.add_child(Kit.vcenter(days))
	return row


## Every day with photos, newest first: its photos small, REFERENCE / ARCHIVED, and a key each to make it the
## reference or to archive it (or bring it back). Nothing is deleted: an archived day stays in the log and its backups.
static func open_manage(rebuild: Callable) -> void:
	Sfx.tap()
	var sh = Kit.sheet("Photo days")
	sh.set_meta("photo_manage_sheet", true)
	_fill_manage(sh, rebuild)
	sh.open()


static func _fill_manage(sh, rebuild: Callable) -> void:
	Kit.clear(sh.box)
	var sts = App.settings()
	sh.box.add_child(Kit.para("THEN starts on the reference day. An archived day is hidden from the compare; it stays in your log and your backups.", 12, Pal.MUTED))
	var gone = PhotoPick.archived(sts)
	var days = PhotoPick.sorted(App.body()).filter(func(e): return PhotoPick.count(e) > 0)
	var ref_ids = []
	for a in TT.PHOTO_KINDS:
		var r = PhotoPick.ref_entry(App.body(), a, sts)
		if not r.is_empty():
			ref_ids.append(str(r.id))
	var wu = App.weight_unit()
	for k in range(days.size() - 1, -1, -1):
		var e = days[k]
		var eid = str(e.id)
		var is_ref = ref_ids.has(eid) and str(sts.get(PhotoPick.REF_KEY, "")) in ["", str(e.date)]
		var off = gone.has(eid)
		var r = Kit.row(Callable(), Pal.GOOD if is_ref else Pal.BORDER, null, 8, 6)
		r.set_meta("photo_day", eid)
		var top = Kit.hbox(6)
		var minis = Kit.hbox(3)
		for a in TT.PHOTO_KINDS:
			var pid = PhotoPick.photo_of(e, a)
			var pf = PhotoFrame.make(pid, Callable(), PhotoStore.ROW_SIDE)
			pf.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			pf.keep_ratio = false
			pf.custom_minimum_size = Vector2(27, 36)
			pf.modulate.a = 0.45 if off else 1.0
			minis.add_child(pf)
		top.add_child(minis)
		var col = Kit.vbox(2)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_child(Kit.clip(PhotoPick.entry_words(e, wu), 13, null, true))
		var tags = Kit.hbox(4)
		if is_ref:
			tags.add_child(Kit.tag("REFERENCE", Pal.GOOD, true, 11))
		if off:
			tags.add_child(Kit.tag("ARCHIVED", Pal.BORDER, true, 11))
		col.add_child(tags)
		top.add_child(col)
		r.add(top)
		var keys = Kit.hbox(6)
		var rk = Kit.button("Reference", "ghost", func():
			PhotoStore.set_reference(str(e.date))
			if gone.has(eid):
				PhotoStore.set_archived(eid, false)
			then_id = null
			Sfx.pop()
			_fill_manage(sh, rebuild)
			rebuild.call(), "sm", "target")
		rk.disabled = is_ref
		rk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rk.set_meta("photo_ref_key", eid)
		keys.add_child(rk)
		var ak = Kit.button("Bring back" if off else "Archive", "ghost", func():
			PhotoStore.set_archived(eid, not off)
			then_id = null
			now_id = null
			Sfx.tick()
			_fill_manage(sh, rebuild)
			rebuild.call(), "sm", "")
		ak.disabled = is_ref and not off
		ak.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ak.set_meta("photo_archive_key", eid)
		keys.add_child(ak)
		r.add(keys)
		sh.box.add_child(r)


static func _set_angle(a: String, rebuild: Callable) -> void:
	angle = a
	then_id = null
	now_id = null
	flip_at = -1
	rebuild.call()


static func _set_view(v: String, rebuild: Callable) -> void:
	view = v
	playing = false
	rebuild.call()


static func _quick(t: String, n: String, rebuild: Callable) -> void:
	Sfx.tick()
	then_id = t
	now_id = n
	rebuild.call()


static func _step(list: Array, which: String, dir: int, rebuild: Callable) -> void:
	Sfx.tick()
	if which == "then":
		then_id = PhotoPick.step(list, then_id, dir)
	else:
		now_id = PhotoPick.step(list, now_id, dir)
	rebuild.call()


## A photo of the pair in its frame, drawn with its line-up.
static func _frame(e: Dictionary, tap: bool = true) -> PhotoFrame:
	var pid = PhotoPick.photo_of(e, angle)
	var f = PhotoFrame.make(pid, open_viewer.bind(pid) if tap else Callable())
	f.align = PhotoStore.align_of(pid)
	return f


## Side by side: the two photos, THEN and NOW, each with its date keys.
static func _side(list: Array, then_e: Dictionary, now_e: Dictionary, wu: String, rebuild: Callable) -> Control:
	var grid = Kit.grid(2, 8)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pair = [then_e, now_e]
	for i in range(2):
		var e = pair[i]
		var which = "then" if i == 0 else "now"
		var cell = Kit.vbox(6)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var frame = PanelContainer.new()
		frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var ring = Pal.ACCENT if i == 1 else Pal.BORDER
		frame.add_theme_stylebox_override("panel", PixBox.make(Pal.OUTLINE, {"ring": ring, "lip": 1, "lip_color": Pal.OUTLINE.lightened(0.08), "pad_h": 4, "pad_v": 4}))
		frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		frame.add_child(_frame(e))
		cell.add_child(frame)
		var tag_row = Kit.hbox(6)
		tag_row.add_child(Kit.vcenter(Kit.tag("THEN" if i == 0 else "NOW", Pal.BORDER if i == 0 else Pal.ACCENT, i == 1, 12)))
		if _is_ref(e):
			var rt = Kit.tag("REF", Pal.GOOD, true, 11)
			rt.set_meta("photo_is_ref", str(e.id))
			tag_row.add_child(Kit.vcenter(rt))
		if PhotoPick.weight_of(e) > 0.0:
			tag_row.add_child(Kit.spacer())
			tag_row.add_child(Kit.vcenter(Kit.label(Fmt.fmt_weight(PhotoPick.weight_of(e), wu), 13, Pal.TEXT, true)))
		cell.add_child(tag_row)
		cell.add_child(_date_keys(list, which, e, rebuild))
		grid.add_child(cell)
	return grid


## A date with a key either side: previous / next check-in with this angle; a tap on the date lists them all.
static func _date_keys(list: Array, which: String, e: Dictionary, rebuild: Callable) -> Control:
	var row = Kit.hbox(4)
	var i = PhotoPick.index_of(list, e.id)
	var prev = Kit.icon_button("chevron_left", _step.bind(list, which, -1, rebuild), "An earlier photo", 34)
	prev.disabled = i <= 0
	prev.set_meta("photo_step", "%s:-1" % which)
	row.add_child(prev)
	var d = LogWidgets.mini_chip(Dates.format_date(str(e.date), {"month": "short", "day": "numeric", "year": "2-digit"}), false, _pick_date.bind(list, which, rebuild), null, 6)
	d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d.clip_text = true
	d.set_meta("photo_date", which)
	row.add_child(d)
	var nxt = Kit.icon_button("chevron_right", _step.bind(list, which, 1, rebuild), "A later photo", 34)
	nxt.disabled = i >= list.size() - 1
	nxt.set_meta("photo_step", "%s:1" % which)
	row.add_child(nxt)
	return row


## Both dates under the overlay, THEN and NOW, each with its keys.
static func _dates(list: Array, then_e: Dictionary, now_e: Dictionary, wu: String, rebuild: Callable) -> Control:
	var grid = Kit.grid(2, 8)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pair = [then_e, now_e]
	for i in range(2):
		var cell = Kit.vbox(4)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var tag_row = Kit.hbox(6)
		tag_row.add_child(Kit.vcenter(Kit.tag("THEN" if i == 0 else "NOW", Pal.BORDER if i == 0 else Pal.ACCENT, i == 1, 12)))
		if PhotoPick.weight_of(pair[i]) > 0.0:
			tag_row.add_child(Kit.spacer())
			tag_row.add_child(Kit.vcenter(Kit.label(Fmt.fmt_weight(PhotoPick.weight_of(pair[i]), wu), 13, Pal.TEXT, true)))
		cell.add_child(tag_row)
		cell.add_child(_date_keys(list, "then" if i == 0 else "now", pair[i], rebuild))
		grid.add_child(cell)
	return grid


## Overlay: one frame, THEN under, NOW over it as much as the fade says; a key held flips to the other. A fade
## key refills this box in place: the same keys in the same places, so nothing moves under the finger.
static func _overlay(then_e: Dictionary, now_e: Dictionary) -> Control:
	var box = Kit.vbox(8)
	_fill_overlay(box, then_e, now_e)
	return box


static func _fill_overlay(box: Control, then_e: Dictionary, now_e: Dictionary) -> void:
	Kit.clear(box)
	var wrap = CenterContainer.new()
	var f = _frame(then_e, false)
	f.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	f.keep_ratio = false
	f.custom_minimum_size = Vector2(270, 360)
	var nid = PhotoPick.photo_of(now_e, angle)
	f.set_over(nid, fade)
	f.over_align = PhotoStore.align_of(nid)
	f.set_meta("photo_overlay", true)
	wrap.add_child(f)
	box.add_child(wrap)
	var keys = []
	for fd in FADES:
		var k = Kit.choice(str(fd[1]), absf(fade - float(fd[0])) < 0.01, _set_fade.bind(float(fd[0]), box, then_e, now_e), Pal.ACCENT, 12)
		k.set_meta("photo_fade", int(round(float(fd[0]) * 100.0)))
		keys.append(k)
	box.add_child(Kit.choice_track(keys))
	var hold = Kit.button("Hold to flip", "secondary", Callable(), "sm", "repeat")
	hold.set_meta("photo_flip_hold", true)
	hold.button_down.connect(func(): f.set_over_alpha(0.0 if fade >= 0.5 else 1.0))
	hold.button_up.connect(func(): f.set_over_alpha(fade))
	box.add_child(hold)
	box.add_child(Kit.para("THEN is under, NOW on top. Pick how much of NOW shows, or hold the key to flip between them.", 11, Pal.MUTED))


static func _set_fade(v: float, box: Control, then_e: Dictionary, now_e: Dictionary) -> void:
	Sfx.tick()
	fade = v
	if is_instance_valid(box):
		_fill_overlay(box, then_e, now_e)


## The flip-book: the angle through every date, oldest first.
static func _flip(list: Array, wu: String) -> Control:
	var box = Kit.vbox(8)
	if flip_at < 0 or flip_at >= list.size():
		flip_at = 0
	var player = FlipPlayer.new()
	player.list = list
	player.wu = wu
	player.angle = angle
	box.add_child(player)
	player.build()
	return box


## The caption under a pair: days apart, the weights and the change, body fat when both have it.
static func _caption(then_e: Dictionary, now_e: Dictionary, wu: String) -> Control:
	var c = PhotoPick.caption(then_e, now_e, wu)
	var chips = Kit.flow(6)
	chips.alignment = FlowContainer.ALIGNMENT_CENTER
	chips.set_meta("photo_caption", str(c.apart))
	chips.add_child(Kit.icon_chip("calendar", str(c.apart), Pal.ACCENT))
	if c.change_kg != null:
		var d = float(c.change_kg)
		chips.add_child(Kit.tag(str(c.change), Pal.GOOD if d < 0.0 else Pal.SECOND, d < 0.0, 12))
	if c.fat_change != null:
		var fd = float(c.fat_change)
		chips.add_child(Kit.tag(str(c.fat_words), Pal.GOOD if fd < 0.0 else Pal.RUN, fd < 0.0, 12))
	return chips


# ---------------------------------------------------------------------------
# The date list, the viewer
# ---------------------------------------------------------------------------

static func _pick_date(list: Array, which: String, rebuild: Callable) -> void:
	Sfx.tap()
	var sh = Kit.sheet("%s photo" % ("Then" if which == "then" else "Now"))
	sh.set_meta("photo_dates", which)
	var wu = App.weight_unit()
	var cur = then_id if which == "then" else now_id
	for k in range(list.size() - 1, -1, -1):
		var e = list[k]
		var r = Kit.row(func():
			if which == "then":
				then_id = str(e.id)
			else:
				now_id = str(e.id)
			sh.close()
			rebuild.call(), Pal.ACCENT if str(e.id) == str(cur) else Pal.BORDER, null, 6, 4)
		var h = Kit.hbox(8)
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var pf = PhotoFrame.make(PhotoPick.photo_of(e, angle), Callable(), PhotoStore.ROW_SIDE)
		pf.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		pf.keep_ratio = false
		pf.custom_minimum_size = Vector2(30, 40)
		h.add_child(pf)
		var w = Kit.clip(PhotoPick.entry_words(e, wu), 13, null, str(e.id) == str(cur))
		w.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(Kit.vcenter(w))
		r.add(h)
		sh.box.add_child(r)
	sh.open()


## One photo, whole, with its date and weight, and keys to the photos of the same angle before and after it.
static func open_viewer(pid) -> void:
	if pid == null:
		return
	var own = PhotoStore.owner_of(pid)
	var sh = Kit.sheet("Progress photo")
	sh.set_meta("photo_viewer", str(pid))
	_fill_viewer(sh, str(pid), own)
	sh.open()


static func _fill_viewer(sh, pid: String, own: Dictionary) -> void:
	Kit.clear(sh.box)
	var big = PhotoFrame.make(pid)
	big.contain = true
	big.keep_ratio = false
	big.custom_minimum_size = Vector2(40, 520)
	sh.box.add_child(big)
	if own.is_empty():
		return
	var a = str(own.angle)
	var list = PhotoPick.with_angle(App.body(), a)
	var i = PhotoPick.index_of(list, own.entry.id)
	var row = Kit.hbox(6)
	var prev = Kit.icon_button("chevron_left", func():
		if i > 0:
			var e = list[i - 1]
			_fill_viewer(sh, str(PhotoPick.photo_of(e, a)), {"entry": e, "angle": a}), "An earlier photo", 40)
	prev.disabled = i <= 0
	row.add_child(prev)
	var w = Kit.clip("%s · %s" % [TT.PHOTO_ANGLE_NAMES[a], PhotoPick.entry_words(own.entry, App.weight_unit())], 13, null, true)
	w.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	w.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	w.set_meta("photo_viewer_caption", true)
	row.add_child(Kit.vcenter(w))
	var nxt = Kit.icon_button("chevron_right", func():
		if i >= 0 and i < list.size() - 1:
			var e = list[i + 1]
			_fill_viewer(sh, str(PhotoPick.photo_of(e, a)), {"entry": e, "angle": a}), "A later photo", 40)
	nxt.disabled = i < 0 or i >= list.size() - 1
	row.add_child(nxt)
	sh.box.add_child(row)
	# (2026-12-03) How this photo is cut wherever it is shown small: the framing sheet.
	var fk = Kit.button("Adjust framing", "secondary", open_framing.bind(pid, func(): _fill_viewer(sh, pid, own)), "md", "target")
	fk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fk.tooltip_text = "Move and zoom how this photo is cut in its small pictures"
	fk.set_meta("photo_frame_key", pid)
	sh.box.add_child(fk)


# ---------------------------------------------------------------------------
# Framing one photo by hand (2026-12-03, the user: "Add a way for me to shift the preview in the body area, still not
# cropped well in preview"). How a photo is cut in every small picture, tile and compare is its line-up transform
# (settings.photoAlign, PhotoFrame.framed). The sheet shows it as the small pictures do (a 3:4 frame) with a drag to
# move it (a finger too: TouchScroll's `tt_pan`), +/- to zoom, the arrows for a pixel at a time, Turn left / right,
# "As taken" and Save. The move is kept so the picture covers the frame (PhotoPick.covered): no dark band at an edge.
# ---------------------------------------------------------------------------

static func open_framing(pid, after: Callable = Callable()) -> void:
	if pid == null:
		return
	Sfx.tap()
	var sh = Kit.sheet("Frame this photo")
	sh.set_meta("photo_framing", str(pid))
	var full = PhotoStore.full(str(pid))
	var tex = Vector2(full.get_width(), full.get_height()) if full != null else Vector2(3, 4)
	var st = {"t": PhotoPick.covered(PhotoStore.align_of(str(pid)), Vector2(3, 4), tex)}
	sh.box.add_child(Kit.para("Drag the photo to move it, + and − to zoom. This is how it shows in the small pictures and the compare; tapping a photo still shows all of it.", 12, Pal.MUTED))
	var wrap = CenterContainer.new()
	var f = PhotoFrame.make(str(pid))
	f.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	f.keep_ratio = false
	f.custom_minimum_size = Vector2(270, 360)
	f.guides = true
	f.align = st.t
	f.set_meta("photo_framing_frame", true)
	wrap.add_child(f)
	sh.box.add_child(wrap)
	# The words, and the photo as small as in the check-in list.
	var under = Kit.hbox(8)
	under.alignment = BoxContainer.ALIGNMENT_CENTER
	var mini = PhotoFrame.make(str(pid), Callable(), PhotoStore.ROW_SIDE)
	mini.framed = false
	mini.keep_ratio = false
	mini.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mini.custom_minimum_size = Vector2(30, 40)
	mini.align = st.t
	mini.set_meta("photo_framing_mini", true)
	under.add_child(mini)
	var words = Kit.clip(PhotoPick.align_words(st.t), 12, Pal.TEXT, true)
	words.set_meta("photo_framing_words", true)
	under.add_child(Kit.vcenter(words))
	sh.box.add_child(under)
	var show = func(t: Dictionary):
		st.t = t
		f.set_align(t)
		mini.set_align(t)
		words.text = PhotoPick.align_words(t)
	f.set_pannable(func(d: Vector2, _done: bool): show.call(PhotoPick.panned(st.t, d, Vector2(3, 4), tex)))
	var nudge = func(dir: String):
		# zoom a little faster than the line-up's keys: 4% a tap
		show.call(PhotoPick.covered(PhotoPick.nudge(st.t, dir, 2 if dir == "in" or dir == "out" else 1), Vector2(3, 4), tex))
	var pad = Kit.hbox(6)
	pad.alignment = BoxContainer.ALIGNMENT_CENTER
	for d in [["arrow_left", "left", "Move left"], ["arrow_up", "up", "Move up"], ["arrow_down", "down", "Move down"], ["arrow_right", "right", "Move right"], ["minus", "out", "Smaller"], ["plus", "in", "Bigger"]]:
		var k = RepeatKey.make(str(d[0]), "", nudge.bind(str(d[1])), str(d[2]))
		k.set_meta("photo_framing_nudge", str(d[1]))
		pad.add_child(k)
	sh.box.add_child(pad)
	var tilt = Kit.hbox(6)
	tilt.alignment = BoxContainer.ALIGNMENT_CENTER
	for d in [["ccw", "Turn left"], ["cw", "Turn right"]]:
		var tk = RepeatKey.make("", str(d[1]), nudge.bind(str(d[0])), str(d[1]), true, 110, 40)
		tk.set_meta("photo_framing_nudge", str(d[0]))
		tilt.add_child(tk)
	sh.box.add_child(tilt)
	var row = Kit.hbox(8)
	var reset = Kit.button("As taken", "ghost", func(): show.call(PhotoPick.clean_align(null)), "sm")
	reset.set_meta("photo_framing_reset", true)
	row.add_child(reset)
	var save = Kit.button("Save", "good", func():
		var ch = {}
		ch[str(pid)] = st.t
		PhotoStore.set_aligns(ch)
		Sfx.pop()
		sh.close()
		if after.is_valid():
			after.call(), "sm", "check")
	save.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save.set_meta("photo_framing_save", true)
	row.add_child(save)
	sh.box.add_child(row)
	sh.open()


# ---------------------------------------------------------------------------
# Line up
# ---------------------------------------------------------------------------

## The sheet: the NOW photo (or THEN) over a ghost of the other, moved and zoomed with nudge keys, saved.
static func open_lineup(then_e: Dictionary, now_e: Dictionary, wu: String, rebuild: Callable) -> void:
	Sfx.tap()
	var sh = Kit.sheet("Line up the photos")
	sh.set_meta("photo_lineup_sheet", true)
	var st = {"which": "now", "t": {}, "then": then_e, "now": now_e, "mode": "keys", "taps": [], "note": ""}
	st.t = PhotoStore.align_of(PhotoPick.photo_of(now_e, angle))
	_fill_lineup(sh, st, rebuild)
	sh.open()


static func _fill_lineup(sh, st: Dictionary, rebuild: Callable) -> void:
	Kit.clear(sh.box)
	var moving = st.now if st.which == "now" else st.then
	var other = st.then if st.which == "now" else st.now
	var mid = PhotoPick.photo_of(moving, angle)
	var oid = PhotoPick.photo_of(other, angle)
	var keys = []
	for w in [["then", "Move THEN"], ["now", "Move NOW"]]:
		var k = Kit.choice(str(w[1]), st.which == str(w[0]), func():
			st.which = str(w[0])
			var mv = st.now if st.which == "now" else st.then
			st.t = PhotoStore.align_of(PhotoPick.photo_of(mv, angle))
			st.taps = []
			st.note = ""
			_fill_lineup(sh, st, rebuild), Pal.ACCENT2, 12)
		keys.append(k)
	sh.box.add_child(Kit.choice_track(keys))
	# Two ways to line up, in the same place: the keys, or two taps on the body.
	var modes = []
	for w in [["keys", "Move by keys"], ["tap", "Two taps"]]:
		var mk = Kit.choice(str(w[1]), str(st.mode) == str(w[0]), func():
			st.mode = str(w[0])
			st.taps = []
			st.note = ""
			_fill_lineup(sh, st, rebuild), Pal.GOOD, 12)
		mk.set_meta("photo_mode", str(w[0]))
		modes.append(mk)
	sh.box.add_child(Kit.choice_track(modes))
	if str(st.mode) == "tap":
		_fill_taps(sh, st, rebuild, mid, oid)
		return
	sh.box.add_child(Kit.para("Move the %s photo until the body sits on the faint one: the same height, the same place. Every compare and the saved picture use it." % ("NOW" if st.which == "now" else "THEN"), 12, Pal.MUTED))
	if str(st.note) != "":
		var nl = Kit.para(str(st.note), 12, Pal.TEXT, true)
		nl.set_meta("photo_tap_note", true)
		sh.box.add_child(nl)
	var wrap = CenterContainer.new()
	var f = PhotoFrame.make(mid)
	f.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	f.keep_ratio = false
	f.custom_minimum_size = Vector2(240, 320)
	f.align = st.t
	f.set_over(oid, 0.45)
	f.over_align = PhotoStore.align_of(oid)
	f.guides = true
	f.set_meta("photo_lineup_frame", true)
	# Both photos' points, when they have them: dots where this photo puts its points, rings where the other's are.
	var mp = PhotoStore.points_of(mid)
	var op = PhotoStore.points_of(oid)
	if mp.size() == 2 and op.size() == 2:
		var otex = PhotoStore.full(oid)
		var osz = Vector2(otex.get_width(), otex.get_height()) if otex != null else Vector2(3, 4)
		var oal = PhotoStore.align_of(oid)
		f.set_marks(mp, [PhotoPick.apply(oal, op[0], Vector2(3, 4), osz), PhotoPick.apply(oal, op[1], Vector2(3, 4), osz)])
	wrap.add_child(f)
	sh.box.add_child(wrap)
	var words = Kit.clip(PhotoPick.align_words(st.t), 12, Pal.TEXT, true)
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.set_meta("photo_align_words", true)
	sh.box.add_child(words)
	var nudge = func(dir: String):
		st.t = PhotoPick.nudge(st.t, dir)
		f.set_align(st.t)
		words.text = PhotoPick.align_words(st.t)
	var pad = Kit.hbox(6)
	pad.alignment = BoxContainer.ALIGNMENT_CENTER
	for d in [["arrow_left", "left", "Move left"], ["arrow_up", "up", "Move up"], ["arrow_down", "down", "Move down"], ["arrow_right", "right", "Move right"], ["minus", "out", "Smaller"], ["plus", "in", "Bigger"]]:
		var k = RepeatKey.make(str(d[0]), "", nudge.bind(str(d[1])), str(d[2]))
		k.set_meta("photo_nudge", str(d[1]))
		pad.add_child(k)
	sh.box.add_child(pad)
	# (2026-11-30) A photo taken at a slant turned straight: half a degree a press.
	var tilt = Kit.hbox(6)
	tilt.alignment = BoxContainer.ALIGNMENT_CENTER
	for d in [["repeat", "ccw", "Turn left", "Turn left"], ["repeat", "cw", "Turn right", "Turn right"]]:
		var tk = RepeatKey.make("", str(d[2]), nudge.bind(str(d[1])), str(d[3]), true, 110, 40)
		tk.set_meta("photo_nudge", str(d[1]))
		tilt.add_child(tk)
	sh.box.add_child(tilt)
	sh.box.add_child(Kit.clip("Hold a key to keep it moving", 11, Pal.MUTED))
	var row = Kit.hbox(8)
	var reset = Kit.button("Reset", "ghost", func():
		st.t = PhotoPick.nudge(st.t, "reset")
		f.set_align(st.t)
		words.text = PhotoPick.align_words(st.t), "sm")
	reset.set_meta("photo_nudge", "reset")
	row.add_child(reset)
	if mp.size() == 2 and op.size() == 2:
		var mt = Kit.button("Match points", "ghost", func():
			st.t = _from_points(mid, oid)
			f.set_align(st.t)
			words.text = PhotoPick.align_words(st.t), "sm")
		mt.set_meta("photo_match_points", true)
		row.add_child(mt)
	var save = Kit.button("Save", "good", func():
		var ch = {}
		ch[str(mid)] = st.t
		PhotoStore.set_aligns(ch)
		Sfx.pop()
		sh.close()
		rebuild.call(), "sm", "check")
	save.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save.set_meta("photo_lineup_save", true)
	row.add_child(save)
	sh.box.add_child(row)


## The transform that puts photo `mid`'s two points on photo `oid`'s (as `oid` is drawn), with `short` when the zoom
## had to stop at 1.
static func _from_points(mid, oid) -> Dictionary:
	var mp = PhotoStore.points_of(mid)
	var op = PhotoStore.points_of(oid)
	if mp.size() != 2 or op.size() != 2:
		return PhotoStore.align_of(mid)
	var mtex = PhotoStore.full(mid)
	var otex = PhotoStore.full(oid)
	var msz = Vector2(mtex.get_width(), mtex.get_height()) if mtex != null else Vector2(3, 4)
	var osz = Vector2(otex.get_width(), otex.get_height()) if otex != null else Vector2(3, 4)
	var oal = PhotoStore.align_of(oid)
	var dst = [PhotoPick.apply(oal, op[0], Vector2(3, 4), osz), PhotoPick.apply(oal, op[1], Vector2(3, 4), osz)]
	return PhotoPick.from_points(mp, dst, Vector2(3, 4), msz)


## Two taps: first the other photo's two points when it has none (once), then this photo's; then the move, zoom and
## turn are worked out and the sheet goes back to the keys with the result on screen, to check, nudge and save.
static func _fill_taps(sh, st: Dictionary, rebuild: Callable, mid, oid) -> void:
	var need_other = PhotoStore.points_of(oid).size() != 2
	var pid = oid if need_other else mid
	var which_words = ("NOW" if st.which == "then" else "THEN") if need_other else ("NOW" if st.which == "now" else "THEN")
	var n = st.taps.size()
	var pw = PhotoPick.POINT_WORDS.get(angle, PhotoPick.POINT_WORDS.front)
	var head = "Tap %d of 2 on the %s photo: %s" % [n + 1, which_words, str(pw[mini(n, 1)][0])]
	var hl = Kit.para(head, 14, Pal.TEXT, true)
	hl.set_meta("photo_tap_step", "%s:%d" % ["other" if need_other else "moving", n + 1])
	sh.box.add_child(hl)
	var sub = "This photo is the one to match. Its two points are kept, so it is asked only once." if need_other else "The game moves, zooms and turns it so these two points sit on the other photo's."
	sh.box.add_child(Kit.para(sub, 12, Pal.MUTED))
	var wrap = CenterContainer.new()
	var f = PhotoFrame.make(pid)
	f.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	f.keep_ratio = false
	f.custom_minimum_size = Vector2(270, 360)
	f.mouse_filter = Control.MOUSE_FILTER_STOP
	f.mouse_default_cursor_shape = Control.CURSOR_CROSS
	f.set_meta("photo_tap_frame", "other" if need_other else "moving")
	f.set_marks(st.taps.duplicate(), [])
	f.on_point = func(p: Array):
		st.taps.append([clampf(float(p[0]), 0.0, 1.0), clampf(float(p[1]), 0.0, 1.0)])
		Sfx.tick()
		if st.taps.size() < 2:
			_fill_lineup(sh, st, rebuild)
			return
		PhotoStore.set_points(str(pid), st.taps)
		st.taps = []
		if need_other:
			_fill_lineup(sh, st, rebuild)
			return
		st.t = _from_points(mid, oid)
		st.mode = "keys"
		st.note = "Lined up from your two points. Check it, nudge if needed, then Save."
		if bool(st.t.get("short", false)):
			st.note += " This photo was taken closer than the other: step back a little next time."
		Sfx.pop()
		_fill_lineup(sh, st, rebuild)
	wrap.add_child(f)
	sh.box.add_child(wrap)
	var row = Kit.hbox(8)
	var again = Kit.button("Start over", "ghost", func():
		st.taps = []
		_fill_lineup(sh, st, rebuild), "sm")
	again.disabled = n == 0
	again.set_meta("photo_tap_again", true)
	again.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(again)
	if not need_other:
		var redo = Kit.button("Retap the other", "ghost", func():
			PhotoStore.set_points(str(oid), [])
			st.taps = []
			_fill_lineup(sh, st, rebuild), "sm")
		redo.set_meta("photo_tap_redo", true)
		redo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(redo)
	sh.box.add_child(row)


# ---------------------------------------------------------------------------
# The picture to keep
# ---------------------------------------------------------------------------

## The before / after picture: the two photos lined up, their dates and weights, the change.
static func picture(then_e: Dictionary, now_e: Dictionary, wu: String) -> Control:
	var p = PanelContainer.new()
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	p.add_theme_stylebox_override("panel", PixBox.window(14, 14, null, 0))
	p.set_meta("tt_paper", true)
	var v = Kit.vbox(8)
	p.add_child(v)
	var cap = PhotoPick.caption(then_e, now_e, wu)
	var head = Kit.label("%s · %s" % [TT.PHOTO_ANGLE_NAMES[angle], str(cap.apart)], 16, Pal.TEXT, true)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(head)
	var row = Kit.hbox(10)
	var pair = [then_e, now_e]
	for i in range(2):
		var cell = Kit.vbox(4)
		var f = _frame(pair[i], false)
		f.keep_ratio = false
		f.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		f.custom_minimum_size = Vector2(240, 320)
		cell.add_child(f)
		var d = Kit.label("%s  %s" % ["THEN" if i == 0 else "NOW", Dates.format_date(str(pair[i].date), {"month": "short", "day": "numeric", "year": "numeric"})], 13, Pal.TEXT, true)
		cell.add_child(d)
		if PhotoPick.weight_of(pair[i]) > 0.0:
			cell.add_child(Kit.label(Fmt.fmt_weight(PhotoPick.weight_of(pair[i]), wu), 13, Pal.MUTED, true))
		row.add_child(cell)
	v.add_child(row)
	var bits = []
	if str(cap.change) != "":
		bits.append(str(cap.change))
	if str(cap.fat_words) != "":
		bits.append(str(cap.fat_words))
	if not bits.is_empty():
		var ch = Kit.label(" · ".join(PackedStringArray(bits)), 15, Pal.TEXT, true)
		ch.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(ch)
	var foot = Kit.label("Tiny Titan", 11, Pal.MUTED)
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_child(foot)
	return p


## Render the picture off screen to a PNG; its path, or "" when it could not be made.
static func save_picture(then_e: Dictionary, now_e: Dictionary, wu: String) -> String:
	var host = Kit.overlay_root
	if host == null or not host.is_inside_tree():
		return ""
	var tree = host.get_tree()
	var vp = SubViewport.new()
	vp.transparent_bg = false
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.size = Vector2i(560, 520)
	var root = Control.new()
	root.theme = Kit.theme()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg = ColorRect.new()
	bg.color = Pal.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var p = picture(then_e, now_e, wu)
	p.position = Vector2(16, 16)
	root.add_child(p)
	vp.add_child(root)
	host.add_child(vp)
	await tree.process_frame
	await tree.process_frame
	var need = p.get_combined_minimum_size()
	p.size = need
	vp.size = Vector2i(int(need.x) + 32, int(need.y) + 32)
	await tree.process_frame
	await tree.process_frame
	await RenderingServer.frame_post_draw
	var img = vp.get_texture().get_image()
	vp.queue_free()
	if img == null or img.is_empty():
		return ""
	var dir = App.recap_dir()
	DirAccess.make_dir_recursive_absolute(dir)
	var path = dir.path_join("before-after-%s-%s-%s.png" % [angle, str(then_e.date), str(now_e.date)])
	if img.save_png(path) != OK:
		return ""
	return path


static func _on_save(then_e: Dictionary, now_e: Dictionary, wu: String) -> void:
	var path = await save_picture(then_e, now_e, wu)
	if path == "":
		Sfx.error()
		App.toast("Could not save the picture.", "bad", "warning")
		return
	Sfx.shutter()
	last_saved = path
	if WebFiles.available():
		# The phone: to the share sheet (Save Image, Messages...). The photos never leave the device otherwise.
		WebFiles.save(path.get_file(), "image/png", FileAccess.get_file_as_bytes(path), "Save or share the picture")
		return
	App.toast("Saved to %s" % path.get_base_dir().get_file().path_join(path.get_file()), "good", "camera")
	if not App.is_test_data():
		OS.shell_show_in_file_manager(ProjectSettings.globalize_path(path))


## The last picture saved (a walkthrough checks it).
static var last_saved: String = ""


## The flip-book's player: the photo, its date and weight, Play / Pause and previous / next. Its own clock
## stops with it (it is freed with the view).
class FlipPlayer extends VBoxContainer:
	var list: Array = []
	var wu: String = "kg"
	var angle: String = "front"
	var _frame: PhotoFrame = null
	var _words: Label = null
	var _play: Button = null
	var _t: float = 0.0

	func build() -> void:
		add_theme_constant_override("separation", 8)
		set_meta("photo_flip", true)
		var wrap = CenterContainer.new()
		_frame = PhotoFrame.make(null, Callable(), PhotoStore.FLIP_SIDE)
		_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		_frame.keep_ratio = false
		_frame.custom_minimum_size = Vector2(270, 360)
		wrap.add_child(_frame)
		add_child(wrap)
		_words = Kit.clip("", 13, null, true)
		_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_words.set_meta("photo_flip_words", true)
		add_child(_words)
		var row = Kit.hbox(8)
		var prev = Kit.icon_button("chevron_left", func(): _go(-1, true), "An earlier photo", 40)
		row.add_child(prev)
		_play = Kit.button("Play", "good", _toggle, "sm", "sun")
		_play.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_play.set_meta("photo_flip_play", true)
		row.add_child(_play)
		var nxt = Kit.icon_button("chevron_right", func(): _go(1, true), "A later photo", 40)
		row.add_child(nxt)
		add_child(row)
		add_child(Kit.para("Every %s photo from the first to the latest. Line them up first for the clearest view." % TT.PHOTO_ANGLE_NAMES[angle].to_lower(), 11, Pal.MUTED))
		_show()
		set_process(PhotoCompare.playing)

	func _show() -> void:
		if list.is_empty():
			return
		var i = clampi(PhotoCompare.flip_at, 0, list.size() - 1)
		var e = list[i]
		var pid = PhotoPick.photo_of(e, angle)
		_frame.set_photo(pid)
		_frame.set_align(PhotoStore.align_of(pid))
		_words.text = "%d of %d · %s" % [i + 1, list.size(), PhotoPick.entry_words(e, wu, false)]
		_play.text = "Pause" if PhotoCompare.playing else "Play"

	func _go(d: int, by_hand: bool) -> void:
		if list.is_empty():
			return
		if by_hand:
			Sfx.tick()
			PhotoCompare.playing = false
			set_process(false)
		var n = list.size()
		PhotoCompare.flip_at = (clampi(PhotoCompare.flip_at, 0, n - 1) + d + n) % n
		_show()

	func _toggle() -> void:
		Sfx.tick()
		PhotoCompare.playing = not PhotoCompare.playing
		_t = 0.0
		set_process(PhotoCompare.playing)
		_show()

	func _process(delta: float) -> void:
		if not PhotoCompare.playing or not is_visible_in_tree():
			return
		_t += delta
		if _t >= PhotoCompare.FLIP_SEC:
			_t = 0.0
			_go(1, false)

	func _exit_tree() -> void:
		set_process(false)
